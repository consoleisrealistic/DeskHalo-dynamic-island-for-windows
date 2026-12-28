import os
import sys
import logging

log = logging.getLogger('island.pc')
on = sys.platform == 'win32'
skipx = {'textinputhost.exe', 'shellexperiencehost.exe', 'searchhost.exe', 'startmenuexperiencehost.exe', 'applicationframehost.exe', 'lockapp.exe', 'systemsettings.exe_'}


def windows(frames=False):
    """The open windows, the front one first. frames: with those of Store apps that live in a frame of Windows."""
    if not on:
        return []
    import ctypes
    from ctypes import wintypes
    u, k, dw = ctypes.windll.user32, ctypes.windll.kernel32, ctypes.windll.dwmapi
    me = os.getpid()
    out = []
    u.GetWindowTextLengthW.argtypes = [wintypes.HWND]
    u.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
    u.GetWindowLongW.argtypes = [wintypes.HWND, ctypes.c_int]
    u.GetWindow.argtypes = [wintypes.HWND, wintypes.UINT]
    u.GetWindow.restype = wintypes.HWND
    u.IsWindowVisible.argtypes = [wintypes.HWND]
    u.IsIconic.argtypes = [wintypes.HWND]
    u.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    fg = u.GetForegroundWindow()

    def exe(pid):
        h = k.OpenProcess(0x1000, False, pid)
        if not h:
            return ''
        try:
            b = ctypes.create_unicode_buffer(1024)
            n = wintypes.DWORD(1024)
            return b.value if k.QueryFullProcessImageNameW(h, 0, b, ctypes.byref(n)) else ''
        finally:
            k.CloseHandle(h)

    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def each(h, _):
        try:
            if not u.IsWindowVisible(h) or u.GetWindow(h, 4):
                return True
            ex = u.GetWindowLongW(h, -20)
            if ex & 0x80 and not ex & 0x40000:
                return True
            cl = ctypes.c_int(0)
            dw.DwmGetWindowAttribute(wintypes.HWND(h), 14, ctypes.byref(cl), 4)
            if cl.value:
                return True
            n = u.GetWindowTextLengthW(h)
            if n <= 0:
                return True
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            pid = wintypes.DWORD()
            u.GetWindowThreadProcessId(h, ctypes.byref(pid))
            if pid.value == me:
                return True
            p = exe(pid.value)
            x = os.path.basename(p).lower()
            if x in skipx and not (frames and x == 'applicationframehost.exe'):
                return True
            out.append(dict(h=int(h), t=b.value[:120], p=p, a=os.path.splitext(os.path.basename(p))[0] if p else '', min=bool(u.IsIconic(h)), fg=int(h) == int(fg or 0)))
        except Exception as e:
            log.debug('window: %s', e)
        return True
    u.EnumWindows(each, 0)
    return out[:40]


def wact(h, a):
    if not on:
        return
    import ctypes
    from ctypes import wintypes
    u = ctypes.windll.user32
    h = wintypes.HWND(int(h))
    if not u.IsWindow(h) or a != 'close' and u.IsHungAppWindow(h):
        # Showing the window of a program that hangs would make DeskHalo wait with it.
        return
    if a == 'focus':
        if u.IsIconic(h):
            u.ShowWindowAsync(h, 9)
        u.keybd_event(0x12, 0, 0, 0)
        u.keybd_event(0x12, 0, 2, 0)
        u.SetForegroundWindow(h)
        u.BringWindowToTop(h)
    elif a == 'min':
        u.ShowWindowAsync(h, 6)
    elif a == 'max':
        u.ShowWindowAsync(h, 3 if not u.IsZoomed(h) else 9)
    elif a == 'close':
        u.PostMessageW(h, 0x0010, 0, 0)


def warm(f):
    if not on:
        return
    import ctypes
    f = min(max(float(f), 0.0), 1.0)
    r, g, b = 1.0, 1.0 - .28 * f, 1.0 - .62 * f
    ramp = (ctypes.c_ushort * 768)()
    for i in range(256):
        ramp[i] = min(65535, int(i * 256 * r))
        ramp[256 + i] = min(65535, int(i * 256 * g))
        ramp[512 + i] = min(65535, int(i * 256 * b))
    u, gd = ctypes.windll.user32, ctypes.windll.gdi32

    class dd(ctypes.Structure):
        _fields_ = [('cb', ctypes.c_ulong), ('name', ctypes.c_wchar * 32), ('str', ctypes.c_wchar * 128), ('flags', ctypes.c_ulong), ('id', ctypes.c_wchar * 128), ('key', ctypes.c_wchar * 128)]
    i, done = 0, 0
    while True:
        d = dd()
        d.cb = ctypes.sizeof(dd)
        if not u.EnumDisplayDevicesW(None, i, ctypes.byref(d), 0):
            break
        i += 1
        if not d.flags & 1:
            continue
        dc = gd.CreateDCW(d.name, None, None, None)
        if dc:
            done += 1 if gd.SetDeviceGammaRamp(dc, ctypes.byref(ramp)) else 0
            gd.DeleteDC(dc)
    if not done:
        dc = u.GetDC(None)
        gd.SetDeviceGammaRamp(dc, ctypes.byref(ramp))
        u.ReleaseDC(None, dc)
