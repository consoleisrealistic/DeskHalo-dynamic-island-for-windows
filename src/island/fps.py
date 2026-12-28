import sys
import time
import struct
import uuid
import ctypes
import threading

name = 'IslandFrameCounter'
dxgi = 'ca11c036-0102-4a2d-a6ad-f03cfed5d3c9'
d3d9 = '783aca0a-790e-4d7f-8451-aa850511c6b9'


class guid(ctypes.Structure):
    _fields_ = [('a', ctypes.c_uint32), ('b', ctypes.c_uint16), ('c', ctypes.c_uint16), ('d', ctypes.c_ubyte * 8)]


class wnode(ctypes.Structure):
    _fields_ = [('size', ctypes.c_uint32), ('provider', ctypes.c_uint32), ('context', ctypes.c_uint64), ('stamp', ctypes.c_int64),
                ('guid', guid), ('clock', ctypes.c_uint32), ('flags', ctypes.c_uint32)]


class props(ctypes.Structure):
    _fields_ = [('node', wnode), ('bufsize', ctypes.c_uint32), ('minbuf', ctypes.c_uint32), ('maxbuf', ctypes.c_uint32), ('maxfile', ctypes.c_uint32),
                ('mode', ctypes.c_uint32), ('flush', ctypes.c_uint32), ('enable', ctypes.c_uint32), ('age', ctypes.c_int32), ('nbuf', ctypes.c_uint32),
                ('free', ctypes.c_uint32), ('lost', ctypes.c_uint32), ('written', ctypes.c_uint32), ('loglost', ctypes.c_uint32), ('rtlost', ctypes.c_uint32),
                ('thread', ctypes.c_void_p), ('fileoff', ctypes.c_uint32), ('nameoff', ctypes.c_uint32)]


class tracehead(ctypes.Structure):
    _fields_ = [('size', ctypes.c_uint16), ('flags', ctypes.c_uint16), ('version', ctypes.c_uint32), ('tid', ctypes.c_uint32), ('pid', ctypes.c_uint32),
                ('stamp', ctypes.c_int64), ('guid', guid), ('cpu', ctypes.c_uint64)]


class trace(ctypes.Structure):
    _fields_ = [('head', tracehead), ('inst', ctypes.c_uint32), ('parent', ctypes.c_uint32), ('pguid', guid), ('mof', ctypes.c_void_p),
                ('moflen', ctypes.c_uint32), ('ctx', ctypes.c_uint32)]


class systime(ctypes.Structure):
    _fields_ = [(k, ctypes.c_uint16) for k in ('y', 'mo', 'dw', 'd', 'h', 'mi', 's', 'ms')]


class zone(ctypes.Structure):
    _fields_ = [('bias', ctypes.c_int32), ('std', ctypes.c_uint16 * 32), ('stddate', systime), ('stdbias', ctypes.c_int32),
                ('day', ctypes.c_uint16 * 32), ('daydate', systime), ('daybias', ctypes.c_int32)]


class filehead(ctypes.Structure):
    _fields_ = [('bufsize', ctypes.c_uint32), ('version', ctypes.c_uint32), ('prov', ctypes.c_uint32), ('cpus', ctypes.c_uint32), ('end', ctypes.c_int64),
                ('timer', ctypes.c_uint32), ('maxfile', ctypes.c_uint32), ('mode', ctypes.c_uint32), ('written', ctypes.c_uint32), ('inst', guid),
                ('logger', ctypes.c_wchar_p), ('file', ctypes.c_wchar_p), ('tz', zone), ('boot', ctypes.c_int64), ('freq', ctypes.c_int64),
                ('start', ctypes.c_int64), ('reserved', ctypes.c_uint32), ('lost', ctypes.c_uint32)]


onrec = getattr(ctypes, "WINFUNCTYPE", ctypes.CFUNCTYPE)(None, ctypes.c_void_p)


class logfile(ctypes.Structure):
    _fields_ = [('file', ctypes.c_wchar_p), ('logger', ctypes.c_wchar_p), ('now', ctypes.c_int64), ('read', ctypes.c_uint32), ('mode', ctypes.c_uint32),
                ('event', trace), ('head', filehead), ('bufcb', ctypes.c_void_p), ('bufsize', ctypes.c_uint32), ('filled', ctypes.c_uint32),
                ('lost', ctypes.c_uint32), ('cb', onrec), ('kernel', ctypes.c_uint32), ('ctx', ctypes.c_void_p)]


def gid(text):
    return guid.from_buffer_copy(uuid.UUID(text).bytes_le)


def block():
    size = ctypes.sizeof(props) + 2048
    buf = ctypes.create_string_buffer(size)
    p = props.from_buffer(buf)
    p.node.size = size
    p.node.flags = 0x00020000
    p.node.clock = 1
    p.mode = 0x00000100
    p.nameoff = ctypes.sizeof(props)
    return buf


class fdesc(ctypes.Structure):
    _fields_ = [('ptr', ctypes.c_uint64), ('size', ctypes.c_uint32), ('type', ctypes.c_uint32)]


class eparams(ctypes.Structure):
    _fields_ = [('version', ctypes.c_uint32), ('prop', ctypes.c_uint32), ('flags', ctypes.c_uint32), ('source', guid), ('desc', ctypes.c_void_p), ('n', ctypes.c_uint32)]


def only(ids):
    raw = struct.pack(f'<BBH{len(ids)}H', 1, 0, len(ids), *ids)
    buf = ctypes.create_string_buffer(raw, len(raw))
    d = fdesc(ctypes.addressof(buf), len(raw), 0x80000200)
    return eparams(2, 0, 0, guid(), ctypes.addressof(d), 1), d, buf


def main():
    if sys.platform != 'win32' or len(sys.argv) < 3:
        return 1
    import psutil
    game, boss = int(sys.argv[1]), int(sys.argv[2])
    adv = ctypes.WinDLL('advapi32')
    adv.StartTraceW.argtypes = [ctypes.POINTER(ctypes.c_uint64), ctypes.c_wchar_p, ctypes.c_void_p]
    adv.ControlTraceW.argtypes = [ctypes.c_uint64, ctypes.c_wchar_p, ctypes.c_void_p, ctypes.c_uint32]
    adv.EnableTraceEx2.argtypes = [ctypes.c_uint64, ctypes.POINTER(guid), ctypes.c_uint32, ctypes.c_ubyte, ctypes.c_uint64, ctypes.c_uint64, ctypes.c_uint32, ctypes.c_void_p]
    adv.OpenTraceW.restype = ctypes.c_uint64
    adv.OpenTraceW.argtypes = [ctypes.c_void_p]
    adv.ProcessTrace.argtypes = [ctypes.POINTER(ctypes.c_uint64), ctypes.c_uint32, ctypes.c_void_p, ctypes.c_void_p]
    adv.CloseTrace.argtypes = [ctypes.c_uint64]

    say = lambda t: (sys.stdout.write(t + '\n'), sys.stdout.flush())
    adv.ControlTraceW(0, name, block(), 1)
    ses = ctypes.c_uint64(0)
    keep = block()
    rc = adv.StartTraceW(ctypes.byref(ses), name, keep)
    if rc == 5:
        say('denied')
        return 2
    if rc != 0:
        say(f'error start {rc}')
        return 3
    count = [0]
    try:
        for g, ids in ((dxgi, (42, 55)), (d3d9, (1,))):
            flt = only(ids)
            rc = adv.EnableTraceEx2(ses.value, ctypes.byref(gid(g)), 1, 4, 0, 0, 0, ctypes.byref(flt[0]))
            if rc != 0:
                rc = adv.EnableTraceEx2(ses.value, ctypes.byref(gid(g)), 1, 4, 0, 0, 0, None)
            if rc != 0:
                say(f'error enable {rc}')

        def seen(rec):
            try:
                if ctypes.c_uint32.from_address(rec + 12).value != game:
                    return
                prov = ctypes.c_uint32.from_address(rec + 24).value
                eid = ctypes.c_uint16.from_address(rec + 40).value
                if (prov == 0xCA11C036 and eid in (42, 55)) or (prov == 0x783ACA0A and eid == 1):
                    count[0] += 1
            except Exception:
                pass

        cb = onrec(seen)
        lf = logfile()
        lf.logger = name
        lf.mode = 0x00000100 | 0x10000000
        lf.cb = cb
        h = adv.OpenTraceW(ctypes.byref(lf))
        if h in (0xFFFFFFFFFFFFFFFF, 0xFFFFFFFF):
            say(f'error open {ctypes.GetLastError()}')
            return 4
        hs = ctypes.c_uint64(h)
        threading.Thread(target=lambda: adv.ProcessTrace(ctypes.byref(hs), 1, None, None), daemon=True).start()
        gone = threading.Event()

        def hang():
            try:
                sys.stdin.read()
            except Exception:
                pass
            gone.set()

        threading.Thread(target=hang, daemon=True).start()
        say('ready')
        last = time.perf_counter()
        while not gone.wait(1) and psutil.pid_exists(game) and psutil.pid_exists(boss):
            now = time.perf_counter()
            n, count[0] = count[0], 0
            say(f'fps {n / (now - last):.1f}')
            last = now
        adv.CloseTrace(h)
    finally:
        adv.ControlTraceW(ses.value, None, block(), 1)
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (BrokenPipeError, KeyboardInterrupt):
        sys.exit(0)
