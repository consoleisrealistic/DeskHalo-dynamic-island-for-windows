"""A short vertical video of a few lyric lines, for stories and reels. Made on the PC, with the part of the song recorded while it plays here."""
import os
import re
import time
import array
import ctypes
import queue
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot, QStandardPaths, QUrl, QTimer
from PySide6.QtGui import QImage

from . import win
from .base import prop
from .lang import tr

log = logging.getLogger('island.reel')
wide, high, fps, longest = 1080, 1920, 30, 20.0
hz = 48000


def stereo(raw, ch, bits, rate):
    """Any shared-mode format to 48 kHz stereo with 16 bits."""
    if (ch, bits, rate) == (2, 16, hz):
        return raw
    a = array.array('f' if bits == 32 else 'h', raw)
    if bits == 32:
        a = array.array('h', [int(max(-1.0, min(1.0, x)) * 32767) for x in a])
    two = []
    for c in (a[::ch], a[1::ch] if ch > 1 else a[::ch]):
        if rate != hz and len(c):
            k, m = rate / hz, len(c) - 1
            c = array.array('h', [int(c[i] + (c[min(m, i + 1)] - c[i]) * (x - i)) for x in (q * k for q in range(int(len(c) * hz / rate))) for i in (min(m, int(x)),)])
        two.append(c)
    out = array.array('h', bytes(4 * len(two[0])))
    out[::2], out[1::2] = two
    return out.tobytes()


def cut(parts, fmt, t0, dur):
    """The sound from t0 on, `dur` seconds of it. Parts are placed by their time, so silence that Windows leaves out stays silent."""
    n = int(dur * hz)
    out, at = bytearray(n * 4), None
    for when, raw in parts:
        i = round((when - t0) * hz)
        if at is not None and abs(i - at) < hz // 30:
            i = at
        b = stereo(raw, *fmt)
        at = i + len(b) // 4
        a, e = max(0, i), min(n, at)
        if e > a:
            out[a * 4:e * 4] = b[(a - i) * 4:(e - i) * 4]
    a = array.array('h', bytes(out))
    top = max(max(a), -min(a)) / 32768 if a else 0.0
    if top < .004:
        return b''
    # A song at low volume is made louder, and both ends fade like the picture.
    g = max(1.0, min(5.0, .85 / top))
    if g > 1:
        a = array.array('h', [int(x * g) for x in a])
    for k, back in ((int(.12 * hz), False), (int(.5 * hz), True)):
        k = min(k, n)
        for q in range(k):
            i = n - 1 - q if back else q
            a[i * 2], a[i * 2 + 1] = a[i * 2] * q // k, a[i * 2 + 1] * q // k
    return a.tobytes()


class tape:
    """Records what this PC plays until stop() is called."""
    def __init__(s):
        s.on, s.parts, s.fmt, s.err, s.ready = True, [], (2, 16, hz), '', threading.Event()
        s.th = threading.Thread(target=s.run, name='reeltape', daemon=True)
        s.th.start()

    def run(s):
        from .hear import speaker
        ole, sp = ctypes.WinDLL('ole32'), None
        ole.CoInitializeEx(None, 0)
        try:
            sp = speaker(ch=2, hz=hz, secs=2)
            s.fmt = sp.fmt
            s.ready.set()
            while s.on:
                time.sleep(.03)
                s.parts += sp.parts()
        except Exception as e:
            s.err = str(e) or 'no sound device'
            log.warning('recording the song failed: %s', e)
        finally:
            if sp is not None:
                sp.close()
            ole.CoUninitialize()
            s.ready.set()

    def stop(s):
        s.on = False


class reel(QObject):
    chg = Signal()
    open = Signal()
    back = Signal(object)
    go = Signal()
    taken = Signal()

    st = prop(str, 'st', chg)
    msg = prop(str, 'msg', chg)
    path = prop(str, 'path', chg)
    part = prop(float, 'part', chg)
    hush = prop(str, 'hush', chg)
    loud = prop(bool, 'loud', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._st, s._msg, s._path, s._part = '', '', '', 0.0
        s.q, s.gen, s.n, s.left, s.wait = None, 0, 0, 0, False
        s._hush, s._loud, s.snd, s.tp, s.job = '', False, b'', None, {}
        s.eye = QTimer(s, interval=60, timeout=s.watch)
        s.back.connect(lambda f: f())

    def stop(s):
        s.halt()
        s.gen += 1
        if s.q is not None:
            s.q.put(None)

    def target(s, name):
        n = re.sub(r'[\\/:*?"<>|\x00-\x1f]+', ' ', name).strip(' .')[:60] or 'Lyrics'
        d = os.path.join(QStandardPaths.writableLocation(QStandardPaths.MoviesLocation) or os.path.expanduser('~'), 'DeskHalo')
        os.makedirs(d, exist_ok=True)
        p, i = os.path.join(d, f'{n}.mp4'), 2
        while os.path.exists(p):
            p, i = os.path.join(d, f'{n} ({i}).mp4'), i + 1
        return p

    def maker(s, p, snd):
        from .mp4 import writer
        if snd:
            try:
                return writer(p, wide, high, fps, sound=snd)
            except OSError as e:
                log.warning('no sound in the video: %s', e)
                m = tr('Windows could not save the sound')
                s.back.emit(lambda: s.quiet(m))
        return writer(p, wide, high, fps)

    def quiet(s, why):
        s._hush, s._loud = why, False
        s.chg.emit()

    @Slot(float, float)
    def record(s, at, dur):
        """Plays the part of the song that starts at `at` once and keeps its sound. taken() follows, with or without sound."""
        m = s.h.media
        if s._st in ('rec', 'make', 'end'):
            return
        s.gen += 1
        s._st, s._msg, s._hush, s._part, s._path, s.snd = 'rec', '', '', 0.0, '', b''
        s.job = dict(at=at, dur=dur, song=(m._title, m._artist), play=m._play, t=time.monotonic(), sk=0.0, marks=[])
        s.tp = s.taper()
        s.chg.emit()
        s.eye.start()

    taper = tape

    def watch(s):
        m, j, now = s.h.media, s.job, time.monotonic()
        if not s.tp.ready.is_set():
            if now - j['t'] > 6:
                s.done(tr('The sound of this PC could not be recorded'))
            return
        if s.tp.err:
            return s.done(tr('The sound of this PC could not be recorded'))
        if not j['sk']:
            # A little earlier, so the player has settled when the part begins.
            j['sk'], j['cut'] = now, time.perf_counter() + .1
            m.seek(max(0.0, j['at'] - 1.6) / max(1.0, m._dur))
            if not m._play:
                m.tog()
            return
        if (m._title, m._artist) != j['song'] or not m._has:
            return s.done(tr('The song changed while it was recorded'))
        pos, gone = m.now(), now - j['sk']
        if m._play and not m.sought and gone > .3:
            j['marks'].append(pos - time.perf_counter())
        p = max(0.0, min(1.0, (pos - j['at']) / j['dur']))
        if abs(p - s._part) > .004:
            s._part = p
            s.chg.emit()
        if gone > 3.5 and not j['at'] - 4 < pos < j['at'] + j['dur'] + 3 or gone > j['dur'] + 9:
            return s.done(tr('This player does not let DeskHalo jump to the part'))
        if pos > j['at'] + j['dur'] + .4 and j['marks']:
            s.done('')

    def halt(s):
        """Ends a recording and leaves the player as it was."""
        s.eye.stop()
        tp, s.tp = s.tp, None
        if tp is not None:
            tp.stop()
            if s.job['sk'] and not s.job['play'] and s.h.media._play:
                s.h.media.tog()
        return tp

    def done(s, why):
        g, j, tp = s.gen, s.job, s.halt()
        if why:
            return s.ripe(g, b'', why)

        def go():
            b, w = b'', ''
            try:
                tp.th.join(2)
                # The clock of the player against the clock of the sound; the middle value leaves out stray reports.
                ms = sorted(j['marks'])
                b = cut([x for x in tp.parts if x[0] > j['cut']], tp.fmt, j['at'] - ms[len(ms) // 2], j['dur'])
                w = '' if b else tr('No sound was heard while the song played')
            except Exception as e:
                log.warning('cutting the sound failed: %s', e)
                w = tr('The sound of this PC could not be recorded')
            s.back.emit(lambda: s.ripe(g, b, w))
        threading.Thread(target=go, name='reelcut', daemon=True).start()

    def ripe(s, g, b, why):
        if g != s.gen or s._st != 'rec':
            return
        s.snd, s._hush = b, why
        s.chg.emit()
        s.taken.emit()

    @Slot(int, str)
    def begin(s, frames, name):
        """Gets ready for `frames` pictures, which then come in through frame()."""
        if s._st in ('make', 'end') or frames <= 0:
            return
        s.gen += 1
        s.n, s.left, s.wait = frames, frames, False
        s.q = queue.Queue()
        snd, s.snd = s.snd, b''
        s._loud = bool(snd)
        if s._st != 'rec':
            s._hush = ''
        s._st, s._msg, s._part, s._path = 'make', '', 0.0, ''
        s.chg.emit()
        threading.Thread(target=s.write, args=(s.gen, s.q, name, snd), name='reel', daemon=True).start()

    @Slot('QVariant', result=bool)
    def frame(s, img):
        """One picture. False: wait for go before the next one."""
        if s._st != 'make':
            return False
        img = QImage(img).convertToFormat(QImage.Format_RGB32)
        if img.isNull():
            s.bad(s.gen, 'empty picture')
            return False
        if (img.width(), img.height()) != (wide, high):
            img = img.scaled(wide, high)
        s.q.put(bytes(img.constBits())[:wide * high * 4])
        s.left -= 1
        s._part = 1 - s.left / s.n
        if s.left <= 0:
            s.q.put(None)
            s._st = 'end'
        s.chg.emit()
        if s.left > 0 and s.q.qsize() > 3:
            s.wait = True
            return False
        return s.left > 0

    def write(s, g, q, name, snd):
        w, p, n = None, '', 0
        try:
            p = s.target(name)
            w = s.maker(p + '.tmp.mp4', snd)
            while True:
                b = q.get()
                if b is None or g != s.gen:
                    break
                w.frame(b)
                n += 1
                if s.wait and q.qsize() < 2:
                    s.wait = False
                    s.back.emit(s.go.emit)
            if g != s.gen or n < s.n:
                raise InterruptedError
            x, w = w, None
            x.end()
            os.replace(p + '.tmp.mp4', p)
            s.back.emit(lambda: s.saved(g, p))
        except InterruptedError:
            s.clean(w, p)
        except Exception as e:
            log.warning('video failed after %d pictures: %s', n, e)
            s.clean(w, p)
            m = str(e)
            s.back.emit(lambda: s.bad(g, m))

    def clean(s, w, p):
        try:
            if w is not None:
                w.close()
            if p and os.path.exists(p + '.tmp.mp4'):
                os.remove(p + '.tmp.mp4')
        except OSError as e:
            log.debug('half a video stays: %s', e)

    def bad(s, g, why):
        if g != s.gen:
            return
        s.gen += 1
        s._st = 'bad'
        # These codes mean that Windows has no H.264 encoder, as on the N editions.
        s._msg = tr('Windows has no video encoder here. Windows N needs the Media Feature Pack from Settings') if any(c in why for c in ('C00D5212', 'C00D36B4', '80040154', 'mfplat', 'mfreadwrite')) else tr('The video could not be saved') + ' · ' + why[:80]
        s.chg.emit()

    def saved(s, g, p):
        if g != s.gen:
            return
        s._st, s._path = 'ok', p
        log.info('lyric video saved, %d pictures', s.n)
        s.chg.emit()

    @Slot()
    def cancel(s):
        if s._st == 'rec':
            s.gen += 1
            s.halt()
        if s._st in ('make', 'end'):
            s.gen += 1
            s.q.put(None)
        s._st, s._msg = '', ''
        s.chg.emit()

    @Slot()
    def fresh(s):
        if s._st in ('ok', 'bad'):
            s._st = ''
            s.chg.emit()

    @Slot()
    def show(s):
        if s._path:
            win.reveal(s._path)

    @Slot()
    def play(s):
        if s._path:
            win.run(s._path)

    @Slot(result=bool)
    def copy(s):
        """The file itself goes to the clipboard, to paste into a chat."""
        if not s._path:
            return False
        from PySide6.QtCore import QMimeData
        from PySide6.QtGui import QGuiApplication
        m = QMimeData()
        m.setUrls([QUrl.fromLocalFile(s._path)])
        QGuiApplication.clipboard().setMimeData(m)
        return True
