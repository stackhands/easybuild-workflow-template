# The pinned stackhands tools of tools.yaml, which the Snakefile's rules run.
# Alone, it needs no configuration:
#   pixi run tools
from hashlib import file_digest
import os
import shutil
import subprocess
from pathlib import Path

from snakemake.exceptions import WorkflowError

tools_dir = Path(os.environ.get("WORKFLOW_TOOLS") or Path(workflow.basedir) / ".tools/bin").resolve()
tools_stamp = str(tools_dir / ".pinned")


localrules: tools


rule tools:
    # The pinned tools of tools.yaml, each download checked against its
    # SHA-256. A local rule: it needs the network, which compute nodes often
    # lack, and jobs only read what it installs.
    input:
        str(Path(workflow.basedir) / "tools.yaml")
    output:
        tools_stamp
    run:
        import platform, tarfile, tempfile, urllib.request, yaml
        pins = yaml.safe_load(Path(input[0]).read_text())
        arch = platform.machine()
        tools_dir.mkdir(parents=True, exist_ok=True)
        installed = []
        for pin in pins["tools"]:
            if pin["arch"] != arch:
                continue
            url = f"{pins['base']}/{pin['asset']}"
            with tempfile.TemporaryDirectory() as tmp:
                file = Path(tmp) / Path(pin["asset"]).name
                with urllib.request.urlopen(url) as got, open(file, "wb") as out:
                    shutil.copyfileobj(got, out)
                with open(file, "rb") as fh:
                    digest = file_digest(fh, "sha256").hexdigest()
                if digest != pin["sha256"]:
                    raise WorkflowError(f"{url}: SHA-256 {digest}, expected {pin['sha256']}")
                if file.name.endswith(".tar.xz"):
                    # Release archives hold one directory with the executables.
                    with tarfile.open(file) as tar:
                        tar.extractall(tmp, filter="data")
                    exes = [p for p in Path(tmp).glob("*/*") if p.is_file() and os.access(p, os.X_OK)]
                else:
                    exes = [file.rename(Path(tmp) / pin["tool"])]
                for exe in exes:
                    dest = tools_dir / exe.name
                    shutil.copyfile(exe, f"{dest}.new")
                    os.chmod(f"{dest}.new", 0o755)
                    os.replace(f"{dest}.new", dest)
                    installed.append(exe.name)
        if not installed:
            raise WorkflowError(f"tools.yaml pins no tool for {arch}")
        # What each installed binary says it is, so a run's log shows the
        # versions it used.
        for name in sorted(installed):
            ran = subprocess.run([str(tools_dir / name), "--version"], capture_output=True, text=True)
            line = (ran.stdout.strip().splitlines() or [""])[0]
            print(line if line.startswith(f"{name} ") else f"{name} {line}".rstrip())
        print(f"tools: {tools_dir}")
        Path(output[0]).write_text("".join(f"{name}\n" for name in sorted(installed)))
