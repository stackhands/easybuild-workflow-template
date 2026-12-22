# The pinned stackhands tools of tools.yaml, which the Snakefile's rules run.
# Alone, it needs no configuration:
#   pixi run tools
from hashlib import file_digest, sha256
import os
import re
import secrets
import shutil
import subprocess
from pathlib import Path, PurePosixPath

from snakemake.exceptions import WorkflowError

tools_dir = Path(os.environ.get("WORKFLOW_TOOLS") or Path(workflow.basedir) / ".tools/bin").resolve()
tools_stamp = str(tools_dir / ".pinned")
tools_manifest_path = Path(workflow.basedir) / "tools.yaml"
# Pinned files of tools.yaml that are not programs, kept beside the tools.
pinned_files_dir = tools_dir / ".files"
_TOOL_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._+-]*$")
_HEX64_RE = re.compile(r"^[0-9a-f]{64}$")


def _tools_manifest_sha256() -> str:
    with tools_manifest_path.open("rb") as fh:
        return file_digest(fh, "sha256").hexdigest()


def _validate_tool_name(name: str) -> str:
    if not isinstance(name, str) or name != Path(name).name or not _TOOL_NAME_RE.fullmatch(name):
        raise WorkflowError(f"Invalid tool name in tools.yaml: {name!r}")
    return name


def _atomic_install_bytes(dest: Path, data: bytes) -> str:
    """Write data into dest atomically without following symlinks; return SHA-256."""
    tmp_path = dest.parent / f".{dest.name}.new.{secrets.token_hex(8)}"
    fd = os.open(tmp_path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o755)
    try:
        view = memoryview(data)
        written = 0
        while written < len(view):
            written += os.write(fd, view[written:])
        os.fsync(fd)
    except BaseException:
        os.close(fd)
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise
    os.close(fd)
    try:
        os.replace(tmp_path, dest)
    except BaseException:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise
    with dest.open("rb") as fh:
        return file_digest(fh, "sha256").hexdigest()


def _extract_pinned_binary_from_tar(archive: Path, tool_name: str) -> bytes:
    """Extract exactly one regular file matching tool_name from archive."""
    import tarfile

    matches = []
    with tarfile.open(archive, "r:*") as tar:
        for member in tar.getmembers():
            raw = member.name.replace("\\", "/")
            parts = PurePosixPath(raw).parts
            if not parts or parts[0] == "/" or ".." in parts:
                raise WorkflowError(f"{archive.name}: unsafe archive member path {member.name!r}")
            if member.issym() or member.islnk():
                raise WorkflowError(f"{archive.name}: archive contains disallowed link {member.name!r}")
            if parts[-1] == tool_name:
                if not member.isreg():
                    raise WorkflowError(f"{archive.name}: member {member.name!r} is not a regular file")
                matches.append(member)
        if len(matches) != 1:
            raise WorkflowError(
                f"{archive.name}: expected exactly 1 regular member named {tool_name!r}, found {len(matches)}"
            )
        stream = tar.extractfile(matches[0])
        if stream is None:
            raise WorkflowError(f"{archive.name}: could not read member {matches[0].name!r}")
        return stream.read()


def verify_pinned_tools(names=None) -> None:
    """Verify installed pinned tools under tools_dir match their stamped SHA-256."""
    if os.environ.get("WORKFLOW_ALLOW_UNPINNED_TOOLS") == "1":
        return
    stamp_path = Path(tools_stamp)
    if stamp_path.is_symlink():
        raise WorkflowError(f"Refusing symlinked tools stamp: {stamp_path}")
    if not stamp_path.is_file():
        probe = list(names) if names is not None else []
        if tools_dir.is_dir() and any((tools_dir / n).exists() or (tools_dir / n).is_symlink() for n in probe):
            raise WorkflowError(f"Missing tools stamp {stamp_path} alongside binaries in {tools_dir}; rerun pixi run tools")
        return
    stamped: dict[str, str] = {}
    for line in stamp_path.read_text().splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) != 2 or not _TOOL_NAME_RE.fullmatch(parts[0]) or not _HEX64_RE.fullmatch(parts[1]):
            raise WorkflowError(f"Malformed tools stamp entry in {stamp_path}: {line!r}")
        stamped[parts[0]] = parts[1]

    import platform, yaml

    pins = yaml.safe_load(tools_manifest_path.read_text())
    arch = platform.machine()
    raw_pins = {
        _validate_tool_name(p["tool"]): p["sha256"]
        for p in pins["tools"]
        if p["arch"] == arch and not str(p["asset"]).endswith(".tar.xz")
    }
    check_names = list(stamped.keys()) if names is None else [n for n in names if n in stamped]
    for name in check_names:
        expected = stamped[name]
        if name in raw_pins and expected != raw_pins[name]:
            raise WorkflowError(f"{name}: stamped SHA-256 {expected} does not match tools.yaml pin {raw_pins[name]}")
        path = tools_dir / name
        if path.is_symlink() or not path.is_file():
            raise WorkflowError(f"Pinned tool missing or symlinked: {path}")
        with path.open("rb") as fh:
            actual = file_digest(fh, "sha256").hexdigest()
        if actual != expected:
            raise WorkflowError(
                f"Pinned tool {path} SHA-256 {actual} does not match expected {expected}; rerun pixi run tools"
            )


def seed_pinned_files(source_dir: Path) -> None:
    """Copy the pinned files of tools.yaml to their places below source_dir.

    EasyBuild looks there before it downloads, and a download from a host
    that does not answer costs a build a minute per try. Each copy is
    executable, since EasyBuild runs config.guess, and is written only when
    the bytes held by the tools rule match the pin. A file the tools rule has
    not fetched is passed over, and EasyBuild downloads as before.
    """
    import yaml

    pins = yaml.safe_load(tools_manifest_path.read_text())
    for pin in pins.get("files", []):
        held = pinned_files_dir / _validate_tool_name(pin["name"])
        if held.is_symlink() or not held.is_file():
            continue
        data = held.read_bytes()
        expected_sha = str(pin["sha256"])
        if sha256(data).hexdigest() != expected_sha:
            raise WorkflowError(f"Pinned file {held} does not match its SHA-256 {expected_sha}; rerun pixi run tools")
        for dest in pin["dests"]:
            parts = PurePosixPath(dest).parts
            if not parts or parts[0] == "/" or ".." in parts:
                raise WorkflowError(f"tools.yaml: unsafe destination {dest!r} for {pin['name']}")
            target = source_dir.joinpath(*parts)
            if target.is_file() and not target.is_symlink() and os.access(target, os.X_OK):
                with target.open("rb") as fh:
                    if file_digest(fh, "sha256").hexdigest() == expected_sha:
                        continue
            target.parent.mkdir(parents=True, exist_ok=True)
            _atomic_install_bytes(target, data)


localrules: tools


rule tools:
    # The pinned tools of tools.yaml, each download checked against its
    # SHA-256. A local rule: it needs the network, which compute nodes often
    # lack, and jobs only read what it installs.
    input:
        str(tools_manifest_path)
    output:
        tools_stamp
    run:
        import platform, tempfile, urllib.request, yaml

        pins = yaml.safe_load(Path(input[0]).read_text())
        arch = platform.machine()
        tools_dir.mkdir(parents=True, exist_ok=True)
        os.chmod(tools_dir, 0o700)
        installed: dict[str, str] = {}
        for pin in pins["tools"]:
            if pin["arch"] != arch:
                continue
            tool_name = _validate_tool_name(pin["tool"])
            if tool_name in installed:
                raise WorkflowError(f"Duplicate tools.yaml entry for {tool_name} ({arch})")
            expected_sha = str(pin["sha256"])
            if not _HEX64_RE.fullmatch(expected_sha):
                raise WorkflowError(f"Invalid SHA-256 for {tool_name}: {expected_sha!r}")
            url = f"{pins['base']}/{pin['asset']}"
            with tempfile.TemporaryDirectory() as tmp:
                asset_name = Path(pin["asset"]).name
                file = Path(tmp) / asset_name
                with urllib.request.urlopen(url) as got, open(file, "wb") as out:
                    shutil.copyfileobj(got, out)
                with open(file, "rb") as fh:
                    digest = file_digest(fh, "sha256").hexdigest()
                if digest != expected_sha:
                    raise WorkflowError(f"{url}: SHA-256 {digest}, expected {expected_sha}")
                if asset_name.endswith(".tar.xz"):
                    payload = _extract_pinned_binary_from_tar(file, tool_name)
                else:
                    payload = file.read_bytes()
                installed_sha = _atomic_install_bytes(tools_dir / tool_name, payload)
                if not asset_name.endswith(".tar.xz") and installed_sha != expected_sha:
                    raise WorkflowError(
                        f"{tool_name}: installed SHA-256 {installed_sha} != expected {expected_sha}"
                    )
                installed[tool_name] = installed_sha
        if not installed:
            raise WorkflowError(f"tools.yaml pins no tool for {arch}")
        for pin in pins.get("files", []):
            file_name = _validate_tool_name(pin["name"])
            expected_sha = str(pin["sha256"])
            if not _HEX64_RE.fullmatch(expected_sha):
                raise WorkflowError(f"Invalid SHA-256 for {file_name}: {expected_sha!r}")
            with urllib.request.urlopen(pin["url"]) as got:
                data = got.read()
            pinned_files_dir.mkdir(parents=True, exist_ok=True)
            got_sha = _atomic_install_bytes(pinned_files_dir / file_name, data)
            if got_sha != expected_sha:
                (pinned_files_dir / file_name).unlink()
                raise WorkflowError(f"{pin['url']}: SHA-256 {got_sha}, expected {expected_sha}")
            print(f"file: {file_name} {got_sha}")
        # What each installed binary says it is, so a run's log shows the
        # versions it used.
        for name in sorted(installed):
            ran = subprocess.run([str(tools_dir / name), "--version"], capture_output=True, text=True)
            line = (ran.stdout.strip().splitlines() or [""])[0]
            print(line if line.startswith(f"{name} ") else f"{name} {line}".rstrip())
        print(f"tools: {tools_dir}")
        stamp_bytes = "".join(f"{name} {installed[name]}\n" for name in sorted(installed)).encode()
        _atomic_install_bytes(Path(output[0]), stamp_bytes)
        os.chmod(output[0], 0o600)
