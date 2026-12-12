"""Execute local Lua harnesses with the system Lua shared library (no WoW)."""
import ctypes, ctypes.util, sys
from pathlib import Path
lib=ctypes.CDLL(ctypes.util.find_library('lua5.4'))
lib.luaL_newstate.restype=ctypes.c_void_p
lib.luaL_openlibs.argtypes=[ctypes.c_void_p]
lib.luaL_loadbufferx.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_char_p,ctypes.c_void_p]
lib.lua_pcallk.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_longlong,ctypes.c_void_p]
lib.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_void_p]
lib.lua_tolstring.restype=ctypes.c_char_p
lib.lua_close.argtypes=[ctypes.c_void_p]
state=lib.luaL_newstate();lib.luaL_openlibs(state)
test,root=map(str,map(Path,sys.argv[1:3]))
source=('assert(loadfile('+repr(test)+'))('+repr(root)+')').encode()
rc=lib.luaL_loadbufferx(state,source,len(source),b'@test-runner',None)
if rc==0:rc=lib.lua_pcallk(state,0,0,0,0,None)
if rc:print(lib.lua_tolstring(state,-1,None).decode(),file=sys.stderr)
lib.lua_close(state)
raise SystemExit(1 if rc else 0)
