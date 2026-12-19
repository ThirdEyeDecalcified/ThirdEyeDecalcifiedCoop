"""Lua 5.4 syntax check (compiles, never runs), for PCs without luac/texluac.
Needs: python -m pip install --user lupa
Usage: python tools/check_lua_syntax.py <file.lua> [...]   (no output = pass)
"""
import sys
import lupa.lua54 as lupa

rt = lupa.LuaRuntime()
compile_only = rt.eval("function(src, name) local f, e = load(src, '@' .. name); return e end")
bad = 0
for path in sys.argv[1:]:
    with open(path, "rb") as fh:
        err = compile_only(fh.read(), path)
    if err:
        print(err)
        bad += 1
sys.exit(1 if bad else 0)
