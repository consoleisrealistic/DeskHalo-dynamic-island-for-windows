import os
import time
import sys
import math
import wave
import struct
import logging
import subprocess
import threading

log = logging.getLogger('island.win')
on = sys.platform == 'win32'

exnoact = 0x08000000
extool = 0x00000080
runkey = r'Software\Microsoft\Windows\CurrentVersion\Run'
themekey = r'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
name = 'DynamicIsland'
hots = ((1, 0x20, 'Space', 'open'), (2, 0x48, 'H', 'hide'), (3, 0x43, 'C', 'colour'), (4, 0x53, 'S', 'screenshot'), (5, 0x47, 'G', 'gaming'), (6, 0x46, 'F', 'ambient'), (7, 0x54, 'T', 'copy text'), (8, 0x41, 'A', 'ask'), (10, 0x56, 'V', 'voice note'), (11, 0x44, 'D', 'voice typing'), (12, 0x50, 'P', 'teleprompter'), (13, 0x4B, 'K', 'search'), (14, 0x4D, 'M', 'mini player'), (15, 0x25, 'Left', 'window left'), (16, 0x27, 'Right', 'window right'), (17, 0x26, 'Up', 'window up'),
        (18, 0x28, 'Down', 'window back'), (19, 0x57, 'W', 'windows'), (20, 0x4C, 'L', 'music lock'), (21, 0x4A, 'J', 'tell DeskHalo'), (22, 0x4F, 'O', 'circle and ask'), (23, 0x4E, 'N', 'name this song'))
# Editors use Ctrl + Alt + arrows a lot, so moving windows starts on another set of keys.
homes = {15: 0x000B, 16: 0x000B, 17: 0x000B, 18: 0x000B}
muted = set()
bound = {}
custom = {}
fwd = [False]
vks = dict(Space=0x20, PrintScreen=0x2C, Up=0x26, Down=0x28, Left=0x25, Right=0x27, Home=0x24, End=0x23, Insert=0x2D, Delete=0x2E, PageUp=0x21, PageDown=0x22, Tab=0x09, Enter=0x0D, Backspace=0x08)


def parse(txt):
    mod, vk = 0, 0
    for p in str(txt or '').split('+'):
        p = p.strip()
        q = p.lower()
        if q in ('ctrl', 'control'):
            mod |= 2
        elif q == 'alt':
            mod |= 1
        elif q == 'shift':
            mod |= 4
        elif q == 'win':
            mod |= 8
        elif p in vks:
            vk = vks[p]
        elif len(p) == 1 and p.upper().isalnum() and p.isascii():
            vk = ord(p.upper())
        elif q.startswith('f') and q[1:].isdigit() and 1 <= int(q[1:]) <= 24:
            vk = 0x6F + int(q[1:])
        else:
            return None
    if not vk or (not mod and vk != 0x2C and not 0x70 <= vk <= 0x87):
        return None
    return mod, vk


def label(mod):
    return ' + '.join(n for b, n in ((8, 'Win'), (2, 'Ctrl'), (1, 'Alt'), (4, 'Shift')) if mod & b)

if on:
    import ctypes
    import winreg
    from ctypes import wintypes

    u32 = ctypes.windll.user32
    k32 = ctypes.windll.kernel32
    sh32 = ctypes.windll.shell32
    u32.GetWindowLongPtrW.restype = ctypes.c_ssize_t
    u32.GetWindowLongPtrW.argtypes = [wintypes.HWND, ctypes.c_int]
    u32.SetWindowLongPtrW.restype = ctypes.c_ssize_t
    u32.SetWindowLongPtrW.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.c_ssize_t]
    u32.SetWindowPos.argtypes = [wintypes.HWND, wintypes.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.UINT]
    u32.SetForegroundWindow.argtypes = [wintypes.HWND]
    u32.RegisterHotKey.argtypes = [wintypes.HWND, ctypes.c_int, wintypes.UINT, wintypes.UINT]
    u32.UnregisterHotKey.argtypes = [wintypes.HWND, ctypes.c_int]


def safe(df=None):
    def wrap(f):
        def run(*a, **k):
            if not on:
                return df
            try:
                return f(*a, **k)
            except Exception as e:
                log.warning('%s failed: %s', f.__name__, e)
                return df
        run.__name__ = f.__name__
        return run
    return wrap


@safe()
def ex(hwnd, bits, add):
    cur = u32.GetWindowLongPtrW(hwnd, -20)
    new = cur | bits if add else cur & ~bits
    if new != cur:
        u32.SetWindowLongPtrW(hwnd, -20, new)


@safe()
def top(hwnd):
    u32.SetWindowPos(hwnd, -1, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010)


@safe()
def front(hwnd):
    u32.SetForegroundWindow(hwnd)


@safe(False)
def busy():
    st = ctypes.c_int(0)
    if sh32.SHQueryUserNotificationState(ctypes.byref(st)) != 0:
        return False
    return st.value in (2, 3, 4)


@safe()
def awake(v):
    k32.SetThreadExecutionState(0x80000000 | (0x00000001 | 0x00000002 if v else 0))


@safe()
def full():
    """Asks Windows to treat the app like the one in front. An island is never the active window, and Windows 11 moves the
    drawing of such apps to slow cores and coarse timers, which is what made its light stutter."""
    class state(ctypes.Structure):
        _fields_ = [('ver', wintypes.DWORD), ('mask', wintypes.DWORD), ('on', wintypes.DWORD)]
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.SetProcessInformation.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
    k.SetPriorityClass.argtypes = [wintypes.HANDLE, wintypes.DWORD]
    me = wintypes.HANDLE(-1)
    s = state(1, 1 | 4, 0)
    if not k.SetProcessInformation(me, 4, ctypes.byref(s), ctypes.sizeof(s)):
        # Windows 10 knows only the first of the two.
        s.mask = 1
        k.SetProcessInformation(me, 4, ctypes.byref(s), ctypes.sizeof(s))
    k.SetPriorityClass(me, 0x8000)


@safe(set())
def rates():
    """The refresh rates of all screens that are on, in Hz."""
    class dev(ctypes.Structure):
        _fields_ = [('cb', wintypes.DWORD), ('name', wintypes.WCHAR * 32), ('text', wintypes.WCHAR * 128), ('flags', wintypes.DWORD), ('id', wintypes.WCHAR * 128), ('key', wintypes.WCHAR * 128)]
    out, i, u = set(), 0, ctypes.WinDLL('user32')
    d = dev()
    d.cb = ctypes.sizeof(dev)
    while u.EnumDisplayDevicesW(None, i, ctypes.byref(d), 0):
        i += 1
        if d.flags & 1:
            # DEVMODEW: its size sits at byte 68 and the refresh rate at byte 184.
            b = ctypes.create_string_buffer(220)
            struct.pack_into('<H', b, 68, 220)
            if u.EnumDisplaySettingsW(d.name, -1, b):
                out.add(struct.unpack_from('<I', b, 184)[0])
    return {x for x in out if x > 1}


@safe(0)
def handback():
    """Gives memory that was only needed for a moment back to Windows. Program files stay where they are: letting go of those
    too made the next click read Qt from the disk again. What is needed later comes back page by page, in microseconds.
    Takes a moment, so call it from a thread. Returns how many bytes it looked at."""
    class info(ctypes.Structure):
        _fields_ = [('base', ctypes.c_size_t), ('whole', ctypes.c_size_t), ('first', wintypes.DWORD), ('part', wintypes.WORD), ('size', ctypes.c_size_t),
                    ('state', wintypes.DWORD), ('protect', wintypes.DWORD), ('type', wintypes.DWORD)]
    k = ctypes.WinDLL('kernel32')
    k.VirtualQuery.argtypes, k.VirtualQuery.restype = [ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t], ctypes.c_size_t
    k.VirtualUnlock.argtypes, k.VirtualUnlock.restype = [ctypes.c_size_t, ctypes.c_size_t], wintypes.BOOL
    m, at, n, step, since = info(), 0, 0, 2 << 20, 0
    while k.VirtualQuery(at, ctypes.byref(m), ctypes.sizeof(m)):
        end = m.base + m.size
        # Private memory that is in use, and no guard pages: those mark the end of a thread's stack.
        if m.state == 0x1000 and m.type == 0x20000 and not m.protect & 0x101:
            for a in range(m.base, end, step):
                size = min(step, end - a)
                # Windows answers "was not locked" and takes the pages out of the working set.
                k.VirtualUnlock(a, size)
                n += size
                since += size
                if since >= 8 << 20:
                    since = 0
                    time.sleep(.002)
        if end <= at:
            break
        at = end
    return n


if on:
    class pmc(ctypes.Structure):
        _fields_ = [('cb', wintypes.DWORD), ('faults', wintypes.DWORD), ('peak', ctypes.c_size_t), ('ws', ctypes.c_size_t), ('a', ctypes.c_size_t), ('b', ctypes.c_size_t), ('c', ctypes.c_size_t), ('d', ctypes.c_size_t), ('page', ctypes.c_size_t), ('peakpage', ctypes.c_size_t)]


if on:
    class pmc2(ctypes.Structure):
        _fields_ = [('cb', wintypes.DWORD), ('faults', wintypes.DWORD)] + [(n, ctypes.c_size_t) for n in ('peak', 'ws', 'a', 'b', 'c', 'd', 'page', 'peakpage', 'priv', 'pws', 'shared')]


@safe(0)
def pws():
    m = pmc2()
    m.cb = ctypes.sizeof(pmc2)
    if ctypes.windll.psapi.GetProcessMemoryInfo(wintypes.HANDLE(-1), ctypes.byref(m), m.cb):
        return int(m.pws) or int(m.ws)
    return 0


@safe(0)
def ws():
    m = pmc()
    m.cb = ctypes.sizeof(pmc)
    if ctypes.windll.psapi.GetProcessMemoryInfo(wintypes.HANDLE(-1), ctypes.byref(m), m.cb):
        return int(m.ws)
    return 0


@safe(0)
def clipseq():
    return int(u32.GetClipboardSequenceNumber())


@safe(False)
def caps():
    return bool(u32.GetKeyState(0x14) & 1)


@safe(False)
def numlock():
    return bool(u32.GetKeyState(0x90) & 1)


@safe(None)
def kblang():
    h = u32.GetForegroundWindow()
    if not h:
        return None
    u32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.c_void_p]
    u32.GetKeyboardLayout.argtypes = [wintypes.DWORD]
    u32.GetKeyboardLayout.restype = ctypes.c_void_p
    hkl = u32.GetKeyboardLayout(u32.GetWindowThreadProcessId(h, None)) or 0
    tag = ctypes.create_unicode_buffer(85)
    if not k32.LCIDToLocaleName(hkl & 0xFFFF, tag, 85, 0):
        return None
    name = ctypes.create_unicode_buffer(128)
    k32.GetLocaleInfoEx(tag.value, 0x2, name, 128)
    return h, hkl, name.value or tag.value, tag.value.split('-')[0].upper()


@safe()
def lock():
    u32.LockWorkStation()


def restore_taskbar(auto_hide):
    """Recover Explorer after an older build exited with its replacement active."""
    if not on:
        return False

    class AppBarData(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('hwnd', wintypes.HWND),
                    ('msg', wintypes.UINT), ('edge', wintypes.UINT),
                    ('rect', wintypes.RECT), ('param', wintypes.LPARAM)]

    try:
        user32 = ctypes.WinDLL('user32')
        find = user32.FindWindowW
        find.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR]
        find.restype = wintypes.HWND
        primary = find('Shell_TrayWnd', None)
        if not primary:
            return False

        update = ctypes.WinDLL('shell32').SHAppBarMessage
        update.argtypes = [wintypes.DWORD, ctypes.POINTER(AppBarData)]
        update.restype = ctypes.c_size_t
        data = AppBarData(size=ctypes.sizeof(AppBarData), hwnd=primary,
                          param=1 if auto_hide else 2)
        update(10, ctypes.byref(data))

        user32.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
        callback = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

        @callback
        def show_tray(hwnd, _):
            name = ctypes.create_unicode_buffer(64)
            user32.GetClassNameW(hwnd, name, len(name))
            if name.value in ('Shell_TrayWnd', 'Shell_SecondaryTrayWnd'):
                user32.ShowWindow(hwnd, 5)
            return True

        user32.GetClassNameW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
        user32.EnumWindows.argtypes = [callback, wintypes.LPARAM]
        return bool(user32.EnumWindows(show_tray, 0))
    except Exception:
        log.exception('Could not restore the Windows taskbar')
        return False


def sfx(path, kind, vol, tone=0):
    tones = {
        1: [(0.0, 659.25), (.08, 880.0)],
        2: [(0.0, 523.25), (.075, 783.99), (.15, 1046.50)]
    }
    variant = f'-{tone}' if kind == 'toast' and tone in tones else ''
    p = os.path.join(path, f'ui-{kind}{variant}-{int(vol * 100)}.wav')
    if os.path.exists(p):
        return p
    rate = 44100
    notes = {'open': [(0.0, 784.0), (0.055, 1174.66)], 'close': [(0.0, 1046.5), (0.05, 698.46)], 'toast': [(0.0, 1318.51), (0.09, 1975.53)]}[kind]
    if kind == 'toast' and tone in tones:
        notes = tones[tone]
    ln = .42 if kind == 'toast' else .26
    buf = [0.0] * int(rate * ln)
    for at, f in notes:
        o = int(at * rate)
        for n in range(len(buf) - o):
            x = n / rate
            env = min(1.0, x * 400) * math.exp(-x * (9 if kind == 'toast' else 18))
            buf[o + n] += .5 * vol * env * (math.sin(2 * math.pi * f * x) + .18 * math.sin(4 * math.pi * f * x))
    with wave.open(p, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, v)) * 30000)) for v in buf))
    return p


def chime(p):
    if os.path.exists(p):
        return p
    rate = 44100
    buf = [0.0] * int(rate * 3.0)
    for rep in (0.0, 0.95):
        for i, f in enumerate((880.0, 1108.73, 1318.51, 1760.0)):
            at = int((rep + i * 0.14) * rate)
            for n in range(int(rate * 1.1)):
                x = n / rate
                env = min(1.0, x * 200) * math.exp(-x * 4.2)
                buf[at + n] += 0.22 * env * (math.sin(2 * math.pi * f * x) + 0.35 * math.sin(4 * math.pi * f * x) + 0.12 * math.sin(6 * math.pi * f * x))
    with wave.open(p, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, v)) * 32000)) for v in buf))
    return p


def adapters(ip):
    """The adapters that carry an address, looked up twice a minute. Windows also lists their filters and lower halves, which
    count the same traffic again."""
    now = time.monotonic()
    if now < adapters.until:
        return adapters.real
    ask, have, buf, r = ip.GetAdaptersAddresses, ctypes.c_ulong(16384), None, 111
    ask.argtypes, ask.restype = [ctypes.c_ulong, ctypes.c_ulong, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p], ctypes.c_ulong
    for _ in range(4):
        if r != 111:
            break
        buf = ctypes.create_string_buffer(have.value)
        r = ask(0, 0xF, None, buf, ctypes.byref(have))
    real, at = set(), ctypes.addressof(buf) if not r else 0
    while at:
        real.add(ctypes.c_uint32.from_address(at + 4).value)
        at = ctypes.c_void_p.from_address(at + 8).value
    adapters.real, adapters.until = real, now + (30 if real else 5)
    return real


adapters.real, adapters.until = set(), 0.0


def netio():
    """Bytes sent and received by all network adapters since the PC started.

    psutil asks Windows for this while it holds back every other Python thread. On some PCs Windows then waits for one of those threads, and DeskHalo never finishes starting."""
    if not on:
        import psutil
        io = psutil.net_io_counters()
        return io.bytes_sent, io.bytes_recv
    ip = ctypes.WinDLL('iphlpapi')
    ip.GetIfTable2.argtypes, ip.GetIfTable2.restype = [ctypes.c_void_p], ctypes.c_ulong
    ip.FreeMibTable.argtypes, ip.FreeMibTable.restype = [ctypes.c_void_p], None
    real = adapters(ip)
    p = ctypes.c_void_p()
    r = ip.GetIfTable2(ctypes.byref(p))
    if r:
        raise OSError(f'network adapters: error {r}')
    try:
        n, size = ctypes.c_uint32.from_address(p.value).value, 1352
        rows = ctypes.string_at(p.value + 8, n * size)
    finally:
        ip.FreeMibTable(p)
    up = down = 0
    for a in range(0, n * size, size):
        # 24 is loopback, which never leaves the PC.
        if struct.unpack_from('<I', rows, a + 8)[0] in real and struct.unpack_from('<I', rows, a + 1128)[0] != 24 and not rows[a + 1152] & 2:
            down += struct.unpack_from('<Q', rows, a + 1208)[0]
            up += struct.unpack_from('<Q', rows, a + 1280)[0]
    return up, down


@safe()
def beep(p=None):
    import winsound

    def go():
        if p and os.path.exists(p):
            winsound.PlaySound(p, winsound.SND_FILENAME | winsound.SND_NODEFAULT)
        else:
            winsound.MessageBeep(winsound.MB_ICONASTERISK)
    threading.Thread(target=safe()(go), name='beep', daemon=True).start()


@safe()
def run(uri):
    """Opens a file, folder, app or link. Windows can take seconds for that (a sleeping drive, a virus scan), so it happens on its own thread."""
    def go():
        ole = ctypes.WinDLL('ole32')
        # Some shell handlers need a thread that is set up like a window's.
        ole.CoInitializeEx(None, 2 | 4)
        try:
            os.startfile(uri)
        except OSError as e:
            log.info('could not open: %s', e)
        finally:
            ole.CoUninitialize()
    threading.Thread(target=go, name='open', daemon=True).start()
    return True


@safe(False)
def member(sid):
    adv = ctypes.WinDLL('advapi32')
    adv.ConvertStringSidToSidW.argtypes = [wintypes.LPCWSTR, ctypes.POINTER(ctypes.c_void_p)]
    adv.CheckTokenMembership.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.POINTER(wintypes.BOOL)]
    k32.LocalFree.argtypes = [ctypes.c_void_p]
    p, ok = ctypes.c_void_p(), wintypes.BOOL(0)
    if not adv.ConvertStringSidToSidW(sid, ctypes.byref(p)):
        return False
    try:
        adv.CheckTokenMembership(None, p, ctypes.byref(ok))
    finally:
        k32.LocalFree(p)
    return bool(ok.value)


def tracer():
    return bool(member('S-1-5-32-544') or member('S-1-5-32-559'))


@safe(False)
def permit():
    who = os.environ.get('USERDOMAIN', '') + '\\' + os.environ.get('USERNAME', '')
    if len(who) < 3 or "'" in who or '"' in who:
        return False
    cmd = f"-NoProfile -WindowStyle Hidden -Command \"Add-LocalGroupMember -SID 'S-1-5-32-559' -Member '{who}'\""
    sh = ctypes.WinDLL('shell32')
    sh.ShellExecuteW.restype = ctypes.c_void_p
    sh.ShellExecuteW.argtypes = [wintypes.HWND, wintypes.LPCWSTR, wintypes.LPCWSTR, wintypes.LPCWSTR, wintypes.LPCWSTR, ctypes.c_int]
    return (sh.ShellExecuteW(None, 'runas', 'powershell.exe', cmd, None, 0) or 0) > 32


if on:
    class shop(ctypes.Structure):
        _fields_ = [('hwnd', wintypes.HWND), ('func', wintypes.UINT), ('src', wintypes.LPCWSTR), ('dst', wintypes.LPCWSTR), ('flags', ctypes.c_ushort), ('aborted', wintypes.BOOL), ('maps', ctypes.c_void_p), ('title', wintypes.LPCWSTR)]


@safe(False)
def recycle(p):
    op = shop()
    op.func = 3
    op.src = os.path.abspath(p) + '\0'
    op.flags = 0x0040 | 0x0010 | 0x0004 | 0x0400
    return sh32.SHFileOperationW(ctypes.byref(op)) == 0 and not op.aborted and not os.path.exists(p)


@safe()
def reveal(p):
    threading.Thread(target=safe()(lambda: subprocess.Popen(['explorer', '/select,', os.path.normpath(p)])), name='reveal', daemon=True).start()


@safe()
def hotkey(reg):
    keys = custom
    bound.clear()
    for i, vk, key, what in hots:
        u32.UnregisterHotKey(None, i)
        if not reg or i in muted:
            continue
        if keys.get(i):
            mod, cv, txt = keys[i]
            if u32.RegisterHotKey(None, i, mod | 0x4000, cv):
                bound[i] = (label(mod), txt.split('+')[-1].strip(), what)
            else:
                bound[i] = ('taken', txt, what)
                log.warning('%s is used by another app, %s shortcut is off', txt, what)
            continue
        for mod, lab in ((homes[i], label(homes[i])),) if i in homes else ((0x0003, 'Ctrl + Alt'), (0x0006, 'Ctrl + Shift'), (0x0007, 'Ctrl + Alt + Shift')):
            if u32.RegisterHotKey(None, i, mod | 0x4000, vk):
                bound[i] = (lab, key, what)
                if mod != 0x0003 and i not in homes:
                    log.info('Ctrl + Alt + %s is used by another app, bound %s + %s instead', key, lab, key)
                break
        else:
            log.warning('no free shortcut for: %s', what)
    u32.UnregisterHotKey(None, 9)
    if reg and fwd[0] and not any(v[1] == 0x2C and not v[0] for v in keys.values()):
        if u32.RegisterHotKey(None, 9, 0x4000, 0x2C):
            log.info('PrtScn handed to the Windows snipping overlay')
    return dict(bound)


@safe()
def snip():
    run('ms-screenclip:')


def changes(d, off):
    """Yields each time a file appears in, leaves or is renamed in a folder, until off is set. For a thread of its own."""
    if not on:
        old = None
        while not off.wait(.5):
            t = os.stat(d).st_mtime_ns
            if old is not None and t != old:
                yield
            old = t
        return
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.FindFirstChangeNotificationW.argtypes = [wintypes.LPCWSTR, wintypes.BOOL, wintypes.DWORD]
    k.FindFirstChangeNotificationW.restype = ctypes.c_void_p
    for f in (k.FindNextChangeNotification, k.FindCloseChangeNotification):
        f.argtypes = [ctypes.c_void_p]
    k.WaitForSingleObject.argtypes = [ctypes.c_void_p, wintypes.DWORD]
    k.WaitForSingleObject.restype = wintypes.DWORD
    h = k.FindFirstChangeNotificationW(d, False, 1)
    if h in (None, ctypes.c_void_p(-1).value):
        raise OSError(f'cannot watch the folder, error {ctypes.get_last_error()}')
    try:
        while not off.is_set():
            r = k.WaitForSingleObject(h, 1500)
            if r == 0x102:
                continue
            if r != 0:
                raise OSError('watching the folder stopped')
            if not k.FindNextChangeNotification(h):
                raise OSError('the folder is gone')
            yield
    finally:
        k.FindCloseChangeNotification(h)


def cmd():
    exe = sys.executable
    if getattr(sys, 'frozen', False):
        return f'"{exe}"'
    w = os.path.join(os.path.dirname(exe), 'pythonw.exe')
    if os.path.exists(w):
        exe = w
    main = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'main.py')
    return f'"{exe}" "{main}"'


@safe()
def packaged():
    n = ctypes.c_uint32(0)
    return k32.GetCurrentPackageFullName(ctypes.byref(n), None) == 122


@safe(False)
def protocol(v):
    # The Store package declares deskhalo:// in its manifest; other installs register it per user.
    if packaged():
        return True
    key = r'Software\Classes\deskhalo'
    if not v:
        for sub in (r'\shell\open\command', r'\shell\open', r'\shell', r'\DefaultIcon', ''):
            try:
                winreg.DeleteKey(winreg.HKEY_CURRENT_USER, key + sub)
            except OSError:
                pass
        return True
    want = cmd() + ' "%1"'
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key + r'\shell\open\command') as k:
            if winreg.QueryValueEx(k, '')[0] == want:
                return True
    except OSError:
        pass
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key) as k:
        winreg.SetValueEx(k, '', 0, winreg.REG_SZ, 'URL:DeskHalo')
        winreg.SetValueEx(k, 'URL Protocol', 0, winreg.REG_SZ, '')
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key + r'\DefaultIcon') as k:
        winreg.SetValueEx(k, '', 0, winreg.REG_SZ, cmd().split('" ')[0].strip('"') + ',0')
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key + r'\shell\open\command') as k:
        winreg.SetValueEx(k, '', 0, winreg.REG_SZ, want)
    return True


def task():
    import asyncio
    from winrt.windows.applicationmodel import StartupTask

    async def get():
        return await StartupTask.get_async('IslandStartup')
    return asyncio.run(get())


def boot(v):
    if packaged():
        import asyncio
        t = task()
        if v:
            async def ask():
                return await t.request_enable_async()
            asyncio.run(ask())
        else:
            t.disable()
        return
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, runkey, 0, winreg.KEY_SET_VALUE) as k:
        if v:
            winreg.SetValueEx(k, name, 0, winreg.REG_SZ, cmd())
        else:
            try:
                winreg.DeleteValue(k, name)
            except FileNotFoundError:
                pass


@safe(False)
def booted():
    if packaged():
        return int(task().state) in (2, 4)
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, runkey) as k:
            winreg.QueryValueEx(k, name)
        return True
    except FileNotFoundError:
        return False


@safe('')
def known(fid):
    import uuid

    class guid(ctypes.Structure):
        _fields_ = [('a', ctypes.c_uint32), ('b', ctypes.c_uint16), ('c', ctypes.c_uint16), ('d', ctypes.c_ubyte * 8)]
    g = guid.from_buffer_copy(uuid.UUID(fid).bytes_le)
    sh, ole = ctypes.WinDLL('shell32'), ctypes.WinDLL('ole32')
    sh.SHGetKnownFolderPath.argtypes = [ctypes.POINTER(guid), wintypes.DWORD, wintypes.HANDLE, ctypes.POINTER(ctypes.c_void_p)]
    sh.SHGetKnownFolderPath.restype = ctypes.c_long
    ole.CoTaskMemFree.argtypes = [ctypes.c_void_p]
    out = ctypes.c_void_p()
    if sh.SHGetKnownFolderPath(ctypes.byref(g), 0, None, ctypes.byref(out)) != 0 or not out.value:
        return ''
    try:
        return ctypes.wstring_at(out.value)
    finally:
        ole.CoTaskMemFree(out)


@safe()
def mutex(n):
    k32.CreateMutexW.restype = ctypes.c_void_p
    k32.CreateMutexW.argtypes = [ctypes.c_void_p, wintypes.BOOL, wintypes.LPCWSTR]
    return k32.CreateMutexW(None, False, n)


@safe()
def theme():
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, themekey, 0, winreg.KEY_READ | winreg.KEY_SET_VALUE) as k:
        try:
            cur = winreg.QueryValueEx(k, 'AppsUseLightTheme')[0]
        except FileNotFoundError:
            cur = 1
        new = 0 if cur else 1
        for n in ('AppsUseLightTheme', 'SystemUsesLightTheme'):
            winreg.SetValueEx(k, n, 0, winreg.REG_DWORD, new)
    # Every open window is told, and each may take its time.
    threading.Thread(target=lambda: u32.SendMessageTimeoutW(0xFFFF, 0x001A, 0, 'ImmersiveColorSet', 0x0002, 200, None), name='theme', daemon=True).start()


if on:
    class rect(ctypes.Structure):
        _fields_ = [('l', ctypes.c_long), ('t', ctypes.c_long), ('r', ctypes.c_long), ('b', ctypes.c_long)]

    class moninfo(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('mon', rect), ('work', rect), ('flags', wintypes.DWORD)]

    u32.GetForegroundWindow.restype = wintypes.HWND
    u32.MonitorFromWindow.restype = wintypes.HANDLE
    u32.MonitorFromWindow.argtypes = [wintypes.HWND, wintypes.DWORD]
    u32.GetMonitorInfoW.argtypes = [wintypes.HANDLE, ctypes.c_void_p]
    u32.GetWindowRect.argtypes = [wintypes.HWND, ctypes.c_void_p]
    u32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.c_void_p]
    u32.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
    k32.OpenProcess.restype = wintypes.HANDLE
    k32.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    k32.CloseHandle.argtypes = [wintypes.HANDLE]
    k32.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
    k32.QueryFullProcessImageNameW.argtypes = [wintypes.HANDLE, wintypes.DWORD, wintypes.LPWSTR, ctypes.c_void_p]


if on:
    class cinfo(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('flags', wintypes.DWORD), ('cur', wintypes.HANDLE), ('x', ctypes.c_long), ('y', ctypes.c_long)]

    class minfo(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('mon', wintypes.RECT), ('work', wintypes.RECT), ('flags', wintypes.DWORD)]


@safe(False)
def hidden():
    c = cinfo()
    c.size = ctypes.sizeof(cinfo)
    return bool(u32.GetCursorInfo(ctypes.byref(c))) and not c.flags & 1


@safe(False)
def fullfore():
    h = u32.GetForegroundWindow()
    if not h:
        return False
    cls = ctypes.create_unicode_buffer(64)
    u32.GetClassNameW(h, cls, 64)
    if cls.value in ('Progman', 'WorkerW', 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd'):
        return False
    pid = wintypes.DWORD(0)
    u32.GetWindowThreadProcessId(h, ctypes.byref(pid))
    if pid.value == os.getpid():
        return False
    r = wintypes.RECT()
    if not u32.GetWindowRect(h, ctypes.byref(r)):
        return False
    u32.MonitorFromWindow.restype = wintypes.HANDLE
    u32.MonitorFromWindow.argtypes = [wintypes.HWND, wintypes.DWORD]
    m = minfo()
    m.size = ctypes.sizeof(minfo)
    if not u32.GetMonitorInfoW(u32.MonitorFromWindow(h, 2), ctypes.byref(m)):
        return False
    return r.left <= m.mon.left and r.top <= m.mon.top and r.right >= m.mon.right and r.bottom >= m.mon.bottom


@safe(0)
def state():
    st = ctypes.c_int(0)
    return st.value if sh32.SHQueryUserNotificationState(ctypes.byref(st)) == 0 else 0


if on:
    class lii(ctypes.Structure):
        _fields_ = [('size', wintypes.UINT), ('time', wintypes.DWORD)]


@safe(0)
def idlems():
    li = lii()
    li.size = ctypes.sizeof(lii)
    if not u32.GetLastInputInfo(ctypes.byref(li)):
        return 0
    return max(0, (k32.GetTickCount() - li.time) & 0xFFFFFFFF)


def exepath(pid):
    path = ''
    h = k32.OpenProcess(0x1000, False, pid)
    if h:
        buf = ctypes.create_unicode_buffer(1024)
        n = wintypes.DWORD(1024)
        if k32.QueryFullProcessImageNameW(h, 0, buf, ctypes.byref(n)):
            path = buf.value
        k32.CloseHandle(h)
    return path


@safe()
def active():
    hwnd = u32.GetForegroundWindow()
    if not hwnd:
        return None
    pid = wintypes.DWORD(0)
    u32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    if not pid.value:
        return None
    path = exepath(pid.value)
    if os.path.basename(path).lower() == 'applicationframehost.exe':
        found = []
        cb = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

        def each(h, _):
            q = wintypes.DWORD(0)
            u32.GetWindowThreadProcessId(h, ctypes.byref(q))
            if q.value and q.value != pid.value:
                found.append(q.value)
                return False
            return True
        u32.EnumChildWindows(wintypes.HWND(hwnd), cb(each), 0)
        if found:
            path = exepath(found[0]) or path
    tb = ctypes.create_unicode_buffer(256)
    u32.GetWindowTextW(hwnd, tb, 256)
    wr, mi = rect(), moninfo()
    mi.size = ctypes.sizeof(moninfo)
    full = False
    if u32.GetWindowRect(hwnd, ctypes.byref(wr)) and u32.GetMonitorInfoW(u32.MonitorFromWindow(hwnd, 2), ctypes.byref(mi)):
        m = mi.mon
        full = wr.l <= m.l and wr.t <= m.t and wr.r >= m.r and wr.b >= m.b
    return dict(pid=pid.value, path=path, title=tb.value, full=full, own=pid.value == os.getpid())



@safe(-1)
def prtsc(v=None):
    import winreg
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Control Panel\Keyboard', 0, winreg.KEY_READ | winreg.KEY_SET_VALUE) as k:
        try:
            cur = int(winreg.QueryValueEx(k, 'PrintScreenKeyForSnippingEnabled')[0])
        except OSError:
            cur = 1
        if v is not None and int(v) != cur:
            winreg.SetValueEx(k, 'PrintScreenKeyForSnippingEnabled', 0, winreg.REG_DWORD, int(v))
            threading.Thread(target=lambda: u32.SendMessageTimeoutW(0xFFFF, 0x001A, 0, ctypes.c_wchar_p('Control Panel\\Keyboard'), 0x0002, 1000, None), name='prtsc', daemon=True).start()
            log.info('Windows Print Screen snipping %s', 'restored' if v else 'turned off for DeskHalo')
        return cur


@safe([])
def running():
    out, seen, me = [], set(), os.getpid()
    proc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def each(h, _):
        if not u32.IsWindowVisible(h) or u32.GetWindow(h, 4) or u32.GetWindowTextLengthW(h) == 0:
            return True
        if u32.GetWindowLongPtrW(h, -20) & 0x80:
            return True
        pid = wintypes.DWORD(0)
        u32.GetWindowThreadProcessId(h, ctypes.byref(pid))
        if pid.value == me or pid.value in seen:
            return True
        seen.add(pid.value)
        p = exepath(pid.value)
        if p and p.lower().endswith('.exe'):
            out.append(p)
        return True

    u32.EnumWindows(proc(each), 0)
    return out


@safe('')
def describe(path):
    v = ctypes.windll.version
    n = v.GetFileVersionInfoSizeW(path, None)
    if not n:
        return ''
    buf = ctypes.create_string_buffer(n)
    if not v.GetFileVersionInfoW(path, 0, n, buf):
        return ''
    ptr = ctypes.c_void_p()
    ln = wintypes.UINT()
    langs = []
    if v.VerQueryValueW(buf, '\\VarFileInfo\\Translation', ctypes.byref(ptr), ctypes.byref(ln)) and ln.value >= 4:
        arr = ctypes.cast(ptr, ctypes.POINTER(ctypes.c_uint16))
        for i in range(0, ln.value // 2, 2):
            langs.append('%04x%04x' % (arr[i], arr[i + 1]))
    for lg in langs + ['040904b0', '040904e4', '000004b0']:
        for k in ('FileDescription', 'ProductName'):
            if v.VerQueryValueW(buf, f'\\StringFileInfo\\{lg}\\{k}', ctypes.byref(ptr), ctypes.byref(ln)) and ln.value > 1:
                s = ctypes.wstring_at(ptr, ln.value - 1).strip()
                if s:
                    return s
    return ''


@safe()
def fore():
    hwnd = u32.GetForegroundWindow()
    if not hwnd:
        return None
    pid = wintypes.DWORD(0)
    u32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    if not pid.value or pid.value == os.getpid():
        return None
    path = ''
    h = k32.OpenProcess(0x1000, False, pid.value)
    if h:
        buf = ctypes.create_unicode_buffer(1024)
        n = wintypes.DWORD(1024)
        if k32.QueryFullProcessImageNameW(h, 0, buf, ctypes.byref(n)):
            path = buf.value
        k32.CloseHandle(h)
    tb = ctypes.create_unicode_buffer(256)
    u32.GetWindowTextW(hwnd, tb, 256)
    wr, mi = rect(), moninfo()
    mi.size = ctypes.sizeof(moninfo)
    full = False
    if u32.GetWindowRect(hwnd, ctypes.byref(wr)) and u32.GetMonitorInfoW(u32.MonitorFromWindow(hwnd, 2), ctypes.byref(mi)):
        m = mi.mon
        full = wr.l <= m.l and wr.t <= m.t and wr.r >= m.r and wr.b >= m.b
    return dict(pid=pid.value, path=path, title=tb.value, full=full)


@safe(True)
def alive(pid):
    h = k32.OpenProcess(0x00100000, False, pid)
    if not h:
        import psutil
        return psutil.pid_exists(pid)
    try:
        return k32.WaitForSingleObject(h, 0) == 258
    finally:
        k32.CloseHandle(h)


if on:
    class blob(ctypes.Structure):
        _fields_ = [('n', wintypes.DWORD), ('p', ctypes.POINTER(ctypes.c_char))]

    c32 = ctypes.windll.crypt32
    k32.LocalFree.argtypes = [ctypes.c_void_p]
    k32.PeekNamedPipe.argtypes = [wintypes.HANDLE, ctypes.c_void_p, wintypes.DWORD, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]


def crypt(data, lock):
    if not on:
        return data
    src = blob(len(data), ctypes.cast(ctypes.create_string_buffer(data, len(data)), ctypes.POINTER(ctypes.c_char)))
    out = blob()
    fn = c32.CryptProtectData if lock else c32.CryptUnprotectData
    if not fn(ctypes.byref(src), None, None, None, None, 0, ctypes.byref(out)):
        raise OSError('windows data protection failed')
    try:
        return ctypes.string_at(out.p, out.n)
    finally:
        k32.LocalFree(out.p)


def waiting(f):
    import msvcrt
    n = wintypes.DWORD(0)
    if not k32.PeekNamedPipe(msvcrt.get_osfhandle(f.fileno()), None, 0, None, ctypes.byref(n), None):
        raise OSError('pipe closed')
    return n.value


if on:
    import threading

    wndproc = ctypes.WINFUNCTYPE(ctypes.c_ssize_t, wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM)

    class wndclass(ctypes.Structure):
        _fields_ = [('style', wintypes.UINT), ('proc', wndproc), ('cls', ctypes.c_int), ('wnd', ctypes.c_int), ('inst', wintypes.HANDLE), ('icon', wintypes.HANDLE),
                    ('cursor', wintypes.HANDLE), ('brush', wintypes.HANDLE), ('menu', wintypes.LPCWSTR), ('name', wintypes.LPCWSTR)]

    u32.DefWindowProcW.restype = ctypes.c_ssize_t
    u32.DefWindowProcW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    u32.CreateWindowExW.restype = wintypes.HWND
    u32.CreateWindowExW.argtypes = [wintypes.DWORD, wintypes.LPCWSTR, wintypes.LPCWSTR, wintypes.DWORD, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int,
                                    wintypes.HWND, wintypes.HANDLE, wintypes.HANDLE, ctypes.c_void_p]
    u32.RegisterClassW.argtypes = [ctypes.c_void_p]
    u32.GetMessageW.argtypes = [ctypes.c_void_p, wintypes.HWND, wintypes.UINT, wintypes.UINT]
    u32.PeekMessageW.argtypes = [ctypes.c_void_p, wintypes.HWND, wintypes.UINT, wintypes.UINT, wintypes.UINT]
    u32.TranslateMessage.argtypes = [ctypes.c_void_p]
    u32.DispatchMessageW.argtypes = [ctypes.c_void_p]
    u32.PostThreadMessageW.argtypes = [wintypes.DWORD, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    k32.GetModuleHandleW.restype = wintypes.HANDLE
    k32.GetModuleHandleW.argtypes = [wintypes.LPCWSTR]

    class pump(threading.Thread):
        def __init__(s, onkey, ondev, onbound):
            super().__init__(name='pump', daemon=True)
            s.onkey, s.ondev, s.onbound = onkey, ondev, onbound
            s.tid = 0
            s.up = threading.Event()

        def handle(s, h, m, w, l):
            if m == 0x0219 and w == 0x0007:
                try:
                    s.ondev()
                except Exception as e:
                    log.debug('device event failed: %s', e)
            return u32.DefWindowProcW(h, m, w, l)

        def run(s):
            try:
                s.tid = k32.GetCurrentThreadId()
                s.proc = wndproc(s.handle)
                wc = wndclass()
                wc.proc = s.proc
                wc.inst = k32.GetModuleHandleW(None)
                wc.name = 'islandpump'
                u32.RegisterClassW(ctypes.byref(wc))
                s.hw = u32.CreateWindowExW(0, 'islandpump', 'island', 0, 0, 0, 0, 0, None, None, wc.inst, None)
                msg = wintypes.MSG()
                u32.PeekMessageW(ctypes.byref(msg), None, 0, 0, 0)
                s.up.set()
                while u32.GetMessageW(ctypes.byref(msg), None, 0, 0) > 0:
                    if msg.message == 0x0312 and int(msg.wParam) == 9:
                        snip()
                    elif msg.message == 0x0312:
                        s.onkey(int(msg.wParam))
                    elif msg.message == 0x8001:
                        s.onbound(hotkey(bool(msg.wParam)) or {})
                    else:
                        u32.TranslateMessage(ctypes.byref(msg))
                        u32.DispatchMessageW(ctypes.byref(msg))
                hotkey(False)
                u32.UnregisterHotKey(None, 9)
            except Exception as e:
                log.warning('shortcut thread stopped: %s', e)
                s.up.set()

        def bind(s, v):
            if s.up.wait(3) and s.tid:
                u32.PostThreadMessageW(s.tid, 0x8001, 1 if v else 0, 0)

        def quit(s):
            if s.tid:
                u32.PostThreadMessageW(s.tid, 0x0012, 0, 0)


def build():
    if not on:
        return 0
    try:
        return int(sys.getwindowsversion().build)
    except Exception as e:
        log.debug('windows build unknown: %s', e)
        return 0


def frost():
    b = build()
    return 2 if b >= 22000 else 1 if b >= 17134 else 0


if on:
    dwm = ctypes.windll.dwmapi
    g32 = ctypes.windll.gdi32
    dwm.DwmSetWindowAttribute.restype = ctypes.c_long
    dwm.DwmSetWindowAttribute.argtypes = [wintypes.HWND, wintypes.DWORD, ctypes.c_void_p, wintypes.DWORD]
    dwm.DwmExtendFrameIntoClientArea.restype = ctypes.c_long
    dwm.DwmExtendFrameIntoClientArea.argtypes = [wintypes.HWND, ctypes.c_void_p]
    g32.CreateRoundRectRgn.restype = wintypes.HANDLE
    g32.CreateRoundRectRgn.argtypes = [ctypes.c_int] * 6
    g32.CreateRectRgn.restype = wintypes.HANDLE
    g32.CreateRectRgn.argtypes = [ctypes.c_int] * 4
    g32.CombineRgn.argtypes = [wintypes.HANDLE, wintypes.HANDLE, wintypes.HANDLE, ctypes.c_int]
    g32.DeleteObject.argtypes = [wintypes.HANDLE]
    g32.GetStockObject.restype = wintypes.HANDLE
    u32.SetWindowRgn.argtypes = [wintypes.HWND, wintypes.HANDLE, wintypes.BOOL]
    u32.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
    u32.DestroyWindow.argtypes = [wintypes.HWND]
    u32.GetWindowRect.argtypes = [wintypes.HWND, ctypes.c_void_p]
    u32.SetWindowCompositionAttribute.restype = wintypes.BOOL
    u32.SetWindowCompositionAttribute.argtypes = [wintypes.HWND, ctypes.c_void_p]

    class accent(ctypes.Structure):
        _fields_ = [('state', ctypes.c_int), ('flags', ctypes.c_int), ('colour', ctypes.c_uint), ('anim', ctypes.c_int)]

    class wca(ctypes.Structure):
        _fields_ = [('attr', ctypes.c_int), ('data', ctypes.c_void_p), ('size', ctypes.c_size_t)]

    class margins(ctypes.Structure):
        _fields_ = [('l', ctypes.c_int), ('r', ctypes.c_int), ('t', ctypes.c_int), ('b', ctypes.c_int)]

    def attr(hwnd, k, v):
        n = ctypes.c_int(int(v))
        return dwm.DwmSetWindowAttribute(hwnd, k, ctypes.byref(n), ctypes.sizeof(n)) == 0

    def blur(hwnd, state, colour):
        a = accent(state, 2, colour, 0)
        d = wca(19, ctypes.cast(ctypes.byref(a), ctypes.c_void_p), ctypes.sizeof(a))
        return bool(u32.SetWindowCompositionAttribute(hwnd, ctypes.byref(d)))

    @safe(False)
    def dark(hwnd):
        if build() < 17763:
            return False
        return attr(hwnd, 20, 1) or attr(hwnd, 19, 1)

    class shade:
        def __init__(s):
            s.hw = 0
            s.mode = 0
            s.geo = None
            s.live = False
            s.proc = wndproc(s.handle)

        def handle(s, h, m, w, l):
            if m == 0x0084:
                return -1
            if m == 0x0021:
                return 3
            return u32.DefWindowProcW(h, m, w, l)

        def make(s):
            if s.hw:
                return True
            try:
                wc = wndclass()
                wc.proc = s.proc
                wc.inst = k32.GetModuleHandleW(None)
                wc.brush = g32.GetStockObject(4)
                wc.name = 'islandshade'
                u32.RegisterClassW(ctypes.byref(wc))
                s.hw = u32.CreateWindowExW(0x08000000 | 0x00000080 | 0x00000008, 'islandshade', 'island shade', 0x80000000, 0, 0, 1, 1, None, None, wc.inst, None) or 0
                if not s.hw:
                    log.warning('backdrop window could not be created: %s', ctypes.get_last_error())
                    return False
                dark(s.hw)
                attr(s.hw, 33, 1)
                return True
            except Exception as e:
                log.warning('backdrop window failed: %s', e)
                s.hw = 0
                return False

        def style(s, mode):
            if mode == s.mode and s.hw:
                return True
            if not s.make():
                return False
            ok = False
            try:
                if mode == 2 and build() >= 22000:
                    blur(s.hw, 0, 0)
                    m = margins(-1, -1, -1, -1)
                    dwm.DwmExtendFrameIntoClientArea(s.hw, ctypes.byref(m))
                    ok = attr(s.hw, 38, 2) if build() >= 22621 else attr(s.hw, 1029, 1)
                    if not ok:
                        ok = blur(s.hw, 4, 0xB0201C1C)
                elif mode == 1:
                    if build() >= 22621:
                        attr(s.hw, 38, 1)
                    ok = blur(s.hw, 4, 0x40100C0C) if build() >= 17134 else False
                    if not ok:
                        ok = blur(s.hw, 3, 0)
            except Exception as e:
                log.warning('backdrop style %s failed: %s', mode, e)
            s.mode = mode if ok else 0
            log.info('backdrop style %s on build %s: %s', mode, build(), 'applied' if ok else 'not supported')
            return ok

        def put(s, top, x, y, w, h, r, cut):
            if not s.hw:
                return
            geo = (int(x), int(y), int(w), int(h), int(r), int(cut))
            if w < 4 or h < 4:
                s.hide()
                return
            try:
                if geo != s.geo:
                    x, y, w, h, r, cut = geo
                    d = max(2, min(r * 2, w, h))
                    rg = g32.CreateRoundRectRgn(0, 0, w + 1, h + 1, d, d)
                    if cut:
                        sq = g32.CreateRectRgn(0, 0 if cut < 0 else h // 2, w, h // 2 if cut < 0 else h)
                        g32.CombineRgn(rg, rg, sq, 2)
                        g32.DeleteObject(sq)
                    if not u32.SetWindowRgn(s.hw, rg, True):
                        g32.DeleteObject(rg)
                    s.geo = geo
                u32.SetWindowPos(s.hw, top, x, y, w, h, 0x0010 | (0 if s.live else 0x0040))
                s.live = True
            except Exception as e:
                log.debug('backdrop move failed: %s', e)

        def rise(s, top):
            if s.hw and s.live:
                try:
                    u32.SetWindowPos(s.hw, top, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010)
                except Exception as e:
                    log.debug('backdrop order failed: %s', e)

        def hide(s):
            if s.hw and s.live:
                try:
                    u32.ShowWindow(s.hw, 0)
                except Exception as e:
                    log.debug('backdrop hide failed: %s', e)
            s.live = False

        def drop(s):
            s.hide()
            if s.hw:
                try:
                    u32.DestroyWindow(s.hw)
                except Exception as e:
                    log.debug('backdrop close failed: %s', e)
            s.hw = 0
            s.mode = 0
            s.geo = None

    def frame(hwnd):
        r = wintypes.RECT()
        if u32.GetWindowRect(hwnd, ctypes.byref(r)):
            return r.left, r.top, r.right - r.left, r.bottom - r.top
        return None


if on:
    k32.OpenFileMappingW.restype = wintypes.HANDLE
    k32.OpenFileMappingW.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.LPCWSTR]
    k32.MapViewOfFile.restype = ctypes.c_void_p
    k32.MapViewOfFile.argtypes = [wintypes.HANDLE, wintypes.DWORD, wintypes.DWORD, wintypes.DWORD, ctypes.c_size_t]
    k32.UnmapViewOfFile.argtypes = [ctypes.c_void_p]


@safe()
def rtss(pid):
    import struct
    h = k32.OpenFileMappingW(4, False, 'RTSSSharedMemoryV2')
    if not h:
        return None
    p = k32.MapViewOfFile(h, 4, 0, 0, 0)
    try:
        if not p:
            return None
        sig, ver, esz, off, cnt = struct.unpack('<IIIII', ctypes.string_at(p, 20))
        if sig != 0x52545353 or not 284 <= esz <= 65536 or off > 1 << 20 or cnt > 512:
            return None
        best = None
        for i in range(cnt):
            e = ctypes.string_at(p + off + i * esz, 284)
            epid = struct.unpack_from('<I', e)[0]
            if not epid:
                continue
            flags, t0, t1, frames, ft = struct.unpack_from('<IIIII', e, 264)
            if t1 <= t0 or not frames:
                continue
            row = (epid == pid, t1, 1000.0 * frames / (t1 - t0), ft / 1000.0)
            if best is None or row[:2] > best[:2]:
                best = row
        return (best[2], best[3]) if best and 1 <= best[2] < 2000 else None
    finally:
        if p:
            k32.UnmapViewOfFile(p)
        k32.CloseHandle(h)


@safe(False)
def ghost(h, v):
    return bool(u32.SetWindowDisplayAffinity(wintypes.HWND(h), 0x11 if v else 0))


def wins():
    dw = ctypes.windll.dwmapi
    out, me = [], os.getpid()
    proc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def each(h, _):
        if not u32.IsWindowVisible(h) or u32.IsIconic(h):
            return True
        pid = wintypes.DWORD(0)
        u32.GetWindowThreadProcessId(h, ctypes.byref(pid))
        if pid.value == me:
            return True
        cl = ctypes.c_int(0)
        if dw.DwmGetWindowAttribute(wintypes.HWND(h), 14, ctypes.byref(cl), 4) == 0 and cl.value:
            return True
        r = wintypes.RECT()
        if dw.DwmGetWindowAttribute(wintypes.HWND(h), 9, ctypes.byref(r), ctypes.sizeof(r)) != 0:
            u32.GetWindowRect(h, ctypes.byref(r))
        if r.right - r.left < 40 or r.bottom - r.top < 30:
            return True
        st = u32.GetWindowLongPtrW(h, -20)
        if st & 0x80 and not st & 0x40000:
            return True
        tb = ctypes.create_unicode_buffer(200)
        u32.GetWindowTextW(h, tb, 200)
        cls = ctypes.create_unicode_buffer(80)
        u32.GetClassNameW(h, cls, 80)
        if cls.value in ('Progman', 'WorkerW', 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') or (not tb.value and cls.value != 'Chrome_WidgetWin_1'):
            return True
        out.append((r.left, r.top, r.right, r.bottom, tb.value))
        return True

    u32.EnumWindows(proc(each), 0)
    return out[:60]


@safe()
def dark(hwnd):
    v = ctypes.c_int(1)
    ctypes.windll.dwmapi.DwmSetWindowAttribute(wintypes.HWND(hwnd), 20, ctypes.byref(v), 4)
    c = ctypes.c_int(0x00100e0e)
    ctypes.windll.dwmapi.DwmSetWindowAttribute(wintypes.HWND(hwnd), 35, ctypes.byref(c), 4)


shells = {'Progman', 'WorkerW', 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd', 'NotifyIconOverflowWindow', 'Windows.UI.Core.CoreWindow', 'ApplicationFrameWindow'}
exes = {}


@safe()
def under(x, y):
    hwnd = u32.GetForegroundWindow()
    if not hwnd or u32.IsIconic(hwnd) or not u32.IsWindowVisible(hwnd):
        return None
    pid = wintypes.DWORD(0)
    u32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    if not pid.value or pid.value == os.getpid():
        return None
    cb = ctypes.create_unicode_buffer(128)
    u32.GetClassNameW(hwnd, cb, 128)
    if cb.value in shells and cb.value != 'ApplicationFrameWindow':
        return None
    exe = exes.get(pid.value)
    if exe is None:
        exe = ''
        h = k32.OpenProcess(0x1000, False, pid.value)
        if h:
            buf = ctypes.create_unicode_buffer(1024)
            n = wintypes.DWORD(1024)
            if k32.QueryFullProcessImageNameW(h, 0, buf, ctypes.byref(n)):
                exe = os.path.basename(buf.value).lower()
            k32.CloseHandle(h)
        if len(exes) > 300:
            exes.clear()
        exes[pid.value] = exe
    wr = rect()
    if not u32.GetWindowRect(hwnd, ctypes.byref(wr)):
        return None
    hit = wr.l <= x < wr.r and wr.t <= y < wr.b
    return dict(exe=exe, hit=hit, zoom=bool(u32.IsZoomed(hwnd)))


if on:
    class abdata(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('hwnd', wintypes.HWND), ('msg', wintypes.UINT), ('edge', wintypes.UINT), ('rc', rect), ('lp', wintypes.LPARAM)]

    sh32.SHAppBarMessage.argtypes = [wintypes.DWORD, ctypes.POINTER(abdata)]
    sh32.SHAppBarMessage.restype = ctypes.c_size_t

bars = {}


@safe(False)
def bar(hwnd, l, t, r, b, edge):
    d = abdata()
    d.size = ctypes.sizeof(abdata)
    d.hwnd = hwnd
    if hwnd not in bars:
        d.msg = u32.RegisterWindowMessageW('IslandAppBar')
        if not sh32.SHAppBarMessage(0, ctypes.byref(d)):
            return False
        bars[hwnd] = None
    d.edge = edge
    d.rc.l, d.rc.t, d.rc.r, d.rc.b = l, t, r, b
    if bars[hwnd] == (l, t, r, b, edge):
        return True
    sh32.SHAppBarMessage(2, ctypes.byref(d))
    if edge == 1:
        d.rc.b = d.rc.t + (b - t)
    else:
        d.rc.t = d.rc.b - (b - t)
    sh32.SHAppBarMessage(3, ctypes.byref(d))
    bars[hwnd] = (l, t, r, b, edge)
    return True


@safe()
def unbar(hwnd):
    if hwnd not in bars:
        return
    d = abdata()
    d.size = ctypes.sizeof(abdata)
    d.hwnd = hwnd
    sh32.SHAppBarMessage(1, ctypes.byref(d))
    bars.pop(hwnd, None)


@safe(False)
def reserve(hwnd, h, low):
    mi = moninfo()
    mi.size = ctypes.sizeof(moninfo)
    if not u32.GetMonitorInfoW(u32.MonitorFromWindow(hwnd, 2), ctypes.byref(mi)):
        return False
    try:
        k = u32.GetDpiForWindow(hwnd) / 96.0
    except Exception:
        k = 1.0
    px = max(8, int(round(h * k)))
    m = mi.mon
    if low:
        return bar(hwnd, m.l, m.b - px, m.r, m.b, 3)
    return bar(hwnd, m.l, m.t, m.r, m.t + px, 1)


@safe(None)
def grab(mw=560, x=None, y=None, w=None, h=None):
    from PySide6.QtGui import QImage
    g32 = ctypes.windll.gdi32
    if w is None:
        x, y = u32.GetSystemMetrics(76), u32.GetSystemMetrics(77)
        w, h = u32.GetSystemMetrics(78), u32.GetSystemMetrics(79)
    sc = min(1.0, mw / max(w, 1))
    ow, oh = max(2, int(w * sc)), max(2, int(h * sc))
    sdc = u32.GetDC(None)
    mdc = g32.CreateCompatibleDC(sdc)
    bmp = g32.CreateCompatibleBitmap(sdc, ow, oh)
    old = g32.SelectObject(mdc, bmp)
    try:
        g32.SetStretchBltMode(mdc, 4)
        g32.StretchBlt(mdc, 0, 0, ow, oh, sdc, x, y, w, h, 0x00CC0020)

        class bih(ctypes.Structure):
            _fields_ = [('size', wintypes.DWORD), ('w', ctypes.c_long), ('h', ctypes.c_long), ('planes', wintypes.WORD), ('bits', wintypes.WORD),
                        ('comp', wintypes.DWORD), ('isize', wintypes.DWORD), ('xp', ctypes.c_long), ('yp', ctypes.c_long), ('cu', wintypes.DWORD), ('ci', wintypes.DWORD)]
        b = bih(ctypes.sizeof(bih), ow, -oh, 1, 32, 0, 0, 0, 0, 0, 0)
        buf = ctypes.create_string_buffer(ow * oh * 4)
        g32.GetDIBits(mdc, bmp, 0, oh, buf, ctypes.byref(b), 0)
        return QImage(bytes(buf), ow, oh, ow * 4, QImage.Format_RGB32).copy()
    finally:
        g32.SelectObject(mdc, old)
        g32.DeleteObject(bmp)
        g32.DeleteDC(mdc)
        u32.ReleaseDC(None, sdc)


@safe()
def mouse(dx=0, dy=0, btn='', wheel=0, hw=0, ax=None, ay=None):
    class mi(ctypes.Structure):
        _fields_ = [('dx', ctypes.c_long), ('dy', ctypes.c_long), ('data', wintypes.DWORD), ('flags', wintypes.DWORD), ('time', wintypes.DWORD), ('extra', ctypes.c_size_t)]

    class ki(ctypes.Structure):
        _fields_ = [('vk', wintypes.WORD), ('scan', wintypes.WORD), ('flags', wintypes.DWORD), ('time', wintypes.DWORD), ('extra', ctypes.c_size_t)]

    class un(ctypes.Union):
        _fields_ = [('mi', mi), ('ki', ki), ('pad', ctypes.c_byte * 32)]

    class inp(ctypes.Structure):
        _fields_ = [('type', wintypes.DWORD), ('u', un)]
    ev = []
    if ax is not None:
        ev.append((int(ax * 65535), int(ay * 65535), 0, 0x0001 | 0x8000 | 0x4000))
    if dx or dy:
        ev.append((int(dx), int(dy), 0, 0x0001))
    if btn:
        f = {'left': (0x2, 0x4), 'right': (0x8, 0x10), 'middle': (0x20, 0x40)}.get(btn.replace('down', '').replace('up', ''))
        if f:
            if btn.endswith('down'):
                ev.append((0, 0, 0, f[0]))
            elif btn.endswith('up'):
                ev.append((0, 0, 0, f[1]))
            else:
                ev += [(0, 0, 0, f[0]), (0, 0, 0, f[1])]
    if wheel:
        ev.append((0, 0, ctypes.c_uint32(int(wheel)).value, 0x0800))
    if hw:
        ev.append((0, 0, ctypes.c_uint32(int(hw)).value, 0x1000))
    if not ev:
        return
    arr = (inp * len(ev))()
    for i, (a, b, d, f) in enumerate(ev):
        arr[i].type = 0
        arr[i].u.mi = mi(a, b, d, f, 0, 0)
    u32.SendInput(len(ev), arr, ctypes.sizeof(inp))


@safe()
def typed(text='', key='', back=0, left=0):
    class ki(ctypes.Structure):
        _fields_ = [('vk', wintypes.WORD), ('scan', wintypes.WORD), ('flags', wintypes.DWORD), ('time', wintypes.DWORD), ('extra', ctypes.c_size_t)]

    class un(ctypes.Union):
        _fields_ = [('ki', ki), ('pad', ctypes.c_byte * 32)]

    class inp(ctypes.Structure):
        _fields_ = [('type', wintypes.DWORD), ('u', un)]
    ev = []
    vks = dict(enter=0x0D, back=0x08, tab=0x09, esc=0x1B, left=0x25, up=0x26, right=0x27, down=0x28, space=0x20, delete=0x2E, home=0x24, end=0x23,
               pgup=0x21, pgdn=0x22, win=0x5B, ctrl=0x11, alt=0x12, shift=0x10, f5=0x74, f11=0x7A)
    if key:
        ks = [vks.get(k.strip().lower()) or (ord(k.strip().upper()) if len(k.strip()) == 1 else None) for k in key.split('+')]
        if None in ks:
            return
        for k in ks:
            ev.append((k, 0, 0))
        for k in reversed(ks):
            ev.append((k, 0, 2))
    ev += [(0x08, 0, 0), (0x08, 0, 2)] * back
    for ch in text[:6000]:
        if ch == '\n':
            ev += [(0x0D, 0, 0), (0x0D, 0, 2)]
            continue
        e = ch.encode('utf-16-le')
        for i in range(0, len(e), 2):
            u = int.from_bytes(e[i:i + 2], 'little')
            ev += [(0, u, 4), (0, u, 6)]
    ev += [(0x25, 0, 1), (0x25, 0, 3)] * left
    if not ev:
        return
    arr = (inp * len(ev))()
    for i, (v, sc, f) in enumerate(ev):
        arr[i].type = 1
        arr[i].u.ki = ki(v, sc, f, 0, 0)
    u32.SendInput(len(ev), arr, ctypes.sizeof(inp))


@safe()
def power(a):
    import subprocess
    if a == 'sleep':
        ctypes.windll.powrprof.SetSuspendState(0, 0, 0)
    elif a == 'shutdown':
        subprocess.Popen(['shutdown', '/s', '/t', '5'], creationflags=0x08000000)
    elif a == 'restart':
        subprocess.Popen(['shutdown', '/r', '/t', '5'], creationflags=0x08000000)
    elif a == 'cancel':
        subprocess.Popen(['shutdown', '/a'], creationflags=0x08000000)
    elif a == 'screenoff':
        u32.PostMessageW(0xFFFF, 0x0112, 0xF170, 2)


lastfg = [0]


@safe()
def notefg():
    h = u32.GetForegroundWindow()
    if not h or h == lastfg[0]:
        return
    pid = wintypes.DWORD(0)
    u32.GetWindowThreadProcessId(h, ctypes.byref(pid))
    if pid.value and pid.value != os.getpid():
        lastfg[0] = h


def hung(h):
    """A window whose program does not answer. Moving or showing it would make this app wait for it."""
    return on and bool(u32.IsHungAppWindow(wintypes.HWND(h)))


def focusfg():
    h = lastfg[0]
    if not h or not u32.IsWindow(h):
        return False
    if hung(h):
        return False
    if u32.IsIconic(h):
        u32.ShowWindowAsync(h, 9)
    u32.keybd_event(0x12, 0, 0, 0)
    u32.keybd_event(0x12, 0, 2, 0)
    u32.SetForegroundWindow(h)
    time.sleep(.08)
    return u32.GetForegroundWindow() == h


def held():
    for vk in (0x10, 0x11, 0x12, 0x5B, 0x5C):
        if u32.GetAsyncKeyState(vk) & 0x8000:
            typed(key={0x10: 'shift', 0x11: 'ctrl', 0x12: 'alt', 0x5B: 'win', 0x5C: 'win'}[vk])


def selected(done):
    """Copies what is selected in the app behind and hands the text to done. The clipboard gets its old text back."""
    from PySide6.QtCore import QTimer
    from PySide6.QtGui import QGuiApplication
    cb = QGuiApplication.clipboard()
    old = cb.text()
    seq = clipseq()
    if not on or not focusfg():
        done('')
        return
    held()
    typed(key='ctrl+c')
    end = time.time() + .7

    def read():
        txt = cb.text()
        if old:
            cb.setText(old)
        done(txt or '')

    def look():
        if clipseq() != seq:
            QTimer.singleShot(40, read)
        elif time.time() > end:
            done('')
        else:
            QTimer.singleShot(30, look)
    look()


@safe(False)
def replace(text):
    from PySide6.QtGui import QGuiApplication
    QGuiApplication.clipboard().setText(text or '')
    if not focusfg():
        return False
    held()
    time.sleep(.05)
    typed(key='ctrl+v')
    return True


def foreground():
    return (u32.GetForegroundWindow() or 0) if on else 0


def down(vk):
    return bool(on and u32.GetAsyncKeyState(vk) & 0x8000)


def hotvk(i):
    """The key of a DeskHalo shortcut, without Ctrl, Alt, Shift or Win. 0 when that shortcut is off."""
    if not on or i not in bound or bound[i][0] == 'taken':
        return 0
    if custom.get(i):
        return custom[i][1]
    return next((vk for n, vk, _, _ in hots if n == i), 0)


@safe(False)
def write(text):
    """Types text into the window in front. In pieces, so slow apps keep up."""
    held()
    time.sleep(.03)
    if '\n' in text or len(text) > 900:
        return putpaste(text)
    h = u32.GetForegroundWindow()
    for i in range(0, len(text), 60):
        if u32.GetForegroundWindow() != h:
            return False
        typed(text=text[i:i + 60])
        time.sleep(.012)
    return True


def clipset(items):
    """Puts formats on the clipboard with the Windows calls, so it works from any thread."""
    k32.GlobalAlloc.restype = ctypes.c_void_p
    k32.GlobalAlloc.argtypes = [wintypes.UINT, ctypes.c_size_t]
    k32.GlobalLock.restype = ctypes.c_void_p
    k32.GlobalLock.argtypes = [ctypes.c_void_p]
    k32.GlobalUnlock.argtypes = [ctypes.c_void_p]
    u32.SetClipboardData.argtypes = [wintypes.UINT, ctypes.c_void_p]
    u32.SetClipboardData.restype = ctypes.c_void_p
    for _ in range(12):
        if u32.OpenClipboard(None):
            break
        time.sleep(.02)
    else:
        return False
    try:
        u32.EmptyClipboard()
        for f, b in items:
            m = k32.GlobalAlloc(0x0002, max(1, len(b)))
            p = k32.GlobalLock(m)
            ctypes.memmove(p, b, len(b))
            k32.GlobalUnlock(m)
            u32.SetClipboardData(f, m)
    finally:
        u32.CloseClipboard()
    return True


def cliptext():
    u32.GetClipboardData.restype = ctypes.c_void_p
    u32.GetClipboardData.argtypes = [wintypes.UINT]
    k32.GlobalLock.restype = ctypes.c_void_p
    k32.GlobalLock.argtypes = [ctypes.c_void_p]
    k32.GlobalUnlock.argtypes = [ctypes.c_void_p]
    if not u32.IsClipboardFormatAvailable(13):
        return None
    for _ in range(12):
        if u32.OpenClipboard(None):
            break
        time.sleep(.02)
    else:
        return None
    try:
        m = u32.GetClipboardData(13)
        p = k32.GlobalLock(m) if m else None
        if not p:
            return None
        t = ctypes.wstring_at(p)
        k32.GlobalUnlock(m)
        return t
    finally:
        u32.CloseClipboard()


def private():
    """Formats that keep a copy out of the Windows clipboard history and cloud clipboard."""
    f = u32.RegisterClipboardFormatW
    return [(f('ExcludeClipboardContentFromMonitorProcessing'), b'\0\0\0\0'), (f('CanIncludeInClipboardHistory'), b'\0\0\0\0'), (f('CanUploadToCloudClipboard'), b'\0\0\0\0')]


@safe(False)
def hush(text):
    """Copies text without leaving it in any clipboard history."""
    if not on:
        return False
    return clipset([(13, text.encode('utf-16-le') + b'\0\0')] + private())


def putpaste(text):
    """Pastes text and puts back what was on the clipboard. Used for several lines: a typed Enter would send a chat message."""
    old = cliptext()
    if old is None and u32.CountClipboardFormats():
        # A picture or files are on the clipboard and cannot be put back from here, so type instead.
        for i, line in enumerate(text.replace('\r', '').split('\n')):
            if i:
                typed(key='shift+enter')
            typed(text=line)
            time.sleep(.012)
        return True
    if not hush(text.replace('\r', '').replace('\n', '\r\n')):
        return False
    typed(key='ctrl+v')
    time.sleep(.45)
    if old is not None:
        clipset([(13, old.encode('utf-16-le') + b'\0\0')] + private())
    return True


def appwins(exe):
    """Visible windows of a program, biggest first: (handle, title)."""
    k = str(exe).lower().removesuffix('.exe')
    out = []
    proc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def each(h, _):
        if not u32.IsWindowVisible(h):
            return True
        n = u32.GetWindowTextLengthW(h)
        if not n:
            return True
        pid = wintypes.DWORD(0)
        u32.GetWindowThreadProcessId(h, ctypes.byref(pid))
        p = exepath(pid.value) if pid.value else ''
        if os.path.splitext(os.path.basename(p or ''))[0].lower() != k:
            return True
        b = ctypes.create_unicode_buffer(n + 1)
        u32.GetWindowTextW(h, b, n + 1)
        r = wintypes.RECT()
        u32.GetWindowRect(h, ctypes.byref(r))
        out.append(((r.right - r.left) * (r.bottom - r.top), h, b.value))
        return True
    u32.EnumWindows(proc(each), 0)
    out.sort(key=lambda x: -x[0])
    return [(h, t) for _, h, t in out]


@safe([])
def titles(exe):
    return [t for _, t in appwins(exe)] if on else []


@safe(False)
def raiseapp(exe):
    ws = appwins(exe)
    if not ws:
        return False
    h = ws[0][0]
    if hung(h):
        return False
    if u32.IsIconic(h):
        u32.ShowWindowAsync(h, 9)
    u32.keybd_event(0x12, 0, 0, 0)
    u32.keybd_event(0x12, 0, 2, 0)
    u32.SetForegroundWindow(h)
    return True


@safe(False)
def cloak(hwnd, v):
    """Leaves a window out of screen sharing, recordings and screenshots. Needs Windows 10 version 2004."""
    if not on or not hwnd:
        return False
    u32.SetWindowDisplayAffinity.argtypes = [wintypes.HWND, wintypes.DWORD]
    return bool(u32.SetWindowDisplayAffinity(hwnd, 0x11 if v else 0))

