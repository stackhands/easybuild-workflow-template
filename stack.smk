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

    localrules: stack, stack_status, stack_plan, stack_unverified, stack_dependents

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
        options = list(_entry(wildcards, "hash").eb_options)
        if not stack.serial:
            # Where installs may overlap, a second run waits for EasyBuild's
            # lock on a shared dependency instead of failing at once.
            options += [f"--wait-on-lock-limit={stack.lock_wait}", "--wait-on-lock-interval=30"]
        return options

    rule stack_install:
        # The same build as rule install: eb-local --cpu-target under
        # eb-keep-logs run, into the stack's prefix.
        input:
            unpack(_install_inputs),
            tools=tools_stamp,
        output:
            str(stack.prefix / ".stack" / "installed" / "{eid}.{ehash}")
        log:
            str(stack_work / "{eid}.{ehash}.install.log")
        threads: threads
        resources:
            eb_prefix=1 if stack.serial else 0,
            **job_resources
        params:
            prefix=str(stack.prefix),
            recipe=lambda w: _entry(w, "hash").build_name,
            robot=lambda w: _entry(w, "hash").robot,
            eb_options=_eb_options,
            logdir=str(stack_work.resolve() / "logs"),
            expected_hashes=lambda w: dict(_entry(w, "hash").input_hashes),
        run:
            sentinel = Path(output[0])
            # Match only sentinels belonging to this exact entry id; wildcards
            # with dots (e.g. foo vs foo.bar) must not collide.
            sentinel_pat = re.compile(rf"^{re.escape(wildcards.eid)}\.[0-9a-f]{{16}}$")
            older = (
                [
                    p
                    for p in sentinel.parent.iterdir()
                    if p != sentinel and sentinel_pat.fullmatch(p.name)
                ]
                if sentinel.parent.is_dir()
                else []
            )
            options = list(params.eb_options)
            # Always pass --rebuild when running an install job so a missing
            # sentinel with a pre-existing module cannot silently skip.
            if not {"--rebuild", "--force", "-f"} & set(options):
                options.append("--rebuild")
            eb_local_build(prefix=params.prefix, recipe=params.recipe,
                name=f"{wildcards.eid}.{wildcards.ehash}", logdir=params.logdir,
                robot=params.robot, options=options, log=log[0],
                expected_hashes=params.expected_hashes)
            sentinel.parent.mkdir(parents=True, exist_ok=True)
            sentinel.write_text(f"{params.prefix}\n")
            for p in older:
                p.unlink(missing_ok=True)

    rule stack_smoke:
        # The same check as rule smoke, with expect_regex for a match
        # anywhere in the output.
        input:
            installed=lambda w: str(stack.installed_path(_entry(w, "smoke_hash"))),
            tools=tools_stamp,
        output:
            str(stack.prefix / ".stack" / "verified" / "{eid}.{ehash}")
        log:
            str(stack_work / "{eid}.{ehash}.smoke.log")
        resources:
            **job_resources
        params:
            prefix=str(stack.prefix),
            application=lambda w: _entry(w, "smoke_hash").module,
            smoke=lambda w: _entry(w, "smoke_hash").smoke,
        run:
            smoke = params.smoke
            regex = "expect_regex" in smoke
            got = smoke_check(prefix=params.prefix, module=params.application,
                command=smoke["command"], expected=smoke["expect_regex" if regex else "expect"],
                regex=regex, log=log[0])
            Path(output[0]).parent.mkdir(parents=True, exist_ok=True)
            Path(output[0]).write_text(got + "\n")

    rule stack:
        input:
            stack_goal

    rule stack_status:
        run:
            report = stack.status
            stack_work.mkdir(parents=True, exist_ok=True)
            (stack_work / "status.json").write_text(json.dumps(report, indent=2) + "\n")
            table = stack.status_text
            (stack_work / "status.txt").write_text(table)
            print(table, end="")

    rule stack_plan:
        run:
            print(stack.plan, end="")

    rule stack_unverified:
        # zig is not pinned in tools.yaml; it comes from PATH, as formal/check.zig does.
        run:
            root = Path(workflow.basedir)
            env = tool_env()
            if shutil.which("zig", path=env["PATH"]) is None:
                raise WorkflowError("zig is not on PATH; stack_unverified is built by build.zig.")
            built = subprocess.run(
                ["zig", "build", "-p", str(root / "zig-out")],
                cwd=root, env=env, capture_output=True, text=True,
            )
            if built.returncode:
                raise WorkflowError(built.stderr or built.stdout or "zig build failed.")
            members = []
            for entry in stack.entries:
                item = {"id": entry.id, "module": entry.module, "install": entry.hash}
                if entry.smoke is not None:
                    item["smoke"] = entry.smoke_hash
                members.append(item)
            # stderr carries filesystem paths. Python decodes those bytes with surrogateescape.
            ran = subprocess.run(
                [
                    str(root / "zig-out" / "bin" / "stack-unverified"),
                    "--installed", str(stack.prefix / ".stack" / "installed"),
                    "--verified", str(stack.prefix / ".stack" / "verified"),
                ],
                input=json.dumps({"members": members}),
                cwd=root, env=env, capture_output=True, text=True,
                errors="surrogateescape",
            )
            if ran.returncode:
                raise WorkflowError(ran.stderr.strip() or f"stack-unverified exited {ran.returncode}.")
            print(ran.stdout, end="")

    rule stack_dependents:
        # zig is not pinned in tools.yaml; it comes from PATH, as formal/check.zig does.
        # --configfile takes every word after it, so --config stack_entry=ID comes before it.
        run:
            raw = config.get("stack_entry", "")
            if raw is None:
                raw = ""
            entry = raw if isinstance(raw, str) else str(raw)
            if entry in stack.skipped:
                raise WorkflowError(f"stack-dependents: stack_entry '{entry}' names an entry that targets excludes.")
            root = Path(workflow.basedir)
            env = tool_env()
            if shutil.which("zig", path=env["PATH"]) is None:
                raise WorkflowError("zig is not on PATH; stack_dependents is built by build.zig.")
            built = subprocess.run(
                ["zig", "build", "-p", str(root / "zig-out")],
                cwd=root, env=env, capture_output=True, text=True,
            )
            if built.returncode:
                raise WorkflowError(built.stderr or built.stdout or "zig build failed.")
            members = [
                {"id": item.id, "module": item.module, "needs": list(item.needs)}
                for item in stack.entries
            ]
            # stderr carries the stack_entry value. Python decodes those bytes with surrogateescape.
            ran = subprocess.run(
                [str(root / "zig-out" / "bin" / "stack-dependents")],
                input=json.dumps({"entry": entry, "members": members}),
                cwd=root, env=env, capture_output=True, text=True,
                errors="surrogateescape",
            )
            if ran.returncode:
                raise WorkflowError(ran.stderr.strip() or f"stack-dependents exited {ran.returncode}.")
            print(ran.stdout, end="")
