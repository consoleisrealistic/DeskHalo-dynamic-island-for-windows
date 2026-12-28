"""Uses the running app the way a person does, for a few minutes, and measures how fast its windows answer.

python tools/livecheck.py Island.exe"""
import ctypes
from ctypes import wintypes
import sys
import threading
import time

import psutil

u = ctypes.WinDLL('user32')
u.SendMessageTimeoutW.argtypes = [wintypes.HWND, ctypes.c_uint, ctypes.c_size_t, ctypes.c_ssize_t, ctypes.c_uint, ctypes.c_uint, ctypes.c_void_p]
u.IsHungAppWindow.argtypes = u.IsWindowVisible.argtypes = [wintypes.HWND]
name = sys.argv[1].lower()
ps = [p for p in psutil.process_iter(['name']) if (p.info['name'] or '').lower() == name]
if not ps:
    print('livecheck: not running')
    sys.exit(1)
me = max(ps, key=lambda p: p.memory_info().rss)
slow, hung, seen, stop, where = [], 0, 0, False, 'start'


def wins():
    out = []

    @ctypes.WINFUNCTYPE(ctypes.c_int, wintypes.HWND, ctypes.c_ssize_t)
    def each(h, _):
        pid = wintypes.DWORD()
        u.GetWindowThreadProcessId(wintypes.HWND(h), ctypes.byref(pid))
        if pid.value == me.pid and u.IsWindowVisible(h):
            out.append(h)
        return 1
    u.EnumWindows(each, 0)
    return out


def watch():
    global hung, seen
    r = ctypes.c_size_t()
    while not stop:
        for h in wins()[:1]:
            t = time.perf_counter()
            u.SendMessageTimeoutW(h, 0, 0, 0, 2, 6000, ctypes.byref(r))
            d = (time.perf_counter() - t) * 1000
            seen += 1
            slow.append((d, where))
            hung += bool(u.IsHungAppWindow(h))
        time.sleep(.05)


def key(*vk):
    for v in vk:
        u.keybd_event(v, 0, 0, 0)
    for v in reversed(vk):
        u.keybd_event(v, 0, 2, 0)


def use(say):
    global where
    where = say
    time.sleep(1.6)


def state(say):
    m = me.memory_full_info()
    print(f'livecheck {say}: private {m.private >> 20} MB, handles {me.num_handles()}, threads {me.num_threads()}, gdi {u.GetGuiResources(int(ctypes.c_void_p(h0).value or 0), 0) if h0 else 0}')
    return m.private >> 20


def look(n):
    try:
        import subprocess
        subprocess.run([sys.executable, '-c', f"from PySide6.QtGui import QGuiApplication as A; a=A([]); a.primaryScreen().grabWindow(0).save(r'logs/live-{n}.jpg')"], timeout=30)
    except Exception as e:
        print('no picture', e)


k = ctypes.WinDLL('kernel32')
k.OpenProcess.restype = ctypes.c_void_p
h0 = k.OpenProcess(0x400, 0, me.pid)
u.GetGuiResources.argtypes = [ctypes.c_void_p, wintypes.DWORD]
C, A, ESC = 0x11, 0x12, 0x1B
steps = (('open', 0x20), ('search', 0x4B), ('windows', 0x57), ('ask', 0x41), ('teleprompter', 0x50), ('song', 0x4E), ('tell', 0x4A), ('mini player', 0x4D), ('lyrics', 0x46), ('circle', 0x4F), ('hide', 0x48), ('show', 0x48))
try:
    first = state('before')
    threading.Thread(target=watch, daemon=True).start()
    rounds = []
    for n in range(6):
        for what, vk in steps:
            key(C, A, vk)
            use(what)
            if n == 1:
                look(what)
            if what not in ('open', 'hide', 'show'):
                key(ESC)
                time.sleep(.5)
        rounds.append(state(f'round {n + 1}'))
    where = 'idle'
    time.sleep(5)
    c0, t0 = sum(me.cpu_times()[:2]), time.time()
    time.sleep(30)
    print(f'livecheck idle cpu: {(sum(me.cpu_times()[:2]) - c0) / (time.time() - t0) * 100:.1f} % of one core')
    state('after')
    stop = True
except psutil.NoSuchProcess:
    print('livecheck: THE APP WAS GONE during', where)
    sys.exit(1)
ds = sorted(d for d, _ in slow)
print(f'livecheck: {seen} checks, half under {ds[len(ds) // 2]:.1f} ms, 99% under {ds[int(len(ds) * .99)]:.0f} ms, slowest {ds[-1]:.0f} ms, hung {hung}')
for d, w in sorted(slow, reverse=True)[:8]:
    print(f'   {d:.0f} ms at {w}')
grew = rounds[-1] - rounds[1]
print(f'livecheck: memory from round 2 to 6: {grew:+d} MB')
sys.exit(1 if hung or ds[-1] > 5000 or grew > 250 else 0)
