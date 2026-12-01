#!/data/data/com.termux/files/usr/opt/nanobot/venv/bin/python
"""Local patch: always run the exec command guard, so tools.exec.denyPatterns
apply even when restrictToWorkspace is off. Called from update.sh.
Exit codes: 0 applied or already applied, 1 upstream code changed, 2 compile failed (rolled back)."""
import importlib.util, pathlib, py_compile, shutil, sys, time

MARK = "# LOCAL PATCH: always run the command guard"
OLD = '''        # Full access is an explicit trust decision. Keep the application-level
        # command guard aligned with the selected access mode instead of
        # continuing to block commands after workspace restriction is disabled.
        if access.restrict_to_workspace:
            guard_error = self._guard_command(
                shlex.join(command) if isinstance(command, list) else command,
                cwd,
                restrict_to_workspace=True,
                workspace_root=workspace_root,
            )
            if guard_error:
                return guard_error
'''
NEW = '''        # LOCAL PATCH: always run the command guard so denyPatterns apply
        # even with full file access. Path restriction still follows the mode.
        guard_error = self._guard_command(
            shlex.join(command) if isinstance(command, list) else command,
            cwd,
            restrict_to_workspace=access.restrict_to_workspace,
            workspace_root=workspace_root,
        )
        if guard_error:
            return guard_error
'''

f = pathlib.Path(importlib.util.find_spec("nanobot").submodule_search_locations[0]) / "agent/tools/shell.py"
src = f.read_text()
if MARK in src:
    print("exec guard patch: already applied"); sys.exit(0)
if OLD not in src:
    print("exec guard patch: NOT applied, upstream code changed. denyPatterns are INACTIVE. Review shell.py.", file=sys.stderr); sys.exit(1)
bak = f.with_name(f"shell.py.bak-{int(time.time())}")
shutil.copy2(f, bak)
f.write_text(src.replace(OLD, NEW, 1))
try:
    py_compile.compile(str(f), doraise=True)
except Exception as e:
    shutil.copy2(bak, f)
    print(f"exec guard patch: compile failed, rolled back: {e}", file=sys.stderr); sys.exit(2)
print(f"exec guard patch: applied (backup {bak.name})")
