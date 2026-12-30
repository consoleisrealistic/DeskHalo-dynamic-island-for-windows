"""Tells Windows where the libraries of the Store package are."""
import os
import sys


def dlls():
    if not getattr(sys, 'frozen', False) or sys.platform != 'win32':
        return
    import ctypes
    k = ctypes.windll.kernel32
    n = ctypes.c_uint32(0)
    if k.GetCurrentPackageFullName(ctypes.byref(n), None) != 122:
        return
    k.SetDefaultDllDirectories.argtypes = [ctypes.c_uint32]
    k.AddDllDirectory.argtypes = [ctypes.c_wchar_p]
    k.AddDllDirectory.restype = ctypes.c_void_p
    base = getattr(sys, '_MEIPASS', os.path.dirname(sys.executable))
    k.SetDefaultDllDirectories(0x1000)
    for d in (base, os.path.join(base, 'PySide6'), os.path.join(base, 'shiboken6'), os.path.dirname(sys.executable)):
        if os.path.isdir(d):
            k.AddDllDirectory(d)
