# Rules for stack mode. Snakefile includes this file; it defines nothing
# unless the config has a `stack:` mapping.
if stack:
    stack_work = Path(".work") / f"stack-{sha256(str(stack.prefix).encode()).hexdigest()[:8]}"
    stack_entries = stack.by_id()
    # Installs into one prefix run one at a time. Two EasyBuild runs that
    # reach the same missing dependency otherwise race on its install
    # directory, and EasyBuild's lock makes the second one fail. Snakemake
    # treats a resource it has no limit for as unlimited, so the limit is set
    # here and `serial: false` turns it off.
    if stack.serial:
        workflow.global_resources.setdefault("eb_prefix", 1)

    localrules: stack, stack_status, stack_plan

    wildcard_constraints:
        eid=r"[A-Za-z0-9][A-Za-z0-9_.+-]*",
        ehash=r"[0-9a-f]{16}",

    def _entry(wildcards, key):
        entry = stack_entries.get(wildcards.eid)
        if entry is None or getattr(entry, key) != wildcards.ehash:
            raise ValueError(f"No stack entry {wildcards.eid} with hash {wildcards.ehash}; use the stack, stack_plan or stack_status targets.")
        return entry

    def _install_inputs(wildcards):
        entry = _entry(wildcards, "hash")
        files = ([entry.recipe_file] if entry.recipe_file else []) + entry.sources + entry.robot_files
        return {
            "files": files,
            "needs": [str(stack.installed_path(stack_entries[n])) for n in entry.needs],
        }

    def _eb_options(wildcards):
        entry = _entry(wildcards, "hash")
        options = (["--workstation"] if workstation else []) + entry.eb_options
        if not stack.serial:
            # Where installs may overlap, a second run waits for EasyBuild's
            # lock on a shared dependency instead of failing at once.
            options += [f"--wait-on-lock-limit={stack.lock_wait}", "--wait-on-lock-interval=30"]
        return options

    rule stack_install:
        input:
            unpack(_install_inputs),
            worker="scripts/owned.sh",
        output:
            str(stack.prefix / ".stack" / "installed" / "{eid}.{ehash}")
        log:
            str(stack_work / "{eid}.{ehash}.install.log")
        threads: threads
        resources:
            eb_prefix=1 if stack.serial else 0,
            **job_resources
        params:
            modules=modules,
            target=target,
            helper=str(config["eb_local_version"]),
            prefix=str(stack.prefix),
            source_dir=str(source_dir),
            recipe=lambda w: _entry(w, "hash").build_name,
            robot=lambda w: arg(":".join(_entry(w, "hash").robot)),
            eb_options=_eb_options,
            logdir=str(stack_work.resolve() / "logs"),
        shell:
            "WORKFLOW_LOGDIR={params.logdir:q} bash {input.worker:q} install {params.prefix:q} {params.target:q} {params.helper:q} "
            "{output:q} {params.recipe:q} {params.source_dir:q} {threads} {params.robot} "
            "{params.modules:q} -- {params.eb_options:q} > {log:q} 2>&1"

    rule stack_smoke:
        input:
            installed=lambda w: str(stack.installed_path(_entry(w, "smoke_hash"))),
            worker="scripts/owned.sh",
        output:
            str(stack.prefix / ".stack" / "verified" / "{eid}.{ehash}")
        log:
            str(stack_work / "{eid}.{ehash}.smoke.log")
        resources:
            **job_resources
        params:
            modules=modules,
            target=target,
            helper=str(config["eb_local_version"]),
            prefix=str(stack.prefix),
            application=lambda w: _entry(w, "smoke_hash").module,
            command=lambda w: _entry(w, "smoke_hash").smoke["command"],
            expected=lambda w: arg(_entry(w, "smoke_hash").smoke.get("expect", _entry(w, "smoke_hash").smoke.get("expect_regex"))),
            mode=lambda w: "regex" if "expect_regex" in _entry(w, "smoke_hash").smoke else "exact",
        shell:
            "WORKFLOW_SMOKE_MODE={params.mode:q} bash {input.worker:q} smoke {params.prefix:q} {params.target:q} {params.helper:q} "
            "{output:q} {params.application:q} {params.expected} {params.modules:q} -- {params.command:q} > {log:q} 2>&1"

    rule stack:
        input:
            stack_goal

    rule stack_status:
        run:
            report = stacklib.status(stack)
            stack_work.mkdir(parents=True, exist_ok=True)
            (stack_work / "status.json").write_text(json.dumps(report, indent=2) + "\n")
            table = stacklib.render_status(report)
            (stack_work / "status.txt").write_text(table)
            print(table, end="")

    rule stack_plan:
        run:
            print(stacklib.plan(stack), end="")
