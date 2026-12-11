from hashlib import file_digest, sha256
import json
import shlex
from pathlib import Path
import sys

configfile: "config.yaml"

target = str(config["target"]).strip()
if not target:
    raise ValueError("Set target in config.local.yaml to the allocation's EESSI_SOFTWARE_SUBDIR.")
if any(ch.isspace() for ch in target) or ".." in Path(target).parts or target.startswith("/"):
    raise ValueError(f"Invalid target value: {target!r}")

modules = config["modules"]
if not isinstance(modules, list) or not all(isinstance(m, str) and m for m in modules):
    raise ValueError("modules must be a list of non-empty module names.")

smoke_command = config["smoke_command"]
if not isinstance(smoke_command, list) or not smoke_command or not all(isinstance(c, str) and c for c in smoke_command):
    raise ValueError("smoke_command must be a non-empty list of command arguments.")

threads = int(config["threads"])
if threads < 1:
    raise ValueError(f"threads must be >= 1, got {threads}")

recipe = config["recipe"]
sources = config["sources"]
if not isinstance(sources, list):
    raise ValueError("sources must be a list of paths.")
source_dir = Path(config["source_dir"]).resolve()
for source in sources:
    if not Path(source).resolve().is_relative_to(source_dir):
        raise ValueError(f"Source is outside source_dir: {source}")


robot_paths = config.get("robot_paths") or []
if not isinstance(robot_paths, list) or not all(isinstance(r, str) and r for r in robot_paths):
    raise ValueError("robot_paths must be a list of directories.")
for robot in robot_paths:
    if not Path(robot).is_dir():
        raise ValueError(f"robot_paths entry is not a directory: {robot}")
if any(":" in robot for robot in robot_paths):
    raise ValueError("robot_paths entries must not contain ':'.")
# Every recipe and patch EasyBuild's robot can pick up decides what gets built.
robot_files = sorted(
    str(f)
    for robot in robot_paths
    for f in Path(robot).rglob("*")
    if f.is_file() and f.suffix in {".eb", ".patch"}
)
workstation = bool(config.get("workstation", False))
# Settings for `--profile profiles/submit`, where Snakemake itself calls sbatch.
slurm = config.get("slurm") or {}
if not isinstance(slurm, dict):
    raise ValueError("slurm must be a mapping.")
unknown = set(slurm) - {"partition", "account", "runtime", "cpus_per_task", "mem_mb", "mem_mb_per_cpu", "constraint", "extra"}
if unknown:
    raise ValueError(f"Unknown slurm settings: {sorted(unknown)}")
job_resources = {
    name: slurm[key]
    for key, name in (
        ("partition", "slurm_partition"),
        ("account", "slurm_account"),
        ("runtime", "runtime"),
        ("cpus_per_task", "cpus_per_task"),
        ("mem_mb", "mem_mb"),
        ("mem_mb_per_cpu", "mem_mb_per_cpu"),
        ("constraint", "constraint"),
        ("extra", "slurm_extra"),
    )
    if slurm.get(key) not in (None, "")
}
eb_options = config.get("eb_options") or []
if not isinstance(eb_options, list) or not all(isinstance(o, str) and o for o in eb_options):
    raise ValueError("eb_options must be a list of EasyBuild options.")


def _sha256_file(path_str: str) -> str:
    p = Path(path_str)
    if not p.is_file():
        raise FileNotFoundError(f"Required workflow input does not exist: {path_str}")
    with p.open("rb") as fh:
        return file_digest(fh, "sha256").hexdigest()


# Snakemake's {x:q} drops an empty string from the command line instead of
# quoting it, and every positional argument of owned.sh after it moves one
# place left. Values that may be empty are quoted here and used without :q.
def arg(value):
    return shlex.quote(str(value))


settings = {
    key: config[key]
    for key in ("modules", "target", "eb_local_version", "source_dir", "module")
}
# smoke_command and expected_output decide the check, not what is installed:
# they are parameters of rule smoke, which Snakemake reruns when they change,
# and changing them leaves the installed prefix where it is. threads is the
# same: how many cores build a package does not change what is installed, so
# moving to a bigger node reuses the prefix.
settings["target"] = target
if robot_paths:
    settings["robot_paths"] = robot_paths
if eb_options:
    settings["eb_options"] = eb_options
if workstation:
    settings["workstation"] = True
settings["files"] = {
    Path(name).as_posix(): _sha256_file(name)
    for name in sorted({recipe, *sources, *robot_files, "scripts/owned.sh"})
}
identity = sha256(json.dumps(settings, sort_keys=True).encode()).hexdigest()[:20]
prefix = Path(config["install_root"]).expanduser().resolve() / identity
installed = str(prefix / ".workflow-installed")
work = f".work/{identity}"
closure_output = config.get("closure_output") or f"{work}/closure.tar.zst"
closure_sign_key = str(config.get("closure_sign_key") or "")
publish = config.get("publish") or {}
if not isinstance(publish, dict) or set(publish) - {"project", "ledger_config"}:
    raise ValueError("publish must be a mapping with project and, optionally, ledger_config.")
ledger = config.get("ledger") or {}
if not isinstance(ledger, dict) or set(ledger) - {"log", "key", "public_key", "actor"}:
    raise ValueError("ledger must be a mapping with log, key, public_key and actor.")


# Stack mode: a `stack:` mapping builds several recipes into one shared prefix
# (rules in stack.smk). Without it the single-recipe rules below apply.
stack = None
if config.get("stack"):
    sys.path.insert(0, str(Path(workflow.basedir) / "scripts"))
    import stack as stacklib

    stack = stacklib.load(
        config["stack"],
        target=target,
        workstation=workstation,
        site_modules=modules,
        helper=str(config["eb_local_version"]),
        source_dir=source_dir,
        base_robot=[str(Path(r).resolve()) for r in robot_paths],
        base_options=eb_options,
    )
    stack_goal = [
        str(stack.verified_path(e) if e.smoke else stack.installed_path(e)) for e in stack.entries
    ]


localrules: all

_cores = getattr(workflow, "_cores", None)
if workflow.is_main_process and not workflow.local_exec and _cores is not None and _cores < threads:
    print(
        f"warning: --cores {_cores} is below threads {threads}; "
        "every build job will run with that many threads. "
        "Pass --cores (profiles/submit sets it).",
        file=sys.stderr,
    )


rule all:
    input:
        stack_goal if stack else f"{work}/verified.txt"


rule install:
    input:
        recipe=recipe,
        sources=sources,
        robot=robot_files,
        worker="scripts/owned.sh",
    output:
        installed
    log:
        f"{work}/install.log"
    threads: threads
    resources:
        **job_resources
    params:
        modules=modules,
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        source_dir=str(source_dir),
        robot=arg(":".join(str(Path(r).resolve()) for r in robot_paths)),
        eb_options=(["--workstation"] if workstation else []) + eb_options,
        logdir=str(Path(work).resolve() / "logs"),
    shell:
        "WORKFLOW_LOGDIR={params.logdir:q} bash {input.worker:q} install {params.prefix:q} {params.target:q} {params.helper:q} "
        "{output:q} {input.recipe:q} {params.source_dir:q} {threads} {params.robot} "
        "{params.modules:q} -- {params.eb_options:q} > {log:q} 2>&1"


rule smoke:
    input:
        installed,
        worker="scripts/owned.sh",
    output:
        f"{work}/verified.txt"
    log:
        f"{work}/verify.log"
    resources:
        **job_resources
    params:
        modules=modules,
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        application=config["module"],
        command=smoke_command,
        expected=arg(config["expected_output"]),
    shell:
        "bash {input.worker:q} smoke {params.prefix:q} {params.target:q} {params.helper:q} "
        "{output:q} {params.application:q} {params.expected} {params.modules:q} -- {params.command:q} > {log:q} 2>&1"


rule export_closure:
    input:
        f"{work}/verified.txt",
        worker="scripts/owned.sh",
    output:
        closure_output
    log:
        f"{work}/closure-export.log"
    resources:
        **job_resources
    params:
        modules=modules,
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        application=config["module"],
        sign_arg=f"--sign={closure_sign_key}" if closure_sign_key else "--no-sign",
    shell:
        "bash {input.worker:q} export {params.prefix:q} {params.target:q} {params.helper:q} "
        "{output:q} {params.application:q} {params.sign_arg:q} {params.modules:q} > {log:q} 2>&1"


rule ledger:
    input:
        closure_output,
        worker="scripts/owned.sh",
    output:
        f"{closure_output}.ledger-proof.json"
    log:
        f"{work}/ledger.log"
    resources:
        **job_resources
    params:
        modules=modules,
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        application=config["module"],
        log=str(Path(str(ledger.get("log", ""))).expanduser()),
        key=str(Path(str(ledger.get("key", ""))).expanduser()),
        public_key=str(Path(str(ledger.get("public_key", ""))).expanduser()),
        actor=arg(ledger.get("actor", "")),
    run:
        if not all(ledger.get(k) for k in ("log", "key", "public_key", "actor")):
            raise ValueError("Set ledger.log, ledger.key, ledger.public_key and ledger.actor to use the ledger rule.")
        shell(
            "bash {input.worker:q} ledger {params.prefix:q} {params.target:q} {params.helper:q} "
            "{output:q} {params.application:q} {input[0]:q} {params.log:q} {params.key:q} "
            "{params.public_key:q} {params.actor} {params.modules:q} > {log:q} 2>&1"
        )


rule publish:
    input:
        f"{work}/verified.txt",
        recipe=recipe,
        robot=robot_files,
        worker="scripts/owned.sh",
    output:
        f"{work}/published.txt"
    log:
        f"{work}/publish.log"
    threads: threads
    resources:
        **job_resources
    params:
        modules=modules,
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        application=config["module"],
        # eb-staged-rebuild refuses a state root under any symlink, and sites
        # often reach shared storage through one (/project -> /gpfs/...).
        project=str(Path(str(publish["project"])).expanduser().resolve()) if publish.get("project") else "",
        robot=arg(":".join(str(Path(r).resolve()) for r in robot_paths)),
        ledger_config=arg(Path(str(publish["ledger_config"])).expanduser() if publish.get("ledger_config") else ""),
        eb_options=eb_options,
        logdir=str(Path(work).resolve() / "logs"),
    run:
        if not publish.get("project"):
            raise ValueError("Set publish.project to the shared tree to use the publish rule.")
        shell(
            "WORKFLOW_LOGDIR={params.logdir:q} bash {input.worker:q} publish {params.prefix:q} {params.target:q} {params.helper:q} "
            "{output:q} {params.application:q} {input.recipe:q} {params.project:q} {params.robot} "
            "{threads} {params.ledger_config} {params.modules:q} -- {params.eb_options:q} > {log:q} 2>&1"
        )


include: "stack.smk"
