"""Writes an MP4 with the H.264 encoder that comes with Windows. The sound, when there is some, becomes AAC."""
import ctypes
import logging

from .com import com, gid, ok, dword, qword

log = logging.getLogger('island.mp4')
video = '{73646976-0000-0010-8000-00aa00389b71}'
h264 = '{34363248-0000-0010-8000-00aa00389b71}'
rgb32 = '{00000016-0000-0010-8000-00aa00389b71}'
audio = '{73647561-0000-0010-8000-00aa00389b71}'
aac, pcm = '{00001610-0000-0010-8000-00aa00389b71}', '{00000001-0000-0010-8000-00aa00389b71}'
chans, hertz = '{37e48bf5-645e-4c5b-89de-ada9e29b696a}', '{5faeeae7-0290-4c31-9e8a-c534f68d9dba}'
speed, block = '{1aab75c8-cfef-451c-ab95-ac034b8e1731}', '{322de230-9eeb-43bd-ab7a-ff412251541d}'
depth, alone = '{f2deb57f-40fa-4764-aa33-ed4f2d1ff669}', '{c9173739-5e56-461c-b713-46fb995cb95f}'
major, sub = '{48eba18e-f8c9-4687-bf11-0a74c9f96a8f}', '{f7e34c9a-42e8-4714-b74b-cb29d72c35e5}'
rate, lace = '{20332624-fb0d-4d9e-bd0d-cbf6786c102e}', '{e2724bb8-e676-4806-b4b2-a8d6efb44ccd}'
fsize, frate = '{1652c33d-d6b2-4012-b834-72030849a37d}', '{c459a2e8-3d2c-4e44-b132-fee5156c7bb0}'
aspect, stride = '{c6376a1e-8d0a-4027-be45-6d9a0ad39bb6}', '{644b4e48-1e02-4516-b0eb-c01ca9d49ac6}'
version = 0x20070
hz = 48000


class writer:
    """frame() takes 32-bit pictures (B, G, R, X), top row first. sound: stereo, 48 kHz, 16 bits, for the whole video."""
    def __init__(s, path, w, h, fps=30, bits=12_000_000, sound=None):
        s.w, s.h, s.fps, s.n = w, h, fps, 0
        s.snd, s.said, s.j = sound, 0, dword()
        s.mf, rw = ctypes.WinDLL('mfplat'), ctypes.WinDLL('mfreadwrite')
        s.ole = ctypes.WinDLL('ole32')
        s.ole.CoInitializeEx(None, 0)
        ok(s.mf.MFStartup(dword(version), dword(0)), 'MFStartup')
        s.s, s.i = com(), dword()
        s.up = True
        try:
            ok(rw.MFCreateSinkWriterFromURL(ctypes.c_wchar_p(path), None, None, ctypes.byref(s.s.p)), 'sink')
            o = s.kind(h264, bits)
            s.s.call(3, o.p, ctypes.byref(s.i))
            o.free()
            o = s.kind(rgb32)
            # A positive row length says that the first row is the top one.
            o.call(21, ctypes.byref(gid(stride)), dword(w * 4))
            s.s.call(4, s.i, o.p, ctypes.c_void_p())
            o.free()
            if s.snd:
                o = s.tone(aac)
                s.s.call(3, o.p, ctypes.byref(s.j))
                o.free()
                o = s.tone(pcm)
                s.s.call(4, s.j, o.p, ctypes.c_void_p())
                o.free()
            s.s.call(5)
        except Exception:
            s.close()
            raise

    def kind(s, what, bits=0):
        t = com()
        ok(s.mf.MFCreateMediaType(ctypes.byref(t.p)), 'type')
        t.call(24, ctypes.byref(gid(major)), ctypes.byref(gid(video)))
        t.call(24, ctypes.byref(gid(sub)), ctypes.byref(gid(what)))
        if bits:
            t.call(21, ctypes.byref(gid(rate)), dword(bits))
        t.call(21, ctypes.byref(gid(lace)), dword(2))
        t.call(22, ctypes.byref(gid(fsize)), qword(s.w << 32 | s.h))
        t.call(22, ctypes.byref(gid(frate)), qword(s.fps << 32 | 1))
        t.call(22, ctypes.byref(gid(aspect)), qword(1 << 32 | 1))
        return t

    def tone(s, what):
        t = com()
        ok(s.mf.MFCreateMediaType(ctypes.byref(t.p)), 'type')
        t.call(24, ctypes.byref(gid(major)), ctypes.byref(gid(audio)))
        t.call(24, ctypes.byref(gid(sub)), ctypes.byref(gid(what)))
        # The encoder knows only a few rates: 24,000 bytes a second is its best one.
        for k, v in ((chans, 2), (hertz, hz), (depth, 16), (speed, 24000 if what == aac else hz * 4)) + (((block, 4), (alone, 1)) if what == pcm else ()):
            t.call(21, ctypes.byref(gid(k)), dword(v))
        return t

    def frame(s, data):
        # The sound stays a little ahead, because the file wants both side by side.
        s.voice((s.n + 1) * hz // s.fps + hz // 2)
        s.put(s.i, data, s.n * 10_000_000 // s.fps, (s.n + 1) * 10_000_000 // s.fps)
        s.n += 1

    def voice(s, to):
        end = min(to, len(s.snd) // 4) if s.snd else 0
        while s.said < end:
            k = min(end - s.said, 4800)
            s.put(s.j, s.snd[s.said * 4:(s.said + k) * 4], s.said * 10_000_000 // hz, (s.said + k) * 10_000_000 // hz)
            s.said += k

    def put(s, i, data, t, e):
        n = len(data)
        b, x = com(), com()
        ok(s.mf.MFCreateMemoryBuffer(dword(n), ctypes.byref(b.p)), 'buffer')
        try:
            at = ctypes.c_void_p()
            b.call(3, ctypes.byref(at), ctypes.c_void_p(), ctypes.c_void_p())
            ctypes.memmove(at, data, n)
            b.call(4)
            b.call(6, dword(n))
            ok(s.mf.MFCreateSample(ctypes.byref(x.p)), 'sample')
            x.call(42, b.p)
            x.call(36, ctypes.c_int64(t))
            x.call(38, ctypes.c_int64(e - t))
            s.s.call(6, i, x.p)
        finally:
            x.free()
            b.free()

    def end(s):
        try:
            s.voice(s.n * hz // s.fps)
            s.s.call(11)
        finally:
            s.close()

    def close(s):
        if s.up:
            s.up = False
            s.s.free()
            s.mf.MFShutdown()
            s.ole.CoUninitialize()
