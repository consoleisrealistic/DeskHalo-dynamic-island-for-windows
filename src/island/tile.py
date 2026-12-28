"""Open windows: small live pictures of them to switch with, and places on the screen to put them."""
import os
import time
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot, QTimer
from PySide6.QtGui import QImage, QColor, QPainter
from PySide6.QtQuick import QQuickImageProvider
from PySide6.QtQml import QQmlImageProviderBase

from . import win, pc
from .base import prop
from .lang import tr

log = logging.getLogger('island.tile')
shots = {}
t, h2 = 1 / 3, .5
# Parts of the free screen: x, y, width, height.
zones = dict(left=(0, 0, h2, 1), right=(h2, 0, h2, 1), top=(0, 0, 1, h2), bottom=(0, h2, 1, h2), tl=(0, 0, h2, h2), tr=(h2, 0, h2, h2), bl=(0, h2, h2, h2), br=(h2, h2, h2, h2),
             l3=(0, 0, t, 1), m3=(t, 0, t, 1), r3=(2 * t, 0, t, 1), l23=(0, 0, 2 * t, 1), r23=(t, 0, 2 * t, 1), mid=(.15, .08, .7, .84), max=(0, 0, 1, 1))
walk = dict(left=('left', 'l3', 'l23'), right=('right', 'r3', 'r23'), up=('max', 'top', 'mid'))
sets = {2: ('left', 'right'), 3: ('l3', 'm3', 'r3'), 4: ('tl', 'tr', 'bl', 'br')}


def spot(zone, area, gap=0):
    """Where a zone is on a screen whose free part is `area` (left, top, right, bottom), in pixels."""
    x, y, w, h = zones[zone]
    l, tp, r, b = area
    aw, ah = r - l, b - tp
    x0, y0, x1, y1 = l + round(x * aw), tp + round(y * ah), l + round((x + w) * aw), tp + round((y + h) * ah)
    if gap:
        # The same space everywhere: whole at the edge of the screen, half on each side of a line between windows.
        x0 += gap if x0 <= l else gap // 2
        y0 += gap if y0 <= tp else gap // 2
        x1 -= gap if x1 >= r else gap - gap // 2
        y1 -= gap if y1 >= b else gap - gap // 2
    return x0, y0, x1, y1


class feed(QQuickImageProvider):
    def __init__(s):
        super().__init__(QQmlImageProviderBase.ImageType.Image)

    def requestImage(s, i, size, want):
        img = shots.get(i.split('?')[0])
        if img is None:
            img = QImage(1, 1, QImage.Format_ARGB32)
            img.fill(0)
        if size is not None:
            size.setWidth(img.width())
            size.setHeight(img.height())
        return img


if win.on:
    import ctypes
    from ctypes import wintypes
    u, g = ctypes.WinDLL('user32', use_last_error=True), ctypes.WinDLL('gdi32')
    dw = ctypes.WinDLL('dwmapi')
    H = wintypes.HANDLE
    for fn, res, args in ((u.GetWindowDC, H, [H]), (u.ReleaseDC, ctypes.c_int, [H, H]), (u.PrintWindow, wintypes.BOOL, [H, H, wintypes.UINT]), (u.IsHungAppWindow, wintypes.BOOL, [H]), (u.IsIconic, wintypes.BOOL, [H]),
                          (u.IsZoomed, wintypes.BOOL, [H]), (u.IsWindow, wintypes.BOOL, [H]), (u.ShowWindow, wintypes.BOOL, [H, ctypes.c_int]), (u.GetWindowRect, wintypes.BOOL, [H, ctypes.c_void_p]),
                          (u.SetWindowPos, wintypes.BOOL, [H, H, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.UINT]), (u.MonitorFromWindow, H, [H, wintypes.DWORD]),
                          (u.GetMonitorInfoW, wintypes.BOOL, [H, ctypes.c_void_p]), (u.GetForegroundWindow, H, []), (u.EnumDisplayMonitors, wintypes.BOOL, [H, ctypes.c_void_p, ctypes.c_void_p, wintypes.LPARAM]),
                          (g.CreateCompatibleDC, H, [H]), (g.CreateCompatibleBitmap, H, [H, ctypes.c_int, ctypes.c_int]), (g.SelectObject, H, [H, H]), (g.DeleteObject, wintypes.BOOL, [H]), (g.DeleteDC, wintypes.BOOL, [H]),
                          (g.SetStretchBltMode, ctypes.c_int, [H, ctypes.c_int]), (g.BitBlt, wintypes.BOOL, [H] + [ctypes.c_int] * 4 + [H] + [ctypes.c_int] * 2 + [wintypes.DWORD]), (g.StretchBlt, wintypes.BOOL, [H] + [ctypes.c_int] * 4 + [H] + [ctypes.c_int] * 4 + [wintypes.DWORD]),
                          (g.GetDIBits, ctypes.c_int, [H, H, wintypes.UINT, wintypes.UINT, ctypes.c_void_p, ctypes.c_void_p, wintypes.UINT]), (dw.DwmGetWindowAttribute, ctypes.c_long, [H, wintypes.DWORD, ctypes.c_void_p, wintypes.DWORD])):
        fn.restype, fn.argtypes = res, args

    class minfo(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('mon', wintypes.RECT), ('work', wintypes.RECT), ('flags', wintypes.DWORD)]

    def area(mon):
        mi = minfo()
        mi.size = ctypes.sizeof(minfo)
        u.GetMonitorInfoW(mon, ctypes.byref(mi))
        w = mi.work
        return w.left, w.top, w.right, w.bottom

    def screens():
        out = []

        @ctypes.WINFUNCTYPE(wintypes.BOOL, H, H, ctypes.c_void_p, wintypes.LPARAM)
        def each(m, dc, r, x):
            out.append(m)
            return True
        u.EnumDisplayMonitors(None, None, each, 0)
        return sorted(out, key=lambda m: area(m)[:2])

    def bounds(h):
        """The rectangle Windows moves, and the one people see. They differ by an invisible border."""
        a, b = wintypes.RECT(), wintypes.RECT()
        u.GetWindowRect(h, ctypes.byref(a))
        if dw.DwmGetWindowAttribute(h, 9, ctypes.byref(b), ctypes.sizeof(b)):
            b = a
        return (a.left, a.top, a.right, a.bottom), (b.left, b.top, b.right, b.bottom)

    def goto(h, r):
        """Puts what is seen of a window at r. False when Windows does not allow it."""
        for _ in range(2):
            a, b = bounds(h)
            x0, y0, x1, y1 = r[0] - (b[0] - a[0]), r[1] - (b[1] - a[1]), r[2] + (a[2] - b[2]), r[3] + (a[3] - b[3])
            ctypes.set_last_error(0)
            if not u.SetWindowPos(h, None, x0, y0, x1 - x0, y1 - y0, 0x0014 | 0x0200):
                return False
            # A window that went to a screen with another scale has a new border, so it is placed once more.
            if bounds(h)[1] == tuple(r):
                break
        return True

    def blank(img):
        s = img.scaled(12, 8)
        return not any(s.pixel(x, y) & 0xFFFFFF for x in range(12) for y in range(8))

    def photo(h, most=760):
        """A small picture of a window, also when other windows cover it. Some windows draw nothing when asked; for them what is on screen is copied."""
        img = snap(h, most, False)
        if img is not None and blank(img):
            img = snap(h, most, True)
            if img is not None and blank(img):
                return None
        return img

    def snap(h, most, plain):
        r = wintypes.RECT()
        if u.IsIconic(h) or u.IsHungAppWindow(h) or not u.GetWindowRect(h, ctypes.byref(r)):
            return None
        w, ht = r.right - r.left, r.bottom - r.top
        if w < 20 or ht < 20:
            return None
        k = min(1.0, most / max(w, ht * 1.6))
        sw, sh = max(1, int(w * k)), max(1, int(ht * k))
        dc = u.GetWindowDC(h)
        a, b = g.CreateCompatibleDC(dc), g.CreateCompatibleDC(dc)
        ba, bb = g.CreateCompatibleBitmap(dc, w, ht), g.CreateCompatibleBitmap(dc, sw, sh)
        try:
            oa, ob = g.SelectObject(a, ba), g.SelectObject(b, bb)
            ok = g.BitBlt(a, 0, 0, w, ht, dc, 0, 0, 0x00CC0020) if plain else u.PrintWindow(h, a, 2)
            g.SetStretchBltMode(b, 4)
            g.StretchBlt(b, 0, 0, sw, sh, a, 0, 0, w, ht, 0x00CC0020)
            g.SelectObject(b, ob)
            hd = (ctypes.c_ubyte * 40)()
            ctypes.memmove(hd, ctypes.string_at((ctypes.c_int32 * 3)(40, sw, -sh), 12) + b'\x01\x00\x20\x00', 16)
            buf = ctypes.create_string_buffer(sw * sh * 4)
            n = g.GetDIBits(b, bb, 0, sh, buf, hd, 0)
            g.SelectObject(a, oa)
            if not ok or not n:
                return None
            img = QImage(buf, sw, sh, sw * 4, QImage.Format_RGB32).copy()
            # Cut the invisible border off.
            o, v = bounds(h)
            cut = [int((v[0] - o[0]) * k + .9), int((v[1] - o[1]) * k + .9), int((o[2] - v[2]) * k + .9), int((o[3] - v[3]) * k + .9)]
            if max(cut) and not u.IsZoomed(h) or u.IsZoomed(h) and max(cut) < 20:
                img = img.copy(cut[0], cut[1], sw - cut[0] - cut[2], sh - cut[1] - cut[3])
            return img
        finally:
            for x in (ba, bb):
                g.DeleteObject(x)
            for x in (a, b):
                g.DeleteDC(x)
            u.ReleaseDC(h, dc)


class tile(QObject):
    chg = Signal()
    shot = Signal()
    nudge = Signal()
    later = Signal(object)

    rows = prop('QVariantList', 'rows', chg)
    msg = prop(str, 'msg', chg)
    screens = prop(int, 'screens', chg)
    rev = prop(int, 'rev', shot)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo or not win.on
        s._rows, s._msg, s._rev, s._screens = [], '', 0, 1
        s.was, s.step, s.live, s.going = {}, (0, '', 0, 0.0), False, False
        s.later.connect(lambda f: f())
        s.tm = QTimer(s, interval=1100, timeout=s.load)
        s.mt = QTimer(s, singleShot=True, interval=3500, timeout=s.hush)

    def say(s, x):
        s._msg = x
        s.mt.start()
        s.chg.emit()

    def hush(s):
        s._msg = ''
        s.chg.emit()

    @Slot(bool)
    def look(s, v):
        """The page is on screen: keep the pictures fresh. Otherwise let go of them."""
        s.live = v
        if v:
            s.load()
            s.tm.start()
        else:
            s.tm.stop()
            shots.clear()
            s._rows = []
            s.chg.emit()

    def load(s):
        if s.going:
            return
        s.going = True

        def go():
            try:
                ws = s.fake() if s.demo else pc.windows()
                n = 1 if s.demo else len(screens())
                rows = []
                for w in ws[:24]:
                    k = str(w['h'])
                    if not s.demo and k not in shots:
                        im = photo(w['h'])
                        if im is not None:
                            shots[k] = im
                    p = shots.get(k)
                    rows.append(dict(h=k, t=w['t'], a=s.name(w), p=w['p'], ic='', min=w['min'], has=p is not None, r=p.width() / max(1, p.height()) if p is not None else 1.6))
                s.later.emit(lambda: s.show(rows, n))
                if not s.demo and s.live:
                    for w in ws[:24]:
                        if not s.live:
                            break
                        im = photo(w['h'])
                        if im is not None:
                            shots[str(w['h'])] = im
                    keep = {str(w['h']) for w in ws}
                    for k in [k for k in shots if k not in keep]:
                        shots.pop(k, None)
                    s.later.emit(s.fresh)
            except Exception as e:
                log.warning('window list failed: %s', e)
            finally:
                s.going = False
        threading.Thread(target=go, name='tile', daemon=True).start()

    def show(s, rows, n):
        if not s.live:
            shots.clear()
            return
        for r in rows:
            r['ic'] = s.icon(r['p'])
        if rows != s._rows or n != s._screens:
            s._rows, s._screens = rows, n
            s.chg.emit()

    def fresh(s):
        if s.live:
            s._rev += 1
            s.shot.emit()
        else:
            shots.clear()

    def name(s, w):
        k = os.path.basename(w['p']).lower()
        try:
            if k in s.h.use.apps:
                return s.h.use.meta(k)['name']
        except Exception as e:
            log.debug('app name: %s', e)
        return w['a'][:1].upper() + w['a'][1:]

    def icon(s, p):
        k = os.path.basename(p).lower()
        try:
            if p:
                s.h.use.icon(k, p)
            return s.h.use.iconurl(k) if k else ''
        except Exception as e:
            log.debug('app icon: %s', e)
            return ''

    def fake(s):
        out = []
        for k, (a, ti, c) in enumerate((('Code', 'hub.py - dynamic island', '#1f2430'), ('Chrome', 'DeskHalo - Google Chrome', '#e8eaed'), ('Spotify', 'Neon Tides - Vela', '#121212'), ('Discord', '#general', '#313338'), ('Explorer', 'Downloads', '#f3f3f3'), ('Figma', 'Pill sketches', '#2c2c2c'))):
            if str(900 + k) not in shots:
                im = QImage((560, 640, 480, 420, 520, 300)[k], 360, QImage.Format_RGB32)
                im.fill(QColor(c))
                p = QPainter(im)
                p.fillRect(0, 0, 640, 22, QColor(c).lighter(130) if QColor(c).lightness() < 128 else QColor(c).darker(108))
                for r in range(9):
                    p.fillRect(28 + r * 7 % 30, 48 + r * 24, 120 + r * 83 % 250, 9, QColor('#7f8ea3' if r % 3 else '#64a8ff'))
                p.end()
                shots[str(900 + k)] = im
            out.append(dict(h=900 + k, t=ti, p='', a=a, min=k == 4, fg=k == 0))
        return out

    # Switching and placing

    @Slot(str, str)
    def act(s, h, a):
        if not s.demo:
            pc.wact(int(h), a)
        if a == 'close':
            s._rows = [r for r in s._rows if r['h'] != h]
            s.chg.emit()
            QTimer.singleShot(500, s.load)

    def gap(s):
        return max(0, min(40, int(s.h.cfg.value('snapgap') or 0)))

    def put(s, h, zone, mon=None):
        """Moves one window into a zone. `h` is a window handle."""
        try:
            if not u.IsWindow(h) or win.hung(h):
                return False
            if h not in s.was:
                s.was[h] = (bounds(h)[1], bool(u.IsZoomed(h)))
                for old in [k for k in s.was if not u.IsWindow(k)]:
                    s.was.pop(old)
            m = mon or u.MonitorFromWindow(h, 2)
            if zone == 'max' and not s.gap():
                if u.IsIconic(h):
                    u.ShowWindow(h, 9)
                if mon:
                    u.ShowWindow(h, 9)
                    goto(h, spot('mid', area(m)))
                u.ShowWindow(h, 3)
                return bool(u.IsZoomed(h))
            if u.IsIconic(h) or u.IsZoomed(h):
                u.ShowWindow(h, 9)
            return goto(h, spot(zone, area(m), s.gap()))
        except Exception as e:
            log.warning('window not placed: %s', e)
            return False

    def told(s, ok):
        if not ok:
            s.say(tr('Windows does not let DeskHalo move that window. It may be running as administrator'))
        return ok

    @Slot(str, str, result=bool)
    def place(s, h, zone):
        if zone not in zones or s.demo:
            return True
        ok = s.told(s.put(int(h), zone))
        if ok:
            pc.wact(int(h), 'focus')
        return ok

    @Slot(int)
    def arrange(s, n):
        """Puts the newest windows side by side."""
        rows = [r for r in s._rows if not r['min']][:n]
        if s.demo or len(rows) < 2:
            if len(rows) < 2:
                s.say(tr('Open at least two windows first'))
            return
        mon = u.MonitorFromWindow(int(rows[0]['h']), 2)
        ok = [s.put(int(r['h']), z, mon) for r, z in zip(rows, sets[len(rows)])]
        for r in reversed(rows):
            pc.wact(int(r['h']), 'focus')
        s.told(all(ok))

    @Slot(str)
    def undo(s, h):
        """Back to where the window was before DeskHalo moved it."""
        h = int(h)
        if s.demo or h not in s.was or win.hung(h):
            return
        r, big = s.was.pop(h)
        if u.IsZoomed(h):
            u.ShowWindow(h, 9)
        goto(h, r)
        if big:
            u.ShowWindow(h, 3)

    @Slot(str)
    def hop(s, h):
        """To the next screen, in the same part of it."""
        h = int(h)
        ms = [] if s.demo else screens()
        if len(ms) < 2 or win.hung(h):
            return
        cur = u.MonitorFromWindow(h, 2)
        to = ms[(ms.index(cur) + 1) % len(ms)] if cur in ms else ms[0]
        big = bool(u.IsZoomed(h))
        if big:
            u.ShowWindow(h, 9)
        a, b, r = area(cur), area(to), bounds(h)[1]
        kx, ky = (b[2] - b[0]) / max(1, a[2] - a[0]), (b[3] - b[1]) / max(1, a[3] - a[1])
        s.told(goto(h, (b[0] + round((r[0] - a[0]) * kx), b[1] + round((r[1] - a[1]) * ky), b[0] + round((r[2] - a[0]) * kx), b[1] + round((r[3] - a[1]) * ky))))
        if big:
            u.ShowWindow(h, 3)

    def key(s, way):
        """A shortcut: moves the window in front. The same one again goes half, third, two thirds."""
        if s.demo:
            return
        h = u.GetForegroundWindow()
        if not h or not any(w['h'] == int(h) for w in pc.windows()):
            return
        h = int(h)
        if way == 'down':
            if h in s.was:
                s.undo(str(h))
            elif not win.hung(h):
                u.ShowWindow(h, 9 if u.IsZoomed(h) else 6)
            s.step = (0, '', 0, 0.0)
            return
        ph, pw, n, at = s.step
        n = (n + 1) % 3 if ph == h and pw == way and time.monotonic() - at < 3 else 0
        s.step = (h, way, n, time.monotonic())
        if not s.put(h, walk[way][n]):
            s.h.say('note', 'win', tr('That window cannot be moved'), tr('It may be running as administrator'), -1.0, '#ff9f0a', '')
