"""Music and the lock screen: a picture of the song for the lock screen of Windows, and a music screen that locks the PC when touched.

Windows lets no app draw or animate on its real lock screen. It can only be given a picture, so the moving view runs before it."""
import os
import time
import logging
import threading

from PySide6.QtCore import QObject, Signal, QTimer, Qt, QRectF
from PySide6.QtGui import QImage, QPainter, QColor, QFont, QLinearGradient, QPainterPath, QGuiApplication

from . import win, wrt, lockback
from .base import prop

log = logging.getLogger('island.lockpic')


def soft(img, w, h):
    """A picture filled over w x h and blurred until only its colours are left."""
    im = img.scaled(w, h, Qt.KeepAspectRatioByExpanding, Qt.SmoothTransformation)
    im = im.copy((im.width() - w) // 2, (im.height() - h) // 2, w, h)
    for n in (24, 40):
        im = im.scaled(n, max(1, n * h // w), Qt.IgnoreAspectRatio, Qt.SmoothTransformation).scaled(w // 4, h // 4, Qt.IgnoreAspectRatio, Qt.SmoothTransformation)
    return im.scaled(w, h, Qt.IgnoreAspectRatio, Qt.SmoothTransformation)


def paint(cover, title, artist, w, h):
    """The song as a wallpaper. The middle is used: Windows puts the clock above it and its own media box below."""
    out = QImage(w, h, QImage.Format_RGB32)
    out.fill(QColor('#0b0b0d'))
    p = QPainter(out)
    p.setRenderHints(QPainter.Antialiasing | QPainter.SmoothPixmapTransform | QPainter.TextAntialiasing)
    if not cover.isNull():
        p.drawImage(0, 0, soft(cover, w, h))
    g = QLinearGradient(0, 0, 0, h)
    for at, a in ((0, 120), (.35, 70), (1, 170)):
        g.setColorAt(at, QColor(0, 0, 0, a))
    p.fillRect(0, 0, w, h, g)
    s = min(h * .34, w * .4)
    r = QRectF((w - s) / 2, h * .315, s, s)
    for k in range(14, 0, -1):
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(0, 0, 0, 9))
        q = r.adjusted(-k * s * .012, -k * s * .006, k * s * .012, k * s * .018)
        p.drawRoundedRect(q, s * .08, s * .08)
    if not cover.isNull():
        path = QPainterPath()
        path.addRoundedRect(r, s * .07, s * .07)
        p.save()
        p.setClipPath(path)
        m = min(cover.width(), cover.height())
        p.drawImage(r, cover, QRectF((cover.width() - m) / 2, (cover.height() - m) / 2, m, m))
        p.restore()
    f = QFont('Segoe UI Variable Display')
    f.setFamilies(['Segoe UI Variable Display', 'Segoe UI', 'DejaVu Sans'])
    for text, y, px, wt, a in ((title, .682, .034, QFont.Bold, 255), (artist, .728, .022, QFont.Medium, 190)):
        f.setPixelSize(int(h * px))
        f.setWeight(wt)
        p.setFont(f)
        p.setPen(QColor(255, 255, 255, a))
        t = p.fontMetrics().elidedText(text, Qt.ElideRight, int(w * .6))
        p.drawText(QRectF(w * .2, h * y - h * px * .7, w * .6, h * px * 1.6), Qt.AlignCenter, t)
    p.end()
    return out


class lockpic(QObject):
    chg = Signal()
    show = Signal()
    later = Signal(object)

    state = prop(str, 'state', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._state = ''
        s.old, s.pic, s.flag = (os.path.join(h.st.d, x) for x in (lockback.own, 'lock-song.jpg', lockback.flag))
        s.eyes, s.shut, s.up = False, 0.0, os.path.exists(s.flag)
        s.key, s.quiet, s.job = None, 0.0, None
        s.shown = lambda: False
        s.later.connect(lambda f: f())
        s.soon = QTimer(s, singleShot=True, interval=3500, timeout=s.put)
        s.tm = QTimer(s, interval=5000, timeout=s.tick)
        h.media.chg.connect(s.moved)
        h.media.hdd.connect(s.moved)
        h.cfg.valueChanged.connect(lambda k, v: s.turn() if k == 'lockart' else s.pace() if k == 'lockidle' else None)

    def start(s):
        s.pace()
        # Before 1.7.0 only the settings said that a song was on the lock screen.
        if s.h.st.get('lockpic', {}).get('on'):
            s.h.st.put('lockpic', dict(on=False))
            s.up = True
            s.work(s.raise_)
        # After a power cut the picture of an old song may still be there.
        if s.mark() and not s.h.media._play:
            QTimer.singleShot(6000, lambda: None if s.h.media._play and s.on() else s.undo())
        elif s.on():
            s.moved()

    def on(s):
        return bool(s.h.cfg.value('lockart'))

    def mark(s):
        return s.up

    def raise_(s):
        with open(s.flag, 'w') as f:
            f.write('A song is on the lock screen\n')
        s.up = True

    def pace(s):
        if s.on() or int(s.h.cfg.value('lockidle') or 0):
            s.tm.start()
        else:
            s.tm.stop()

    def turn(s):
        s.pace()
        s.key = None
        if s.on():
            s.moved()
        else:
            s.undo()

    def moved(s):
        if s.on() and s.h.media._play and time.monotonic() > s.shut:
            s.quiet = 0.0
            s.soon.start()

    def tick(s):
        m = s.h.media
        if s.on() and s.mark() and not m._play:
            s.quiet = s.quiet or time.monotonic()
            if time.monotonic() - s.quiet > 15:
                s.undo()
        n = int(s.h.cfg.value('lockidle') or 0)
        if n and m._play and m._title and win.on and not s.shown() and not s.h.game._name and win.idlems() > n * 60000 and not (win.fore() or {}).get('full'):
            s.show.emit()

    def work(s, fn):
        """One change at a time, away from the page."""
        old = s.job

        def go():
            if old is not None:
                old.join(20)
            try:
                fn()
                s.later.emit(lambda: s.tell('ok'))
            except Exception as e:
                log.warning('lock screen picture: %s', e)
                s.later.emit(lambda: s.tell('no'))
        s.job = threading.Thread(target=go, name='lockpic', daemon=True)
        s.job.start()

    def tell(s, v):
        if v != s._state:
            s._state = v
            s.chg.emit()

    def put(s):
        m = s.h.media
        if not s.on() or not m._play or not m._title or s.demo:
            return
        f, spare = m.hdfile if m._hd and m.hdfile else m.file, m.file
        key = (m._title, m._artist, f)
        if key == s.key:
            return
        s.key = key
        scr = QGuiApplication.primaryScreen()
        r = scr.devicePixelRatio()
        w, h = int(scr.geometry().width() * r), int(scr.geometry().height() * r)
        t, a = m._title, m._artist

        def go():
            if not s.mark():
                wrt.lockget(s.old + '.tmp')
                os.replace(s.old + '.tmp', s.old)
            im = QImage(f or '')
            if not paint(im if not im.isNull() else QImage(spare or ''), t, a, w, h).save(s.pic, 'jpg', 93):
                raise OSError('the picture was not written')
            if time.monotonic() < s.shut:
                return
            s.raise_()
            if not s.eyes:
                try:
                    lockback.watch(s.h.st.d)
                    s.eyes = True
                except OSError as e:
                    log.warning('nobody watches over the lock screen picture: %s', e)
            wrt.lockset(s.pic)
            log.info('lock screen picture updated')
        s.work(go)

    def undo(s):
        busy = s.job is not None and s.job.is_alive()
        if s.demo or not (s.mark() or busy):
            return
        s.key = None

        def go():
            if not s.mark():
                return
            lockback.back(s.h.st.d)
            s.up = False
            log.info('lock screen picture put back')
        s.work(go)

    def stop(s):
        """DeskHalo closes: the own picture of the person comes back first."""
        s.tm.stop()
        s.leave()

    def leave(s, *_):
        """Also when Windows signs out or shuts down. Should that be called off, songs come back after a minute."""
        s.soon.stop()
        s.shut = time.monotonic() + 60
        s.undo()
        if s.job:
            s.job.join(3)
