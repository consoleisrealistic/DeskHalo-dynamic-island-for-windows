"""The few Windows Runtime calls the bundled packages do not cover: the lock screen picture and Windows Hello."""
import sys
import time
import ctypes
import logging

log = logging.getLogger('island.wrt')
on = sys.platform == 'win32'


class guid(ctypes.Structure):
    _fields_ = [('a', ctypes.c_uint32), ('b', ctypes.c_uint16), ('c', ctypes.c_uint16), ('d', ctypes.c_ubyte * 8)]

    @classmethod
    def of(cls, t):
        import uuid
        return cls.from_buffer_copy(uuid.UUID(t).bytes_le)


info = '00000036-0000-0000-c000-000000000046'
stream = '905a0fe1-bc53-11df-8c49-001e4fc686da'
locks = '3ee9d3ad-b607-40ae-b426-7631d9821269'
hello = 'af4f3f91-564c-4ddc-b8b5-973447627c65'
helloin = '39e050c3-4e74-441a-8dc0-b81104df949c'
helloop = 'fd596ffd-2318-558f-9dbe-d21df43764a5'


def vt(p, i, *types):
    """Method i of a COM object, ready to call."""
    f = ctypes.WINFUNCTYPE(ctypes.c_long, ctypes.c_void_p, *types)
    return f(ctypes.cast(ctypes.cast(p, ctypes.POINTER(ctypes.c_void_p))[0], ctypes.POINTER(ctypes.c_void_p))[i])


def need(hr, what):
    if hr < 0:
        raise OSError(f'{what} failed: 0x{hr & 0xFFFFFFFF:08X}')


def drop(p):
    if p and p.value:
        vt(p, 2)(p)


class hstr:
    def __init__(s, t):
        s.h = ctypes.c_void_p()
        c = ctypes.windll.combase
        c.WindowsCreateString.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_void_p]
        c.WindowsDeleteString.argtypes = [ctypes.c_void_p]
        need(c.WindowsCreateString(t, len(t.encode('utf-16-le')) // 2, ctypes.byref(s.h)), 'string')

    def __enter__(s):
        return s.h

    def __exit__(s, *a):
        ctypes.windll.combase.WindowsDeleteString(s.h)


class room:
    """Runs its body on a thread that Windows Runtime calls may use."""

    def __enter__(s):
        c = ctypes.windll.combase
        for n in ('RoInitialize', 'RoGetActivationFactory'):
            getattr(c, n).restype = ctypes.c_long
        c.RoGetActivationFactory.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
        s.ok = c.RoInitialize(1) >= 0
        return s

    def __exit__(s, *a):
        if s.ok:
            ctypes.windll.combase.RoUninitialize()


def factory(name, iid):
    p = ctypes.c_void_p()
    with hstr(name) as h:
        need(ctypes.windll.combase.RoGetActivationFactory(h, ctypes.byref(guid.of(iid)), ctypes.byref(p)), name)
    return p


def wait(op, secs):
    """Waits until an async operation ends."""
    a = ctypes.c_void_p()
    need(vt(op, 0, ctypes.c_void_p, ctypes.c_void_p)(op, ctypes.byref(guid.of(info)), ctypes.byref(a)), 'async')
    try:
        st, end = ctypes.c_int32(0), time.monotonic() + secs
        while True:
            need(vt(a, 7, ctypes.c_void_p)(a, ctypes.byref(st)), 'status')
            if st.value:
                break
            if time.monotonic() > end:
                vt(a, 9)(a)
                raise OSError('Windows did not answer in time')
            time.sleep(.03)
        if st.value != 1:
            hr = ctypes.c_long(0)
            vt(a, 8, ctypes.c_void_p)(a, ctypes.byref(hr))
            raise OSError(f'Windows refused: 0x{hr.value & 0xFFFFFFFF:08X}')
    finally:
        drop(a)


def answer(op):
    r = ctypes.c_int32(-1)
    need(vt(op, 8, ctypes.c_void_p)(op, ctypes.byref(r)), 'result')
    return r.value


def lockset(path):
    """Makes a picture file the lock screen picture of this user."""
    with room():
        f, st, op = factory('Windows.System.UserProfile.LockScreen', locks), ctypes.c_void_p(), ctypes.c_void_p()
        try:
            fn = ctypes.windll.shcore.CreateRandomAccessStreamOnFile
            fn.restype, fn.argtypes = ctypes.c_long, [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_void_p]
            need(fn(path, 0, ctypes.byref(guid.of(stream)), ctypes.byref(st)), 'open picture')
            need(vt(f, 9, ctypes.c_void_p, ctypes.c_void_p)(f, st, ctypes.byref(op)), 'lock screen')
            wait(op, 15)
        finally:
            for x in (op, st, f):
                drop(x)


def lockget(path):
    """Saves the lock screen picture in use now to a file."""
    with room():
        f, st, cs = factory('Windows.System.UserProfile.LockScreen', locks), ctypes.c_void_p(), ctypes.c_void_p()
        try:
            need(vt(f, 7, ctypes.c_void_p)(f, ctypes.byref(st)), 'read lock screen')
            fn = ctypes.windll.shcore.CreateStreamOverRandomAccessStream
            fn.restype, fn.argtypes = ctypes.c_long, [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
            need(fn(st, ctypes.byref(guid.of('0000000c-0000-0000-c000-000000000046')), ctypes.byref(cs)), 'stream')
            read, buf, n, out = vt(cs, 3, ctypes.c_void_p, ctypes.c_ulong, ctypes.c_void_p), ctypes.create_string_buffer(65536), ctypes.c_ulong(0), bytearray()
            while True:
                need(read(cs, buf, 65536, ctypes.byref(n)), 'read')
                if not n.value or len(out) > 60_000_000:
                    break
                out += buf.raw[:n.value]
        finally:
            for x in (cs, st, f):
                drop(x)
    if len(out) < 100:
        raise OSError('the lock screen picture is empty')
    with open(path, 'wb') as fh:
        fh.write(out)


def canhello():
    """Whether Windows Hello (face, finger or PIN) can be asked."""
    if not on:
        return False
    try:
        with room():
            f, op = factory('Windows.Security.Credentials.UI.UserConsentVerifier', hello), ctypes.c_void_p()
            try:
                need(vt(f, 6, ctypes.c_void_p)(f, ctypes.byref(op)), 'hello')
                wait(op, 8)
                return answer(op) == 0
            finally:
                drop(op)
                drop(f)
    except Exception as e:
        log.info('windows hello unavailable: %s', e)
        return False


def askhello(hwnd, text):
    """Asks for face, finger or PIN. True only when Windows says it is the user."""
    with room():
        f, op = factory('Windows.Security.Credentials.UI.UserConsentVerifier', helloin), ctypes.c_void_p()
        try:
            with hstr(text) as h:
                need(vt(f, 6, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p)(f, hwnd, h, ctypes.byref(guid.of(helloop)), ctypes.byref(op)), 'hello')
            wait(op, 120)
            return answer(op) == 0
        finally:
            drop(op)
            drop(f)
