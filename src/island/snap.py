import os
import time
import logging

from PySide6.QtCore import QObject, Signal, Slot, QUrl
from PySide6.QtGui import QImage, QGuiApplication
from PySide6.QtQuick import QQuickImageProvider
from PySide6.QtQml import QQmlImageProviderBase

from . import win
from .base import shelf, prop, later

log = logging.getLogger('island.snap')
pics = ('.png', '.jpg', '.jpeg', '.webp', '.bmp')
store = {}


class feed(QQuickImageProvider):
    def __init__(s):
        super().__init__(QQmlImageProviderBase.ImageType.Image)

    def requestImage(s, i, size, want):
        img = store.get(i.split('?')[0])
        if img is None:
            img = QImage(1, 1, QImage.Format_ARGB32)
            img.fill(0)
        if size is not None:
            size.setWidth(img.width())
            size.setHeight(img.height())
        if want is not None and want.isValid() and want.width() > 0 and want.height() > 0 and (want.width() < img.width() or want.height() < img.height()):
            from PySide6.QtCore import Qt
            return img.scaled(want, Qt.KeepAspectRatio, Qt.SmoothTransformation)
        return img


class snap(QObject):
    chg = Signal()
    loaded = Signal()
    want = Signal(str, int)
    edit = Signal()
    saved = Signal(str, bool)
    wrote = Signal(bool, bool)

    dir = prop(str, 'dir', chg)
    recent = prop('QVariantList', 'recent', chg)
    src = prop(str, 'src', loaded)
    full = prop(str, 'full', loaded)
    iw = prop(int, 'iw', loaded)
    ih = prop(int, 'ih', loaded)
    when = prop(float, 'when', loaded)
    app = prop(str, 'app', loaded)

    def __init__(s, cfg):
        super().__init__()
        s.cfg = cfg
        s._dir = ''
        s._recent = []
        # Taken since the start, newest first. Pictures Windows took are in here too.
        s.hung = []
        s._src = s._full = s._app = ''
        s._iw = s._ih = 0
        s._when = 0.0
        s.n = 0
        s.quiet = None
        s.home, s.turn = None, 0
        s.where()

    def start(s):
        s.scan()

    def where(s):
        d = str(s.cfg.value('shotdir') or '').strip()
        if not d:
            root = os.path.join(os.path.expanduser('~'), 'Pictures')
            # An older version used another name. Which one is there gets checked once, in the background.
            if s.home is None:
                s.home = os.path.join(root, 'DeskHalo Screenshots')
                later(lambda: shelf('Pictures', 'Screenshots'), s.found, 'shotdir')
            d = s.home
        if d != s._dir:
            s._dir = d
            s.chg.emit()
        return d

    def found(s, d):
        if d and d != s.home:
            s.home = d
            s.where()
            s.scan()

    def hid(s):
        return set(x for x in str(s.cfg.value('shothide') or '').split('|') if x)

    @Slot(str)
    def hide(s, p):
        h = [x for x in str(s.cfg.value('shothide') or '').split('|') if x]
        if p not in h:
            h.append(p)
        s.cfg.insert('shothide', '|'.join(h[-300:]))
        s.cfg.valueChanged.emit('shothide', s.cfg.value('shothide'))
        s.scan()

    @Slot()
    def unhide(s):
        s.cfg.insert('shothide', '')
        s.cfg.valueChanged.emit('shothide', '')
        s.scan()

    @Slot(str)
    def trash(s, p):
        if not p or (os.path.dirname(os.path.normpath(p)).lower() != os.path.normpath(s.where()).lower() and p not in [x['p'] for x in s.hung]):
            return

        def done(ok):
            if not ok:
                log.warning('could not move %s to the Recycle Bin', p)
            else:
                log.info('screenshot moved to the Recycle Bin: %s', p)
                s.hung = [x for x in s.hung if x['p'] != p]
            s.scan()
        later(lambda: win.on and os.path.isfile(p) and win.recycle(p), done, 'recycle')

    def kind(s):
        return ('png', 'jpg', 'webp', 'bmp')[max(0, min(3, int(s.cfg.value('shotfmt') or 0)))]

    @Slot(result=str)
    def ext(s):
        return s.kind()

    def write(s, img, p):
        from PySide6.QtCore import Qt
        k = float(s.cfg.value('shotscale') or 1.0)
        if 0 < k < 1:
            img = img.scaled(max(1, round(img.width() * k)), max(1, round(img.height() * k)), Qt.KeepAspectRatio, Qt.SmoothTransformation)
        x = os.path.splitext(p)[1].lower().lstrip('.')
        x = 'jpg' if x == 'jpeg' else x if x in ('png', 'jpg', 'webp', 'bmp') else 'png'
        if x in ('jpg', 'bmp'):
            img = img.convertToFormat(QImage.Format_RGB32)
        q = int(s.cfg.value('shotq') or 92) if x in ('jpg', 'webp') else -1
        if x == 'png' and s.cfg.value('shotsmall'):
            q = 0
        return img.save(p, x.upper(), q)

    @Slot(QImage, str, bool, bool)
    def keep(s, img, p, copy, auto):
        """Saves the edited picture. wrote says how it went. With auto a name that is taken gets a number."""
        if img.isNull() or not p:
            s.wrote.emit(False, copy)
            return

        def go():
            os.makedirs(os.path.dirname(p), exist_ok=True)
            q, k, (base, ext) = p, 2, os.path.splitext(p)
            while auto and os.path.exists(q):
                q = f'{base} ({k}){ext}'
                k += 1
            return q if s.write(img, q) else ''

        def done(q):
            if not q:
                log.warning('could not save screenshot to %s', p)
            else:
                log.info('screenshot saved %s (%dx%d)', q, img.width(), img.height())
                if copy:
                    s.clip(img)
                s.saved.emit(q, copy)
                s.scan()
            s.wrote.emit(bool(q), copy)
        later(go, done, 'shotsave')

    def clip(s, img):
        if s.quiet:
            s.quiet()
        QGuiApplication.clipboard().setImage(img)

    @Slot(QImage)
    def copy(s, img):
        s.clip(img)
        s.saved.emit('', True)

    @Slot()
    def scan(s):
        d, hd = s.where(), s.hid()
        s.turn += 1
        turn = s.turn

        def go():
            with os.scandir(d) as it:
                fs = [(x.stat().st_mtime, x.path) for x in it if x.name.lower().endswith(pics) and x.path not in hd]
            return [dict(p=p, u=QUrl.fromLocalFile(p).toString(), n=os.path.basename(p)) for _, p in sorted(fs, reverse=True)[:12]]

        def done(r):
            if turn == s.turn and (r or []) != s._recent:
                s._recent = r or []
                s.chg.emit()
        later(go, done, 'shotlist')

    def hold(s, img, app=''):
        s.n += 1
        store['cur'] = img
        s._src = f'image://snap/cur?{s.n}'
        s._iw, s._ih = img.width(), img.height()
        s._when = time.time()
        s._app = app
        s.loaded.emit()

    def line(s, p=''):
        """The pictures for the line, newest first."""
        if p:
            p = os.path.normpath(p)
            s.hung = [dict(p=p, u=QUrl.fromLocalFile(p).toString(), n=os.path.basename(p))] + [x for x in s.hung if x['p'] != p][:11]
        have = [x['p'] for x in s.hung]
        return (s.hung + [x for x in s._recent if x['p'] not in have])[:18]

    @Slot(str)
    def lost(s, p):
        s.hung = [x for x in s.hung if x['p'] != p]

    @Slot(str)
    def lift(s, p):
        """Puts a saved picture on the clipboard."""
        later(lambda: QImage(p).convertToFormat(QImage.Format_ARGB32_Premultiplied), lambda i: i is not None and not i.isNull() and s.clip(i), 'shotcopy')

    def freeze(s, img):
        s.n += 1
        store['full'] = img
        s._full = f'image://snap/full?{s.n}'
        s.loaded.emit()

    @Slot(str, int)
    def take(s, mode, delay):
        s.want.emit(mode, max(0, int(delay)))

    @Slot()
    def choose(s):
        from PySide6.QtWidgets import QFileDialog
        d = QFileDialog.getExistingDirectory(None, 'Save screenshots to', s.where())
        if d:
            s.cfg.insert('shotdir', os.path.normpath(d))
            s.cfg.valueChanged.emit('shotdir', os.path.normpath(d))
            s.scan()

    @Slot()
    def reset(s):
        s.cfg.insert('shotdir', '')
        s.cfg.valueChanged.emit('shotdir', '')
        s.scan()

    @Slot()
    def folder(s):
        d = s.where()
        later(lambda: os.makedirs(d, exist_ok=True), lambda _: win.run(d), 'shotdir')

    @Slot(str)
    def reopen(s, p):
        def done(img):
            if img is None or img.isNull():
                log.warning('could not open %s', p)
                return
            s.hold(img, os.path.splitext(os.path.basename(p))[0])
            s.edit.emit()
        later(lambda: QImage(p).convertToFormat(QImage.Format_ARGB32_Premultiplied), done, 'shotopen')

    @Slot(str, result=str)
    def target(s, ext):
        d = s.where()
        lt = time.localtime(s._when or time.time())
        nm = int(s.cfg.value('shotname') or 0)
        pre = ''.join(c for c in str(s.cfg.value('shotpre') or '').strip() if c not in '<>:"/\\|?*')[:40]
        app = ''.join(c for c in (s._app or '') if c not in '<>:"/\\|?*').strip()[:40]
        if nm == 1 and app:
            base = time.strftime(f'{app} %Y-%m-%d %H.%M.%S', lt)
        elif nm == 2:
            base = time.strftime(f'{pre or "Shot"} %Y%m%d-%H%M%S', lt)
        elif nm == 3:
            base = (pre or 'Screenshot') + ' ' + str(int(s.cfg.value('shotnum') or 1))
            s.cfg.insert('shotnum', int(s.cfg.value('shotnum') or 1) + 1)
            s.cfg.valueChanged.emit('shotnum', s.cfg.value('shotnum'))
        else:
            base = time.strftime('Screenshot %Y-%m-%d at %H.%M.%S', lt)
        return os.path.join(d, f'{base}.{ext}')

    @Slot(str, result=str)
    def ask(s, ext):
        from PySide6.QtWidgets import QFileDialog
        fl = {'png': 'PNG image (*.png)', 'jpg': 'JPEG image (*.jpg)', 'webp': 'WebP image (*.webp)', 'bmp': 'Bitmap (*.bmp)'}
        order = [ext] + [x for x in fl if x != ext]
        p, _ = QFileDialog.getSaveFileName(None, 'Save screenshot', s.target(ext), ';;'.join(fl[x] for x in order if x in fl))
        return p or ''

    @Slot(str)
    def show(s, p):
        win.reveal(p)
