"""Small helpers to call Windows COM objects by their place in the interface."""
import ctypes
import uuid
from ctypes import wintypes


class guid(ctypes.Structure):
    _fields_ = [('b', ctypes.c_ubyte * 16)]


def gid(x):
    return guid((ctypes.c_ubyte * 16)(*uuid.UUID(x).bytes_le))


class com:
    """One interface pointer. call(n, ...) runs its nth function and raises when Windows reports an error."""
    def __init__(s, p=None):
        s.p = p if isinstance(p, ctypes.c_void_p) else ctypes.c_void_p(p)

    def call(s, n, *args):
        tab = ctypes.cast(s.p, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p)))[0]
        r = ctypes.WINFUNCTYPE(ctypes.c_long, ctypes.c_void_p, *[type(a) if not isinstance(a, type(ctypes.byref(ctypes.c_int()))) else ctypes.c_void_p for a in args])(tab[n])(s.p, *args)
        if r < 0:
            raise OSError(f'0x{r & 0xffffffff:08X} in call {n}')
        return r

    def free(s):
        if s.p:
            tab = ctypes.cast(s.p, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p)))[0]
            ctypes.WINFUNCTYPE(ctypes.c_ulong, ctypes.c_void_p)(tab[2])(s.p)
            s.p = ctypes.c_void_p()


def ok(r, what=''):
    r = ctypes.c_long(r).value
    if r < 0:
        raise OSError(f'0x{r & 0xffffffff:08X} {what}'.strip())
    return r


def make(cls, iid):
    ole = ctypes.WinDLL('ole32')
    ole.CoInitializeEx(None, 2)
    c = com()
    ok(ole.CoCreateInstance(ctypes.byref(gid(cls)), None, 5, ctypes.byref(gid(iid)), ctypes.byref(c.p)), 'CoCreateInstance')
    return c


dword, qword, hwnd = wintypes.DWORD, ctypes.c_uint64, wintypes.HWND
