#!/data/data/com.termux/files/usr/opt/nanobot/venv/bin/python
"""Local patch: do not replay signed thinking blocks to Anthropic.
They are bound to the original tools/prefix; replaying them after the tools
list changes causes a 400. Called from update.sh.
Exit codes: 0 applied or already applied, 1 upstream code changed, 2 compile failed (rolled back)."""
import importlib.util, pathlib, py_compile, shutil, sys, time

MARK = "# Signed thinking blocks are bound to the original tools/prefix"
OLD = '''        for tb in cast(Iterable[object], msg.get("thinking_blocks") or []):
'''
NEW = '''        # Signed thinking blocks are bound to the original tools/prefix; replaying them after
        # the tools list changes causes a 400, so they are not sent back.
        for tb in cast(Iterable[object], []):
'''

f = pathlib.Path(importlib.util.find_spec("nanobot").submodule_search_locations[0]) / "providers/anthropic_provider.py"
src = f.read_text()
if MARK in src:
    print("anthropic thinking patch: already applied"); sys.exit(0)
if src.count(OLD) != 1:
    print("anthropic thinking patch: NOT applied, upstream code changed. Thinking blocks may cause 400s. Review anthropic_provider.py.", file=sys.stderr); sys.exit(1)
bak = f.with_name(f"anthropic_provider.py.bak-{int(time.time())}")
shutil.copy2(f, bak)
f.write_text(src.replace(OLD, NEW, 1))
try:
    py_compile.compile(str(f), doraise=True)
except Exception as e:
    shutil.copy2(bak, f)
    print(f"anthropic thinking patch: compile failed, rolled back: {e}", file=sys.stderr); sys.exit(2)
print(f"anthropic thinking patch: applied (backup {bak.name})")
