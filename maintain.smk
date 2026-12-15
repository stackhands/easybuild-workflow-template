# What this repository keeps that a person regenerates, not what a run
# builds: the example source tarball and the eOn recipes. Run with
#   pixi run maintain example_source
#   pixi run maintain eon_plan --config variant=core
# Neither is an input of the Snakefile's rules, so regenerating them never
# starts a rebuild by itself.
import gzip
import hashlib
import io
import json
import os
import shutil
import subprocess
import tarfile
from pathlib import Path

import yaml
from snakemake.exceptions import WorkflowError

here = Path(workflow.basedir)
cache = Path(os.environ.get("EON_PLAN_CACHE") or Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "eon-plan")
variant = str(config.get("variant", "core"))
tools = Path(os.environ.get("WORKFLOW_TOOLS") or here / ".tools/bin").resolve()


def eb_stack(*args, **kw):
    exe = shutil.which("eb-stack", path=f"{tools}:{os.environ.get('PATH', '')}")
    if exe is None:
        raise WorkflowError("eb-stack is not on PATH; run pixi run tools")
    return subprocess.run([exe, *map(str, args)], check=True, **kw)


def fetch(dest, url, ref):
    """dest at ref, fetched alone: a shallow clone of one commit or tag."""
    if not (dest / ".git").is_dir():
        subprocess.run(["git", "init", "-q", str(dest)], check=True)
        subprocess.run(["git", "-C", str(dest), "remote", "add", "origin", url], check=True)
    subprocess.run(["git", "-C", str(dest), "fetch", "-q", "--depth", "1", "origin", ref], check=True)
    subprocess.run(["git", "-C", str(dest), "checkout", "-q", "FETCH_HEAD"], check=True)


# The program's mode in each committed example archive; 1.0 predates the
# executable bit for group and others.
program_mode = {"1.0": 0o744}


rule example_source:
    # Byte-for-byte the committed tarball from the same payload, whatever the
    # umask, owner, clock or checkout modes: names sorted, times 0, owner 0,
    # directories 0755, the program 0744 (1.0) or 0755, other files 0644,
    # and gzip without a name or time (RFC 1952 OS=Unix, 0x03).
    #   pixi run maintain sources/workflow-hello-1.1.tar.gz
    input:
        sorted(str(p) for p in (here / "examples/payload").rglob("*"))
    output:
        "sources/workflow-hello-{version}.tar.gz"
    wildcard_constraints:
        version=r"[0-9]+(\.[0-9]+)*"
    params:
        mode=lambda w: program_mode.get(w.version, 0o755),
    run:
        payload = here / "examples/payload"
        prefix = f"workflow-hello-{wildcards.version}"
        buf = io.BytesIO()
        with gzip.GzipFile(filename="", mode="wb", fileobj=buf, mtime=0, compresslevel=6) as gz:
            with tarfile.open(fileobj=gz, mode="w", format=tarfile.GNU_FORMAT) as tf:
                items = [payload] + sorted(payload.rglob("*"), key=lambda p: p.relative_to(payload).as_posix())
                for item in items:
                    rel = item.relative_to(payload).as_posix()
                    arcname = prefix if rel == "." else f"{prefix}/{rel}"
                    ti = tf.gettarinfo(str(item), arcname=arcname)
                    ti.uid = 0
                    ti.gid = 0
                    ti.uname = ""
                    ti.gname = ""
                    ti.mtime = 0
                    if item.is_dir():
                        ti.mode = 0o755
                    elif item.parent.name == "bin":
                        ti.mode = params.mode
                    else:
                        ti.mode = 0o644
                    if item.is_file():
                        with item.open("rb") as fh:
                            tf.addfile(ti, fh)
                    else:
                        tf.addfile(ti)
        raw = bytearray(buf.getvalue())
        raw[9] = 0x03  # RFC 1952 OS=Unix, matching GNU gzip -n byte-for-byte
        out_path = Path(output[0])
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_bytes(raw)
        digest = hashlib.sha256(raw).hexdigest()
        print(f"{digest}  {output[0]}")


rule example_sources:
    # Every example archive the recipes and the stack example use.
    input:
        expand("sources/workflow-hello-{version}.tar.gz", version=["1.0", "1.1", "1.2"])


rule eon_plan:
    # eb-stack ports the conda-forge recipes to easyconfigs for the stack
    # policy, then checks the root recipe against what it resolves to.
    input:
        "examples/eon/plan.yaml",
        "examples/eon/stacks/foss-2026.1.toml",
        f"examples/eon/packages/eon-{variant}.toml",
    output:
        directory(f"examples/eon/plans/{variant}"),
    run:
        pins = yaml.safe_load(Path(input[0]).read_text())
        eon = here / "examples/eon"
        for name, pin in pins["feedstocks"].items():
            fetch(cache / "feedstocks" / name, pin["url"], pin["commit"])
        fetch(cache / "easybuild-easyconfigs", pins["easybuild"]["url"], pins["easybuild"]["ref"])
        easyconfigs = cache / "easybuild-easyconfigs/easybuild/easyconfigs"
        catalog = cache / "catalog.toml"
        lines = ["schema_version = 1"]
        for entry in pins["catalog"]:
            source = cache / "feedstocks" / entry["feedstock"] / "recipe" / entry["recipe"]
            configs = [str(eon / "packages/common.toml"), str(eon / f"packages/{entry['layer']}.toml")]
            lines += ["", "[[packages]]", f"name = {json.dumps(entry['name'])}",
                f"source = {json.dumps(str(source))}", 'format = "conda-forge"',
                'toolchain = { name = "foss", version = "2026.1" }',
                f"package_config = {json.dumps(configs)}"]
        catalog.write_text("\n".join(lines) + "\n")
        bundle = cache / "bundles" / f"eon-{variant}"
        shutil.rmtree(bundle, ignore_errors=True)
        eb_stack("package", "plan",
            "--source", cache / "feedstocks/eon-feedstock/recipe/recipe.yaml", "--format", "conda-forge",
            "--toolchain", pins["toolchain"],
            "--package-config", eon / "packages/common.toml",
            "--package-config", eon / f"packages/eon-{variant}.toml",
            "--easyconfigs", easyconfigs, "--easyconfigs", eon / "companions",
            "--package-catalog", catalog,
            "--stack-policy", eon / "stacks/foss-2026.1.toml",
            "--conda-source", cache / "feedstocks",
            "--out-dir", bundle)
        root = next((bundle / "easyconfigs/e/eOn").glob("eOn-*.eb"))
        with open(bundle / "recipe-check.json", "w") as out:
            eb_stack("recipe", "check", "--recipe", root, "--easyconfigs", easyconfigs,
                "--easyconfigs", eon / "companions", "--easyconfigs", bundle / "easyconfigs", stdout=out)
        shutil.copytree(bundle / "easyconfigs", eon / "easyconfigs", dirs_exist_ok=True)
        out = Path(output[0])
        out.mkdir(parents=True, exist_ok=True)
        for name in ("build-order.json", "closure.sbom.cdx.json"):
            shutil.copy2(bundle / name, out / name)
        for lock in (bundle / "locks").glob("*.lock.json"):
            shutil.copy2(lock, out / lock.name)
        print(f"bundle: {bundle}")
