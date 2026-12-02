from hashlib import sha256
import json
from pathlib import Path

configfile: "config.yaml"

target = config["target"]
if not target:
    raise ValueError("Set target in config.local.yaml to the allocation's EESSI_SOFTWARE_SUBDIR.")
if not config["smoke_command"]:
    raise ValueError("smoke_command must contain the installed executable.")

recipe = config["recipe"]
sources = config["sources"]
source_dir = Path(config["source_dir"]).resolve()
for source in sources:
    if not Path(source).resolve().is_relative_to(source_dir):
        raise ValueError(f"Source is outside source_dir: {source}")

settings = {
    key: config[key] for key in ("modules", "target", "eb_local_version", "threads", "source_dir", "module", "smoke_command", "expected_output")
}
settings["files"] = {
    name: sha256(Path(name).read_bytes()).hexdigest()
    for name in [recipe, *sources, "scripts/owned.sh"]
}
identity = sha256(json.dumps(settings, sort_keys=True).encode()).hexdigest()[:20]
prefix = Path(config["install_root"]).expanduser().resolve() / identity
installed = str(prefix / ".workflow-installed")
work = f".work/{identity}"


rule all:
    input:
        f"{work}/verified.txt"


rule install:
    input:
        recipe=recipe,
        sources=sources,
        worker="scripts/owned.sh",
    output:
        installed
    log:
        f"{work}/install.log"
    threads: config["threads"]
    params:
        modules=config["modules"],
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        source_dir=str(source_dir),
    shell:
        "bash {input.worker:q} install {params.prefix:q} {params.target:q} {params.helper:q} "
        "{output:q} {input.recipe:q} {params.source_dir:q} {threads} {params.modules:q} > {log:q} 2>&1"


rule smoke:
    input:
        installed,
        worker="scripts/owned.sh",
    output:
        f"{work}/verified.txt"
    log:
        f"{work}/verify.log"
    params:
        modules=config["modules"],
        target=target,
        helper=str(config["eb_local_version"]),
        prefix=str(prefix),
        application=config["module"],
        command=config["smoke_command"],
        expected=config["expected_output"],
    shell:
        "bash {input.worker:q} smoke {params.prefix:q} {params.target:q} {params.helper:q} "
        "{output:q} {params.application:q} {params.expected:q} {params.modules:q} -- {params.command:q} > {log:q} 2>&1"
