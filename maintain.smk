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
import re
import secrets
import shutil
import subprocess
import tarfile
from pathlib import Path

import yaml
from snakemake.exceptions import WorkflowError

_SAFE_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
_SHA40_RE = re.compile(r"^[0-9a-f]{40}$")


def _safe_name(value: str, label: str) -> str:
    if not isinstance(value, str) or value != Path(value).name or not _SAFE_NAME_RE.fullmatch(value):
        raise WorkflowError(f"Unsafe {label}: {value!r}")
    return value


def _confine(path: Path, root: Path, label: str) -> Path:
    resolved_root = root.resolve()
    resolved_path = path.resolve()
    if not resolved_path.is_relative_to(resolved_root) or resolved_path == resolved_root:
        raise WorkflowError(f"{label} escapes {resolved_root}: {resolved_path}")
    return resolved_path


here = Path(workflow.basedir).resolve()
cache = Path(os.environ.get("EON_PLAN_CACHE") or Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "eon-plan").resolve()
variant = _safe_name(str(config.get("variant", "core")), "variant")
tools = Path(os.environ.get("WORKFLOW_TOOLS") or here / ".tools/bin").resolve()


def eb_stack(*args, **kw):
    exe = shutil.which("eb-stack", path=f"{tools}:{os.environ.get('PATH', '')}")
    if exe is None:
        raise WorkflowError("eb-stack is not on PATH; run pixi run tools")
    return subprocess.run([exe, *map(str, args)], check=True, **kw)


def fetch(dest: Path, url: str, ref: str, *, require_sha: bool = True) -> str:
    """Fetch ref into a confined checkout without executing repo hooks; return HEAD SHA."""
    dest = _confine(dest, cache, "fetch destination")
    if require_sha and not _SHA40_RE.fullmatch(ref):
        raise WorkflowError(f"Pinned commit must be a 40-char lowercase SHA, got {ref!r}")
    git_safe = ["git", "-c", "core.hooksPath=/dev/null", "-c", "protocol.ext.allow=never"]
    if dest.exists():
        if not (dest / ".git").is_dir() or (dest / ".git").is_symlink():
            raise WorkflowError(f"Refusing non-git or symlinked cache dir: {dest}")
        subprocess.run([*git_safe, "-C", str(dest), "remote", "set-url", "origin", url], check=True)
    else:
        dest.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run([*git_safe, "init", "-q", str(dest)], check=True)
        subprocess.run([*git_safe, "-C", str(dest), "remote", "add", "origin", url], check=True)
    subprocess.run([*git_safe, "-C", str(dest), "fetch", "-q", "--depth", "1", "origin", ref], check=True)
    subprocess.run([*git_safe, "-C", str(dest), "checkout", "-q", "--detach", "FETCH_HEAD"], check=True)
    head = subprocess.run(
        [*git_safe, "-C", str(dest), "rev-parse", "HEAD"],
        capture_output=True, text=True, check=True,
    ).stdout.strip()
    if require_sha and head != ref:
        raise WorkflowError(f"{dest}: checked out {head}, expected pinned SHA {ref}")
    return head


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
                    if item.is_symlink():
                        raise WorkflowError(f"Refusing symlink in example payload: {item}")
                    if not (item.is_dir() or item.is_file()):
                        raise WorkflowError(f"Refusing special file in example payload: {item}")
                    rel = item.relative_to(payload).as_posix()
                    arcname = prefix if rel == "." else f"{prefix}/{rel}"
                    ti = tf.gettarinfo(str(item), arcname=arcname)
                    if not (ti.isreg() or ti.isdir()):
                        raise WorkflowError(f"Refusing non-regular tar member: {item}")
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
        resolved_shas = {}
        for name, pin in pins["feedstocks"].items():
            safe_fs = _safe_name(name, "feedstock")
            resolved_shas[safe_fs] = fetch(cache / "feedstocks" / safe_fs, pin["url"], pin["commit"], require_sha=True)
        resolved_shas["easybuild-easyconfigs"] = fetch(
            cache / "easybuild-easyconfigs",
            pins["easybuild"]["url"],
            pins["easybuild"]["ref"],
            require_sha=_SHA40_RE.fullmatch(str(pins["easybuild"]["ref"])) is not None,
        )
        easyconfigs = cache / "easybuild-easyconfigs/easybuild/easyconfigs"
        catalog = cache / "catalog.toml"
        lines = ["schema_version = 1"]
        for entry in pins["catalog"]:
            safe_fs = _safe_name(entry["feedstock"], "catalog feedstock")
            safe_recipe = _safe_name(entry["recipe"], "catalog recipe")
            safe_layer = _safe_name(entry["layer"], "catalog layer")
            source = _confine(cache / "feedstocks" / safe_fs / "recipe" / safe_recipe, cache / "feedstocks", "catalog source")
            layer_cfg = _confine(eon / "packages" / f"{safe_layer}.toml", eon / "packages", "layer config")
            configs = [str(eon / "packages/common.toml"), str(layer_cfg)]
            lines += ["", "[[packages]]", f"name = {json.dumps(entry['name'])}",
                f"source = {json.dumps(str(source))}", 'format = "conda-forge"',
                'toolchain = { name = "foss", version = "2026.1" }',
                f"package_config = {json.dumps(configs)}"]
        catalog.write_text("\n".join(lines) + "\n")
        bundle = _confine(cache / "bundles" / f"eon-{variant}", cache / "bundles", "bundle directory")
        shutil.rmtree(bundle, ignore_errors=True)
        eb_stack("package", "plan",
            "--source", cache / "feedstocks/eon-feedstock/recipe/recipe.yaml", "--format", "conda-forge",
            "--toolchain", pins["toolchain"],
            "--package-config", eon / "packages/common.toml",
            "--package-config", _confine(eon / "packages" / f"eon-{variant}.toml", eon / "packages", "variant config"),
            "--easyconfigs", easyconfigs, "--easyconfigs", eon / "companions",
            "--package-catalog", catalog,
            "--stack-policy", eon / "stacks/foss-2026.1.toml",
            "--conda-source", cache / "feedstocks",
            "--out-dir", bundle)
        bundle_ecs = bundle / "easyconfigs"
        for item in bundle_ecs.rglob("*"):
            if item.is_symlink():
                raise WorkflowError(f"Refusing symlink in generated bundle: {item}")
        roots = sorted((bundle_ecs / "e/eOn").glob("eOn-*.eb"))
        if not roots:
            raise WorkflowError(f"No eOn easyconfig generated under {bundle_ecs / 'e/eOn'}")
        checks = []
        for root in roots:
            ran = eb_stack("recipe", "check", "--recipe", root, "--easyconfigs", easyconfigs,
                "--easyconfigs", eon / "companions", "--easyconfigs", bundle_ecs, capture_output=True, text=True)
            checks.append(ran.stdout)
        (bundle / "recipe-check.json").write_text("\n".join(checks))
        # Replace examples/eon/easyconfigs cleanly so dropped recipes do not linger.
        target_ecs = eon / "easyconfigs"
        staging_ecs = eon / f".easyconfigs.new.{secrets.token_hex(6)}"
        shutil.copytree(bundle_ecs, staging_ecs, symlinks=False)
        old_ecs = eon / f".easyconfigs.old.{secrets.token_hex(6)}"
        if target_ecs.exists():
            os.replace(target_ecs, old_ecs)
        try:
            os.replace(staging_ecs, target_ecs)
        except BaseException:
            if old_ecs.exists() and not target_ecs.exists():
                os.replace(old_ecs, target_ecs)
            shutil.rmtree(staging_ecs, ignore_errors=True)
            raise
        shutil.rmtree(old_ecs, ignore_errors=True)
        out = _confine(Path(output[0]), eon / "plans", "plan output")
        out.mkdir(parents=True, exist_ok=True)
        (out / "resolved-commits.json").write_text(json.dumps(resolved_shas, indent=2, sort_keys=True) + "\n")
        for name in ("build-order.json", "closure.sbom.cdx.json"):
            shutil.copy2(bundle / name, out / name)
        for lock in sorted((bundle / "locks").glob("*.lock.json")):
            shutil.copy2(lock, out / lock.name)
        print(f"bundle: {bundle}")
