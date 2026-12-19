"""Stack manifest: expand, validate, hash and report on a set of EasyBuild entries.

The Snakefile imports this module when the config has a `stack:` mapping.
It holds no Snakemake state; every function takes plain values.
"""

from __future__ import annotations

import fnmatch
import json
import re
from dataclasses import dataclass, field
from hashlib import file_digest, sha256
from pathlib import Path

ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.+-]*$")
SENTINEL_RE = re.compile(r"^(?P<id>.+)\.(?P<hash>[0-9a-f]{16})$")
STACK_KEYS = {"prefix", "entries", "matrix", "robot_paths", "eb_options", "serial", "lock_wait"}
ENTRY_KEYS = {"id", "recipe", "module", "robot_paths", "eb_options", "needs", "smoke", "targets", "sources"}
MATRIX_KEYS = {"name", "versions", "toolchain", "variants", "robot_paths", "eb_options", "needs", "smoke", "targets", "sources"}
VARIANT_KEYS = {"versionsuffix", "eb_options", "needs", "smoke", "sources"}
SMOKE_KEYS = {"command", "expect", "expect_regex"}


@dataclass
class Entry:
    id: str
    recipe: str
    recipe_file: str | None
    module: str
    robot: list[str]
    robot_files: list[str]
    eb_options: list[str]
    needs: list[str]
    smoke: dict | None
    targets: list[str] | None
    sources: list[str]
    hash: str = ""
    smoke_hash: str = ""
    input_hashes: dict[str, str] = field(default_factory=dict)
    extra: dict = field(default_factory=dict)

    @property
    def installed_name(self) -> str:
        return f"{self.id}.{self.hash}"

    @property
    def verified_name(self) -> str:
        return f"{self.id}.{self.smoke_hash}"

    @property
    def build_name(self) -> str:
        """What eb-local is asked to build: the resolved file, else the robot name."""
        return self.recipe_file or self.recipe


@dataclass
class Stack:
    prefix: Path
    entries: list[Entry]  # needs-first order, manifest order otherwise
    skipped: list[str]  # ids excluded by `targets`
    serial: bool
    lock_wait: int

    def by_id(self) -> dict[str, Entry]:
        return {e.id: e for e in self.entries}

    def installed_path(self, entry: Entry) -> Path:
        return self.prefix / ".stack" / "installed" / entry.installed_name

    def verified_path(self, entry: Entry) -> Path:
        return self.prefix / ".stack" / "verified" / entry.verified_name


def _fail(where: str, message: str) -> ValueError:
    return ValueError(f"stack {where}: {message}")


def _str_list(value, where: str, key: str) -> list[str]:
    if value is None:
        return []
    if not isinstance(value, list) or not all(isinstance(v, str) and v for v in value):
        raise _fail(where, f"{key} must be a list of non-empty strings.")
    return list(value)


def _sha256_file(path: str) -> str:
    p = Path(path)
    if not p.is_file():
        raise FileNotFoundError(f"Required stack input does not exist: {path}")
    with p.open("rb") as fh:
        return file_digest(fh, "sha256").hexdigest()


def _check_smoke(smoke, where: str):
    if smoke in (None, False):
        return None
    if not isinstance(smoke, dict) or set(smoke) - SMOKE_KEYS:
        raise _fail(where, f"smoke must be a mapping with only {sorted(SMOKE_KEYS)}.")
    command = _str_list(smoke.get("command"), where, "smoke.command")
    if not command:
        raise _fail(where, "smoke.command must be a non-empty list.")
    if ("expect" in smoke) == ("expect_regex" in smoke):
        raise _fail(where, "smoke needs exactly one of expect and expect_regex.")
    out = {"command": command}
    for key in ("expect", "expect_regex"):
        if key in smoke:
            if not isinstance(smoke[key], str):
                raise _fail(where, f"smoke.{key} must be a string.")
            out[key] = smoke[key]
    if "expect_regex" in out:
        try:
            re.compile(out["expect_regex"])
        except re.error as err:
            raise _fail(where, f"smoke.expect_regex does not compile: {err}") from err
    return out


def _substitute(value, fields: dict[str, str]):
    """Replace {name}, {version}, {toolchain}, {suffix}, {variant}; other braces stay."""
    if isinstance(value, str):
        for key, text in fields.items():
            value = value.replace("{" + key + "}", text)
        return value
    if isinstance(value, list):
        return [_substitute(v, fields) for v in value]
    if isinstance(value, dict):
        return {k: _substitute(v, fields) for k, v in value.items()}
    return value


def expand_matrix(matrix) -> list[dict]:
    """Turn `matrix` items into entry mappings in EasyBuild's naming."""
    if matrix in (None, []):
        return []
    if not isinstance(matrix, list):
        raise _fail("matrix", "must be a list of mappings.")
    entries = []
    for pos, item in enumerate(matrix):
        where = f"matrix[{pos}]"
        if not isinstance(item, dict) or set(item) - MATRIX_KEYS:
            raise _fail(where, f"must be a mapping with only {sorted(MATRIX_KEYS)}.")
        name = item.get("name")
        versions = item.get("versions")
        if not isinstance(name, str) or not name:
            raise _fail(where, "name is required.")
        where = f"matrix {name}"
        if not isinstance(versions, list) or not versions:
            raise _fail(where, "versions must be a non-empty list.")
        toolchain = str(item.get("toolchain") or "")
        if toolchain.upper() == "SYSTEM":
            toolchain = ""
        variants = item.get("variants")
        if variants is None:
            variants = {None: {}}
        elif not isinstance(variants, dict) or not variants:
            raise _fail(where, "variants must be a non-empty mapping of name to settings.")
        for version in versions:
            for variant, spec in variants.items():
                spec = spec or {}
                if not isinstance(spec, dict) or set(spec) - VARIANT_KEYS:
                    raise _fail(f"{where} variant {variant}", f"settings allow only {sorted(VARIANT_KEYS)}.")
                suffix = str(spec.get("versionsuffix") or "")
                full = f"{version}" + (f"-{toolchain}" if toolchain else "") + suffix
                fields = {
                    "name": name,
                    "version": str(version),
                    "toolchain": toolchain,
                    "suffix": suffix,
                    "variant": str(variant or ""),
                }
                entry_id = f"{name}-{version}" + (f"-{variant}" if variant is not None else "")
                entry = {"id": entry_id, "recipe": f"{name}-{full}.eb", "module": f"{name}/{full}"}
                for key in ("robot_paths", "targets"):
                    if key in item:
                        entry[key] = item[key]
                for key in ("eb_options", "needs", "sources"):
                    entry[key] = _str_list(item.get(key), where, key) + _str_list(spec.get(key), where, key)
                smoke = spec["smoke"] if "smoke" in spec else item.get("smoke")
                if smoke not in (None, False):
                    entry["smoke"] = smoke
                entries.append(_substitute(entry, fields))
    return entries


def _find_recipe(recipe: str, robot: list[str]) -> str | None:
    """A recipe path that exists, else a unique literal filename under robot paths, else None."""
    if Path(recipe).is_file():
        return recipe
    if "/" not in recipe:
        for directory in robot:
            hits = sorted(
                p for p in Path(directory).rglob("*") if p.is_file() and p.name == recipe
            )
            if len(hits) > 1:
                names = ", ".join(str(h) for h in hits)
                raise ValueError(f"Ambiguous recipe {recipe!r} under {directory}: {names}")
            if hits:
                return str(hits[0])
    return None


def _robot_files(robot: list[str]) -> list[str]:
    return sorted(
        str(f)
        for directory in robot
        for f in Path(directory).rglob("*")
        if f.is_file() and f.suffix in {".eb", ".patch"}
    )


def _order(entries: list[Entry]) -> list[Entry]:
    """Needs first, manifest order otherwise; a cycle names its members."""
    by_id = {e.id: e for e in entries}
    done: list[Entry] = []
    state: dict[str, int] = {}

    def visit(entry: Entry, trail: list[str]):
        if state.get(entry.id) == 2:
            return
        if state.get(entry.id) == 1:
            raise _fail(f"entry {entry.id}", "needs form a cycle: " + " -> ".join(trail + [entry.id]))
        state[entry.id] = 1
        for need in entry.needs:
            visit(by_id[need], trail + [entry.id])
        state[entry.id] = 2
        done.append(entry)

    for entry in entries:
        visit(entry, [])
    return done


def load(
    cfg: dict,
    *,
    target: str,
    workstation: bool,
    helper: str,
    procedure: str,
    source_dir: Path,
    base_robot: list[str],
    base_options: list[str],
    audit_allow: str | None = None,
    audit_allow_sha256: str = "",
    tools_yaml_sha256: str = "",
) -> Stack:
    """Validate the `stack` mapping and return its entries with hashes."""
    if not isinstance(cfg, dict) or set(cfg) - STACK_KEYS:
        raise _fail("config", f"must be a mapping with only {sorted(STACK_KEYS)}.")
    if not cfg.get("prefix"):
        raise _fail("config", "prefix is required (one owned prefix for the whole stack).")
    prefix = Path(str(cfg["prefix"])).expanduser().resolve()
    shared_robot = [str(Path(r).resolve()) for r in base_robot + _str_list(cfg.get("robot_paths"), "config", "robot_paths")]
    shared_options = base_options + _str_list(cfg.get("eb_options"), "config", "eb_options")
    serial = cfg.get("serial", True)
    if not isinstance(serial, bool):
        raise _fail("config", "serial must be true or false.")
    lock_wait = int(cfg.get("lock_wait", 7200))
    if lock_wait < -1:
        raise _fail("config", "lock_wait must be -1 or more (seconds).")

    raw = cfg.get("entries") or []
    if not isinstance(raw, list):
        raise _fail("entries", "must be a list of mappings.")
    raw = list(raw) + expand_matrix(cfg.get("matrix"))
    if not raw:
        raise _fail("config", "needs entries or matrix with at least one item.")

    seen: dict[str, Entry] = {}
    modules_by_id: dict[str, str] = {}
    skipped: list[str] = []
    all_needs: dict[str, list[str]] = {}
    for pos, item in enumerate(raw):
        entry_id = item.get("id") if isinstance(item, dict) else None
        where = f"entry {entry_id}" if entry_id else f"entries[{pos}]"
        if not isinstance(item, dict) or set(item) - ENTRY_KEYS:
            raise _fail(where, f"must be a mapping with only {sorted(ENTRY_KEYS)}.")
        if not isinstance(entry_id, str) or not ID_RE.match(entry_id):
            raise _fail(where, "id is required and must match [A-Za-z0-9][A-Za-z0-9_.+-]*.")
        if entry_id in seen or entry_id in all_needs:
            raise _fail(where, "id is not unique.")
        recipe, module = item.get("recipe"), item.get("module")
        if not isinstance(recipe, str) or not recipe:
            raise _fail(where, "recipe is required.")
        if not isinstance(module, str) or module.count("/") != 1 or not all(module.split("/")):
            raise _fail(where, "module must be NAME/VERSION.")
        own_robot = [str(Path(r).resolve()) for r in _str_list(item.get("robot_paths"), where, "robot_paths")]
        for directory in own_robot:
            if not Path(directory).is_dir():
                raise _fail(where, f"robot_paths entry is not a directory: {directory}")
        robot = shared_robot + [r for r in own_robot if r not in shared_robot]
        for directory in robot:
            if ":" in directory or not Path(directory).is_dir():
                raise _fail(where, f"robot path is not a directory without ':': {directory}")
        sources = _str_list(item.get("sources"), where, "sources")
        for source in sources:
            if not Path(source).resolve().is_relative_to(source_dir):
                raise _fail(where, f"source is outside source_dir: {source}")
        targets = item.get("targets")
        if targets is not None:
            targets = _str_list(targets, where, "targets")
        needs = _str_list(item.get("needs"), where, "needs")
        all_needs[entry_id] = needs
        if module in modules_by_id.values():
            other = next(i for i, m in modules_by_id.items() if m == module)
            raise _fail(where, f"module {module} is already installed by entry {other}.")
        modules_by_id[entry_id] = module
        if targets is not None and not any(fnmatch.fnmatchcase(target, t) for t in targets):
            skipped.append(entry_id)
            seen[entry_id] = None  # type: ignore[assignment]
            continue
        recipe_file = _find_recipe(recipe, robot)
        if recipe_file is None and "/" in recipe:
            raise _fail(where, f"recipe file not found: {recipe}")
        seen[entry_id] = Entry(
            id=entry_id,
            recipe=recipe,
            recipe_file=recipe_file,
            module=module,
            robot=robot,
            robot_files=_robot_files(robot),
            eb_options=shared_options + _str_list(item.get("eb_options"), where, "eb_options"),
            needs=needs,
            smoke=_check_smoke(item.get("smoke"), where),
            targets=targets,
            sources=sources,
        )
    for entry_id, needs in all_needs.items():
        for need in needs:
            if need not in all_needs:
                raise _fail(f"entry {entry_id}", f"needs {need}, which is not an entry id.")
            if need == entry_id:
                raise _fail(f"entry {entry_id}", "needs itself.")
            if seen[entry_id] is not None and seen[need] is None:
                raise _fail(f"entry {entry_id}", f"needs {need}, which `targets` excludes for {target}.")
    entries = _order([e for e in seen.values() if e is not None])
    # An entry's hash covers its own recipe and the files the robot may pick
    # up for its dependencies, not the recipes of its sibling entries: editing
    # one entry's recipe rebuilds that entry and its dependents only.
    entry_recipes = {e.recipe_file for e in entries if e.recipe_file}
    for entry in entries:
        entry.robot_files = [f for f in entry.robot_files if f not in entry_recipes - {entry.recipe_file}]

    by_id = {e.id: e for e in entries}
    for entry in entries:
        input_hashes: dict[str, str] = {}
        if entry.recipe_file:
            recipe_digest = _sha256_file(entry.recipe_file)
            input_hashes[entry.recipe_file] = recipe_digest
            files = {Path(entry.recipe).as_posix(): recipe_digest}
        else:
            files = {Path(entry.recipe).as_posix(): "robot"}
        for name in sorted({*entry.sources, *entry.robot_files}):
            digest = _sha256_file(name)
            files[Path(name).as_posix()] = digest
            input_hashes[name] = digest
        if audit_allow:
            input_hashes[audit_allow] = audit_allow_sha256 or _sha256_file(audit_allow)
        entry.input_hashes = input_hashes
        identity = {
            "module": entry.module,
            "recipe": entry.recipe,
            "files": files,
            "eb_options": entry.eb_options,
            "robot": entry.robot,
            "target": target,
            "eb_local_version": helper,
            "workstation": workstation,
            "source_dir": str(source_dir),
            "procedure": procedure,
            "audit_allow_sha256": audit_allow_sha256,
            "tools_yaml_sha256": tools_yaml_sha256,
            "needs": {n: by_id[n].hash for n in entry.needs},
        }
        entry.hash = sha256(json.dumps(identity, sort_keys=True).encode()).hexdigest()[:16]
        entry.smoke_hash = sha256(json.dumps({"install": entry.hash, "smoke": entry.smoke}, sort_keys=True).encode()).hexdigest()[:16]
    return Stack(prefix=prefix, entries=entries, skipped=skipped, serial=serial, lock_wait=lock_wait)


def _present(directory: Path) -> dict[str, set[str]]:
    found: dict[str, set[str]] = {}
    if directory.is_dir():
        for path in directory.iterdir():
            match = SENTINEL_RE.match(path.name)
            if match:
                found.setdefault(match["id"], set()).add(match["hash"])
    return found


def status(stack: Stack) -> dict:
    """Rows for every entry, plus ids present in the prefix but not in the manifest."""
    installed = _present(stack.prefix / ".stack" / "installed")
    verified = _present(stack.prefix / ".stack" / "verified")
    rows = []
    for e in stack.entries:
        have = installed.get(e.id, set())
        current = e.hash in have
        if not have:
            state, changed = "missing", "-"
        else:
            state, changed = "installed", "no" if current else "yes"
        if e.smoke is None:
            smoke = "none"
        elif current and e.smoke_hash in verified.get(e.id, set()):
            smoke = "ok"
        else:
            smoke = "not run"
        rows.append({"id": e.id, "module": e.module, "state": state, "smoke": smoke, "recipe_changed": changed, "note": ""})
    manifest = {e.id for e in stack.entries} | set(stack.skipped)
    for entry_id in sorted(set(installed) - manifest):
        rows.append({"id": entry_id, "module": "-", "state": "installed", "smoke": "-", "recipe_changed": "-", "note": "not in manifest"})
    for entry_id in stack.skipped:
        rows.append({"id": entry_id, "module": "-", "state": "-", "smoke": "-", "recipe_changed": "-", "note": "excluded by targets"})
    return {"prefix": str(stack.prefix), "entries": rows}


def render_status(report: dict) -> str:
    header = ("ID", "MODULE", "STATE", "SMOKE", "CHANGED", "NOTE")
    body = [(r["id"], r["module"], r["state"], r["smoke"], r["recipe_changed"], r["note"]) for r in report["entries"]]
    widths = [max(len(row[i]) for row in [header, *body]) for i in range(len(header))]
    lines = ["  ".join(cell.ljust(widths[i]) for i, cell in enumerate(row)).rstrip() for row in [header, *body]]
    return "\n".join(lines) + "\n"


def plan(stack: Stack) -> str:
    """The builds and checks a run would start, in order. Nothing runs."""
    installed = _present(stack.prefix / ".stack" / "installed")
    lines = [f"prefix: {stack.prefix}", f"installs: {'one at a time' if stack.serial else 'concurrent where needs allow'}"]
    step = 0
    for e in stack.entries:
        have = installed.get(e.id, set())
        if e.hash in have:
            continue
        step += 1
        why = "new" if not have else "changed (recipe, options or a needed entry)"
        needs = f" after {', '.join(e.needs)}" if e.needs else ""
        lines.append(f"{step:3d}  build  {e.id}  {e.module}  [{why}]{needs}")
    verified = _present(stack.prefix / ".stack" / "verified")
    for e in stack.entries:
        if e.smoke is not None and e.smoke_hash not in verified.get(e.id, set()):
            step += 1
            lines.append(f"{step:3d}  smoke  {e.id}  {e.module}")
    if step == 0:
        lines.append("nothing to do")
    return "\n".join(lines) + "\n"
