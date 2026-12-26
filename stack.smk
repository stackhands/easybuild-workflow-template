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
    # Smoke checks run one at a time. Each starts with `eb-local dev`, and
    # eb-local up to 3.17.4 fails when two of them write the RPATH wrappers
    # of one build environment at the same moment.
    workflow.global_resources.setdefault("eb_dev", 1)

    # How rule stack gets its installs. "fill" builds the entries that are
    # not installed in this process, with `eb-stack stack fill` naming what
    # starts and the cores of each. "rules" runs one stack_install job per
    # entry, each on `threads` cores.
    # Where Snakemake submits each job to a scheduler, this process sits on
    # the node that submits, so nothing builds in it: the default there is
    # "rules", and "fill" is refused.
    stack_scheduler = config.get("stack_scheduler", "fill" if workflow.local_exec else "rules")
    if stack_scheduler not in ("fill", "rules"):
        raise WorkflowError(f"stack_scheduler must be fill or rules, not {stack_scheduler!r}.")
    if stack_scheduler == "fill" and not workflow.local_exec:
        raise WorkflowError("stack_scheduler: fill builds in this process; run it inside an allocation, or use stack_scheduler: rules where Snakemake submits the jobs.")

    localrules: stack, stack_status, stack_plan, stack_unverified, stack_fill, stack_filled, stack_dependents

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
            eb_dev=1,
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

    def _stack_inputs(wildcards):
        # The checkpoint ends before the goal is read again, so the entries
        # it installed need no stack_install job.
        if stack_scheduler == "fill":
            checkpoints.stack_filled.get()
        return stack_goal

    rule stack:
        input:
            _stack_inputs

    def _fill_pending():
        return [e for e in stack.entries if not stack.installed_path(e).exists()]

    def _fill_plan_dir(pending):
        """A directory per set of pending builds, so one state file serves one graph."""
        key = sha256("\n".join(f"{e.id}.{e.hash}" for e in pending).encode()).hexdigest()[:16]
        return stack_work.resolve() / "fill" / key

    def _fill_write_schedule(plan_dir, pending):
        """The pending entries as the task graph `eb-stack stack fill` reads."""
        ids = {e.id for e in pending}
        tasks = [
            {
                "id": e.id,
                "kind": "line",
                "line": number,
                "module": e.module,
                "text": e.build_name,
                "modules": [e.module],
                "weight": 1,
                "inodes": 0,
                "needs": [n for n in e.needs if n in ids],
            }
            for number, e in enumerate(pending, start=1)
        ]
        plan_dir.mkdir(parents=True, exist_ok=True)
        schedule = plan_dir / "schedule.json"
        if not schedule.exists():
            schedule.write_text(json.dumps({"schema_version": 1, "tasks": tasks}, indent=2) + "\n")

    def _fill_install(entry, cores):
        """Build one entry on cores cores and mark it installed, as rule stack_install does."""
        sentinel = stack.installed_path(entry)
        sentinel_pat = re.compile(rf"^{re.escape(entry.id)}\.[0-9a-f]{{16}}$")
        older = (
            [p for p in sentinel.parent.iterdir() if p != sentinel and sentinel_pat.fullmatch(p.name)]
            if sentinel.parent.is_dir()
            else []
        )
        # Builds overlap here, so a second run waits for EasyBuild's lock on a
        # shared dependency instead of failing at once.
        options = list(entry.eb_options) + [f"--wait-on-lock-limit={stack.lock_wait}", "--wait-on-lock-interval=30"]
        if not {"--rebuild", "--force", "-f"} & set(options):
            options.append("--rebuild")
        name = f"{entry.id}.{entry.hash}"
        eb_local_build(prefix=str(stack.prefix), recipe=entry.build_name, name=name,
            logdir=str(stack_work.resolve() / "logs"), robot=entry.robot, options=options,
            log=str(stack_work / f"{name}.install.log"),
            expected_hashes=dict(entry.input_hashes), parallel=cores)
        sentinel.parent.mkdir(parents=True, exist_ok=True)
        sentinel.write_text(f"{stack.prefix}\n")
        for p in older:
            p.unlink(missing_ok=True)

    def _fill_run():
        """Build the entries that are not installed, as `eb-stack stack fill` hands them out."""
        from concurrent.futures import FIRST_COMPLETED, ThreadPoolExecutor, wait
        import socket
        import time

        verify_pinned_tools(["eb-stack", "eb-local", "eb-keep-logs"])
        pending = _fill_pending()
        if not pending:
            print("stack_fill: every entry is installed.")
        else:
            by_id = {e.id: e for e in pending}
            plan_dir = _fill_plan_dir(pending)
            _fill_write_schedule(plan_dir, pending)
            ask = [
                "eb-stack", "stack", "fill", "--json", "--plan-dir", str(plan_dir),
                "--worker", f"{socket.gethostname()}-{os.getpid()}",
                "--cores", str(workflow.cores), "--lease", "600",
            ]
            mem = os.environ.get("SLURM_MEM_PER_NODE", "")
            if mem.isdigit() and int(mem) > 0:
                ask += ["--mem-mb", mem]
            running, reports, failed = {}, [], []
            with ThreadPoolExecutor(max_workers=max(1, int(workflow.cores))) as pool:
                while True:
                    ran = subprocess.run(ask + reports, env=tool_env(), capture_output=True, text=True)
                    reports = []
                    if ran.returncode == 76:
                        break
                    if ran.returncode == 77 and not running:
                        raise WorkflowError(f"stack_fill: {', '.join(failed) or 'a task'} failed and the entries left wait for it; logs are in {stack_work}.")
                    if ran.returncode not in (0, 75, 77):
                        raise WorkflowError(ran.stderr.strip() or f"eb-stack stack fill exited {ran.returncode}.")
                    answer = json.loads(ran.stdout.splitlines()[0])
                    for task in answer.get("start", []):
                        print(f"stack_fill: start {task['id']} on {task['cores']} cores")
                        future = pool.submit(_fill_install, by_id[task["id"]], int(task["cores"]))
                        running[future] = (task["id"], time.monotonic())
                    if not running:
                        time.sleep(30)
                        continue
                    # The wait ends after 240 s without a finished build, so
                    # the next call renews the lease of the builds that run.
                    finished, _ = wait(running, timeout=240, return_when=FIRST_COMPLETED)
                    for future in finished:
                        eid, began = running.pop(future)
                        if future.exception() is None:
                            seconds = max(1, int(time.monotonic() - began))
                            print(f"stack_fill: {eid} installed in {seconds} s")
                            reports += ["--done", f"{eid}={seconds}"]
                        else:
                            print(f"stack_fill: {eid} failed: {future.exception()}")
                            failed.append(eid)
                            reports += ["--failed", eid]
            if failed:
                raise WorkflowError(f"stack_fill: {', '.join(failed)} failed; logs are in {stack_work}.")

    def _fill_marker():
        """One file per set of entries, so a changed entry runs the checkpoint again."""
        key = sha256("\n".join(f"{e.id}.{e.hash}" for e in stack.entries).encode()).hexdigest()[:16]
        return stack_work / "fill" / f"{key}.filled"

    rule stack_fill:
        # Builds the entries that are not installed, in this process, on the
        # cores of --cores. `eb-stack stack fill` names the entries to start
        # and the cores of each, every time a build ends.
        input:
            tools=tools_stamp
        run:
            _fill_run()

    checkpoint stack_filled:
        # What rule stack waits for under stack_scheduler: fill. The same
        # builds as rule stack_fill, with a file that records that this set
        # of entries went through them.
        input:
            tools=tools_stamp
        output:
            str(_fill_marker())
        run:
            _fill_run()
            Path(output[0]).parent.mkdir(parents=True, exist_ok=True)
            Path(output[0]).write_text("\n".join(f"{e.id}.{e.hash}" for e in stack.entries) + "\n")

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
            if stack_scheduler == "fill":
                print("scheduler: fill (eb-stack names the builds that start and the cores of each; the installs line is for stack_scheduler: rules)")
            else:
                print("scheduler: rules (one stack_install job per entry)")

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
        # The target comes before --config and --configfile, which take the words after them.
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
