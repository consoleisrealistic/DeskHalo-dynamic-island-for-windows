"""Lyrics on the wallpaper, behind the desktop icons. The wallpaper file itself is never changed."""
import os
import sys
import time
import ctypes
import logging
from ctypes import wintypes

from PySide6.QtCore import QObject, Qt, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQuick import QQuickView

from . import win
from .base import prop, later, bury

log = logging.getLogger('island.wall')
here = os.path.dirname(os.path.abspath(__file__))
linger = 8


def setup():
    u = ctypes.WinDLL('user32')
    h, i, p = wintypes.HWND, ctypes.c_int, ctypes.c_void_p
    for n, res, args in (('FindWindowW', h, (wintypes.LPCWSTR, wintypes.LPCWSTR)), ('FindWindowExW', h, (h, h, wintypes.LPCWSTR, wintypes.LPCWSTR)), ('SetParent', h, (h, h)), ('GetForegroundWindow', h, ()),
                         ('SendMessageTimeoutW', p, (h, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM, wintypes.UINT, wintypes.UINT, p)), ('GetWindowLongPtrW', ctypes.c_ssize_t, (h, i)),
                         ('SetWindowLongPtrW', ctypes.c_ssize_t, (h, i, ctypes.c_ssize_t)), ('SetWindowPos', wintypes.BOOL, (h, h, i, i, i, i, wintypes.UINT)), ('MapWindowPoints', i, (h, h, p, wintypes.UINT)),
                         ('SetLayeredWindowAttributes', wintypes.BOOL, (h, wintypes.DWORD, wintypes.BYTE, wintypes.DWORD)), ('IsWindow', wintypes.BOOL, (h,)), ('IsWindowVisible', wintypes.BOOL, (h,)),
                         ('IsZoomed', wintypes.BOOL, (h,)), ('GetClassNameW', i, (h, wintypes.LPWSTR, i)), ('GetWindowThreadProcessId', wintypes.DWORD, (h, p)), ('MonitorFromWindow', p, (h, wintypes.DWORD)),
                         ('GetWindowRect', wintypes.BOOL, (h, p)), ('GetSysColor', wintypes.DWORD, (i,)), ('RedrawWindow', wintypes.BOOL, (h, p, p, wintypes.UINT)), ('MonitorFromPoint', p, (wintypes.POINT, wintypes.DWORD)),
                         ('GetMonitorInfoW', wintypes.BOOL, (p, p)), ('SystemParametersInfoW', wintypes.BOOL, (wintypes.UINT, wintypes.UINT, p, wintypes.UINT))):
        f = getattr(u, n)
        f.restype, f.argtypes = res, list(args)
    return u


u = setup() if sys.platform == 'win32' else None


class info(ctypes.Structure):
    _fields_ = [('size', wintypes.DWORD), ('mon', wintypes.RECT), ('work', wintypes.RECT), ('flags', wintypes.DWORD)]


def cls(h):
    b = ctypes.create_unicode_buffer(80)
    u.GetClassNameW(h, b, 80)
    return b.value


def behind():
    """The window the wallpaper is drawn on: (parent, window to stay under), or None when this Windows has no such place."""
    pm = u.FindWindowW('Progman', None)
    if not pm:
        return None
    u.SendMessageTimeoutW(pm, 0x052C, 0xD, 1, 0, 1000, None)
    # Since Windows 11 24H2 icons and wallpaper are both children of one window.
    if u.GetWindowLongPtrW(pm, -20) & 0x00200000:
        icons = u.FindWindowExW(pm, None, 'SHELLDLL_DefView', None)
        return (pm, icons) if icons else None
    got = []

    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def each(h, _):
        if u.FindWindowExW(h, None, 'SHELLDLL_DefView', None):
            w = u.FindWindowExW(None, h, 'WorkerW', None)
            if w:
                got.append(w)
        return True
    u.EnumWindows(each, 0)
    return (got[0], None) if got else None


def taken(parent, mine):
    """Another program draws the wallpaper, such as Wallpaper Engine or Lively."""
    pid = wintypes.DWORD()
    u.GetWindowThreadProcessId(parent, ctypes.byref(pid))
    h = u.FindWindowExW(parent, None, None, None)
    while h:
        p = wintypes.DWORD()
        u.GetWindowThreadProcessId(h, ctypes.byref(p))
        if h != mine and p.value != pid.value and u.IsWindowVisible(h):
            return True
        h = u.FindWindowExW(parent, h, None, None)
    return False


def picture(rect):
    """The wallpaper of the screen at `rect` (left, top, right, bottom): path, how it is fitted, colour behind it."""
    path, fit = '', 4
    c = u.GetSysColor(1)
    col = QColor(c & 255, c >> 8 & 255, c >> 16 & 255)
    try:
        from .com import make, dword
        d = make('{c2cf3110-460e-4fc1-b9d0-8a1c0c9cc4bd}', '{b92b56a9-8b55-4e14-9a89-0199bbb6f93b}')
        try:
            free = ctypes.WinDLL('ole32').CoTaskMemFree
            free.argtypes = [ctypes.c_void_p]
            n = dword()
            d.call(6, ctypes.byref(n))
            for i in range(n.value):
                mid = ctypes.c_wchar_p()
                d.call(5, dword(i), ctypes.byref(mid))
                r = wintypes.RECT()
                try:
                    d.call(7, mid, ctypes.byref(r))
                except OSError:
                    # A screen that is not connected now.
                    continue
                if n.value == 1 or (r.left, r.top) == rect[:2]:
                    p = ctypes.c_wchar_p()
                    d.call(4, mid, ctypes.byref(p))
                    path = p.value or ''
                    break
            v = ctypes.c_int(4)
            d.call(11, ctypes.byref(v))
            fit = v.value
        finally:
            d.free()
    except Exception as e:
        log.info('wallpaper by screen: %s', e)
        b = ctypes.create_unicode_buffer(520)
        if u.SystemParametersInfoW(0x73, 520, b, 0):
            path = b.value
    if not path or not os.path.isfile(path):
        # A slideshow or Spotlight keeps its picture here.
        path = os.path.join(os.environ.get('APPDATA', ''), 'Microsoft', 'Windows', 'Themes', 'TranscodedWallpaper')
    return (path if os.path.isfile(path) else ''), fit, col


class wall(QObject):
    chg = Signal()
    gone = Signal()

    on = prop(bool, 'on', chg)
    glass = prop(bool, 'glass', chg)
    pic = prop(str, 'pic', chg)
    fit = prop(int, 'fit', chg)
    col = prop(QColor, 'col', chg)
    still = prop(bool, 'still', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s.asking = False
        s._on, s._glass, s._pic, s._fit, s._col, s._still = False, False, '', 4, QColor('#101014'), False
        s.v, s.hw, s.ear, s.last, s.seen = None, 0, 0, 0.0, 0.0
        s.screen = None
        s.tm = QTimer(s, interval=700, timeout=s.look)
        h.cfg.valueChanged.connect(lambda k, v: k in ('wally', 'lyrics') and s.sync())
        s.end = QTimer(s, singleShot=True, interval=1100, timeout=s.kill)

    def start(s):
        s.sync()

    def stop(s):
        s.tm.stop()
        s.kill()

    def sync(s):
        if s.h.cfg.value('wally'):
            s.tm.start()
            s.look()
        else:
            s.tm.stop()
            s.fade()

    def look(s):
        """Shows the lyrics while a song with lyrics plays and the desktop is free, and rests otherwise."""
        m, now = s.h.media, time.monotonic()
        sing = bool(m._has and m._lines and s.h.cfg.value('lyrics'))
        if sing and m._play:
            s.last = now
        want = sing and now - s.last < linger and not s.h.game._name and not s.busy()
        if not want:
            if s.v is not None and s._on:
                s.fade()
            return
        if s.v is not None and win.on and not s._glass and not u.IsWindow(s.hw):
            # Explorer was restarted and took the window with it.
            log.info('the wallpaper window is gone, making a new one')
            s.kill()
        if s.v is None:
            s.show()
        if s.v is None:
            return
        s.end.stop()
        if not s._on:
            s._on = True
            s.chg.emit()
        st = s.covered()
        if st != s._still:
            s._still = st
            s.chg.emit()
            s.listen(not st)
        if win.on and now - s.seen > 6 and not st:
            s.seen = now
            s.paper()

    # Set by the app: whether the full-screen music view is open.
    busy = staticmethod(lambda: False)

    def rect(s):
        g = s.screen.geometry()
        if not win.on:
            return (g.x(), g.y(), g.x() + g.width(), g.y() + g.height())
        # Qt keeps the corner of a screen in real pixels, only its size is scaled.
        i = info()
        i.size = ctypes.sizeof(i)
        m = u.MonitorFromPoint(wintypes.POINT(g.x() + 5, g.y() + 5), 2)
        u.GetMonitorInfoW(m, ctypes.byref(i))
        return (i.mon.left, i.mon.top, i.mon.right, i.mon.bottom)

    def covered(s):
        """A maximized or full-screen window hides the desktop, so drawing can rest."""
        if not win.on:
            return False
        f = u.GetForegroundWindow()
        if not f or cls(f) in ('Progman', 'WorkerW', 'Shell_TrayWnd'):
            return False
        a = s.rect()
        r = wintypes.RECT()
        u.GetWindowRect(f, ctypes.byref(r))
        mon = u.MonitorFromWindow(f, 2) == u.MonitorFromPoint(wintypes.POINT(a[0] + 5, a[1] + 5), 2)
        return bool(mon and (u.IsZoomed(f) or (r.left <= a[0] and r.top <= a[1] and r.right >= a[2] and r.bottom >= a[3] - 60)))

    def paper(s):
        if not win.on or s._glass:
            return
        if s.asking:
            return
        s.asking, r = True, s.rect()

        def go():
            p, f, c = picture(r)
            # The file keeps its name when the picture changes, so its time is part of the address.
            return QUrl.fromLocalFile(p).toString() + f'?{int(os.path.getmtime(p))}' if p else '', f, c

        def done(v):
            s.asking = False
            if v and v != (s._pic, s._fit, s._col):
                s._pic, s._fit, s._col = v
                s.chg.emit()
        later(go, done, 'wallpaper')

    def listen(s, v):
        a = s.h.vol
        if v:
            a.tap(True)
            s.ear = a.ears
        elif s.ear and a.hear == s.ear:
            a.tap(False)
            s.ear = 0

    def show(s):
        s.screen = s.pick() or QGuiApplication.primaryScreen()
        place = None
        if win.on:
            try:
                place = behind()
                if place and taken(place[0], None):
                    log.info('another program draws the wallpaper, lyrics float above it')
                    place = None
            except Exception as e:
                log.warning('no place behind the icons: %s', e)
        s._glass = place is None and win.on
        s.seen = time.monotonic()
        s.paper()
        s.chg.emit()
        v = QQuickView()
        if s._glass:
            f = v.format()
            f.setAlphaBufferSize(8)
            v.setFormat(f)
            v.setColor(QColor(0, 0, 0, 0))
        else:
            v.setColor(s._col)
        fl = Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowStaysOnBottomHint
        v.setFlags(fl | Qt.WindowTransparentForInput if s._glass else fl)
        v.setTitle('DeskHalo wallpaper')
        for k, o in s.h.ctx().items():
            v.rootContext().setContextProperty(k, o)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(here, 'qml', 'Wall.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('wall qml: %s', e.toString())
            v.deleteLater()
            return
        v.setScreen(s.screen)
        v.setGeometry(s.screen.geometry())
        s.v = v
        if place:
            s.hw = int(v.winId())
            try:
                s.nail(s.hw, *place)
            except Exception as e:
                log.warning('could not sit behind the icons: %s', e)
        v.show()
        if place:
            s.nail(s.hw, *place)
        s.listen(True)
        log.info('wallpaper lyrics shown%s', ', above the icons' if s._glass else '')

    @staticmethod
    def pick():
        return None

    def nail(s, h, parent, under):
        """Puts the window behind the icons, over the wallpaper."""
        r = s.rect()
        u.SetWindowLongPtrW(h, -16, (u.GetWindowLongPtrW(h, -16) & ~0x80000000 & ~0x00CF0000) | 0x40000000)
        if under:
            u.SetWindowLongPtrW(h, -20, u.GetWindowLongPtrW(h, -20) | 0x00080000)
            u.SetLayeredWindowAttributes(h, 0, 255, 2)
        if not u.SetParent(h, parent):
            raise OSError('SetParent was refused')
        p = wintypes.POINT(r[0], r[1])
        u.MapWindowPoints(None, parent, ctypes.byref(p), 1)
        u.SetWindowPos(h, under or 0, p.x, p.y, r[2] - r[0], r[3] - r[1], 0x0010 | 0x0020)

    def fade(s):
        if s.v is None:
            return
        if s._on:
            s._on = False
            s.chg.emit()
        s.end.start()

    def kill(s):
        s.end.stop()
        s.listen(False)
        v, s.v, s._on = s.v, None, False
        if v is None:
            return
        try:
            bury(v)
        except RuntimeError:
            pass
        if win.on and not s._glass:
            pm = u.FindWindowW('Progman', None)
            u.RedrawWindow(pm, None, None, 0x0001 | 0x0004 | 0x0080)
        s.chg.emit()

    @Slot()
    def again(s):
        """After a change of screen."""
        if s.v is not None:
            s.kill()
