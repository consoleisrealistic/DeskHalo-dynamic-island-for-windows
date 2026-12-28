"""Watches a starting app: how fast its window answers, and who uses the processor meanwhile.

python tools/startwatch.py Island.exe 45"""
import ctypes
from ctypes import wintypes
import sys
import time

import psutil

u = ctypes.WinDLL('user32')
u.SendMessageTimeoutW.argtypes = [wintypes.HWND, ctypes.c_uint, ctypes.c_size_t, ctypes.c_ssize_t, ctypes.c_uint, ctypes.c_uint, ctypes.c_void_p]
name, secs = sys.argv[1].lower(), float(sys.argv[2])


def wins(pid):
    out = []

    @ctypes.WINFUNCTYPE(ctypes.c_int, wintypes.HWND, ctypes.c_ssize_t)
    def each(h, _):
        p = wintypes.DWORD()
        u.GetWindowThreadProcessId(wintypes.HWND(h), ctypes.byref(p))
        if p.value == pid and u.IsWindowVisible(wintypes.HWND(h)):
            out.append(h)
        return 1
    u.EnumWindows(each, 0)
    return out


def cpus():
    out = {}
    for p in psutil.process_iter(['pid', 'name', 'cpu_times']):
        c = p.info['cpu_times']
        if c and p.info['pid']:
            out[p.info['pid']] = (p.info['name'], c.user + c.system)
    return out


t0 = time.time()
me = None
old, at = cpus(), time.time()
worst = []
r = ctypes.c_size_t()
while time.time() - t0 < secs:
    if not me:
        me = next((p for p in psutil.process_iter(['name']) if name in ((p.info['name'] or '').lower(), str(p.pid))), None)
        if me:
            print(f'{time.time() - t0:.1f} s: process {me.pid}')
    for h in wins(me.pid)[:1] if me else ():
        t = time.perf_counter()
        ok = u.SendMessageTimeoutW(h, 0, 0, 0, 0, 20000, ctypes.byref(r))
        worst.append((time.perf_counter() - t) * 1000 if ok else 20000)
    if time.time() - at > 1.5:
        now = cpus()
        took = time.time() - at
        top = sorted(((v - old.get(i, (n, 0))[1], n) for i, (n, v) in now.items()), reverse=True)[:5]
        print(f'{time.time() - t0:5.1f} s: slowest answer {max(worst or [0]):5.0f} ms, all {psutil.cpu_percent():3.0f} %, ' + ', '.join(f'{n} {d / took * 100:.0f}' for d, n in top if d > .03))
        old, at, worst = now, time.time(), []
    time.sleep(.04)
