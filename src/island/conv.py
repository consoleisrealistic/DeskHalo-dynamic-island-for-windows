import os
import time
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot, Property, QTimer, QUrl, QBuffer, QByteArray, QIODevice, Qt, QSizeF, QRectF, QMarginsF
from PySide6.QtGui import QImage, QImageReader, QPainter, QPdfWriter, QPageSize, QPageLayout, QColor

from . import base

log = logging.getLogger('island.conv')
exts = ('.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif', '.ico', '.tif', '.tiff', '.heic', '.avif', '.jfif')


def human(n):
    for u in ('B', 'KB', 'MB', 'GB'):
        if n < 1024 or u == 'GB':
            return f'{n:.0f} {u}' if u in ('B', 'KB') else f'{n:.1f} {u}'
        n /= 1024


def fit(img, size):
    if size == 'orig' or img.isNull():
        return img
    w, h = img.width(), img.height()
    if size == '50':
        return img.scaled(max(1, w // 2), max(1, h // 2), Qt.KeepAspectRatio, Qt.SmoothTransformation)
    n = int(size)
    if max(w, h) <= n:
        return img
    return img.scaled(n, n, Qt.KeepAspectRatio, Qt.SmoothTransformation)


def flat(img):
    if img.hasAlphaChannel():
        out = QImage(img.size(), QImage.Format_RGB32)
        out.fill(QColor('#ffffff'))
        p = QPainter(out)
        p.drawImage(0, 0, img)
        p.end()
        return out
    return img.convertToFormat(QImage.Format_RGB32)


def enc(img, fmt, q):
    ba = QByteArray()
    b = QBuffer(ba)
    b.open(QIODevice.WriteOnly)
    if fmt == 'jpg':
        flat(img).save(b, 'JPG', int(q))
    elif fmt == 'webp':
        img.save(b, 'WEBP', int(q))
    elif fmt == 'png':
        img.save(b, 'PNG', 9 - int(q) // 12)
    elif fmt == 'ico':
        s = 256 if max(img.width(), img.height()) >= 256 else max(16, max(img.width(), img.height()))
        sq = QImage(s, s, QImage.Format_ARGB32)
        sq.fill(Qt.transparent)
        sm = img.scaled(s, s, Qt.KeepAspectRatio, Qt.SmoothTransformation)
        p = QPainter(sq)
        p.drawImage((s - sm.width()) // 2, (s - sm.height()) // 2, sm)
        p.end()
        sq.save(b, 'ICO')
    b.close()
    return bytes(ba.data())


def squeeze(img, fmt, kb):
    lim = int(kb) * 1024
    cur = img
    for _ in range(8):
        lo, hi, best = 8, 95, None
        while lo <= hi:
            m = (lo + hi) // 2
            d = enc(cur, fmt, m)
            if len(d) <= lim:
                best, lo = d, m + 1
            else:
                hi = m - 1
        if best is not None:
            return best, cur
        cur = cur.scaled(max(1, int(cur.width() * .8)), max(1, int(cur.height() * .8)), Qt.KeepAspectRatio, Qt.SmoothTransformation)
    return enc(cur, fmt, 8), cur


class conv(QObject):
    chg = Signal()
    note = Signal(str, str, str)
    later = Signal(object)

    def __init__(s, st):
        super().__init__()
        s.st = st
        s._items = []
        o = st.get('conv', {}) or {}
        s._fmt = o.get('fmt', 'jpg')
        s._q = int(o.get('q', 80))
        s._mode = o.get('mode', 'quality')
        s._kb = int(o.get('kb', 200))
        s._size = o.get('size', 'orig')
        s._dest = o.get('dest', 'same')
        s._est = ''
        s._busy = ''
        s._prog = 0.0
        s._res = {}
        s.gen = 0
        s.later.connect(lambda f: f())
        s.et = QTimer(s, interval=350, singleShot=True, timeout=s.estimate)

    def keep(s):
        s.st.put('conv', dict(fmt=s._fmt, q=s._q, mode=s._mode, kb=s._kb, size=s._size, dest=s._dest))

    @Property('QVariantList', notify=chg)
    def items(s):
        return s._items

    @Property('QVariantMap', notify=chg)
    def opts(s):
        return dict(fmt=s._fmt, q=s._q, mode=s._mode, kb=s._kb, size=s._size, dest=s._dest)

    @Property(str, notify=chg)
    def est(s):
        return s._est

    @Property(str, notify=chg)
    def busy(s):
        return s._busy

    @Property(float, notify=chg)
    def prog(s):
        return s._prog

    @Property('QVariantMap', notify=chg)
    def res(s):
        return s._res

    @Slot()
    def dismiss(s):
        if s._res:
            s._res = {}
            s.chg.emit()

    @Slot()
    def reveal(s):
        p = s._res.get('path')
        if p:
            from . import win
            if win.on:
                win.reveal(p)
            else:
                from PySide6.QtGui import QDesktopServices
                QDesktopServices.openUrl(QUrl.fromLocalFile(os.path.dirname(p)))

    @Slot()
    def openit(s):
        p = s._res.get('path')
        if p:
            from PySide6.QtGui import QDesktopServices
            QDesktopServices.openUrl(QUrl.fromLocalFile(p))

    def step(s, k, n):
        s._prog = k / max(1, n)
        s._busy = f'Converting {min(k + 1, n)} of {n}…' if k < n else 'Finishing…'
        s.chg.emit()

    @Property(str, notify=chg)
    def total(s):
        return human(sum(x['b'] for x in s._items)) if s._items else ''

    @Slot('QVariantList', result=int)
    def add(s, urls):
        ps = [QUrl(str(u)).toLocalFile() if str(u).startswith('file:') else str(u) for u in urls]
        ps = [os.path.normpath(p) for p in ps if p]

        def go():
            out = []
            for p in ps:
                if not os.path.isfile(p) or not p.lower().endswith(exts) and not QImageReader.imageFormat(p):
                    continue
                q, b = QImageReader(p).size(), os.path.getsize(p)
                out.append(dict(p=p, n=os.path.basename(p), x=os.path.splitext(p)[1].lstrip('.').upper()[:4], b=b, sz=human(b), u=QUrl.fromLocalFile(p).toString(), w=q.width(), h=q.height()))
            return out

        def done(r):
            old = {x['p'] for x in s._items}
            new = [x for x in {x['p']: x for x in r or []}.values() if x['p'] not in old]
            if new:
                s._items += new
                s.chg.emit()
                s.et.start()
            elif ps and not r:
                s.note.emit('Only images can be converted', 'JPG, PNG, WEBP, BMP, GIF, ICO, TIFF', '')
        base.later(go, done, 'convadd')
        return len(ps)

    @Slot()
    def choose(s):
        from PySide6.QtWidgets import QFileDialog
        fs, _ = QFileDialog.getOpenFileNames(None, 'Pick images', os.path.expanduser('~'), 'Images (*.jpg *.jpeg *.png *.webp *.bmp *.gif *.ico *.tif *.tiff *.jfif)')
        if fs:
            s.add(fs)

    @Slot(str)
    def rm(s, p):
        s._items = [x for x in s._items if x['p'] != p]
        s.chg.emit()
        s.et.start()

    @Slot()
    def clear(s):
        s._items = []
        s._est = ''
        s.chg.emit()

    @Slot(str, 'QVariant')
    def set(s, k, v):
        if k == 'fmt' and v in ('jpg', 'png', 'webp', 'pdf', 'ico'):
            s._fmt = v
        elif k == 'q':
            s._q = max(5, min(100, int(v)))
        elif k == 'mode' and v in ('quality', 'target'):
            s._mode = v
        elif k == 'kb':
            s._kb = max(10, min(50000, int(v)))
        elif k == 'size' and v in ('orig', '50', '3840', '1920', '1280', '800', '512'):
            s._size = v
        elif k == 'dest' and v in ('same', 'downloads'):
            s._dest = v
        s.keep()
        s.chg.emit()
        s.et.start()

    def plan(s):
        return dict(fmt=s._fmt, q=s._q, mode=s._mode, kb=s._kb, size=s._size, dest=s._dest)

    def estimate(s):
        if not s._items:
            s._est = ''
            s.chg.emit()
            return
        s.gen += 1
        g, items, o = s.gen, list(s._items), s.plan()
        threading.Thread(target=s.guess, args=(g, items, o), daemon=True).start()

    def guess(s, g, items, o):
        tot, src = 0, 0
        for x in items[:12]:
            if g != s.gen:
                return
            try:
                img = fit(QImage(x['p']), o['size'])
                fmt = 'jpg' if o['fmt'] == 'pdf' else o['fmt']
                if o['mode'] == 'target' and fmt in ('jpg', 'webp'):
                    d, _ = squeeze(img, fmt, o['kb'])
                else:
                    d = enc(img, fmt, o['q'])
                tot += len(d)
                src += x['b']
            except Exception as e:
                log.debug('estimate %s: %s', x['p'], e)
        if len(items) > 12 and src:
            k = sum(x['b'] for x in items) / src
            tot, src = int(tot * k), int(src * k)
        txt = f'About {human(tot)}' + (f' · saves {human(src - tot)}' if src > tot else f' · {human(tot - src)} bigger' if tot > src else '')
        s.later.emit(lambda: (setattr(s, '_est', txt), s.chg.emit()) if g == s.gen else None)

    @Slot()
    def go(s):
        if not s._items or s._busy:
            return
        s._busy = 'Converting…'
        s._prog = 0.0
        s._res = {}
        s.chg.emit()
        threading.Thread(target=s.work, args=(list(s._items), s.plan()), daemon=True).start()

    def outdir(s, p, o):
        if o['dest'] == 'downloads':
            d = os.path.join(os.path.expanduser('~'), 'Downloads', 'DeskHalo Converted')
            os.makedirs(d, exist_ok=True)
            return d
        return os.path.dirname(p)

    def free(s, path):
        base, ext = os.path.splitext(path)
        i = 1
        while os.path.exists(path):
            path = f'{base} ({i}){ext}'
            i += 1
        return path

    def work(s, items, o):
        outs, fail = [], 0
        try:
            if o['fmt'] == 'pdf':
                first = items[0]['p']
                out = s.free(os.path.join(s.outdir(first, o), (os.path.splitext(os.path.basename(first))[0] if len(items) == 1 else 'Images ' + time.strftime('%Y-%m-%d')) + '.pdf'))
                w = QPdfWriter(out)
                w.setResolution(72)
                w.setCreator('DeskHalo')
                p = None
                for i, x in enumerate(items):
                    s.later.emit(lambda k=i, n=len(items): s.step(k, n))
                    img = flat(fit(QImage(x['p']), o['size'] if o['size'] != 'orig' else '3840'))
                    if img.isNull():
                        fail += 1
                        continue
                    w.setPageLayout(QPageLayout(QPageSize(QSizeF(img.width(), img.height()), QPageSize.Point), QPageLayout.Portrait, QMarginsF(0, 0, 0, 0)))
                    if p is None:
                        p = QPainter(w)
                    else:
                        w.newPage()
                    p.drawImage(QRectF(0, 0, img.width(), img.height()), img)
                if p is not None:
                    p.end()
                    outs.append(out)
            else:
                ext = {'jpg': '.jpg', 'png': '.png', 'webp': '.webp', 'ico': '.ico'}[o['fmt']]
                for i, x in enumerate(items):
                    s.later.emit(lambda k=i, n=len(items): s.step(k, n))
                    try:
                        img = fit(QImage(x['p']), o['size'])
                        if img.isNull():
                            fail += 1
                            continue
                        if o['mode'] == 'target' and o['fmt'] in ('jpg', 'webp'):
                            d, _ = squeeze(img, o['fmt'], o['kb'])
                        else:
                            d = enc(img, o['fmt'], o['q'])
                        out = s.free(os.path.join(s.outdir(x['p'], o), os.path.splitext(x['n'])[0] + ext))
                        with open(out, 'wb') as f:
                            f.write(d)
                        outs.append(out)
                    except Exception as e:
                        fail += 1
                        log.warning('convert %s: %s', x['p'], e)
        except Exception as e:
            log.warning('convert failed: %s', e)
        src = sum(x['b'] for x in items)
        tot = sum(os.path.getsize(p) for p in outs if os.path.exists(p))
        s.later.emit(lambda: s.finish(outs, fail, src, o['fmt'], tot))

    def finish(s, outs, fail, src=0, fmt='', tot=0):
        s._busy = ''
        s._prog = 1.0
        if outs:
            pct = round((1 - tot / src) * 100) if src else 0
            s._res = dict(n=len(outs), fail=fail, before=human(src), after=human(tot), pct=pct, path=outs[0], folder=os.path.basename(os.path.dirname(outs[0])) or outs[0][:3],
                          fmt=fmt.upper(), name=os.path.basename(outs[0]), at=time.time())
        else:
            s._res = dict(n=0, fail=fail, at=time.time())
        s.chg.emit()
        if outs:
            s.note.emit(f'Converted {len(outs)} file{"s" if len(outs) != 1 else ""}', human(tot) + (f' · {fail} failed' if fail else ''), outs[0])
        else:
            s.note.emit('Could not convert', 'The images could not be read', '')
