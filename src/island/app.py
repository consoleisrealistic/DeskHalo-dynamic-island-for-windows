import gc
import os
import sys
import time
import logging
import re
import threading
import faulthandler

from PySide6.QtCore import Qt, QObject, Signal, Slot, QUrl, QTimer, QRect, QRectF, QPointF, QPoint, QVariantAnimation, QEasingCurve, QLoggingCategory, QLockFile, QMetaObject, Q_ARG
from PySide6.QtGui import QCursor, QFont, QIcon, QPixmap, QPainter, QColor, QRegion, QAction, QGuiApplication, QImage, QLinearGradient, QDesktopServices
from PySide6.QtQuick import QQuickView
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtWidgets import QApplication, QSystemTrayIcon, QMenu

from shiboken6 import isValid

from . import lang, win, ver
from .base import home, flush, bury, desk as desk_
from .hub import hub
from .desk import desk
from .snap import feed
from .tile import feed as wfeed

log = logging.getLogger('island.app')
size = (900, 560)
# Desktop widgets and how many looks each has, for --shot.
looks = (('clock', 16), ('world', 2), ('wx', 8), ('media', 9), ('vis', 3), ('photo', 3), ('sys', 8), ('cal', 6), ('next', 2), ('todo', 3), ('focus', 2), ('cd', 4), ('prog', 4), ('score', 2), ('tick', 3), ('git', 2),
         ('dock', 2), ('water', 2), ('stime', 4), ('bat', 5), ('net', 3), ('disk', 3), ('greet', 3), ('quote', 2), ('note', 8), ('moon', 2))
linkicons = ('bell', 'check', 'x', 'bolt', 'code', 'term', 'github', 'bot', 'agents', 'down', 'up', 'star', 'flag', 'timer', 'rem', 'spark', 'sync', 'cal')


class wire(QObject):
    key = Signal(int)
    dev = Signal()
    bound = Signal(object)


class opener(QObject):
    """Every link and file of the app opens through here. Qt waits for Windows while it opens something, this does not."""
    @Slot(QUrl)
    def go(s, u):
        win.run(os.path.normpath(u.toLocalFile()) if u.isLocalFile() else bytes(u.toEncoded()).decode('ascii', 'ignore'))


class app:
    def __init__(s, a):
        s.a = a
        s.dir = home(a.data)
        QGuiApplication.setHighDpiScaleFactorRoundingPolicy(Qt.HighDpiScaleFactorRoundingPolicy.PassThrough)
        QLoggingCategory.setFilterRules('qt.text.font.db=false')
        if win.on:
            win.full()
            if len(win.rates()) > 1 and 'QSG_USE_SIMPLE_ANIMATION_DRIVER' not in os.environ:
                # Qt counts frames at the speed of the main screen. With screens of different speeds it has to go by the clock.
                os.environ['QSG_USE_SIMPLE_ANIMATION_DRIVER'] = '1'
        s.q = QApplication(sys.argv[:1])
        f = QFont()
        f.setFamilies(['Segoe UI Variable Display', 'Segoe UI', 'Nirmala UI', 'Microsoft YaHei UI', 'Yu Gothic UI', 'Malgun Gothic', 'Leelawadee UI', 'Segoe UI Emoji', 'Segoe UI Symbol'] if win.on else ['DejaVu Sans'])
        s.q.setFont(f)
        s.q.setQuitOnLastWindowClosed(False)
        s.q.setApplicationName('DeskHalo')
        desk_()
        if win.on:
            s.opener = opener()
            for k in ('http', 'https', 'file', 'mailto', 'tel', 'ms-settings', 'ms-windows-store', 'spotify'):
                QDesktopServices.setUrlHandler(k, s.opener, 'go')
        s.lk = QLockFile(os.path.join(s.dir, 'run.lock'))
        s.lk.setStaleLockTime(0)
        s.one = s.lk.tryLock(50)
        s.mx = win.mutex('IslandAppMutex') if s.one else None
        s.hwnd = 0
        s.guarded, s.wt2, s.av0 = False, None, 0.0
        s.hid = False
        s.lent, s.leanat, s.leanfor = False, 0.0, 30
        s.dk, s.dgh, s.dmv, s.dst, s.dcalm = False, False, None, 0.0, False
        s.ins = False
        s.look = False
        s.at = None
        s.last_pointer_move = 0.0
        s.drag_timer = None
        s.seen = set()
        s.ev = None
        s.sv = None
        s.pv = None
        s.prefs_view = s.shell = s.early = s.pot = None
        s.gv = None
        s.tv = None
        s.hv = None

    def icon(s):
        if getattr(s, 'ico', None) is None:
            s.ico = s.mkicon()
        return s.ico

    def mkicon(s):
        f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assets', 'island.ico')
        if os.path.exists(f):
            return QIcon(f)
        pm = QPixmap(64, 64)
        pm.fill(Qt.transparent)
        p = QPainter(pm)
        p.setRenderHint(QPainter.Antialiasing)
        p.setPen(Qt.NoPen)
        p.setBrush(QColor('#000000'))
        p.drawRoundedRect(4, 20, 56, 24, 12, 12)
        p.setBrush(QColor('#30d158'))
        p.drawEllipse(42, 27, 10, 10)
        p.end()
        return QIcon(pm)

    def build(s):
        s.h = hub(s.dir, s.a.demo)
        if getattr(s.a, 'lang', None):
            s.h.speak(s.a.lang)
        s.h.dk = desk(s.h, s.icon())
        v = s.v = QQuickView()
        f = v.format()
        f.setAlphaBufferSize(8)
        v.setFormat(f)
        v.setColor(Qt.transparent)
        v.setFlags(Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.NoDropShadowWindowHint)
        v.setTitle('DeskHalo')
        v.setIcon(s.icon())
        v.engine().addImageProvider('win', wfeed())
        for k, o in s.h.ctx().items():
            v.rootContext().setContextProperty(k, o)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Main.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('qml: %s', e.toString())
            return False
        s.r = v.rootObject()
        s.r.stChanged.connect(lambda: s.r.property('st') == 'idle' and s.rested())
        s.r.zoned.connect(s.zone)
        s.r.shaded.connect(s.shade)
        s.r.grab.connect(s.drag)
        s.r.drop.connect(s.moved)
        s.h.want.connect(s.grab)
        s.h.snap.connect(lambda: s.shoot('region', 0))
        s.h.shot.want.connect(s.shoot)
        s.h.lens.want.connect(lambda: s.shoot('ocr'))
        s.h.circle.want.connect(lambda: s.shoot('circle'))
        s.h.circle.shut.connect(s.unsnip)
        s.h.pet.outchg.connect(s.petout)
        s.h.pet.held.connect(s.petheld)
        s.h.pet.dropped.connect(s.petdrop)
        s.h.hear.show.connect(lambda: None if s.r.property('st') == 'open' and s.r.property('page') == 'song' else s.call('open', 'song'))
        s.h.reel.open.connect(s.reel)
        s.h.wall.pick = lambda: s.v.screen()
        s.h.wall.busy = lambda: getattr(s, 'av', None) is not None
        s.h.phoneshot.connect(lambda: s.shoot('full'))
        s.h.phoneopen.connect(lambda: s.call('open', 'home'))
        s.h.shot.edit.connect(s.editor)
        s.h.hang = s.hang
        s.pod = s.r.findChild(QObject, 'pod')
        for x in (s.pod.widthChanged, s.pod.heightChanged, s.r.stChanged, s.r.goneChanged):
            x.connect(s.lineat)
        s.h.prefs.connect(s.prefs)
        s.h.islandpage.connect(lambda page: s.call('open', page))
        s.h.crewview.connect(s.agents)
        s.h.timeview.connect(s.screen)
        s.h.hidei.connect(lambda: s.r.setProperty('off', True))
        s.h.rest.connect(s.doze)
        s.h.stage.connect(s.ambient)
        s.h.lockpic.show.connect(s.musiclock)
        s.h.lockpic.shown = lambda: getattr(s, 'av', None) is not None
        s.h.locknow.connect(s.locknow)
        s.h.auth.wid = lambda: s.hwnd
        s.h.auth.chg.connect(s.cloak)
        s.h.game.chg.connect(s.place)
        s.h.prompt.state.connect(s.cloak)
        s.h.cfg.valueChanged.connect(s.tune)
        v.activeChanged.connect(lambda: s.h.focus(v.isActive()))
        s.q.screenAdded.connect(lambda x: s.wall(x, True))
        s.q.screenRemoved.connect(lambda x: s.wall(x, False))
        s.q.primaryScreenChanged.connect(lambda _: s.place())
        return True

    def tune(s, k, v):
        if k == 'phide':
            s.cloak()
        if k in ('dodge', 'dodgeall', 'dodgeapps', 'dodgeside'):
            s.dodging()
        if k in ('screen', 'bottom', 'scale', 'anyw', 'fx', 'fy') and not getattr(s, 'mvg', False):
            s.place()
            s.dodging()
        elif k == 'tray' and getattr(s, 't', None):
            s.t.setVisible(bool(v))

    def place(s):
        if getattr(s, 'mvg', False):
            return
        sc = s.q.screens()
        if getattr(s, 'r', None) is not None:
            s.r.setProperty('shk', '')
        s.h.seen(len(sc))
        i = int(s.h.cfg.value('screen') or 0)
        scr = (s.q.screenAt(QCursor.pos()) if i < 0 else sc[i] if i < len(sc) else None) or s.q.primaryScreen()
        g = scr.geometry()
        gm = s.h.game
        tiny = bool(gm._name) and gm._mode == 1
        low = gm._pos >= 3 if tiny else bool(s.h.cfg.value('bottom'))
        side = gm._pos % 3 - 1 if tiny else (-1 if int(s.h.cfg.value('dodgeside') or 0) == 0 else 1) if getattr(s, 'dk', False) and int(s.h.cfg.value('dodge') or 0) == 2 else 0
        k = float(s.h.cfg.value('scale'))
        y = (g.bottom() + 1 - size[1] if int(s.h.cfg.value('dodge') or 0) == 3 else scr.availableGeometry().bottom() + 1 - size[1]) if low else g.y()
        x = g.x() + (g.width() - size[0]) // 2
        if side < 0:
            x = g.x() + 10 - int(size[0] / 2 - 274 * k)
        elif side > 0:
            x = g.x() + g.width() - 10 - int(size[0] / 2 + 274 * k)
        edge = 0
        window_w, window_h = size
        if s.h.cfg.value('anyw') and not tiny:
            fx = min(1.0, max(0.0, float(s.h.cfg.value('fx'))))
            fy = min(1.0, max(0.0, float(s.h.cfg.value('fy'))))
            if .14 <= fy <= .86:
                edge = -1 if fx <= .08 else 1 if fx >= .92 else 0
            cx = g.x() + fx * g.width()
            cy = g.y() + fy * g.height()
            want = fy > .5
            if want != bool(s.h.cfg.value('bottom')):
                s.h.put('bottom', want)
            gp = float(s.r.property('gap') or 8) * k if getattr(s, 'r', None) is not None else 8 * k
            hh = 17 * k
            if edge:
                work = scr.availableGeometry()
                window_w = min(work.width(), max(size[0], int(860 * k + 20)))
                window_h = min(work.height(), max(size[1], int(472 * k + 64)))
                x = work.x() if edge < 0 else work.right() + 1 - window_w
            else:
                x = int(round(cx - window_w / 2))
            y = int(round(cy + hh - window_h + gp)) if want else int(round(cy - hh - gp))
            if edge:
                y = min(max(y, work.top()), work.bottom() + 1 - window_h)
        previous_edge = s.r.property('edgeSide')
        s.r.setProperty('edgeSide', edge)
        s.r.setProperty('hz', float(scr.refreshRate() or 60))
        s.h.rate(float(scr.refreshRate() or 60))
        geo = QRect(x, y, window_w, window_h)
        if geo != s.v.geometry() or scr is not s.v.screen():
            old = s.v.geometry()
            if previous_edge == edge and scr is s.v.screen() and old.y() == y and old.size() == geo.size() and old.x() != x and s.v.isVisible():
                a = getattr(s, 'slide', None)
                if a is None:
                    a = s.slide = QVariantAnimation(s.v)
                    a.setDuration(380)
                    a.setEasingCurve(QEasingCurve.OutCubic)
                    a.valueChanged.connect(lambda p: s.v.setPosition(p))
                a.stop()
                a.setStartValue(old.topLeft())
                a.setEndValue(geo.topLeft())
                a.start()
            else:
                if getattr(s, 'slide', None) is not None:
                    s.slide.stop()
                s.v.setScreen(scr)
                s.v.setGeometry(geo)
        if not scr.property('dhseen'):
            scr.setProperty('dhseen', True)
            scr.geometryChanged.connect(lambda _: s.place())

    def drag(s):
        if getattr(s, 'mvg', False):
            return
        if s.drag_timer is None:
            s.drag_timer = QTimer(interval=8, timeout=s.follow)
        if getattr(s, 'slide', None) is not None:
            s.slide.stop()
        s.mvg = True
        s.moff = QCursor.pos() - s.v.position()
        s.drag_timer.start()

    def follow(s):
        if not getattr(s, 'mvg', False):
            s.drag_timer.stop()
            return
        c = QCursor.pos()
        scr = s.q.screenAt(c) or s.v.screen() or s.q.primaryScreen()
        g = scr.geometry()
        c = QPoint(min(max(c.x(), g.x() + 4), g.right() - 4), min(max(c.y(), g.y()), g.bottom()))
        p = c - s.moff
        if p != s.v.position():
            s.v.setPosition(p)
        if not (QGuiApplication.mouseButtons() & Qt.LeftButton):
            s.moved()

    def moved(s):
        if not getattr(s, 'mvg', False):
            return
        s.drag_timer.stop()
        p = s.r.findChild(QObject, 'pod')
        if p is None:
            s.mvg = False
            return
        g0 = s.v.geometry()
        pt = p.mapToScene(QPointF(p.width() / 2, p.height() / 2))
        cx, cy = g0.x() + pt.x(), g0.y() + pt.y()
        scr = s.q.screenAt(QPoint(int(cx), int(cy))) or s.v.screen() or s.q.primaryScreen()
        g = scr.geometry()
        sc = s.q.screens()
        if scr in sc and int(s.h.cfg.value('screen') or 0) >= 0:
            s.h.put('screen', sc.index(scr))
        s.h.put('fx', round(min(1.0, max(0.0, (cx - g.x()) / g.width())), 4))
        s.h.put('fy', round(min(1.0, max(0.0, (cy - g.y()) / g.height())), 4))
        s.mvg = False
        s.place()

    def dodging(s):
        m = int(s.h.cfg.value('dodge') or 0)
        if not hasattr(s, 'dt'):
            s.dk, s.dgh, s.dmv, s.dst = False, False, None, 0.0
            s.dt = QTimer(interval=350, timeout=s.dcheck)
        s.dt.setInterval(350)
        if m in (1, 2, 4) and win.on:
            s.dt.start()
        else:
            s.dt.stop()
            s.dset(False)
        if s.hwnd and win.on:
            if m == 3:
                win.reserve(s.hwnd, 40 * float(s.h.cfg.value('scale') or 1) + 2, bool(s.h.cfg.value('bottom')))
            else:
                win.unbar(s.hwnd)
        s.place()

    def dcheck(s):
        g = s.v.geometry()
        k = s.v.devicePixelRatio()
        low = bool(s.h.cfg.value('bottom'))
        cx = int((g.x() + g.width() / 2) * k)
        sg = s.v.screen().geometry() if s.v.screen() else g
        cy = int(((sg.bottom() - 14) if low else (sg.y() + 14)) * k)
        if getattr(s, 'dk', False) and int(s.h.cfg.value('dodge') or 0) == 2:
            cx = int((sg.x() + sg.width() / 2) * k)
        u = win.under(cx, cy)
        names = {x.strip().lower() for x in str(s.h.cfg.value('dodgeapps') or '').replace(';', ',').split(',') if x.strip()}
        names |= {n if n.endswith('.exe') else n + '.exe' for n in list(names)}
        on = bool(u) and u['hit'] and (bool(s.h.cfg.value('dodgeall')) or u['exe'] in names)
        s.dset(on)

    def dset(s, on):
        if getattr(s, 'dk', False) == on:
            return
        s.dk = on
        m = int(s.h.cfg.value('dodge') or 0)
        s.r.setProperty('dodge', ('', 'slim', 'corner', 'space', 'ghost')[m] if on else '')
        if not on:
            s.ghost(False)
        if m == 2 or not on:
            s.place()

    def ghost(s, on):
        if getattr(s, 'dgh', False) == on:
            return
        s.dgh = on
        s.r.setProperty('ghost', on)
        if s.hwnd:
            win.ex(s.hwnd, 0x20, on or getattr(s, 'gx', False))

    def zone(s, x, y, w, h):
        s.v.setMask(QRegion(QRect(int(x), int(y), int(w) + 1, int(h) + 1)))

    def shade(s, on, x, y, w, h, r, cut):
        if not s.hwnd:
            return
        try:
            sh = getattr(s, 'sh', None)
            mode = int(s.h.cfg.value('theme') or 0)
            mode = 1 if mode in (4, 5) else mode
            if not on or mode not in (1, 2):
                if sh:
                    sh.hide()
                return
            if sh is None:
                sh = s.sh = win.shade()
            if not sh.style(mode):
                sh.hide()
                s.h.unblur(mode - 1)
                return
            g = win.frame(s.hwnd)
            if not g:
                sh.hide()
                return
            k = s.v.devicePixelRatio()
            x0 = max(0, round(x * k) + 1)
            y0 = max(0, round(y * k) + 1)
            x1 = min(g[2], round((x + w) * k) - 1)
            y1 = min(g[3], round((y + h) * k) - 1)
            sh.put(s.hwnd, g[0] + x0, g[1] + y0, x1 - x0, y1 - y0, max(1, round(r * k) - 1), cut)
        except Exception as e:
            log.debug('backdrop update failed: %s', e)

    def cloak(s):
        """While the teleprompter runs or sign-in codes are open, the island is left out of screen sharing and recordings."""
        want = s.h.auth._open or s.h.prompt._on and bool(s.h.cfg.value('phide'))
        if want == getattr(s, 'cloaked', False) or not s.hwnd:
            return
        s.cloaked = want
        ok = win.cloak(s.hwnd, want)
        if want and s.h.prompt._on:
            s.h.prompt.shown(ok)

    def grab(s, v):
        if not s.hwnd:
            return
        win.ex(s.hwnd, win.exnoact, not v)
        if v:
            s.v.requestActivate()
            win.front(s.hwnd)

    def watch(s):
        still = win.on and win.idlems() > 60000
        if still != getattr(s, 'still', False):
            s.still = still
            s.r.setProperty('still', still)
            s.pt.setInterval(600 if still else (60 if s.look else 180))
            if getattr(s, 'dt', None) is not None:
                s.dt.setInterval(1500 if still else 350)
        st = win.state()
        s.fsg = st in (2, 3, 4) or win.fullfore()
        s.h.fs = s.fsg
        if s.h.held:
            s.h.unhold()
        hid = bool(s.h.cfg.value('hidefs')) and st in (2, 3, 4)
        if hid != s.hid:
            s.hid = hid
            s.r.setProperty('hid', hid)
            if getattr(s, 'ptv', None) is not None:
                s.ptv.setVisible(not hid)
        if s.hwnd and st != 3 and (not hid or s.h.game._name):
            win.top(s.hwnd)
            if getattr(s, 'sh', None):
                s.sh.rise(s.hwnd)
        if int(s.h.cfg.value('screen') or 0) < 0 and s.r.property('st') == 'idle':
            s.place()

    def shield(s, on):
        if getattr(s, 'gx', False) == on:
            return
        s.gx = on
        if on:
            log.info('game or full-screen app in front: DeskHalo ignores the pointer')
        if s.hwnd:
            win.ex(s.hwnd, 0x20, on or getattr(s, 'dgh', False))

    def poll(s):
        win.notefg()
        b = s.r.property('body')
        guard = s.r.property('st') == 'idle' and (bool(s.h.game._name) or getattr(s, 'fsg', False) or (s.h.game.cur is not None) or win.hidden())
        s.shield(guard)
        if guard:
            if s.ins:
                s.ins = False
                s.r.setProperty('inside', False)
            return
        p = QCursor.pos() - s.v.position()
        thin = b.height() <= 4 and b.width() > 0
        ins = b.width() > 0 and (QRectF(b.x() - 10, b.y() - 1, b.width() + 20, b.height() + 3).contains(QPointF(p)) if thin else b.adjusted(-5, -5, 5, 5).contains(QPointF(p)))
        ghost_idle = s.r.property('dodge') == 'ghost' and s.r.property('st') == 'idle' and b.width() > 0
        if ghost_idle:
            low = bool(s.h.cfg.value('bottom'))
            near = b.adjusted(-8, -40 if low else -8, 8, 8 if low else 40).contains(QPointF(p))
            if not ins:
                s.dmv = None
                s.dcalm = False
            elif not s.dcalm:
                now = time.monotonic()
                if p != s.dmv:
                    s.dmv = p
                    s.dst = now
                delay = max(0, min(5000, int(s.h.cfg.value('ghostdelay'))))
                s.dcalm = (now - s.dst) * 1000 >= delay
            s.ghost(near and not s.dcalm)
            ins = ins and s.dcalm
        else:
            s.dmv = None
            s.dcalm = False
            s.ghost(False)
        look = bool(s.r.property('gaze'))
        now = time.monotonic()
        if look and p != s.at:
            s.at = p
            s.last_pointer_move = now
            s.r.setProperty('eye', QPointF(p))
        far = b.width() <= 0 or not b.adjusted(-240, -120, 240, 160).contains(QPointF(p))
        if getattr(s, 'still', False):
            want = 600
        elif look:
            want = (90 if now - s.last_pointer_move < 2 else 250) if not far else 400
        else:
            want = 400 if far else 150
        if ghost_idle and near and not s.dcalm:
            want = min(want, 50)
        if look != s.look or want != s.pt.interval():
            s.look = look
            s.pt.setInterval(want)
        ghost_ready = ghost_idle and s.dcalm
        if ghost_ready != s.r.property('ghostReady'):
            s.r.setProperty('ghostReady', ghost_ready)
        if ins != s.ins:
            s.ins = ins
            s.r.setProperty('inside', ins)

    def wall(s, scr, add):
        s.place()
        s.h.wall.again()
        if s.h.cfg.value('thw'):
            s.h.say('hw', 'screen', scr.name().lstrip('\\\\.\\') or 'Display', 'Connected' if add else 'Disconnected', -1.0, '#30d158' if add else '#98989f', '')

    def shoot(s, mode='region', delay=0):
        if getattr(s, 'sv', None) is not None:
            return
        s.unhang()
        s.r.setProperty('st', 'idle')
        s.r.setProperty('calm', True)
        if delay > 0:
            s.h.say('timer', 'shot', f'Screenshot in {delay} s', 'Get ready', -1.0, '#ffffff', '')
            QTimer.singleShot(delay * 1000 - 200 if delay * 1000 > 400 else 200, lambda: s.r.setProperty('tst', None))
        QTimer.singleShot(max(260, delay * 1000 + 60), lambda: s.shot(mode))

    def selftest(s):
        s.h.cfg.insert('linkpin', False)
        s.h.link.toggle(True)

        def ping():
            import urllib.request
            import urllib.parse
            import json
            try:
                u = 'http://127.0.0.1:%d/%s/' % (s.h.link.http.server_address[1], s.h.link.tok)
                st = json.load(urllib.request.urlopen(u + 'api/state', timeout=5))
                pg = urllib.request.urlopen(u, timeout=5).read()
                log.info('selftest link ok, %d keys, page %d bytes, qr %s', len(st), len(pg), bool(s.h.link._qr))
                sc = urllib.request.urlopen(u + 'api/screen?w=640', timeout=8).read()
                log.info('selftest screen %s, %d bytes', 'ok' if sc[:2] == b'\xff\xd8' else 'FAIL', len(sc))
                rq = urllib.request.Request(u + 'api/in', data=json.dumps({'t': 'm', 'x': 5, 'y': 5}).encode(), headers={'Content-Type': 'application/json'})
                log.info('selftest input %s', json.load(urllib.request.urlopen(rq, timeout=5)))
                log.info('selftest state media %s sys %s apps %d', sorted(st.get('media', {})), st.get('sys'), len(st.get('apps', [])))
            except Exception as e:
                log.warning('selftest link FAIL: %s', e)
            lv = s.h.live
            for sp in ('cricket', 'soccer'):
                try:
                    g = lv.espn(sp)
                    log.info('selftest scores %s: %d events, first %s', sp, len(g), g[0] if g else None)
                except Exception as e:
                    log.warning('selftest scores %s FAIL: %s', sp, e)
            try:
                from .live import get
                j = get('https://query1.finance.yahoo.com/v8/finance/chart/BTC-USD?range=1d&interval=15m', 10)
                log.info('selftest ticker BTC %s', j['chart']['result'][0]['meta'].get('regularMarketPrice'))
                j = get('https://query1.finance.yahoo.com/v8/finance/chart/USDINR=X?range=1d&interval=1d', 10)
                log.info('selftest fx USDINR %s', j['chart']['result'][0]['meta'].get('regularMarketPrice'))
                j = get('https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=en&dt=t&q=' + urllib.parse.quote('こんにちは'), 10)
                log.info('selftest translate %s', j[0][0][0])
            except Exception as e:
                log.warning('selftest web FAIL: %s', e)
            try:
                from . import pc
                ws = pc.windows()
                log.info('selftest windows %d: %s', len(ws), [w['a'] for w in ws][:6])
                pc.warm(0.3)
                pc.warm(0.0)
                log.info('selftest warm ok')
            except Exception as e:
                log.warning('selftest pc FAIL: %s', e)
            try:
                u2 = 'http://127.0.0.1:%d/%s/' % (s.h.link.http.server_address[1], s.h.link.tok)
                w = json.load(urllib.request.urlopen(u2 + 'api/wins', timeout=8))
                log.info('selftest phone windows %d', len(w))
            except Exception as e:
                log.warning('selftest phone windows FAIL: %s', e)
            log.info('selftest privacy cam %s mic %s, dls %s', lv._cam, lv._mic, lv._dls)
            os._exit(0)
        QTimer.singleShot(3000, lambda: threading.Thread(target=ping, daemon=True).start())

    def shot(s, mode):
        try:
            scr = s.q.screenAt(QCursor.pos()) or s.q.primaryScreen()
            img = scr.grabWindow(0).toImage().convertToFormat(QImage.Format_ARGB32_Premultiplied)
            s.r.setProperty('calm', False)
            if img.isNull():
                raise OSError('screen capture returned nothing')
            if mode == 'full':
                f = win.fore() or {}
                s.h.shot.hold(img, f.get('title', ''))
                s.after()
                return
            s.snip(scr, img, mode)
        except Exception as e:
            log.warning('screenshot failed: %s', e)
            s.r.setProperty('calm', False)

    def snip(s, scr, img, mode):
        g, dpr = scr.geometry(), scr.devicePixelRatio()
        ws = []
        for l, t, r, b, n in win.wins() or []:
            x, y, w, h = (l - g.x()) / dpr, (t - g.y()) / dpr, (r - l) / dpr, (b - t) / dpr
            if x + w > 4 and y + h > 4 and x < g.width() - 4 and y < g.height() - 4:
                ws.append(dict(x=max(0.0, x), y=max(0.0, y), w=min(w, g.width() - max(0.0, x)), h=min(h, g.height() - max(0.0, y)), n=n))
        s.h.shot.freeze(img)
        v = QQuickView()
        v.engine().addImageProvider('snap', feed())
        v.setColor(QColor('#000000'))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint)
        for k, o in s.h.ctx().items():
            v.rootContext().setContextProperty(k, o)
        v.rootContext().setContextProperty('wins', ws)
        v.rootContext().setContextProperty('mode', mode)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Circle.qml' if mode == 'circle' else 'Snip.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('snip qml: %s', e.toString())
            v.deleteLater()
            return
        s.sv = v
        o = v.rootObject()

        def pick(x, y, w, h, n):
            r = QRect(round(x * dpr), round(y * dpr), round(w * dpr), round(h * dpr)).intersected(img.rect())
            if mode == 'circle':
                # The screen stays, because the answer appears next to the circle.
                if r.width() > 7 and r.height() > 7:
                    s.h.circle.start(img.copy(r))
                return
            s.unsnip()
            if r.width() < 3 or r.height() < 3:
                return
            if mode == 'ocr':
                s.h.lens.take(img.copy(r))
                return
            s.h.shot.hold(img.copy(r), n)
            QTimer.singleShot(0, s.after)

        o.picked.connect(pick)
        o.quit.connect(s.unsnip)
        v.setScreen(scr)
        v.setGeometry(g)
        v.showFullScreen()
        v.requestActivate()

    def unsnip(s):
        v = getattr(s, 'sv', None)
        s.sv = None
        if s.h.circle._st or s.h.circle.img is not None:
            s.h.circle.close()
        if v is not None:
            bury(v)

    def after(s):
        if s.h.cfg.value('shotedit'):
            s.editor()
            return
        sh = s.h.shot
        from .snap import store
        p = sh.target(sh.kind())
        sh.keep(store['cur'], p, bool(s.h.cfg.value('shotcopy')), True)

    def editor(s):
        old = getattr(s, 'ev', None)
        if old is not None:
            s.ev = None
            bury(old)
        v = QQuickView()
        v.engine().addImageProvider('snap', feed())
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint)
        v.setTitle('DeskHalo Screenshot')
        v.setIcon(s.icon())
        for k, o in s.h.ctx().items():
            v.rootContext().setContextProperty(k, o)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Studio.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('editor qml: %s', e.toString())
            v.deleteLater()
            return
        scr = s.v.screen() or s.q.primaryScreen()
        v.setScreen(scr)
        v.setGeometry(scr.availableGeometry())
        s.ev = v
        v.rootObject().quit.connect(lambda: v.close())
        v.visibleChanged.connect(lambda on: None if on else QTimer.singleShot(0, lambda: s.unedit(v)))
        s.held()
        v.show()
        v.requestActivate()
        log.info('screenshot editor opened, %dx%d image', s.h.shot._iw, s.h.shot._ih)

    def reel(s):
        """The lyric video maker, a window over the screen the island is on."""
        old = getattr(s, 'rv', None)
        if old is not None:
            old.requestActivate()
            return
        if getattr(s, 'av', None) is not None:
            s.stage()
        v = QQuickView()
        f = v.format()
        f.setAlphaBufferSize(8)
        v.setFormat(f)
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint)
        v.setTitle('DeskHalo lyric video')
        v.setIcon(s.icon())
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Reel.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('reel qml: %s', e.toString())
            v.deleteLater()
            return
        scr = s.v.screen() or s.q.primaryScreen()
        v.setScreen(scr)
        v.setGeometry(scr.availableGeometry())
        s.rv = v
        s.h.media.fast(True)
        v.rootObject().quit.connect(lambda: v.close())

        def gone(on):
            if not on:
                s.rv = None
                s.h.reel.cancel()
                s.h.media.fast(False)
                s.held()
                bury(v)
        v.visibleChanged.connect(gone)
        s.r.setProperty('st', 'idle')
        s.held()
        v.show()
        v.requestActivate()

    def agents(s, k='', f=''):
        if s.gv is not None:
            o = s.gv.rootObject()
            if o is not None:
                QMetaObject.invokeMethod(o, 'go', Q_ARG('QVariant', k), Q_ARG('QVariant', f))
            s.gv.requestActivate()
            return
        v = QQuickView()
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint)
        v.setTitle('DeskHalo Agents')
        v.setIcon(s.icon())
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.rootContext().setContextProperty('want', dict(key=k, file=f))
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Crew.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('agents qml: %s', e.toString())
            v.deleteLater()
            return
        scr = s.v.screen() or s.q.primaryScreen()
        v.setScreen(scr)
        v.setGeometry(scr.availableGeometry())
        s.gv = v
        v.rootObject().quit.connect(lambda: v.close())

        def gone(on):
            if not on:
                s.gv = None
                s.held()
                s.h.crew.pick('')
                s.h.crew.undiff()
                bury(v)

        v.visibleChanged.connect(gone)
        s.r.setProperty('st', 'idle')
        s.held()
        v.show()
        v.requestActivate()

    def hello(s):
        if s.hv is not None:
            s.hv.requestActivate()
            return
        v = QQuickView()
        f = v.format()
        f.setAlphaBufferSize(8)
        v.setFormat(f)
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint | Qt.Window)
        v.setTitle('Welcome to DeskHalo')
        v.setIcon(s.icon())
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.setResizeMode(QQuickView.SizeViewToRootObject)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Hello.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('hello qml: %s', e.toString())
            v.deleteLater()
            s.h.put('hello', True)
            return
        o = v.rootObject()
        scr = s.q.primaryScreen()
        g = scr.availableGeometry()
        v.setScreen(scr)
        v.setPosition(g.x() + (g.width() - o.width()) // 2, g.y() + (g.height() - o.height()) // 2)
        s.hv = v

        def sync():
            if s.hv is not None and s.hv.rootObject() is not None:
                s.hv.rootObject().setProperty('isopen', s.r.property('st') == 'open')

        s.r.stChanged.connect(sync)

        def done(clock):
            s.h.put('hello', True)
            if clock and not any(d['k'] == 'clock' for d in s.h.dk.items):
                s.h.dk.add('clock')
            try:
                s.r.stChanged.disconnect(sync)
            except (RuntimeError, TypeError):
                pass
            s.hv = None
            bury(v)
            QTimer.singleShot(400, lambda: s.call('open', 'home'))

        def bye():
            log.info('license declined, quitting')
            s.leave()

        o.done.connect(done)
        o.quit.connect(bye)
        v.show()
        v.requestActivate()

    def dsk(s, k, sty=0):
        for d in list(s.h.dk.items):
            s.h.dk.remove(d['id'])
        s.h.dk.add(k, sty)

    def screen(s):
        if s.tv is not None:
            s.tv.requestActivate()
            return
        v = QQuickView()
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint)
        v.setTitle('DeskHalo Screen Time')
        v.setIcon(s.icon())
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Screen.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('screen time qml: %s', e.toString())
            v.deleteLater()
            return
        scr = s.v.screen() or s.q.primaryScreen()
        v.setScreen(scr)
        v.setGeometry(scr.availableGeometry())
        s.tv = v
        v.rootObject().quit.connect(lambda: v.close())

        def gone(on):
            if not on:
                s.tv = None
                s.held()
                bury(v)

        v.visibleChanged.connect(gone)
        s.r.setProperty('st', 'idle')
        s.held()
        v.show()
        v.requestActivate()

    def prefs_shell(s):
        if s.shell is not None:
            return s.shell
        v = s.shell = QQuickView()
        v.setObjectName('deskhaloSettings')
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint)
        v.setTitle('DeskHalo Settings')
        v.setIcon(s.icon())
        for k, o in s.h.ctx().items():
            v.rootContext().setContextProperty(k, o)
        v.setResizeMode(QQuickView.SizeRootObjectToView)
        return v

    @staticmethod
    def qml(name):
        return QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', name))

    def prepare_prefs(s):
        if s.prefs_view is not None:
            return s.prefs_view
        v = s.prefs_shell()
        s.shell = s.early = None
        v.setSource(s.qml('Prefs.qml'))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('settings qml: %s', e.toString())
            v.deleteLater()
            return
        s.prefs_view = v
        v.rootObject().minimizeRequested.connect(lambda: v.setWindowState(Qt.WindowMinimized))

        def state_changed(state):
            if s.pv is not v or not isValid(v):
                return
            minimized = state == Qt.WindowMinimized
            panel = v.rootObject()
            panel.setProperty('minimized', minimized)
            s.h.pane = '' if minimized else panel.property('sec')
            if not minimized:
                s.r.setProperty('st', 'idle')
            s.held()

        v.windowStateChanged.connect(state_changed)

        def gone(visible, closing=False):
            if not visible and s.pv is v and isValid(v) and (closing or v.windowState() != Qt.WindowMinimized):
                panel = v.rootObject()
                show_test = panel.property('tryNotification')
                panel.setProperty('tryNotification', False)
                panel.setProperty('presented', False)
                s.pv = None
                s.held()
                s.h.pane = ''
                if show_test:
                    QTimer.singleShot(0, s.h.preview_notification)

        def close_settings():
            v.hide()
            gone(False, closing=True)

        v.rootObject().quit.connect(close_settings)
        v.visibleChanged.connect(gone)
        return v

    def warm_prefs(s):
        # Building Settings ahead of time takes the UI thread for a moment, so it waits for a pause in
        # mouse and keyboard input and for the island to be idle, retrying a few times before giving up.
        if s.prefs_view is not None:
            return
        if s.hv is not None:
            # The welcome window is open and moving. Settings would make it stutter.
            QTimer.singleShot(2000, s.warm_prefs)
            return
        if s.early is None:
            # Reading and compiling the page is the long part, and Qt can do that on its own thread.
            s.early = QQmlComponent(s.prefs_shell().engine(), s.qml('Prefs.qml'), QQmlComponent.Asynchronous)
        if s.early.isLoading():
            QTimer.singleShot(150, s.warm_prefs)
            return
        s.wtries = getattr(s, 'wtries', 0) + 1
        quiet = not win.on or win.idlems() > 1200
        if quiet and s.r.property('st') == 'idle' and not s.ins and not s.r.property('held'):
            s.prepare_prefs()
            QTimer.singleShot(4000, s.cook)
        elif s.wtries < 300:
            QTimer.singleShot(1000, s.warm_prefs)

    def cook(s, names=('Snip.qml', 'Ambient.qml', 'Circle.qml', 'Studio.qml', 'Crew.qml', 'Screen.qml', 'Reel.qml', 'Float.qml', 'Wall.qml', 'Line.qml')):
        """Compiles the other windows once after an update, on Qt's thread, so the first time one opens is as quick as the next."""
        if s.pot is None:
            if s.h.st.get('cooked', '') == ver or os.path.exists(s.qml('Prefs.qmlc').toLocalFile()):
                return
            s.pot = [QQmlEngine(), None, list(names)]
        eng, c, left = s.pot
        if c is not None and c.isLoading():
            QTimer.singleShot(200, s.cook)
            return
        if left:
            s.pot[1] = QQmlComponent(eng, s.qml(left.pop(0)), QQmlComponent.Asynchronous)
            QTimer.singleShot(200, s.cook)
            return
        s.pot = None
        s.h.st.put('cooked', ver)

    def fitprefs(s, scr):
        if not scr.property('dhprefs'):
            scr.setProperty('dhprefs', True)
            scr.availableGeometryChanged.connect(lambda g, x=scr: s.pv is not None and s.pv.isVisible() and s.pv.screen() is x and s.pv.setGeometry(g))

    def prefs(s):
        go, s.h.goto = str(getattr(s.h, 'goto', '') or ''), ''
        if s.pv is not None:
            if go:
                s.pv.rootObject().setProperty('sec', go)
            scr = s.v.screen() or s.q.primaryScreen()
            if s.pv.screen() is not scr or s.pv.geometry() != scr.availableGeometry():
                s.pv.setScreen(scr)
                s.pv.setGeometry(scr.availableGeometry())
            s.fitprefs(scr)
            if s.pv.windowState() == Qt.WindowMinimized:
                s.pv.showNormal()
            else:
                QMetaObject.invokeMethod(s.pv.rootObject(), 'reactivate')
            s.pv.requestActivate()
            return
        v = s.prepare_prefs()
        if v is None:
            return
        scr = s.v.screen() or s.q.primaryScreen()
        v.setScreen(scr)
        v.setGeometry(scr.availableGeometry())
        s.fitprefs(scr)
        if v.windowState() == Qt.WindowMinimized:
            v.setWindowState(Qt.WindowNoState)
            v.rootObject().setProperty('minimized', False)
        s.pv = v
        v.rootObject().setProperty('sec', go or 'general')
        v.rootObject().setProperty('presented', True)
        s.r.setProperty('st', 'idle')
        s.held()
        v.show()
        v.requestActivate()

    def held(s):
        settings_open = s.pv is not None and s.pv.windowState() != Qt.WindowMinimized
        on = settings_open or any(getattr(s, n, None) is not None for n in ('gv', 'ev', 'tv', 'rv'))
        s.r.setProperty('held', on)
        if not on:
            QTimer.singleShot(3000, lambda: s.slim(True))
            QTimer.singleShot(3500, s.rested)

    def unedit(s, v):
        if s.ev is v:
            s.ev = None
        s.held()
        bury(v)

    def pick(s):
        try:
            p = QCursor.pos()
            scr = s.q.screenAt(p) or s.q.primaryScreen()
            g = scr.geometry()
            c = QColor(scr.grabWindow(0, p.x() - g.x(), p.y() - g.y(), 1, 1).toImage().pixel(0, 0)).name()
            s.h.clip.copy(c)
            s.h.say('pick', 'dot', c.upper(), 'Copied', -1.0, c, '')
        except Exception as e:
            log.warning('color pick failed: %s', e)

    def key(s, i):
        if i == 1:
            s.call('flip')
        elif i == 2:
            s.r.setProperty('off', not s.r.property('off'))
        elif i == 3:
            s.pick()
        elif i == 4:
            s.shoot()
        elif i == 5:
            s.h.game.flip()
        elif i == 6:
            s.ambient()
        elif i == 7:
            s.shoot('ocr')
        elif i == 8:
            s.call('open', 'ask')
        elif i == 10:
            s.h.live.voicenote()
        elif i == 11:
            s.h.talk.tog()
        elif i == 12:
            s.h.prompt.tog()
        elif i == 13:
            s.call('open', 'find')
        elif i == 14:
            s.h.put('floaton', not s.h.cfg.value('floaton'))
        elif i in (15, 16, 17, 18):
            s.h.tile.key({15: 'left', 16: 'right', 17: 'up', 18: 'down'}[i])
        elif i == 19:
            if s.r.property('st') == 'open' and s.r.property('page') == 'wins':
                s.h.tile.nudge.emit()
            else:
                s.call('open', 'wins')
        elif i == 20:
            s.musiclock()
        elif i == 21 and s.h.cfg.value('wtell'):
            if s.h.talk._st == '':
                s.h.doer.clear()
                s.call('open', 'find')
            s.h.talk.order()
        elif i == 22 and s.h.cfg.value('wcircle'):
            s.shoot('circle')
        elif i == 23 and s.h.cfg.value('wsong'):
            s.h.hear.tog()

    def floats(s, k='floaton', v=None):
        """The mini player: a small window of its own that stays on top and remembers its place."""
        if k not in ('floaton', 'floatsty'):
            return
        if not s.h.cfg.value('floaton'):
            v, s.fv = getattr(s, 'fv', None), None
            if v is not None:
                bury(v)
            return
        if getattr(s, 'fv', None) is not None:
            return
        v = QQuickView()
        f = v.format()
        f.setAlphaBufferSize(8)
        v.setFormat(f)
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus)
        v.setTitle('DeskHalo mini player')
        v.setIcon(s.icon())
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.setResizeMode(QQuickView.SizeViewToRootObject)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Float.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('mini player qml: %s', e.toString())
            v.deleteLater()
            return
        s.fv = v
        at = s.h.st.get('float', {})
        p = QPoint(int(at.get('x', -99999)), int(at.get('y', -99999)))
        scr = s.q.screenAt(p + QPoint(40, 40))
        if scr is None:
            g = (s.q.primaryScreen()).availableGeometry()
            p = QPoint(g.right() - v.width(), g.bottom() - v.height())
        v.setPosition(p)
        s.ft = QTimer(v, singleShot=True, interval=350, timeout=s.floatset)
        v.xChanged.connect(lambda _: s.ft.start())
        v.yChanged.connect(lambda _: s.ft.start())
        v.widthChanged.connect(lambda _: s.ft.start())
        v.heightChanged.connect(lambda _: s.ft.start())
        v.rootObject().moved.connect(lambda: v.startSystemMove())
        v.show()
        log.info('mini player shown')

    def hang(s, p='', late=False):
        """Hangs the screenshots on a line under the island. False when this is not the moment, and the usual pop-up comes instead."""
        if not s.h.cfg.value('hangline') or s.h.game._name or s.h.prompt._on or not s.v.isVisible():
            return False
        if s.r.property('gone'):
            # Choosing a region covers the whole screen for a moment, which looks like a full-screen app until the next look.
            if s.hid and not late:
                QTimer.singleShot(700, lambda: s.hang(p, True))
                return True
            return False
        if p and getattr(s, 'lv', None) is not None and s.h.shot.hung[:1] and s.h.shot.hung[0]['p'] == os.path.normpath(p):
            return True
        rows = s.h.shot.line(p)
        if not rows:
            return False
        v = getattr(s, 'lv', None)
        if v is None:
            v = QQuickView()
            f = v.format()
            f.setAlphaBufferSize(8)
            v.setFormat(f)
            v.setColor(QColor(0, 0, 0, 0))
            v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus)
            v.setTitle('DeskHalo screenshots')
            v.setIcon(s.icon())
            for n, o in s.h.ctx().items():
                v.rootContext().setContextProperty(n, o)
            v.setResizeMode(QQuickView.SizeRootObjectToView)
            v.setSource(s.qml('Line.qml'))
            if v.status() != QQuickView.Ready:
                for e in v.errors():
                    log.error('line qml: %s', e.toString())
                v.deleteLater()
                return False
            s.lv = v
            o = v.rootObject()
            o.gone.connect(s.unhang)
            o.area.connect(s.linezone)
            o.all.connect(lambda: s.call('open', 'shot') if s.h.cfg.value('wshot') else s.h.shot.folder())
        if s.r.property('st') == 'open':
            QMetaObject.invokeMethod(s.r, 'shut')
        s.lineat(True)
        v.setMask(QRegion())
        v.show()
        QMetaObject.invokeMethod(v.rootObject(), 'hang', Q_ARG('QVariant', rows), Q_ARG('QVariant', bool(p)))
        s.v.raise_()
        return True

    def lineat(s, fresh=False):
        """Keeps the line under the island, which changes its size with what it shows."""
        v = getattr(s, 'lv', None)
        if v is None:
            return
        if fresh is not True and (s.r.property('st') == 'open' or s.r.property('gone')):
            QMetaObject.invokeMethod(v.rootObject(), 'leave')
            return
        k = float(s.r.property('k') or 1)
        w, h = s.pod.width(), s.pod.height()
        at = s.pod.mapToScene(QPointF(w / 2, 0))
        low, gap = bool(s.r.property('bot')), float(s.r.property('gap'))
        x = s.v.x() + at.x()
        y = s.v.y() + (s.v.height() - (gap + h) * k if low else gap * k)
        scr = s.v.screen() or s.q.primaryScreen()
        g = scr.geometry()
        z = max(.8, min(1.5, k))
        ww, hh = int(min(g.width(), 760 * z)), int(330 * z)
        wx = int(max(g.x(), min(g.right() + 1 - ww, x - ww / 2)))
        wy = int(max(g.y(), s.v.y() + s.v.height() + 1 - hh)) if low else int(max(g.y(), min(y, g.bottom() + 1 - hh)))
        o = v.rootObject()
        o.setProperty('k', z)
        o.setProperty('up', low)
        o.setProperty('isle', QRectF((x - w * k / 2 - wx) / z, (y - wy) / z, w * k / z, h * k / z))
        if QRect(wx, wy, ww, hh) != v.geometry():
            v.setScreen(scr)
            v.setGeometry(wx, wy, ww, hh)

    def linezone(s, parts):
        v = getattr(s, 'lv', None)
        if v is not None:
            v.setMask(s.region(parts))

    def petzone(s, parts):
        v = getattr(s, 'ptv', None)
        if v is not None:
            v.setMask(s.region(parts))

    @staticmethod
    def region(parts):
        """A window's own part from what its page says: [x, y, width, height, round]. Nothing means all of it."""
        z = QRegion()
        for x, y, w, h, *o in (parts.toVariant() if hasattr(parts, 'toVariant') else parts) or []:
            z += QRegion(QRect(int(x), int(y), int(w) + 1, int(h) + 1), QRegion.Ellipse if o and o[0] else QRegion.Rectangle)
        return z

    def unhang(s):
        v, s.lv = getattr(s, 'lv', None), None
        if v is not None:
            bury(v)

    def petout(s):
        """The pet on the desktop: a small window of its own that walks, and that you can put anywhere."""
        if not s.h.pet._out:
            v, s.ptv = getattr(s, 'ptv', None), None
            if v is not None:
                s.h.pet.spot = [v.x(), v.y()]
                bury(v)
            return
        if getattr(s, 'ptv', None) is not None:
            return
        v = QQuickView()
        f = v.format()
        f.setAlphaBufferSize(8)
        v.setFormat(f)
        v.setColor(QColor(0, 0, 0, 0))
        v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus)
        v.setTitle('DeskHalo pet')
        v.setIcon(s.icon())
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.setResizeMode(QQuickView.SizeViewToRootObject)
        v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'PetRoam.qml')))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('pet qml: %s', e.toString())
            v.deleteLater()
            s.h.pet.home()
            return
        s.ptv = v
        v.rootObject().zone.connect(s.petzone)
        s.petzone(v.rootObject().property('parts'))
        x, y = s.h.pet.spot
        if s.q.screenAt(QPoint(int(x) + v.width() // 2, int(y) + v.height() // 2)) is None or (x, y) == (-1, -1):
            g = (s.v.screen() or s.q.primaryScreen()).availableGeometry()
            x, y = g.right() - v.width() - 120, g.bottom() - v.height() + 1
        v.setPosition(int(x), int(y))
        s.petarea()
        if s.hid:
            return
        v.show()

    def petarea(s):
        """The part of the screen it may walk on."""
        v = getattr(s, 'ptv', None)
        if v is not None:
            g = (s.q.screenAt(QPoint(v.x() + v.width() // 2, v.y() + v.height() // 2)) or s.q.primaryScreen()).availableGeometry()
            v.rootObject().setProperty('area', QRectF(g.x(), g.y(), g.width(), g.height()))

    def petheld(s, x, y):
        v = getattr(s, 'ptv', None)
        if v is not None:
            v.rootObject().setProperty('carried', True)
            v.setPosition(int(x - v.width() / 2), int(y - v.height() * .62))

    def petdrop(s, x, y):
        v = getattr(s, 'ptv', None)
        if v is None:
            return
        s.petarea()
        v.rootObject().setProperty('carried', False)
        s.h.pet.spot = [v.x(), v.y()]

    def floatset(s):
        """After a move: back inside the screen, close to an edge it sits neatly at it, and the place is saved."""
        v = getattr(s, 'fv', None)
        if v is None:
            return
        if QGuiApplication.mouseButtons() & Qt.LeftButton:
            s.ft.start()
            return
        scr = s.q.screenAt(QPoint(v.x() + v.width() // 2, v.y() + v.height() // 2)) or s.q.primaryScreen()
        g, m = scr.availableGeometry(), -4
        x = max(g.left() + m, min(g.right() - v.width() - m, v.x()))
        y = max(g.top() + m, min(g.bottom() - v.height() - m, v.y()))
        x = g.left() + m if x - g.left() < 36 else g.right() - v.width() - m if g.right() - v.width() - x < 36 else x
        y = g.top() + m if y - g.top() < 36 else g.bottom() - v.height() - m if g.bottom() - v.height() - y < 36 else y
        if (x, y) != (v.x(), v.y()):
            v.setPosition(x, y)
        s.h.st.put('float', dict(x=x, y=y))

    def ambient(s):
        s.guarded = False
        QTimer.singleShot(0, s.stage)

    def musiclock(s):
        """The music screen that locks the PC. Windows itself locks as soon as a key is pressed or the mouse leaves it."""
        if getattr(s, 'av', None) is not None:
            s.guarded = True
            s.av.rootObject().setProperty('guard', True)
        else:
            s.guarded = True
            QTimer.singleShot(0, s.stage)

    def locknow(s):
        """Locks Windows first, then closes the music screen behind it."""
        if getattr(s, 'av', None) is None:
            return
        s.guarded = False
        if s.wt2 is not None:
            s.wt2.stop()
        win.lock()
        QTimer.singleShot(900, lambda: s.av is not None and s.stage())

    def sentry(s):
        v = getattr(s, 'av', None)
        if v is None or not s.guarded:
            s.wt2.stop()
            return
        me = v.isActive() or time.monotonic() - s.av0 < 1.5
        if not v.geometry().adjusted(-1, -1, 1, 1).contains(QCursor.pos()) or not me:
            s.locknow()

    def stage(s):
        v = getattr(s, 'av', None)
        if v is not None:
            s.av = None
            s.h.vol.tap(False)
            s.h.media.tight(False)
            bury(v)
            s.r.setProperty('off', s.avoff)
            s.h.media.look(bool(s.r.property('wantpos')))
            QTimer.singleShot(400, s.doze)
            log.info('ambient mode closed')
            return
        try:
            v = QQuickView()
            v.setColor(QColor('#000000'))
            v.setFlags(Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint)
            v.setTransientParent(s.v)
            v.setTitle('DeskHalo Ambient')
            v.setIcon(s.icon())
            for k, o in s.h.ctx().items():
                v.rootContext().setContextProperty(k, o)
            v.setResizeMode(QQuickView.SizeRootObjectToView)
            v.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Ambient.qml')))
            if v.status() != QQuickView.Ready:
                for e in v.errors():
                    log.error('ambient qml: %s', e.toString())
                v.deleteLater()
                return
            scr = s.v.screen() or s.q.primaryScreen()
            v.setScreen(scr)
            v.setGeometry(scr.geometry())
            s.avoff = bool(s.r.property('off'))
            s.r.setProperty('off', True)
            s.av = v
            v.showFullScreen()
            v.visibleChanged.connect(lambda on: None if on else QTimer.singleShot(0, lambda: s.av is v and s.stage()))
            v.requestActivate()
            s.av0 = time.monotonic()
            if s.guarded:
                v.rootObject().setProperty('guard', True)
                c = scr.geometry()
                if not c.contains(QCursor.pos()):
                    QCursor.setPos(c.center())
                s.wt2 = s.wt2 or QTimer(interval=80, timeout=s.sentry)
                s.wt2.start()
            log.info('ambient mode opened on %s', scr.name())
        except Exception as e:
            log.error('ambient mode failed: %s', e)

    def plugged(s):
        s.h.plugs.poke()
        s.h.vol.fresh = True

    def bail(s):
        def go():
            time.sleep(4)
            log.warning('quitting took over 4 s, closing now')
            s.dump('quit')
            flush(3)
            logging.shutdown()
            os._exit(0)
        threading.Thread(target=go, name='bail', daemon=True).start()

    def dump(s, why):
        try:
            with open(os.path.join(s.dir, 'crash.log'), 'a', encoding='utf-8') as f:
                f.write(f'--- {why} {time.strftime("%Y-%m-%d %H:%M:%S")} ---\n')
                f.flush()
                faulthandler.dump_traceback(f, all_threads=True)
        except Exception as e:
            log.debug('stack dump failed: %s', e)

    def guard(s):
        s.beat = time.monotonic()
        s.gt = QTimer(interval=1000, timeout=lambda: setattr(s, 'beat', time.monotonic()))
        s.gt.start()

        def watch():
            hung = False
            while True:
                time.sleep(2)
                late = time.monotonic() - s.beat
                if late > 6 and not hung:
                    hung = True
                    log.warning('ui thread blocked for %.0f s', late)
                    s.dump('hang')
                elif late < 2:
                    hung = False
        threading.Thread(target=watch, name='guard', daemon=True).start()

    def halt(s):
        s.h.notes.finish()
        if s.prefs_view is not None:
            s.prefs_view.hide()
            s.prefs_view.setSource(QUrl())
        if s.hwnd:
            win.unbar(s.hwnd)
        if getattr(s, 'pm', None):
            s.pm.quit()
        for n in ('pt', 'wt', 'zt', 'bt', 'ft', 'drag_timer'):
            tm = getattr(s, n, None)
            if tm is not None:
                tm.stop()
        if getattr(s, 'sh', None):
            s.sh.drop()
        if getattr(s, 'av', None) is not None:
            s.av.setSource(QUrl())
        s.v.setSource(QUrl())

    def settle(s):
        # Loaded now, so the first QR code does not wait for them.
        threading.Thread(target=lambda: __import__('segno'), name='warm', daemon=True).start()
        gc.collect()
        gc.freeze()
        s.lean()
        s.zt = QTimer(interval=15000, timeout=s.nap)
        s.zt.start()

    def nap(s):
        if s.r.property('st') == 'idle' and not s.ins:
            s.slim()
            s.lean()

    def lean(s, most=44 << 20):
        """Keeps the memory of the closed island small. Memory that is really in use comes straight back, so when that happens
        the next try waits longer."""
        now = time.monotonic()
        if not win.on or s.lent or now < s.leanat or not isValid(s.r) or s.r.property('st') != 'idle' or s.ins:
            return
        if any(getattr(s, n, None) is not None for n in ('pv', 'gv', 'ev', 'tv', 'av', 'hv', 'sv')):
            return
        was = win.pws()
        if was < most:
            s.leanfor = 30
            return
        s.lent = True

        def go():
            t = time.perf_counter()
            try:
                win.handback()
                log.debug('memory handed back in %d ms: %d MB, now %d MB', (time.perf_counter() - t) * 1000, was / 1048576, win.pws() / 1048576)
            finally:
                s.lent = False
        threading.Thread(target=go, name='lean', daemon=True).start()
        s.leanat = now + s.leanfor
        s.leanfor = min(600, s.leanfor * 2)

    def slim(s, force=False):
        """Frees what the pages left behind."""
        if not isValid(s.r) or s.r.property('st') != 'idle' or s.ins or not (force or getattr(s, 'still', False)):
            return
        if any(getattr(s, n, None) is not None for n in ('pv', 'gv', 'ev', 'tv', 'av')):
            return
        s.nn = getattr(s, 'nn', 0) + 1
        if force or s.nn % 8 == 1:
            try:
                s.v.engine().collectGarbage()
                gc.collect()
            except Exception as e:
                log.debug('idle cleanup failed: %s', e)

    def doze(s):
        try:
            s.v.engine().collectGarbage()
            gc.collect()
        except Exception as e:
            log.debug('idle cleanup failed: %s', e)
        s.lean()

    def rested(s):
        # The island just closed. Wait for its animation, then let go of what the page used.
        s.leanfor = 30
        s.leanat = 0
        QTimer.singleShot(2500, lambda: s.lean(70 << 20))

    def probe(s):
        s.last = time.perf_counter()
        s.frames = 0
        s.v.frameSwapped.connect(s.count, Qt.DirectConnection)

        def watchdog():
            # Debug only: when the UI thread freezes for over a second, log where it is stuck.
            import traceback
            ui = threading.main_thread().ident
            seen = 0.0
            while True:
                time.sleep(0.25)
                late = time.perf_counter() - s.last
                if late > 0.6 and s.last != seen:
                    seen = s.last
                    names = {t.ident: t.name for t in threading.enumerate()}
                    log.warning('ui thread late %.1f s, what every thread is doing:', late)
                    for tid, f in sys._current_frames().items():
                        if tid == threading.get_ident():
                            continue
                        st = traceback.extract_stack(f)[-(8 if tid == ui else 4):]
                        log.warning('  [%s]', names.get(tid, tid))
                        for fs in st:
                            log.warning('    %s:%d %s: %s', os.path.basename(fs.filename), fs.lineno, fs.name, (fs.line or '').strip()[:110])

        threading.Thread(target=watchdog, name='watchdog', daemon=True).start()

        def beat():
            n = time.perf_counter()
            gap = (n - s.last) * 1000
            s.last = n
            if gap > 160:
                log.warning('ui thread stalled %d ms (state %s, page %s, mini %s)', gap, s.r.property('st'), s.r.property('page'), s.r.property('mini'))

        def rate():
            s.laps = getattr(s, 'laps', 0) + 1
            if s.laps % 6 == 0:
                try:
                    import psutil
                    import threading
                    me = s.__dict__.setdefault('me', psutil.Process())
                    names = {t.native_id: t.name for t in threading.enumerate()}
                    names[threading.main_thread().native_id] = 'ui'
                    now = {t.id: t.user_time + t.system_time for t in me.threads()}
                    old = s.__dict__.get('tcpu', {})
                    s.tcpu = now
                    top = sorted(((now[i] - old.get(i, now[i]), names.get(i, f'native-{i}')) for i in now), reverse=True)[:6]
                    log.debug('thread cpu over 30 s on %d cores: %s', psutil.cpu_count() or 1, ', '.join(f'{n} {d * 1000 / 30:.1f} ms/s' for d, n in top if d > 0.01))
                    log.debug('own usage: %.1f%% cpu, %d MB private, %d MB working set', me.cpu_percent(None) / (psutil.cpu_count() or 1), me.memory_full_info().uss / 1048576, me.memory_info().rss / 1048576)
                except Exception as e:
                    log.debug('usage readout failed: %s', e)
            if s.frames:
                why = ''
                if s.frames > 15:
                    why = ' ' + ' '.join(f'{k}={s.r.property(k)}' for k in ('busy', 'lit', 'alarm', 'hov', 'inside', 'mini', 'calm', 'gaze', 'still', 'sip', 'away', 'gone', 'kb'))
                    why += f' play={s.h.media.property("play")} tst={s.r.property("tst") is not None}'
                    why += ' sigs=' + ','.join(f'{k}:{v}' for k, v in sorted(s.sigs.items(), key=lambda x: -x[1])[:8])
                    why += ' evs=' + ','.join(f'{k}:{v}' for k, v in sorted(s.evs.items(), key=lambda x: -x[1])[:8])
                log.debug('rendered %d frames in 5 s (state %s, page %s)%s', s.frames, s.r.property('st'), s.r.property('page'), why)
            s.sigs.clear()
            s.evs.clear()
            s.frames = 0

        s.sigs = {}
        try:
            from PySide6.QtCore import QMetaMethod
            for nm, o in s.h.ctx().items():
                if not isinstance(o, QObject) or nm == 'cfg':
                    continue
                mo = o.metaObject()
                for i in range(QObject.staticMetaObject.methodCount(), mo.methodCount()):
                    m = mo.method(i)
                    if m.methodType() == QMetaMethod.Signal:
                        key = f'{nm}.{bytes(m.name()).decode()}'
                        sig = getattr(o, bytes(m.name()).decode(), None)
                        if sig is not None and hasattr(sig, 'connect'):
                            sig.connect(lambda *a, k=key: s.sigs.__setitem__(k, s.sigs.get(k, 0) + 1))
            s.h.cfg.valueChanged.connect(lambda k, v: s.sigs.__setitem__('cfg.' + k, s.sigs.get('cfg.' + k, 0) + 1))
        except Exception as e:
            log.debug('signal census failed: %s', e)

        class evc(QObject):
            def eventFilter(self, o, e):
                k = int(e.type())
                s.evs[k] = s.evs.get(k, 0) + 1
                return False
        s.evs = {}
        s.evf = evc()
        s.v.installEventFilter(s.evf)
        s.bt = QTimer(interval=100, timeout=beat)
        s.bt.start()
        s.ft = QTimer(interval=5000, timeout=rate)
        s.ft.start()

    def count(s):
        s.frames += 1

    def call(s, fn, *a):
        from PySide6.QtCore import Q_ARG
        QMetaObject.invokeMethod(s.r, fn, *[Q_ARG('QVariant', x) for x in a])

    def leave(s):
        s.h.ending = True
        s.q.quit()

    def tray(s):
        s.t = None
        if s.a.notray or not QSystemTrayIcon.isSystemTrayAvailable():
            return
        s.t = QSystemTrayIcon(s.icon(), s.q)
        s.t.setToolTip('DeskHalo')
        m = s.m = QMenu()
        rows = [
            ('Open DeskHalo', lambda: s.call('open', 'home')),
            ('Start a timer', lambda: s.call('open', 'timer')),
            ('Files', lambda: s.call('open', 'shelf')),
            ('Clipboard', lambda: s.call('open', 'clip')),
            None,
            ('Play or pause', s.h.media.tog),
            ('Keep awake', lambda: s.h.act('awake')),
            ('Hide or show', lambda: s.r.setProperty('off', not s.r.property('off'))),
            None,
            ('Settings', lambda: s.call('open', 'set')),
            ('Quit', s.leave),
        ]
        for row in rows:
            if row is None:
                m.addSeparator()
                continue
            act = QAction(lang.tr(row[0]), m)
            s.h.langchg.connect(lambda a=act, t=row[0]: a.setText(lang.tr(t)))
            act.triggered.connect(lambda _=False, f=row[1]: f())
            m.addAction(act)
        s.t.setContextMenu(m)
        s.t.activated.connect(lambda why: why == QSystemTrayIcon.Trigger and s.call('flip'))
        s.t.setVisible(bool(s.h.cfg.value('tray')))

    def store(s):
        out = s.a.shot
        os.makedirs(out, exist_ok=True)
        h, r = s.h, s.r
        words = ['Streetlights hum a softer tune', 'Every window turning gold', 'We drive until the city sleeps', 'And the night is ours to hold', 'Radio low, the road is open', 'Neon fading in the rain', 'Hold the wheel and let it go', 'We will find our way again']
        rows = [(i * 3.2 + j * 25.6, w, []) for j in range(10) for i, w in enumerate(words)]
        lyr = lambda: h.media.words((h.media._title, h.media._artist), rows)
        for k in ('wask', 'wagents', 'wtime', 'wwx', 'wcal', 'wclip', 'wstats'):
            h.cfg.insert(k, True)
        ev = lambda **m: h.crew.handle(dict(island_agent=m.pop('a', 'claude'), session_id=m.pop('sid', '1'), cwd=m.pop('cwd', 'C:/dev/deskhalo'), **m), None)

        def agents():
            s.call('shut')
            ev(hook_event_name='SessionStart')
            ev(hook_event_name='UserPromptSubmit', prompt='Add a dark mode toggle to settings')
            ev(hook_event_name='PreToolUse', tool_name='Edit', tool_input=dict(file_path='C:/dev/deskhalo/ui/Settings.tsx'))
            ev(a='codex', sid='2', cwd='C:/dev/api', hook_event_name='SessionStart')
            ev(a='codex', sid='2', cwd='C:/dev/api', hook_event_name='UserPromptSubmit', prompt='Write tests for the auth routes')
            ev(a='codex', sid='2', cwd='C:/dev/api', hook_event_name='PreToolUse', tool_name='Bash', tool_input=dict(command='npm test'))
            h.crew.show()
            QTimer.singleShot(1500, lambda: (r.setProperty('tst', None), s.call('open', 'agents'), QTimer.singleShot(600, lambda: (r.setProperty('tst', None), s.call('open', 'agents')))))

        def ask():
            h.ask._chat = [dict(role='user', text='What should I pack for 3 days in Goa?', ctx=False, at=time.time()), dict(role='model', text='**Light and breezy.** Two pairs of shorts, 4 cotton tees, a linen shirt for dinners, swimwear, flip-flops and sunscreen (SPF 50). Add a light rain jacket if you go in monsoon.', src=[], live=False, at=time.time(), web=False)]
            h.ask.chg.emit()
            s.call('open', 'ask')

        steps = [
            ('01_home', lambda: (h.media.load(0), QTimer.singleShot(400, lyr), QTimer.singleShot(900, lambda: s.call('open', 'home')))),
            ('02_ambient', lambda: (s.call('shut'), lyr(), h.cfg.insert('amb', 0), s.ambient())),
            ('03_studio', lambda: (lyr(), h.cfg.insert('amb', 5))),
            ('04_ask', lambda: (s.ambient(), ask())),
            ('06_time', lambda: (s.call('shut'), h.use.demo(), s.screen())),
            ('07_cursors', lambda: (QMetaObject.invokeMethod(s.tv.rootObject(), 'shut'), s.prefs(), QTimer.singleShot(700, lambda: s.pv.rootObject().setProperty('sec', 'cursors')))),
            ('08_glow', lambda: s.pv.rootObject().setProperty('sec', 'glow')),
            ('08b_look', lambda: s.pv.rootObject().setProperty('sec', 'look')),
            ('08c_general', lambda: s.pv.rootObject().setProperty('sec', 'general')),
            ('09_wx', lambda: (QMetaObject.invokeMethod(s.pv.rootObject(), 'shut'), h.wx.fill(dict(utc_offset_seconds=19800, current=dict(temperature_2m=27.4, apparent_temperature=29.1, relative_humidity_2m=58, wind_speed_10m=11.2, weather_code=2, is_day=1, precipitation=0),
                hourly=dict(time=[int(time.time()) + 3600 * i for i in range(14)], temperature_2m=[27 - i * .4 for i in range(14)], precipitation_probability=[5, 10, 20, 45, 70, 80, 60, 30, 10, 5, 5, 0, 0, 0], weather_code=[2, 2, 3, 61, 63, 63, 61, 3, 2, 1, 0, 0, 0, 0], precipitation=[0] * 14),
                daily=dict(time=[int(time.time()) + 86400 * i for i in range(6)], weather_code=[2, 63, 3, 0, 1, 95], temperature_2m_max=[29, 26, 27, 30, 31, 28], temperature_2m_min=[17, 16, 15, 16, 18, 17], sunrise=[int(time.time())] * 6, sunset=[int(time.time()) + 40000] * 6, precipitation_probability_max=[20, 80, 30, 0, 5, 90])), time.time(), False), setattr(h.wx, '_city', 'Mumbai, MH, IN'), h.wx.chg.emit(), r.setProperty('tst', None), s.call('open', 'wx'), QTimer.singleShot(800, lambda: (r.setProperty('tst', None), s.call('open', 'wx'))))),
            ('10_stats', lambda: s.call('open', 'stats')),
            ('11_agents', agents),
            ('12_pet', lambda: (s.call('shut'), h.pet.adopt(2, 0, 'Bao'), h.pet.p.update(full=72.0, energy=80.0, joy=76.0, level=4, xp=30), h.pet.chg.emit(), s.call('open', 'pet'))),
            ('13_tasks', lambda: ([h.todo.add(x) for x in ('Pay rent today 6pm !! @home', 'Finish the deck today !!! #work @Work', 'Call mom tomorrow 6pm !high #family', 'Buy milk and bread @Errands')], s.call('open', 'todo'))),
            ('14_desk', lambda: (s.call('shut'), s.prefs(), QTimer.singleShot(700, lambda: s.pv.rootObject().setProperty('sec', 'desk')))),
            ('15_reel', lambda: (QMetaObject.invokeMethod(s.pv.rootObject(), 'shut'), h.media.load(0), lyr(), QTimer.singleShot(700, h.reel.open.emit))),
        ]

        def snap(n):
            from PySide6.QtGui import QGuiApplication
            QGuiApplication.primaryScreen().grabWindow(0).save(os.path.join(out, n + '.png'))

        only = os.environ.get('DH_ONLY', '')
        if only:
            steps = [x for x in steps if any(x[0].startswith(o) for o in only.split(','))]

        def go(i=0):
            if i >= len(steps):
                s.leave()
                return
            try:
                steps[i][1]()
            except Exception:
                log.exception('store shot %s', steps[i][0])
            QTimer.singleShot(3500, lambda: (snap(steps[i][0]), go(i + 1)))

        r.setProperty('hold', True)
        QTimer.singleShot(2500, go)

    def spill(s, top, name):
        """For checking translations: logs every text that runs out of the box it sits in."""
        def walk(it, box):
            if not it.isVisible() or it.opacity() < .05:
                return
            r = it.mapRectToScene(QRectF(0, 0, it.width(), it.height()))
            t = it.property('text')
            w = it.property('contentWidth')
            if isinstance(t, str) and t and w and box is not None:
                over = max(r.x() + w - box.right(), box.x() - r.x()) if w > r.width() - 1 else 0
                if over > 2:
                    log.info('SPILL %s %d px: %s', name, over, t[:80])
            c = it.property('color')
            if it.clip() or (it.property('radius') is not None and isinstance(c, QColor) and c.alpha() > 6 and it.width() > 20):
                box = r if box is None or not it.clip() else r.intersected(box)
            for k in it.childItems():
                walk(k, box)
        walk(top, None)

    def shots(s):
        if os.environ.get('DESKHALO_STORE'):
            return s.store()
        out = s.a.shot
        os.makedirs(out, exist_ok=True)
        h, r = s.h, s.r
        steps = [
            ('01_idle', lambda: None),
            ('02_media', lambda: h.media.load(0)),
            ('02b_pill_title', lambda: (h.put('pilltxt', 1), r.setProperty('tst', None))),
            ('02c_pill_nolyrics', lambda: (h.put('pilltxt', 0), h.put('lyrics', False))),
            ('02d_pill_cover', lambda: (h.put('pilltxt', 2), h.put('lyrics', True))),
            ('02e_pill_back', lambda: h.put('pilltxt', 0)),
            ('03_toast_track', lambda: h.track()),
            ('04_toast_vol', lambda: h.loud(0.62, False)),
            ('04b_toast_note', lambda: h.note('Discord', 'graa', 'chin up kitties its not over yet')),
            ('04c_toast_copy', lambda: h.toast.emit('clip', 'Copied', 'pip install -r requirements.txt', -1.0, '#30d158', '')),
            ('04d_toast_alarm', lambda: h.rang('25 min', '')),
            ('04e_toast_rem', lambda: h.remind('1', 'Call the bank about the card')),
            ('04h_held', lambda: (setattr(h, 'fs', True), h.say('note', 'app:WhatsApp', 'Riya', 'WhatsApp', -1.0, '#ffd60a', 'hi'), h.say('note', 'app:WhatsApp', 'Riya', 'WhatsApp', -1.0, '#ffd60a', 'call me'), h.say('note', 'app:Telegram', 'Dev', 'Telegram', -1.0, '#ffd60a', 'x'), h.say('down', 'down', 'report.pdf', 'Downloaded', -1.0, '#30d158', ''), log.info('HELD %d', len(h.held)), setattr(h, 'fs', False), h.unhold())),
            ('04j_intro', lambda: s.intro()),
            ('04i_link_peek', lambda: s.link('deskhalo://peek?title=Build%20done&text=All%20tests%20passed&icon=check&color=30d158')),
            ('04g_toast_shot', lambda: h.say('copy', 'clip', 'Screenshot copied', 'Clipboard', -1.0, '#30d158', '')),
            ('04f_toast_hw', lambda: (r.setProperty('tst', None), h.toast.emit('usb', 'SanDisk Ultra', 'Connected', -1.0, '#30d158', ''))),
            ('04k_otp', lambda: (setattr(h, 'fs', False), h.note('WhatsApp', 'WhatsApp', 'Your WhatsApp code: 482-913. Do not share this code'))),
            ('04l_note_long', lambda: (r.setProperty('tst', None), h.note('Telegram', 'Rahul Sharma', 'Bhai kal ka plan confirm hai kya? Main 6 baje tak pahunch jaunga, tu ticket le lena please, aur charger bhi le aana'))),
            ('04m_link', lambda: (r.setProperty('tst', None), h.toast.emit('link', 'Link copied', 'github.com', -1.0, '#0a84ff', 'https://github.com/consoleisrealistic\x1fOpen=open:x;QR code=qr:x'))),
            ('04n_todo', lambda: (r.setProperty('tst', None), h.task('1', 'Pay rent'))),
            ('04o_bat', lambda: (r.setProperty('tst', None), h.toast.emit('bat', 'Battery low', '12%', -1.0, '#ff453a', ''))),
            ('04p_caps', lambda: (r.setProperty('tst', None), h.toast.emit('caps', 'Caps Lock', 'On', -1.0, '#30d158', ''))),
            ('04q_flown', lambda: (r.setProperty('tst', None), h.flown('up', '6E2341', 'New Delhi'))),
            ('04r_lost', lambda: (r.setProperty('tst', None), h.unsaid('Haan bhai main kal subah 9 baje tak pahunch jaunga, tum ready rehna aur gaadi ka intezaam kar lena'))),
            ('05a_twin', lambda: (r.setProperty('tst', None), r.setProperty('hold', False), h.media.load(0), h.tmr.go(1500))),
            ('05a2_wait', lambda: r.setProperty('tst', None)),
            ('05b_call', lambda: (h.tmr.stop(), setattr(h.calls, '_on', True), setattr(h.calls, '_app', 'Discord'), setattr(h.calls, '_tint', '#5865f2'), setattr(h.calls, 't0', time.time() - 754), h.calls.chg.emit())),
            ('05c_call_card', lambda: r.setProperty('inside', True)),
            ('05d_call_muted', lambda: h.calls.mute()),
            ('05e_call_end', lambda: (r.setProperty('inside', False), h.calls.end(), h.media.take(None, None))),
            ('05f_talk', lambda: (setattr(h.talk, 't0', time.time() - 8), setattr(h.talk, '_lv', [.1, .3, .6, .9, .5, .2, .4, .8, 1, .7, .3, .2, .5, .6]), h.talk.set('on'), h.talk.lvl.emit())),
            ('05g_talk_busy', lambda: h.talk.set('busy')),
            ('05h_flight', lambda: (h.talk.set(''), setattr(h.fly, 'rows', demofly()), h.fly.chg.emit())),
            ('05i_flight_twin', lambda: h.tmr.go(1500)),
            ('05j_flights', lambda: (r.setProperty('hold', True), h.tmr.stop(), s.r.setProperty('livetab', 'fly'), s.call('open', 'live'))),
            ('05k_flights_none', lambda: (setattr(h.fly, 'rows', []), setattr(h.fly, '_err', 'No route found for that flight number'), h.fly.chg.emit())),
            ('05l_script', lambda: s.call('open', 'prompt')),
            ('05m_prompt', lambda: (h.put('pwait', False), h.prompt.go())),
            ('05n_prompt2', lambda: None),
            ('05o_prompt_end', lambda: (h.prompt.end(), h.put('pwait', True))),
            ('05p_dock_note', lambda: (r.setProperty('hold', False), h.put('dock', True), h.note('WhatsApp', 'Mom', 'Dinner at 8'))),
            ('05q_dock_twin', lambda: (r.setProperty('tst', None), h.media.load(0), h.tmr.go(90))),
            ('05r_dock_off', lambda: (h.put('dock', False), h.tmr.stop(), r.setProperty('hold', True))),
            ('05_timer', lambda: (r.setProperty('tst', None), h.tmr.go(1500))),
            ('06_home', lambda: s.call('open', 'home')),
            ('06a_home_play', lambda: (h.media.load(0), s.call('open', 'home'))),
            ('06d_shelf_none', lambda: s.call('open', 'shelf')),
            ('06e_apps_none', lambda: (setattr(h.apps, 'all', []), h.apps.chg.emit(), s.call('open', 'apps'))),
            ('06f_shots', lambda: s.call('open', 'shot')),
            ('06g_shots_two', lambda: (setattr(h.shot, '_recent', [dict(p=f'/tmp/sh{i}.png', u=f'file:///tmp/sh{i}.png') for i in range(3)]), h.shot.chg.emit())),
            ('06b_home_idle', lambda: (h.media.take(None, None), h.rem.add('Send invoice', time.time() + 5400, ''), h.rem.add('Call the bank', time.time() + 90000, ''), s.call('open', 'home'))),
            ('06c_all', lambda: (h.put("tabgrid", True), s.call("open", "all"))),
            ('07_timer', lambda: s.call('open', 'timer')),
            ('08_clip', lambda: ([h.clip._items.insert(0, dict(t=t, p=i == 2)) for i, t in enumerate(['https://github.com/shandilyaswagat/dynamic_ledge', 'pip install -r requirements.txt', 'meeting moved to 4:30, bring the charger'])], h.clip.sort(), s.call('open', 'clip'))),
            ('09_shelf', lambda: (h.shelf._items.extend([h.shelf.make(p) for p in ('/tmp/report.pdf', '/tmp/cover.png', '/tmp/projects', '/tmp/build.zip')]), h.shelf.chg.emit(), s.call('open', 'shelf'))),
            ('09_newyear_count', lambda: (r.setProperty('hold', False), r.setProperty('st', 'idle'), setattr(h.newyear, '_st', 'count'), setattr(h.newyear, '_year', 2027), setattr(h.newyear, '_left', 7), h.newyear.chg.emit())),
            ('09_newyear_card', lambda: (setattr(h.newyear, '_st', 'card'), h.newyear.chg.emit())),
            ('09_newyear_done', lambda: (setattr(h.newyear, '_st', ''), h.newyear.chg.emit())),
            ('10_notes', lambda: (h.notes.set('ship the island\n- test on two monitors\n- record a demo'), h.notes.chg.emit(), s.call('open', 'notes'))),
            ('11_stats', lambda: s.call('open', 'stats')),
            ('11b_stats_scroll', lambda: s.r.setProperty('dbg', 330)),
            ('12_cal', lambda: s.call('open', 'cal')),
            ('12b_cal_hol', lambda: h.put('holcc', 'IN')),
            ('12c_agents_lim', lambda: (h.crew.limit('claude', {'five_hour': {'used_percentage': 78, 'resets_at': int(time.time() + 4380)}, 'seven_day': {'used_percentage': 31, 'resets_at': int(time.time() + 300000)}}), h.crew.limit('codex', {'primary': {'used_percent': 22.0, 'window_minutes': 300, 'resets_at': time.time() + 9000}, 'secondary': {'used_percent': 93.0, 'window_minutes': 10080, 'resets_at': time.time() + 200000}}), r.setProperty('tst', None), s.call('open', 'agents'))),
            ('12c_ctl', lambda: s.call('open', 'ctl')),
            ('12d_apps', lambda: (setattr(h.apps, 'all', [h.apps.make(p) for p in ('/a/Chrome.lnk', '/a/Discord.lnk', '/a/Spotify.lnk', '/a/Visual Studio Code.lnk', '/a/Telegram.lnk', '/a/Steam.lnk', '/a/Notepad.lnk', '/a/Terminal.lnk')]), setattr(h.apps, '_pins', h.apps.all[:3]), h.apps.chg.emit(), s.call('open', 'apps'))),
            ('12e_rem', lambda: (h.rem.add('Call the bank about the card', time.time() + 3600, ''), h.rem.add('Stand up and stretch', time.time() + 86400, 'day'), s.call('open', 'rem'))),
            ('12b_feed', lambda: (h.note('Spotify', 'Now on tour', 'Tickets near you this weekend'), s.call('open', 'feed'))),
            ('13_set', lambda: s.prefs()),
            ('13b_set_look', lambda: s.pv.rootObject().setProperty('sec', 'look')),
            ('13c_set_widgets', lambda: s.pv.rootObject().setProperty('sec', 'widgets')),
            ('13d_set_alerts', lambda: s.pv.rootObject().setProperty('sec', 'alerts')),
            ('13j_glow', lambda: (h.cfg.insert('ledc', 1), s.pv.rootObject().setProperty('sec', 'glow'))),
            ('13e_set_game', lambda: (setattr(h.game, 'rows', [dict(k='c:/riot games/valorant/valorant.exe', n='VALORANT', m=1, p=2), dict(k='c:/steam/steamapps/common/cs2/cs2.exe', n='cs2', m=-1, p=-1)]), h.game.show(), s.pv.rootObject().setProperty('sec', 'game'))),
            ('13f_game_tiny', lambda: (s.call('shut'), h.game.flip())),
            ('13g_game_dash', lambda: (r.setProperty('hold', True), s.call('open', 'game'))),
            ('13h_game_off', lambda: (s.call('shut'), h.game.flip())),
            ('13k_connect', lambda: (r.setProperty('hold', True), s.prefs(), s.pv.rootObject().setProperty('sec', 'link'))),
            ('13l_wx', lambda: (h.wx.fill(dict(utc_offset_seconds=19800, current=dict(temperature_2m=27.4, apparent_temperature=29.1, relative_humidity_2m=58, wind_speed_10m=11.2, weather_code=2, is_day=1, precipitation=0),
                hourly=dict(time=[int(time.time()) + 3600 * i for i in range(14)], temperature_2m=[27 - i * .4 for i in range(14)], precipitation_probability=[5, 10, 20, 45, 70, 80, 60, 30, 10, 5, 5, 0, 0, 0], weather_code=[2, 2, 3, 61, 63, 63, 61, 3, 2, 1, 0, 0, 0, 0], precipitation=[0] * 14),
                daily=dict(time=[int(time.time()) + 86400 * i for i in range(6)], weather_code=[2, 63, 3, 0, 1, 95], temperature_2m_max=[29, 26, 27, 30, 31, 28], temperature_2m_min=[17, 16, 15, 16, 18, 17], sunrise=[int(time.time())] * 6, sunset=[int(time.time()) + 40000] * 6, precipitation_probability_max=[20, 80, 30, 0, 5, 90])), time.time(), False), setattr(h.wx, '_city', 'New Delhi, DL, IN'), h.wx.chg.emit(), s.call('open', 'wx'))),
            ('13n_meet', lambda: (setattr(h.meet, '_linked', True), setattr(h.meet, 'rows', [dict(id='a', t='Sprint review', s=time.time() + 240, e=time.time() + 3600, url='https://meet.google.com/abc-defg-hij', plat='gmeet', who='Priya', n=6), dict(id='b', t='Vendor call', s=time.time() + 7200, e=time.time() + 9000, url='https://zoom.us/j/123', plat='zoom', who='alex@example.com', n=3), dict(id='c', t='Dentist', s=time.time() + 90000, e=time.time() + 93000, url='', plat='', who='', n=0)]), h.meet.show(), h.meet.chg.emit(), s.call('open', 'meet'))),
            ('13o_meet_toast', lambda: (s.call('shut'), h.call('a', 'Sprint review', 'Google Meet · starts 14:30'))),
            ('13p_idle_pill', lambda: (r.setProperty('tst', None), h.tmr.stop(), h.media.take(None, None), r.setProperty('eye', QPointF(700, 300)))),
            ('13q_hud', lambda: (h.mon.take(None, ['RTX 4060', 71.0, 68.0, 5.2, 8.0]), h.mon.frames(144, 6.9), h.game.flip())),
            ('13r_hud_off', lambda: h.game.flip()),
            ('14_dock', lambda: (h.cfg.insert('dock', True), s.call('shut'))),
            ('15_dock_home', lambda: (r.setProperty('hold', True), s.call('open', 'home'))),
            ('20_wx', lambda: (r.setProperty('hold', True), s.call('open', 'wx'))),
            ('24_clip2', lambda: ([h.clip._items.insert(0, dict(t=t, p=False, a=time.time() - i * 900)) for i, t in enumerate(['#F4A259', 'Linen tote — natural, 38 × 42 cm, $24', 'https://deskhalo.online/download'])], h.clip.sort(), s.call('open', 'clip'))),
            ('25_timer', lambda: (r.setProperty('hold', True), h.live.focuson(25, 'rain'), s.call('open', 'timer'))),
            ('26_conv', lambda: (h.conv.add(['/tmp/cover.png', '/tmp/cover2.jpg']), s.call('open', 'conv'))),
            ('27_note', lambda: (s.call('shut'), r.setProperty('tst', None), h.note('WhatsApp', 'Mom', 'Dinner at 8, dont be late'))),
            ('28_live', lambda: (r.setProperty('hold', True), setattr(h.live, '_scores', [
                dict(id='c:1', sp='cricket', lg='IPL', a='MI', b='CSK', an='Mumbai Indians', bn='Chennai Super Kings', sa='186/4', sb='142/6', st='in', d='CSK need 45 runs in 22 balls', sum='', t='', la='', lb=''),
                dict(id='s:1', sp='soccer', lg='EPL', a='ARS', b='MCI', an='Arsenal', bn='Manchester City', sa='2', sb='1', st='in', d="78'", sum='', t='', la='', lb=''),
                dict(id='s:2', sp='soccer', lg='LALIGA', a='RMA', b='BAR', an='Real Madrid', bn='Barcelona', sa='', sb='', st='pre', d='', sum='', t='2026-12-02T20:00Z', la='', lb=''),
                dict(id='c:2', sp='cricket', lg='TEST', a='IND', b='AUS', an='India', bn='Australia', sa='412', sb='233/5', st='post', d='India won by 7 wickets', sum='', t='', la='', lb='')]),
                setattr(h.live, '_ticks', [dict(s='BTC-USD', n='BTC', p=1, c=2.41, ps='$97,412', pts=[90,92,91,95,94,97,96,99,101,100,104], pc=95),
                dict(s='^NSEI', n='NSEI', p=1, c=-0.62, ps='24,318', pts=[100,99,101,98,97,98,96,95,96,94], pc=99), dict(s='TCS.NS', n='TCS', p=1, c=0.88, ps='₹4,102', pts=[50,51,50,52,53,52,54,55], pc=51)]),
                setattr(h.live, '_cds', [dict(n='Goa trip', t=time.time() + 86400 * 12), dict(n='Exams', t=time.time() + 86400 * 40), dict(n='Mom birthday', t=time.time() + 3600 * 30)]),
                h.live.every(), s.call('open', 'live'))),
            ('33_notch_flared', lambda: (r.setProperty('hold', False), h.cfg.insert('dock', True), h.cfg.insert('nstyle', 1), h.cfg.insert('led', 2), h.cfg.insert('ledm', 6), s.call('shut'))),
            ('34_notch_open', lambda: (h.cfg.insert('ledm', 7), s.call('open', 'home'))),
            ('35_notch_round', lambda: (h.cfg.insert('nstyle', 3), h.cfg.insert('ledm', 8), s.call('shut'))),
            ('36_pill_outline', lambda: (h.cfg.insert('dock', False), h.cfg.insert('led', 0), h.cfg.insert('pstyle', 1), s.call('shut'))),
            ('37_pill_float', lambda: (h.cfg.insert('pstyle', 2), s.call('shut'))),
            ('38_pill_squircle', lambda: (h.cfg.insert('pstyle', 3), s.call('open', 'home'))),
            ('39_count', lambda: (r.setProperty('hold', True), setattr(h.live, '_cds', [dict(n='Goa trip', t=time.time() + 86400 * 12 + 5000), dict(n='Semester exams', t=time.time() + 86400 * 40), dict(n='Mom birthday', t=time.time() + 3600 * 30)]), h.live.every(), s.call('open', 'timer'))),
            ('40_markets', lambda: (setattr(h.live, '_tickbad', ['XYZQ']), h.live.every(), s.call('open', 'live'))),
            ('41_phone_pin', lambda: (h.link.setProperty('live', True) if False else None, setattr(h.link, '_live', True), setattr(h.link, '_pincode', '482159'), setattr(h.link, '_pinend', time.time() + 170), h.link.chg.emit(), r.setProperty('hold', True), s.call('open', 'phone'))),
            ('99_smoke', lambda: smoke()),
            ('42_sum', lambda: (r.setProperty('hold', True), setattr(h.ask, '_out', dict(kind='sum', text='- **Battery life** improves about 20% thanks to the new chip\n- Ships in March at the same price\n- Camera gains a 5x zoom and better low light\n- Older models get the software update too', busy=False, err='', src='', title='theverge.com/phone-review')), setattr(h.ask, '_keyok', True), h.ask.setProperty('mode', 'sum'), s.call('open', 'ask'))),
            ('43_write', lambda: (setattr(h.ask, '_out', dict(kind='write', text="Hi Priya, thanks for the update. I'll review the draft today and send my notes by Friday morning.", busy=False, err='', src='', title='professional')), h.cfg.insert('wtone', 'professional'), h.ask.setProperty('mode', 'write'), h.ask.chg.emit())),
            ('44_stats', lambda: (setattr(h.mon, '_sens', dict(cput=58.5, cpuw=23.4, ssdt=41, wsig=82, wrate=866)), setattr(h.mon, '_gpu', ['RTX 4060 Laptop GPU', 37.0, 64.0, 3.1, 8.0, 48.0, 42.0]), h.mon.deepd.emit(), s.call('open', 'stats'))),
            ('45_convdone', lambda: (h.conv.add(['/tmp/cover2.jpg']), s.call('open', 'conv'), QTimer.singleShot(400, lambda: (setattr(h.conv, '_res', dict(n=3, fail=0, before='4.2 MB', after='680 KB', pct=84, path='/tmp/x.jpg', folder='DeskHalo Converted', fmt='JPG', name='x.jpg', at=time.time())), h.conv.chg.emit())))),
            ('46_tasks', lambda: (r.setProperty('hold', True), [h.todo.add(x) for x in ['Pay rent friday 6pm !! @home', 'Finish the deck for Monday !!! #work', 'Call mom tomorrow', 'Buy milk today', 'Book dentist next week !']], h.todo.sub(h.todo.items[1]['id'], 'Outline'), h.todo.sub(h.todo.items[1]['id'], 'Charts'), h.todo.subtog(h.todo.items[1]['id'], 0), h.todo.tog(h.todo.items[3]['id']), s.call('open', 'todo'))),
            ('47_rem', lambda: (h.rem.add('Call the bank about the card', time.time() + 3600, ''), h.rem.add('Stand up and stretch', time.time() + 600, 'day'), h.rem.add('Send invoice', time.time() - 900, ''), s.call('open', 'rem'))),
            ('48_water', lambda: (h.water.add(250), h.water.add(350), s.call('open', 'water'))),
            ('49_speed', lambda: (setattr(h.spd, '_down', 212.4), setattr(h.spd, '_up', 48.2), setattr(h.spd, '_ping', 18), setattr(h.spd, '_jit', 2.1), setattr(h.spd, '_state', 'done'), setattr(h.spd, '_where', 'Mumbai · Jio'), setattr(h.spd, '_hist', [dict(down=x, up=30, ping=20, jit=2, at=0, where='') for x in (120, 180, 95, 210, 160, 212.4)]), h.spd.chg.emit(), s.call('open', 'speed'))),
            ('50_apps', lambda: s.call('open', 'apps')),
            *[(f'8d{i:03d}_{k}{n}', lambda k=k, n=n: s.dsk(k, n)) for i, (k, n) in enumerate((k, n) for k, c in looks for n in range(c))],
            ('8d29_p_wx0', lambda: s.dsk('p:wx')),
            ('8d30_p_game0', lambda: s.dsk('p:game')),
            ('8d31_p_ctl0', lambda: s.dsk('p:ctl')),
            ('7h0_hello', lambda: s.hello()),
            ('7h1_hello_ok', lambda: s.hv.rootObject().setProperty('ok', True)),
            ('7h2_hello_eula', lambda: s.hv.rootObject().findChild(QObject, 'rd').setProperty('open', True) if s.hv.rootObject().findChild(QObject, 'rd') else None),
            ('7h3_hello_welcome', lambda: s.hv.rootObject().go(1)),
            ('7h4_hello_open', lambda: s.hv.rootObject().go(2)),
            ('7h5_hello_opened', lambda: s.hv.rootObject().setProperty('isopen', True)),
            ('7h6_hello_yours', lambda: s.hv.rootObject().go(3)),
            ('7h7_hello_done', lambda: s.hv.rootObject().go(4)),
            ('8t_full', lambda: (h.use.demo(), s.screen())),
            ('8t_full2', lambda: None),
            ('50e_home', lambda: (r.setProperty('tst', None), s.call('open', 'home'))),
            ('50a_time', lambda: (h.use.demo(), s.call('open', 'time'))),
            ('50b_cal', lambda: s.call('open', 'cal')),
            ('50c_feed', lambda: (h.note('Spotify', 'Now on tour', 'Tickets near you this weekend'), h.note('WhatsApp', 'Asha', 'Running 10 min late, start without me'), s.call('open', 'feed'))),
            ('50d_wx', lambda: s.call('open', 'wx')),
            ('51_ctl', lambda: (setattr(h, '_mix', [dict(n='Spotify', k='spotify', v=.8, m=False, act=True), dict(n='Chrome', k='chrome', v=.45, m=False, act=True), dict(n='Discord', k='discord', v=.6, m=True, act=False), dict(n='Valorant', k='valorant', v=1.0, m=False, act=True), dict(n='System sounds', k='system sounds', v=.3, m=False, act=False)]), h.mixchg.emit(), s.call('open', 'ctl'))),
            ('51d_pick', lambda: (s.call('open', 'ctl'), QTimer.singleShot(300, lambda: s.v.rootObject().findChild(QObject, 'ctlr').setProperty('pk', 'out') if s.v.rootObject().findChild(QObject, 'ctlr') else None))),
            ('51c_ctl3', lambda: (setattr(h, '_mix', [dict(n='Spotify', k='spotify', v=.8, m=False, act=True), dict(n='Chrome', k='chrome', v=.45, m=False, act=False), dict(n='Discord', k='discord', v=.6, m=True, act=False)]), h.mixchg.emit(), s.call('open', 'ctl'))),
            ('51b_ctl0', lambda: (setattr(h, '_mix', []), h.mixchg.emit(), s.call('open', 'ctl'))),
            ('52_game', lambda: s.call('open', 'game')),
            ('53_shot', lambda: s.call('open', 'shot')),
            ('54a_limits', lambda: (h.crew.limit('claude', {'five_hour': {'used_percentage': 78, 'resets_at': int(time.time() + 4380)}, 'seven_day': {'used_percentage': 31, 'resets_at': int(time.time() + 300000)}}), h.crew.limit('codex', {'primary': {'used_percent': 22.0, 'window_minutes': 300, 'resets_at': time.time() + 9000}, 'secondary': {'used_percent': 93.0, 'window_minutes': 10080, 'resets_at': time.time() + 200000}}))),
            ('54_agents', lambda: s.call('open', 'agents')),
            ('54b_limits_idle', lambda: (h.put('idlecustom', True), h.put('idlecenter', 'limits'), s.call('shut'))),
            ('54c_limits_idle_back', lambda: (h.put('idlecustom', False), h.put('idlecenter', 'clock'))),
            ('90_set_look', lambda: (s.call('shut'), s.prefs(), QTimer.singleShot(500, lambda: s.pv.rootObject().setProperty('sec', 'look')))),
            ('90b_set_notch', lambda: s.h.put('dock', True)),
            ('90c_set_pill', lambda: (s.h.put('dock', False), s.h.put('pstyle', 4))),
            ('90d_set_desk', lambda: (s.dsk('clock'), s.h.dk.add('p:wx'), s.h.dk.add('media'), s.pv.rootObject().setProperty('sec', 'desk'))),
            ('90l_set_hold', lambda: s.pv.rootObject().setProperty('sec', 'alerts')),
            ('90l2_set_hold', lambda: (lambda f, k: f.setProperty('contentY', max(0, k.mapToItem(f.property('contentItem'), 0, 0).y() - 160)))(s.pv.rootObject().findChild(QObject, 'setsfl'), s.pv.rootObject().findChild(QObject, 'holdPick'))),
            ('90m_set_links', lambda: s.pv.rootObject().setProperty('sec', 'general')),
            ('90m2_set_links', lambda: (lambda f, k: f.setProperty('contentY', max(0, k.mapToItem(f.property('contentItem'), 0, 0).y() - 120)))(s.pv.rootObject().findChild(QObject, 'setsfl'), s.pv.rootObject().findChild(QObject, 'linksOpt'))),
            ('90n_set_hol', lambda: s.pv.rootObject().setProperty('sec', 'widgets')),
            ('90n2_set_hol', lambda: (lambda f, k: f.setProperty('contentY', max(0, k.mapToItem(f.property('contentItem'), 0, 0).y() - 200)))(s.pv.rootObject().findChild(QObject, 'setsfl'), s.pv.rootObject().findChild(QObject, 'holField'))),
            ('90o_set_lim', lambda: s.pv.rootObject().setProperty('sec', 'agents')),
            ('90o2_set_lim', lambda: (lambda f, k: f.setProperty('contentY', max(0, k.mapToItem(f.property('contentItem'), 0, 0).y() - 100)))(s.pv.rootObject().findChild(QObject, 'setsfl'), s.pv.rootObject().findChild(QObject, 'limOpt'))),
            ('90k_set_pill_pick', lambda: s.pv.rootObject().setProperty('sec', 'widgets')),
            ('90k2_set_pill_pick', lambda: (lambda f, k: f.setProperty('contentY', max(0, k.mapToItem(f.property('contentItem'), 0, 0).y() - 160)))(s.pv.rootObject().findChild(QObject, 'setsfl'), s.pv.rootObject().findChild(QObject, 'pillPick'))),
            ('90f_set_look', lambda: s.pv.rootObject().setProperty('sec', 'look')),
            ('90g_set_look_end', lambda: s.pv.rootObject().findChild(QObject, 'setsfl').setProperty('contentY', max(0, s.pv.rootObject().findChild(QObject, 'setsfl').property('contentHeight') - s.pv.rootObject().findChild(QObject, 'setsfl').property('height'))) if s.pv.rootObject().findChild(QObject, 'setsfl') else None),
            ('90e_set_desk_end', lambda: s.pv.rootObject().findChild(QObject, 'setsfl').setProperty('contentY', max(0, s.pv.rootObject().findChild(QObject, 'setsfl').property('contentHeight') - s.pv.rootObject().findChild(QObject, 'setsfl').property('height'))) if s.pv.rootObject().findChild(QObject, 'setsfl') else None),
            ('90p_set_voice', lambda: (h.snips.put_('', ';addr', '221B Baker Street, London'), h.snips.put_('', 'brb', 'be right back'), s.pv.rootObject().setProperty('sec', 'voice'))),
            ('90q_set_voice2', lambda: s.pv.rootObject().findChild(QObject, 'setsfl').setProperty('contentY', 400)),
            ('90r_set_shortcuts', lambda: s.pv.rootObject().setProperty('sec', 'shortcuts')),
            ('91_set_glow', lambda: s.pv.rootObject().setProperty('sec', 'glow')),
            ('92_set_general', lambda: s.pv.rootObject().setProperty('sec', 'general')),
            ('93_set_widgets', lambda: s.pv.rootObject().setProperty('sec', 'widgets')),
            ('21_phone', lambda: (r.setProperty('hold', True), s.call('open', 'phone'))),
            ('22_shelf2', lambda: (h.shelf._items.extend([h.shelf.make(p) for p in ('/tmp/a.py', '/tmp/notes.txt', '/tmp/song.mp3', '/tmp/clip.mp4')]), h.shelf.chg.emit(), s.call('open', 'shelf'))),
            ('23_notes2', lambda: (h.notes.put(h.notes.make(), 'Launch checklist', '<p>Final copy review</p><p>Screenshots ready</p>'), h.notes.put(h.notes.make(), 'Call with Asha', '<p>Thursday 4 pm</p>'), s.call('open', 'notes'))),
            ('16_glass_bottom', lambda: (h.cfg.insert('dock', False), h.cfg.insert('theme', 3), h.cfg.insert('bottom', True), s.place())),
        ]

        def demofly():
            D, B, N = dict(c='DEL', city='New Delhi', la=28.57, lo=77.1), dict(c='BOM', city='Mumbai', la=19.09, lo=72.87), dict(c='JFK', city='New York', la=40.64, lo=-73.78)
            t = time.time()
            return [dict(no='6E2341', icao='IGO2341', iata='6E2341', line='IndiGo', a=D, b=B, st='air', la=0, lo=0, alt=35000, gs=452, left=612, full=1138, pct=.46, eta=t + 4300, seen=t, at=t, told=False, sure=True, end=0),
                    dict(no='AI101', icao='AIC101', iata='AI101', line='Air India', a=D, b=N, st='wait', la=0, lo=0, alt=0, gs=0, left=11750, full=11750, pct=0.0, eta=0, seen=0, at=0, told=False, sure=True, end=0)]

        def smoke():
            import traceback
            L = h.live
            calls = [lambda: L.focuson(25, 'rain'), L.pomotog, L.pomotog, L.pomoskip, L.pomoskip, L.pomoreset, L.focusoff,
                     lambda: L.addcd('Test', time.time() + 999), lambda: L.delcd('Test'), L.tickpoke, lambda: L.tickrm('BTC'), lambda: L.pinscore('x'), lambda: L.pinscore('x'),
                     h.tmr.lap, lambda: h.link.newpin(), lambda: h.link.trypin('0000'), lambda: h.conv.add([]), h.conv.clear, lambda: h.conv.set('fmt', 'png'),
                     lambda: h.note('Chrome', 'Hi', 'Body'), lambda: h.ask.refresh() if hasattr(h.ask, 'refresh') else None, h.capscheck, lambda: h.mon.fpsrun(0)]
            for i, c in enumerate(calls):
                try:
                    c()
                except Exception:
                    log.error('SMOKE %d failed\n%s', i, traceback.format_exc())
            log.info('SMOKE done')

        def snap(n):
            view = (s.hv if n.startswith('7h') and s.hv is not None else list(s.h.dk.vs.values())[-1] if n.startswith('8d') and s.h.dk.vs else s.tv if n.startswith('8t') and s.tv is not None else s.pv if s.pv is not None else s.v)
            img = view.grabWindow()
            if os.environ.get('DESKHALO_SPILL'):
                s.spill(view.contentItem(), n)
            bg = QImage(img.size(), QImage.Format_RGB32)
            p = QPainter(bg)
            g = QLinearGradient(0, 0, bg.width(), bg.height())
            g.setColorAt(0, QColor('#3a6df0'))
            g.setColorAt(1, QColor('#e9a7c8'))
            p.fillRect(bg.rect(), g)
            p.drawImage(0, 0, img)
            p.end()
            bg.save(os.path.join(out, n + '.png'))

        only = os.environ.get('DH_ONLY', '')
        if only:
            steps = [x for x in steps if any(x[0].startswith(o) for o in only.split(','))]

        def go(i=0):
            if i >= len(steps):
                s.leave()
                return
            # Settings holds the island closed, so it goes away before a step that is not about Settings.
            if s.pv is not None and not steps[i][0].startswith('9') and steps[i][0].split('_')[0] not in ('13', '13b', '13c', '13d', '13e', '13j', '13k', '08', '08b', '08c'):
                s.pv.rootObject().quit.emit()
            steps[i][1]()
            QTimer.singleShot(1500, lambda: (snap(steps[i][0]), go(i + 1)))

        r.setProperty('hold', True)
        QTimer.singleShot(600, go)

    def pipe(s):
        return 'DeskHalo-' + ''.join(c for c in (os.environ.get('USERNAME') or os.environ.get('USER') or 'me') if c.isalnum())

    def forward(s, url):
        from PySide6.QtNetwork import QLocalSocket
        k = QLocalSocket()
        k.connectToServer(s.pipe())
        if not k.waitForConnected(1500):
            return False
        k.write((url[:4000] + '\n').encode('utf-8'))
        k.waitForBytesWritten(1500)
        k.disconnectFromServer()
        return True

    def listen(s):
        from PySide6.QtNetwork import QLocalServer
        QLocalServer.removeServer(s.pipe())
        s.ls = QLocalServer()
        s.ls.setSocketOptions(QLocalServer.UserAccessOption)
        s.ls.newConnection.connect(s.accept)
        if not s.ls.listen(s.pipe()):
            log.warning('link listener failed: %s', s.ls.errorString())

    def accept(s):
        while s.ls.hasPendingConnections():
            c = s.ls.nextPendingConnection()
            buf = []

            def read(c=c, buf=buf, end=False):
                if buf and buf[0] is None:
                    return
                buf.append(bytes(c.readAll()))
                data = b''.join(buf)
                if b'\n' in data or len(data) >= 16384 or (end and data):
                    buf[:] = [None]
                    s.link(data.split(b'\n')[0][:16384].decode('utf-8', 'replace'))
                    if not end:
                        c.disconnectFromServer()
            c.readyRead.connect(read)
            c.disconnected.connect(lambda c=c, buf=buf: read(c, buf, True))
            c.disconnected.connect(c.deleteLater)

    def link(s, url):
        from urllib.parse import urlsplit, parse_qs, unquote
        url = str(url or '').strip()[:4096]
        if not url.lower().startswith('deskhalo:'):
            return
        u = urlsplit(url)
        path = [unquote(x) for x in (u.netloc + u.path).split('/') if x]
        what = (path[0] if path else 'show').lower()
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        log.info('link: %s', what)
        if what == 'show':
            QMetaObject.invokeMethod(s.r, 'open', Q_ARG('QVariant', ''))
            return
        if not s.h.cfg.value('links'):
            log.info('links are off in Settings')
            return
        if what == 'peek':
            text = q.get('text', '').strip()[:300]
            title = q.get('title', '').strip()[:80]
            if not text and not title:
                return
            icon = q.get('icon', 'bell').lower()
            icon = icon if icon in linkicons else 'bell'
            col = q.get('color', '#0a84ff')
            col = col if re.fullmatch(r'#?[0-9a-fA-F]{6}', col) else '#0a84ff'
            col = col if col.startswith('#') else '#' + col
            frm = re.sub(r'[^\w .:/@-]', '', q.get('from', '')).strip()[:30]
            s.h.say('link', icon, title or text, 'Link' + (' · ' + frm if frm else ''), -1.0, col, text if title else '')
        elif what == 'open':
            page = (path[1] if len(path) > 1 else '').lower()
            page = dict(weather='wx', calendar='cal', tasks='todo', reminders='rem', notifications='feed', clipboard='clip', system='stats', screentime='time',
                        controls='ctl', timers='timer', screenshot='shot', converter='conv', music='home').get(page, page)
            pages = s.r.property('ph')
            pages = pages.toVariant() if hasattr(pages, 'toVariant') else pages
            if page and isinstance(pages, dict) and (page in pages or page in ('rem', 'todo', 'water')) and page != 'set':
                QMetaObject.invokeMethod(s.r, 'open', Q_ARG('QVariant', page))
        elif what == 'timer':
            try:
                sec = float(q.get('min', 0)) * 60 + float(q.get('sec', 0)) if q else float((path[1] if len(path) > 1 else '0').rstrip('m')) * 60
            except ValueError:
                return
            if 0 < sec <= 86400:
                s.h.tmr.go(sec)
        elif what == 'settings':
            if time.monotonic() - getattr(s, 'lastset', -99.0) < 10:
                return
            s.lastset = time.monotonic()
            sec = (path[1] if len(path) > 1 else '').lower()
            s.h.goto = sec if re.fullmatch(r'[a-z]{2,16}', sec or '') else ''
            s.prefs()

    def intro(s):
        h = time.localtime().tm_hour
        hi = 'Good morning' if 5 <= h < 12 else 'Good afternoon' if 12 <= h < 17 else 'Good evening' if 17 <= h < 22 else 'Hello, night owl'
        s.h.toast.emit('intro', hi, '', -1.0, '#ffb36b', 'DeskHalo is ready')

    def run(s):
        if not s.one and not s.a.shot:
            log.info('already running, passing on %s', s.a.link or 'show')
            s.forward(getattr(s.a, 'link', None) or 'deskhalo://show')
            return 0
        if not s.build():
            return 1
        s.place()
        s.v.show()
        s.hwnd = int(s.v.winId()) if win.on else 0
        if s.hwnd:
            win.ex(s.hwnd, win.exnoact | win.extool, True)
            win.dark(s.hwnd)
            win.top(s.hwnd)
        s.h.start()
        s.h.dk.start()
        s.tray()
        if not s.a.shot:
            s.listen()
            if win.on:
                win.protocol(bool(s.h.cfg.value('links')))
            if getattr(s.a, 'link', None):
                QTimer.singleShot(1500, lambda: s.link(s.a.link))
        if not s.h.cfg.value('hello') and not s.a.shot:
            QTimer.singleShot(900, s.hello)
        elif s.h.cfg.value('intro') and not s.a.shot and not getattr(s.a, 'link', None):
            QTimer.singleShot(1100, s.intro)
        s.w = wire()
        s.w.key.connect(s.key)
        s.w.dev.connect(s.plugged)
        s.w.bound.connect(s.h.bound)
        if win.on:
            s.pm = win.pump(s.w.key.emit, s.w.dev.emit, s.w.bound.emit)
            s.pm.start()
            s.h.pm = s.pm
        s.h.prt()
        s.h.bind(bool(s.h.cfg.value('hotkey')))
        s.wt = QTimer(interval=1500, timeout=s.watch)
        s.wt.start()
        s.pt = QTimer(interval=180, timeout=s.poll)
        s.pt.start()
        s.dodging()
        QTimer.singleShot(2500, s.warm_prefs)
        s.h.cfg.valueChanged.connect(s.floats)
        QTimer.singleShot(1800, s.floats)
        QTimer.singleShot(12000, s.settle)
        if s.a.debug:
            s.probe()
        po = os.environ.get('DESKHALO_PERF_OPEN', '')
        if po:
            QTimer.singleShot(15000, lambda: (s.r.setProperty('hold', True), s.call('open', po)))
        if s.a.demo and not s.a.shot:
            QTimer.singleShot(800, lambda: s.h.media.load(0))
        if s.a.shot:
            s.shots()
        if getattr(s.a, 'selftest', False):
            QTimer.singleShot(6000, s.selftest)
        s.h.up.leave.connect(s.leave)
        s.q.commitDataRequest.connect(lambda *_: setattr(s.h, 'ending', True))
        s.q.commitDataRequest.connect(s.h.lockpic.leave)
        s.q.aboutToQuit.connect(s.bail)
        s.q.aboutToQuit.connect(s.halt)
        s.q.aboutToQuit.connect(s.h.dk.stop)
        s.q.aboutToQuit.connect(s.h.stop)
        s.guard()
        log.info('island up, data in %s', s.dir)
        return s.q.exec()
