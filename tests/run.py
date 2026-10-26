"""Syntax-check and smoke-test BuffCheck3 in a mock WoW environment.

usage: pip install lupa && python -I tests/run.py .
"""
import os
import sys

import lupa.luajit21 as lupa

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(HERE)


def toc_files():
    files = []
    with open(os.path.join(ADDON, "BuffCheck3.toc"), encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.endswith(".lua"):
                files.append(line)
    return files


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def run(mode):
    print(f"== {mode}")
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(f'MODE = "{mode}"')
    lua.execute(read(os.path.join(HERE, "mock.lua")))
    lua.execute(read(os.path.join(ADDON, "libs", "LibStub", "LibStub.lua")))
    # fake glow lib so glow code paths run
    lua.execute('local l = LibStub:NewLibrary("LibCustomGlow-1.0", 1) '
                'l.ButtonGlow_Start = function(b) b.__glow = true end '
                'l.ButtonGlow_Stop = function(b) b.__glow = false end')
    loader = lua.eval("""function(src, name, ns)
        local fn, err = loadstring(src, "@" .. name)
        if not fn then error(err) end
        fn("BuffCheck3", ns)
    end""")
    ns = lua.table()
    lua.execute("""GLOBAL_WRITES = {}
        setmetatable(_G, {__newindex = function(t, k, v)
            local info = debug.getinfo(2, "S")
            if info and info.source:match("%.lua$") then GLOBAL_WRITES[k] = info.source end
            rawset(t, k, v)
        end})""")
    for name in toc_files():
        loader(read(os.path.join(ADDON, name)), name, ns)
    failures = lua.execute(read(os.path.join(HERE, "scenario.lua")))
    allowed = {"BuffCheck3", "BINDING_HEADER_BUFFCHECK3", "SLASH_BUFFCHECK1", "SLASH_BUFFCHECK2",
               "BuffCheck3_SavedConsumes", "BuffCheck3_Config", "BuffCheck3_Textures", "BuffCheck3CharDB"}
    for k, src in lua.globals().GLOBAL_WRITES.items():
        if k not in allowed and not str(k).startswith("BINDING_NAME_CLICK BuffCheck3Slot"):
            print(f"  global written: {k} ({src})")
            failures += 1
    return failures


total = 0
for mode in ("era", "forever"):
    total += run(mode)
sys.exit(1 if total else 0)
