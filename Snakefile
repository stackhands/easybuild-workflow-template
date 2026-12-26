from hashlib import file_digest, sha256
from snakemake.exceptions import WorkflowError
import json
import os
import re
import shutil
import subprocess
from pathlib import Path
import sys

configfile: "config.yaml"

target = str(config["target"]).strip()
if not target:
    raise ValueError("Set target in config.local.yaml to the allocation's EESSI_SOFTWARE_SUBDIR.")
if any(ch.isspace() for ch in target) or ".." in Path(target).parts or target.startswith("/"):
    raise ValueError(f"Invalid target value: {target!r}")

if config.get("modules"):
    print("warning: modules is not used: eb-local loads EESSI for the target itself.", file=sys.stderr)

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
resolved_robot_paths = []
for robot in robot_paths:
    rp = Path(robot).resolve()
    if not rp.is_dir():
        raise ValueError(f"robot_paths entry is not a directory: {robot}")
    if ":" in robot or ":" in str(rp):
        raise ValueError(f"robot_paths entries (and resolved paths) must not contain ':': {robot} -> {rp}")
    resolved_robot_paths.append(str(rp))
# Every recipe and patch EasyBuild's robot can pick up decides what gets built.
robot_files = sorted(
    str(f)
    for robot in robot_paths
    for f in Path(robot).rglob("*")
    if f.is_file() and f.suffix in {".eb", ".patch"}
)
# Packages whose own code selects wider instructions at run time, for the
# audit eb-local runs on what it installed.
audit_allow = str(config.get("audit_allow") or "")
if audit_allow and not Path(audit_allow).is_file():
    raise ValueError(f"audit_allow is not a file: {audit_allow}")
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


# The pinned stackhands tools from tools.smk (pixi run tools) come first on PATH in
# every job; without them, the tools of the login environment are used.
include: "tools.smk"


def tool_env():
    env = dict(os.environ)
    env["PATH"] = f"{tools_dir}:{env.get('PATH', '')}"
    return env


def check_eb_local():
    """Refuse an eb-local other than the version config.yaml pins."""
    verify_pinned_tools(["eb-local", "eb-keep-logs"])
    want = str(config["eb_local_version"])
    exe = shutil.which("eb-local", path=tool_env()["PATH"])
    if exe is None:
        raise WorkflowError("eb-local is not on PATH; run pixi run tools.")
    line = subprocess.run([exe, "--version"], capture_output=True, text=True, check=True).stdout.split()
    if line[:1] != ["eb-local"] or line[1:2] != [want]:
        raise WorkflowError(f"Expected eb-local {want}; {exe} is {' '.join(line[:2]) or 'unknown'}.")


def _verify_input_hashes(expected_hashes):
    if not expected_hashes:
        return
    for path_str, expected in sorted(expected_hashes.items()):
        actual = _sha256_file(path_str)
        if actual != expected:
            raise WorkflowError(
                f"Input {path_str} changed since planning: SHA-256 {actual}, expected {expected}"
            )


def _format_robot_arg(robot_dirs):
    resolved = []
    for r in robot_dirs:
        rp = str(Path(r).resolve())
        if ":" in rp:
            raise WorkflowError(f"Resolved robot path contains ':': {rp}")
        resolved.append(rp)
    return "--robot=" + ":".join(resolved)


def eb_local_build(*, prefix, recipe, name, logdir, robot, options, log, expected_hashes=None, parallel=None):
    """Build recipe into prefix for the target under eb-keep-logs run.

    eb-local builds natively on a node of the target and behind a CPU mask
    elsewhere, and audits what it installed. eb-keep-logs keeps the output in
    logdir/<name>.stdout.log and, when the build fails, its EasyBuild logs.
    parallel is the core count of this build; threads applies without it.
    """
    check_eb_local()
    _verify_input_hashes(expected_hashes)
    seed_pinned_files(source_dir)
    build = (["--workstation"] if workstation else []) + ["--cpu-target", target]
    if audit_allow:
        build += ["--audit-allow", str(Path(audit_allow).resolve())]
    build += [recipe, f"--sourcepath={source_dir}", f"--max-parallel={parallel or threads}"]
    if robot:
        build.append(_format_robot_arg(robot))
    env = tool_env()
    env["EB_LOCAL_PREFIX"] = str(prefix)
    cmd = [
        "eb-keep-logs", "run",
        "--name", str(name),
        "--log-dir", str(logdir),
        "--tmp-logdir", f"{prefix}/.eb-local/logs",
        "--", "eb-local", *build, *options,
    ]
    Path(log).parent.mkdir(parents=True, exist_ok=True)
    with open(log, "w") as out:
        subprocess.run(cmd, env=env, stdout=out, stderr=subprocess.STDOUT, check=True)


def smoke_check(*, prefix, module, command, expected, regex=False, log):
    """Run command in module's environment; return its output.

    eb-local dev --json gives the environment the module loads in. The
    command must resolve inside prefix, and its output must equal expected,
    or with regex, contain a match for it.
    """
    verify_pinned_tools(["eb-local"])
    env = tool_env()
    env["EB_LOCAL_PREFIX"] = str(prefix)
    with open(log, "w") as out:
        change = subprocess.run(["eb-local", "dev", "--json", module], env=env,
            capture_output=True, text=True)
        out.write(change.stderr)
        if change.returncode:
            raise WorkflowError(f"eb-local dev {module} failed; see {log}")
        doc = json.loads(change.stdout)
        for var in doc["set"]:
            env[var["name"]] = var["value"]
        for name in doc["unset"]:
            env.pop(name, None)
        exe = shutil.which(command[0], path=env.get("PATH", ""))
        if exe is None:
            raise WorkflowError(f"{command[0]} is not on PATH after loading {module}")
        if not Path(exe).resolve().is_relative_to(Path(prefix)):
            raise WorkflowError(f"{exe} is outside the owned prefix {prefix}")
        ran = subprocess.run([str(Path(exe).resolve()), *command[1:]], env=env,
            capture_output=True, text=True)
        out.write(ran.stdout + ran.stderr)
    got = ran.stdout.rstrip("\n")
    ok = re.search(expected, got) is not None if regex else got == expected
    if ran.returncode or not ok:
        how = "does not match" if regex else "is not"
        raise WorkflowError(f"Smoke-test output (status {ran.returncode}) {how} {expected!r}:\n{got}")
    return got


settings = {
    key: config[key]
    for key in ("target", "eb_local_version", "source_dir", "module")
}
# smoke_command and expected_output decide the check, not what is installed:
# they are parameters of rule smoke, which Snakemake reruns when they change,
# and changing them leaves the installed prefix where it is. threads is the
# same: how many cores build a package does not change what is installed, so
# moving to a bigger node reuses the prefix.
settings["target"] = target
# How a build is run is part of what it installs.
procedure = "eb-local --cpu-target, eb-keep-logs run"
settings["procedure"] = procedure
if robot_paths:
    settings["robot_paths"] = robot_paths
if eb_options:
    settings["eb_options"] = eb_options
if workstation:
    settings["workstation"] = True
if audit_allow:
    settings["audit_allow"] = audit_allow
tools_manifest_sha256 = _tools_manifest_sha256()
settings["tools_yaml_sha256"] = tools_manifest_sha256
settings["files"] = {
    Path(name).as_posix(): _sha256_file(name)
    for name in sorted({recipe, *sources, *robot_files, *([audit_allow] if audit_allow else [])})
}
single_input_hashes = {
    name: _sha256_file(name)
    for name in sorted({recipe, *sources, *robot_files, *([audit_allow] if audit_allow else [])})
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
if not isinstance(ledger, dict) or set(ledger) - {"log", "key", "public_key", "actor", "stack"}:
    raise ValueError("ledger must be a mapping with log, key, public_key, actor and, optionally, stack.")


# Stack mode: a `stack:` mapping builds several recipes into one shared prefix
# (rules in stack.smk). Without it the single-recipe rules below apply.
stack = None
if config.get("stack"):
    import tempfile
    from dataclasses import dataclass, make_dataclass

    def _stack_build_name(self) -> str:
        return self.recipe_file or self.recipe

    StackEntry = make_dataclass(
        "StackEntry",
        [
            ("id", str),
            ("recipe", str),
            ("recipe_file", str | None),
            ("module", str),
            ("robot", list),
            ("robot_files", list),
            ("eb_options", list),
            ("needs", list),
            ("smoke", dict | None),
            ("targets", list | None),
            ("sources", list),
            ("hash", str),
            ("smoke_hash", str),
            ("input_hashes", dict),
        ],
        namespace={"build_name": property(_stack_build_name)},
    )

    @dataclass
    class StackManifest:
        prefix: Path
        entries: list
        skipped: list
        serial: bool
        lock_wait: int
        status: dict
        status_text: str
        plan: str

        def by_id(self) -> dict:
            return {e.id: e for e in self.entries}

        def installed_path(self, entry: StackEntry) -> Path:
            return self.prefix / ".stack" / "installed" / f"{entry.id}.{entry.hash}"

        def verified_path(self, entry: StackEntry) -> Path:
            return self.prefix / ".stack" / "verified" / f"{entry.id}.{entry.smoke_hash}"

    def _stack_binary() -> Path:
        named = os.environ.get("WORKFLOW_STACK")
        if named:
            return Path(named)
        base = Path(workflow.basedir)
        built = base / "zig-out" / "bin" / "stack"
        if built.is_file():
            return built
        zig = shutil.which("zig")
        if zig is None:
            raise WorkflowError("stack mode needs the stack binary: install Zig and run zig build stack in the workflow directory, or set WORKFLOW_STACK")
        done = subprocess.run([zig, "build", "stack"], cwd=base, capture_output=True, text=True)
        if done.returncode != 0 or not built.is_file():
            raise WorkflowError(f"zig build stack failed: {done.stderr.strip()}")
        return built

    request = {
        "stack": config["stack"],
        "target": target,
        "workstation": workstation,
        "helper": str(config["eb_local_version"]),
        "procedure": procedure,
        "source_dir": str(source_dir),
        "base_robot": list(resolved_robot_paths),
        "base_options": list(eb_options),
        "audit_allow": audit_allow,
        "audit_allow_sha256": _sha256_file(audit_allow) if audit_allow else "",
        "tools_yaml_sha256": tools_manifest_sha256,
    }
    with tempfile.TemporaryDirectory(prefix="workflow-stack-") as scratch:
        request_file = Path(scratch) / "request.json"
        request_file.write_text(json.dumps(request))
        # stderr carries filesystem paths. Python decodes those bytes with surrogateescape.
        done = subprocess.run(
            [str(_stack_binary()), "load", str(request_file)],
            capture_output=True,
            text=True,
            errors="surrogateescape",
        )
    if done.returncode != 0:
        raise ValueError(done.stderr.strip())
    loaded = json.loads(done.stdout)
    stack = StackManifest(
        prefix=Path(loaded["prefix"]),
        entries=[
            StackEntry(**{**e, "input_hashes": dict(e["input_hashes"])})
            for e in loaded["entries"]
        ],
        skipped=loaded["skipped"],
        serial=loaded["serial"],
        lock_wait=loaded["lock_wait"],
        status=loaded["status"],
        status_text=loaded["status_text"],
        plan=loaded["plan"],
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
        (lambda wildcards: _stack_inputs(wildcards)) if stack else f"{work}/verified.txt"


rule install:
    input:
        recipe=recipe,
        sources=sources,
        robot=robot_files,
        audit_allow=[audit_allow] if audit_allow else [],
        tools=tools_stamp,
    output:
        installed
    log:
        f"{work}/install.log"
    threads: threads
    resources:
        **job_resources
    params:
        prefix=str(prefix),
        name=Path(recipe).stem,
        logdir=str(Path(work).resolve() / "logs"),
        expected_hashes=dict(single_input_hashes),
    run:
        options = list(eb_options)
        if not {"--rebuild", "--force", "-f"} & set(options):
            options.append("--rebuild")
        eb_local_build(prefix=params.prefix, recipe=input.recipe, name=params.name,
            logdir=params.logdir, robot=list(resolved_robot_paths),
            options=options, log=log[0], expected_hashes=params.expected_hashes)
        Path(output[0]).write_text(f"{prefix}\n")


rule smoke:
    input:
        installed,
        tools=tools_stamp,
    output:
        f"{work}/verified.txt"
    log:
        f"{work}/verify.log"
    resources:
        **job_resources
    params:
        application=config["module"],
        command=smoke_command,
        expected=str(config["expected_output"]),
    run:
        got = smoke_check(prefix=prefix, module=params.application, command=params.command,
            expected=params.expected, log=log[0])
        Path(output[0]).write_text(got + "\n")


rule export_closure:
    # The receipt eb-local prints names the closure id and archive digest
    # the ledger records.
    input:
        f"{work}/verified.txt",
        tools=tools_stamp,
    output:
        closure_output,
        f"{closure_output}.json",
    log:
        f"{work}/closure-export.log"
    resources:
        **job_resources
    params:
        prefix=str(prefix),
        application=config["module"],
    run:
        verify_pinned_tools(["eb-local"])
        env = tool_env()
        env["EB_LOCAL_PREFIX"] = params.prefix
        cmd = ["eb-local", "closure", "export", params.application, "-o", output[0]]
        if closure_sign_key:
            cmd += ["--sign", closure_sign_key]
        cmd.append("--json")
        Path(output[1]).parent.mkdir(parents=True, exist_ok=True)
        Path(log[0]).parent.mkdir(parents=True, exist_ok=True)
        with open(output[1], "w") as receipt_out, open(log[0], "w") as err_out:
            subprocess.run(cmd, env=env, stdout=receipt_out, stderr=err_out, check=True)


rule ledger:
    # One call records the archive in the signed RFC 9162 log and writes its
    # inclusion proof; a second checks the archive against that proof, as a
    # receiver would. Both read only files, so no stack is loaded.
    input:
        archive=closure_output,
        receipt=f"{closure_output}.json",
        tools=tools_stamp,
    output:
        f"{closure_output}.ledger-proof.json"
    log:
        f"{work}/ledger.log"
    params:
        application=config["module"],
        stack=str(ledger.get("stack") or "2026.06"),
        target=target,
        prefix=str(prefix),
        log=str(Path(str(ledger.get("log", ""))).expanduser()),
        head=str(Path(str(ledger.get("log", ""))).expanduser()) + ".head.json",
        key=str(Path(str(ledger.get("key", ""))).expanduser()),
        public_key=str(Path(str(ledger.get("public_key", ""))).expanduser()),
        actor=str(ledger.get("actor", "")),
    run:
        if not all(ledger.get(k) for k in ("log", "key", "public_key", "actor")):
            raise ValueError("Set ledger.log, ledger.key, ledger.public_key and ledger.actor to use the ledger rule.")
        verify_pinned_tools(["eb-stack", "eb-local"])
        env = tool_env()
        Path(log[0]).parent.mkdir(parents=True, exist_ok=True)
        with open(log[0], "w") as out:
            subprocess.run(
                [
                    "eb-stack", "ledger", "ingest-closure",
                    "--log", params.log,
                    "--export", input.receipt,
                    "--module", params.application,
                    "--stack", params.stack,
                    "--target", params.target,
                    "--actor", params.actor,
                    "--location", params.prefix,
                    "--key", params.key,
                    "--head-out", params.head,
                    "--public-key", params.public_key,
                    "--proof-out", output[0],
                ],
                env=env, stdout=out, stderr=subprocess.STDOUT, check=True,
            )
            subprocess.run(
                [
                    "eb-local", "closure", "verify", input.archive,
                    "--ledger-proof", output[0],
                    "--ledger-pubkey", params.public_key,
                ],
                env=env, stdout=out, stderr=subprocess.STDOUT, check=True,
            )


rule publish:
    # eb-local promotes the verified build when the project lacks the
    # module, and otherwise rebuilds it beside the live tree with
    # eb-staged-rebuild, which exchanges the trees; eb-keep-logs keeps the
    # output and, on failure, the EasyBuild logs.
    input:
        f"{work}/verified.txt",
        recipe=recipe,
        robot=robot_files,
        tools=tools_stamp,
    output:
        f"{work}/published.json"
    log:
        f"{work}/publish.log"
    threads: threads
    resources:
        **job_resources
    params:
        prefix=str(prefix),
        application=config["module"],
        name=Path(recipe).stem + ".publish",
        logdir=str(Path(work).resolve() / "logs"),
        # eb-staged-rebuild refuses a state root under any symlink, and sites
        # often reach shared storage through one (/project -> /gpfs/...).
        project=str(Path(str(publish["project"])).expanduser().resolve()) if publish.get("project") else "",
    run:
        if not publish.get("project"):
            raise ValueError("Set publish.project to the shared tree to use the publish rule.")
        check_eb_local()
        verify_pinned_tools(["eb-staged-rebuild"])
        Path(params.project).mkdir(parents=True, exist_ok=True)
        staged = ["--verify", "--build-dir", os.environ.get("TMPDIR") or f"{params.project}/.build"]
        if publish.get("ledger_config"):
            staged += ["--ledger-config", str(Path(str(publish["ledger_config"])).expanduser())]
        options = [w for s in staged for w in ("--staged", s)]
        rebuild = [input.recipe, f"--parallel={threads}"]
        if resolved_robot_paths:
            rebuild.append(_format_robot_arg(resolved_robot_paths))
        rebuild += eb_options
        ebtmp = Path(params.logdir) / "publish-eb-tmp"
        ebtmp.mkdir(parents=True, exist_ok=True)
        env = tool_env()
        env["EB_LOCAL_PREFIX"] = params.prefix
        env["EASYBUILD_TMPDIR"] = str(ebtmp)
        cmd = [
            "eb-keep-logs", "run",
            "--name", params.name,
            "--log-dir", params.logdir,
            "--tmp-logdir", str(ebtmp),
            "--",
            "eb-local", "closure", "publish", params.application,
            "--to", params.project,
            "--target", target,
            "--json", *options, "--", *rebuild,
        ]
        Path(log[0]).parent.mkdir(parents=True, exist_ok=True)
        ran = subprocess.run(cmd, env=env, capture_output=True, text=True)
        Path(log[0]).write_text(ran.stdout + ran.stderr)
        if ran.returncode:
            raise WorkflowError(f"publish failed (status {ran.returncode}); see {log[0]}")
        stdout_lines = [ln for ln in ran.stdout.splitlines() if ln.strip()]
        if not stdout_lines:
            raise WorkflowError(f"publish produced no JSON receipt on stdout; see {log[0]}")
        doc = json.loads(stdout_lines[-1])
        if not isinstance(doc, dict) or doc.get("kind") != "closure-publish":
            raise WorkflowError(
                f"Unexpected publish receipt on stdout (expected kind='closure-publish'): {doc!r}"
            )
        Path(output[0]).write_text(json.dumps(doc) + "\n")


include: "stack.smk"
