import os
import time
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QUrl, Property
from PySide6.QtCore import Qt, QSize
from PySide6.QtGui import QGuiApplication, QImage, QImageReader

from . import win
from .base import shelf as folder, prop, disk, later

log = logging.getLogger('island.misc')
clipmax = 60
clipbig = 20000
shelfmax = 30
pics = ('.png', '.jpg', '.jpeg', '.bmp', '.webp')
partial = ('.crdownload', '.part', '.tmp', '.download', '.opdownload', '.partial')


class tmr(QObject):
    chg = Signal()
    done = Signal(str, str)

    mode = prop(str, 'mode', chg)
    run = prop(bool, 'run', chg)
    val = prop(float, 'val', chg)
    total = prop(float, 'total', chg)
    tag = prop(str, 'tag', chg)
    laps = prop('QVariantList', 'laps', chg)

    def __init__(s):
        super().__init__()
        s._mode = ''
        s._tag = ''
        s._laps = []
        s._run = False
        s._val = s._total = 0.0
        s.base = 0.0
        s.mark = 0.0
        s.tm = QTimer(s, interval=100, timeout=s.beat)

    def beat(s):
        el = s.base + (time.monotonic() - s.mark if s._run else 0.0)
        if s._mode == 'down':
            s._val = max(0.0, s._total - el)
            if s._val <= 0:
                n, tag = s._total, s._tag
                s.stop()
                if tag == 'focus':
                    s.go(300)
                    s._tag = 'break'
                    s.chg.emit()
                s.done.emit(f'{int(n // 60)} min' if n >= 60 else f'{int(n)} sec', tag)
                return
        else:
            s._val = el
        s.chg.emit()

    @Slot(float)
    def go(s, sec):
        if sec <= 0:
            return
        s._mode, s._run, s._total, s._val, s._tag = 'down', True, float(sec), float(sec), ''
        s.base, s.mark = 0.0, time.monotonic()
        s.tm.start()
        s.chg.emit()

    @Slot()
    def focus(s):
        s.go(1500)
        s._tag = 'focus'
        s.chg.emit()

    @Slot()
    def lap(s):
        if s._mode == 'up':
            prev = s._laps[0]['at'] if s._laps else 0.0
            s._laps = [dict(n=len(s._laps) + 1, at=s._val, d=s._val - prev)] + s._laps
            s.chg.emit()

    @Slot()
    def up(s):
        s._laps = []
        s._mode, s._run, s._total, s._val, s._tag = 'up', True, 0.0, 0.0, ''
        s.base, s.mark = 0.0, time.monotonic()
        s.tm.start()
        s.chg.emit()

    @Slot(float)
    def add(s, sec):
        if s._mode == 'down':
            s._total = max(s._total + sec, 1.0)
            s.beat()

    @Slot()
    def tog(s):
        if not s._mode:
            return
        if s._run:
            s.base += time.monotonic() - s.mark
            s.tm.stop()
        else:
            s.mark = time.monotonic()
            s.tm.start()
        s._run = not s._run
        s.chg.emit()

    @Slot()
    def stop(s):
        s.tm.stop()
        s._mode, s._run, s._val, s._total, s._tag = '', False, 0.0, 0.0, ''
        s.chg.emit()


class clip(QObject):
    chg = Signal()
    copied = Signal(str)
    pic = Signal(object)
    items = prop('QVariantList', 'items', chg)

    def __init__(s, st):
        super().__init__()
        s.st = st
        s._items = []
        for t in st.get('pins', []):
            if not isinstance(t, str):
                continue
            if t.startswith('img:'):
                s._items.append(dict(t=t, p=True, a=0, img=QUrl.fromLocalFile(t[4:]).toString(), w=0, h=0))
            else:
                s._items.append(dict(t=t, p=True, a=0))
        later(s.sizes([x['t'][4:] for x in s._items if x['t'].startswith('img:')]), s.sized, 'pins')
        s.tidy()
        s.cb = QGuiApplication.clipboard()
        s.skip = ''
        s.mute = 0.0
        s.sig = None
        s.live = True
        s.left = 0
        s.frm = {}
        s.seq = win.clipseq()
        s.rt = QTimer(s, interval=90, singleShot=True, timeout=s.read)
        s.wt = QTimer(s, interval=500, timeout=s.watch)
        s.cb.dataChanged.connect(s.take)
        if win.on:
            s.wt.start()

    def save(s):
        s.st.put('pins', [x['t'] for x in s._items if x['p']])

    @staticmethod
    def sizes(ps):
        return lambda: {p: (q.width(), q.height()) for p, q in ((p, QImageReader(p).size()) for p in ps)}

    def sized(s, r):
        if not r:
            return
        for x in list(s._items):
            q = r.get(x['t'][4:]) if x['t'].startswith('img:') else None
            if q and q[0] < 1:
                s._items.remove(x)
            elif q:
                x['w'], x['h'] = q
        s.chg.emit()

    @staticmethod
    def folder():
        import tempfile
        return os.path.join(tempfile.gettempdir(), 'deskhalo-clips')

    def tidy(s):
        # Copied images live in a temp folder; drop the ones no clip points at any more.
        keep = {os.path.normcase(x['t'][4:]) for x in s._items if x['t'].startswith('img:')}

        def go():
            t = time.time()
            if not os.path.isdir(s.folder()):
                return
            for f in os.listdir(s.folder()):
                p = os.path.join(s.folder(), f)
                # Pictures copied since the start are in use, even though this list is older.
                if os.path.normcase(p) not in keep and os.path.getmtime(p) < t - 5:
                    os.remove(p)
        disk.put('clips', go)

    def drop(s, xs):
        for x in xs:
            if x['t'].startswith('img:') and not x['p']:
                disk.put(x['t'][4:] + '#', lambda p=x['t'][4:]: os.path.exists(p) and os.remove(p))

    def sort(s):
        s._items = [x for x in s._items if x['p']] + [x for x in s._items if not x['p']]
        loose = [x for x in s._items if not x['p']][clipmax:]
        s._items = [x for x in s._items if x not in loose]
        s.drop(loose)
        s.chg.emit()

    def watch(s):
        n = win.clipseq()
        if n and n != s.seq:
            s.seq = n
            s.take()

    def take(s):
        s.seq = win.clipseq() or s.seq
        s.left = 5
        s.frm = win.fore() or {}
        s.rt.start()

    def read(s):
        try:
            md = s.cb.mimeData()
            fs = md.formats() if md is not None else []
            if not fs and s.left > 0:
                s.left -= 1
                s.rt.start()
                return
            if md is None or any('ExcludeClipboardContentFromMonitorProcessing' in f for f in fs):
                return
            if md.hasImage() and not md.hasText() and not md.hasUrls():
                s.image()
                return
            if not md.hasText() or not s.live:
                return
            t = md.text()
        except Exception as e:
            log.debug('clipboard read failed: %s', e)
            return
        if not t.strip() or len(t) > clipbig:
            return
        if t == s.skip:
            s.skip = ''
            return
        if s._items and s._items[0]['t'] == t:
            return
        old = next((x for x in s._items if x['t'] == t), None)
        if old:
            s._items.remove(old)
        s._items.insert(0, dict(t=t, p=bool(old and old['p']), a=time.time()))
        s.sort()
        s.copied.emit(' '.join(t.split())[:160])

    def image(s):
        if time.monotonic() < s.mute:
            return
        img = s.cb.image()
        if img.isNull() or img.width() < 48 or img.height() < 48:
            return
        w, h = img.width(), img.height()
        sig = (w, h, img.pixel(w // 2, h // 2), img.pixel(w // 3, h // 4), img.pixel(w - 9, h - 9), img.pixel(7, h // 2))
        now = time.monotonic()
        if s.sig and s.sig[0] == sig and now - s.sig[1] < 4:
            return
        s.sig = (sig, now)
        at = time.time()
        p = os.path.join(s.folder(), f'{int(at * 1000)}.png')

        def go():
            os.makedirs(s.folder(), exist_ok=True)
            return img.save(p, 'PNG', 92)

        def done(ok):
            if ok:
                x = dict(t='img:' + p, p=False, a=at, img=QUrl.fromLocalFile(p).toString(), w=w, h=h)
                # Something copied while the picture was being saved stays above it.
                i = sum(1 for y in s._items if not y['p'] and y['a'] > at)
                s._items = [y for y in s._items if y['p']] + [y for y in s._items if not y['p']]
                s._items.insert(sum(1 for y in s._items if y['p']) + i, x)
                s.sort()
        later(go, done, 'clipimage')
        s.pic.emit(img)

    def find(s, t):
        return next((x for x in s._items if x['t'] == t), None)

    @Slot(str)
    def copy(s, t):
        if t.startswith('img:'):
            def done(img):
                if img is not None and not img.isNull():
                    s.mute = time.monotonic() + 3
                    s.cb.setImage(img)
            later(lambda: QImage(t[4:]), done, 'clipimage')
            return
        s.skip = t
        s.cb.setText(t)

    @Slot(str)
    def pin(s, t):
        x = s.find(t)
        if x:
            x['p'] = not x['p']
            s.sort()
            s.save()

    @Slot(str)
    def rm(s, t):
        x = s.find(t)
        if x:
            s._items.remove(x)
            x['p'] = False
            s.drop([x])
            s.chg.emit()
            s.save()

    @Slot()
    def wipe(s):
        s.drop([x for x in s._items if not x['p']])
        s._items = [x for x in s._items if x['p']]
        s.chg.emit()


imgx = {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'ico', 'heic'}
kinds = {'img': imgx, 'vid': {'mp4', 'mkv', 'mov', 'avi', 'webm'}, 'aud': {'mp3', 'wav', 'flac', 'm4a', 'ogg'}, 'doc': {'pdf', 'doc', 'docx', 'txt', 'md', 'rtf', 'ppt', 'pptx', 'xls', 'xlsx', 'csv'},
         'zip': {'zip', 'rar', '7z', 'tar', 'gz'}, 'code': {'py', 'js', 'ts', 'html', 'css', 'json', 'go', 'java', 'c', 'cpp', 'cs', 'rs', 'qml', 'sh', 'bat'}, 'app': {'exe', 'msi', 'lnk', 'apk'}}


def human(n):
    for u in ('B', 'KB', 'MB', 'GB'):
        if n < 1024 or u == 'GB':
            return f'{n:.0f} {u}' if u in ('B', 'KB') else f'{n:.1f} {u}'
        n /= 1024


class shelf(QObject):
    chg = Signal()
    note = Signal(str, str)
    items = prop('QVariantList', 'items', chg)
    cur = prop(str, 'cur', chg)
    busy = prop(str, 'busy', chg)

    def __init__(s, st):
        super().__init__()
        s.st = st
        sh = st.get('shelves', None)
        if not isinstance(sh, dict) or not sh:
            sh = {'Desk': [p for p in st.get('shelf', []) if isinstance(p, str)]}
        s.all = {k: [p for p in v if isinstance(p, str)] for k, v in sh.items()}
        c = st.get('shelfcur', '')
        s._cur = c if c in s.all else next(iter(s.all))
        s._busy = ''
        s.load()

    def load(s):
        s._items = [s.guess(p) for p in s.all.get(s._cur, [])]
        s.check([x['p'] for x in s._items])

    def guess(s, p):
        """What the name alone tells. A file can be on a drive that is asleep or gone, so the disk is asked in the background."""
        n = os.path.basename(p.rstrip('\\/')) or p
        x = os.path.splitext(n)[1].lstrip('.').lower()[:5]
        return dict(p=p, n=n, d=False, x=x.upper()[:4], u=QUrl.fromLocalFile(p).toString(), b=0, sz='', t=0, k=next((a for a, v in kinds.items() if x in v), 'file'), img=x in imgx, at=time.time())

    def check(s, ps, then=None):
        def done(r):
            for x in list(s._items) if r else ():
                y = r.get(x['p'], 0)
                if y is None:
                    s._items.remove(x)
                elif y:
                    x.update(y, at=x['at'])
            s.chg.emit()
            if then:
                then()
        if ps:
            later(lambda: {p: s.make(p) if os.path.exists(p) else None for p in ps}, done, 'shelf')

    def make(s, p):
        n = os.path.basename(p.rstrip('\\/')) or p
        d = os.path.isdir(p)
        x = '' if d else os.path.splitext(n)[1].lstrip('.').lower()[:5]
        try:
            stt = os.stat(p)
            b, t = (0 if d else stt.st_size), stt.st_mtime
        except OSError:
            b, t = 0, 0
        k = 'dir' if d else next((a for a, v in kinds.items() if x in v), 'file')
        return dict(p=p, n=n, d=d, x=x.upper()[:4], u=QUrl.fromLocalFile(p).toString(), b=b, sz='Folder' if d else human(b), t=t, k=k, img=x in imgx, at=time.time())

    @Property('QVariantList', notify=chg)
    def shelves(s):
        return [dict(n=k, c=len(s._items) if k == s._cur else len(v)) for k, v in s.all.items()]

    @Property(str, notify=chg)
    def total(s):
        return human(sum(x['b'] for x in s._items))

    def save(s):
        s.all[s._cur] = [x['p'] for x in s._items]
        s.st.put('shelves', s.all)
        s.st.put('shelfcur', s._cur)
        s.st.put('shelf', s.all[s._cur])
        s.chg.emit()

    @Slot('QVariantList', result=int)
    def add(s, urls):
        n, new = 0, []
        for u in urls:
            p = QUrl(str(u)).toLocalFile() if str(u).startswith('file:') else str(u)
            p = os.path.normpath(p) if p else ''
            if not p or any(x['p'] == p for x in s._items):
                continue
            s._items.insert(0, s.guess(p))
            new.append(p)
            n += 1
        s._items = s._items[:shelfmax]
        if n:
            s.save()
            s.check(new, s.save)
        return n

    @Slot()
    def choose(s):
        from PySide6.QtWidgets import QFileDialog
        fs, _ = QFileDialog.getOpenFileNames(None, 'Add to shelf', os.path.expanduser('~'))
        if fs:
            s.add(fs)

    @Slot(str)
    def open(s, p):
        win.run(p)

    @Slot(str)
    def show(s, p):
        win.reveal(p)

    @Slot(str)
    def rm(s, p):
        s._items = [x for x in s._items if x['p'] != p]
        s.save()

    @Slot('QVariantList')
    def rmmany(s, ps):
        ps = set(ps)
        s._items = [x for x in s._items if x['p'] not in ps]
        s.save()

    @Slot()
    def wipe(s):
        s._items = []
        s.save()

    @Slot(str)
    def pick(s, n):
        if n in s.all:
            s.save()
            s._cur = n
            s.load()
            s.save()

    @Slot(str)
    def newshelf(s, n):
        n = n.strip()[:24] or f'Shelf {len(s.all) + 1}'
        base, i = n, 2
        while n in s.all:
            n = f'{base} {i}'
            i += 1
        s.save()
        s.all[n] = []
        s._cur = n
        s.load()
        s.save()

    @Slot(str)
    def delshelf(s, n):
        if n in s.all and len(s.all) > 1:
            s.all.pop(n)
            if s._cur == n:
                s._cur = next(iter(s.all))
                s.load()
            s.save()

    @Slot('QVariantList', str)
    def moveshelf(s, ps, n):
        if n not in s.all or n == s._cur:
            return
        ps = [p for p in ps if p in {x['p'] for x in s._items}]
        s.all[n] = (ps + [p for p in s.all[n] if p not in ps])[:shelfmax]
        s._items = [x for x in s._items if x['p'] not in ps]
        s.save()
        s.note.emit(f'Moved {len(ps)} to {n}', '')

    @Slot('QVariantList')
    def copy(s, ps):
        from PySide6.QtCore import QMimeData
        ps = list(ps)

        def go():
            fs = [p for p in ps if os.path.exists(p)]
            return fs, QImage(fs[0]) if len(fs) == 1 and os.path.splitext(fs[0])[1].lstrip('.').lower() in imgx else None

        def done(r):
            if not r or not r[0]:
                return
            md = QMimeData()
            md.setUrls([QUrl.fromLocalFile(p) for p in r[0]])
            if r[1] is not None and not r[1].isNull():
                md.setImageData(r[1])
            QGuiApplication.clipboard().setMimeData(md)
            s.note.emit(f'Copied {len(r[0])} file{"s" if len(r[0]) > 1 else ""}', 'Paste in any folder or chat')
        later(go, done, 'shelfcopy')

    @Slot('QVariantList')
    def zipit(s, ps):
        ps = list(ps)
        if not ps or s._busy:
            return
        s._busy = 'Zipping…'
        s.chg.emit()
        threading.Thread(target=s.dozip, args=(ps,), daemon=True).start()

    def dozip(s, ps):
        import zipfile
        ps = [p for p in ps if os.path.exists(p)]
        if not ps:
            QTimer.singleShot(0, s, lambda: s.zipped('', 0))
            return
        out = os.path.join(os.path.expanduser('~'), 'Downloads', ('DeskHalo ' + time.strftime('%Y-%m-%d %H-%M') if len(ps) > 1 else os.path.splitext(os.path.basename(ps[0].rstrip('\\/')))[0]) + '.zip')
        base, i = out[:-4], 2
        while os.path.exists(out):
            out = f'{base} ({i}).zip'
            i += 1
        try:
            with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
                for p in ps:
                    if os.path.isdir(p):
                        root = os.path.dirname(p.rstrip('\\/'))
                        for dp, _, fs in os.walk(p):
                            for f in fs:
                                fp = os.path.join(dp, f)
                                z.write(fp, os.path.relpath(fp, root))
                    else:
                        z.write(p, os.path.basename(p))
            ok, size = out, os.path.getsize(out)
        except Exception as e:
            log.warning('zip failed: %s', e)
            ok, size = '', 0
            try:
                os.remove(out)
            except OSError:
                pass
        QTimer.singleShot(0, s, lambda: s.zipped(ok, size))

    def zipped(s, out, size):
        s._busy = ''
        if out:
            s.add([out])
            s.note.emit('Zipped ' + os.path.basename(out), human(size) + ' · in Downloads')
        else:
            s.note.emit('Could not zip', '')
        s.chg.emit()

    @Slot('QVariantList')
    def moveto(s, ps):
        import shutil
        from PySide6.QtWidgets import QFileDialog
        d = QFileDialog.getExistingDirectory(None, 'Move to folder', os.path.expanduser('~'))
        if not d:
            return
        ps = list(ps)

        def go():
            out = {}
            for p in ps:
                try:
                    dst = os.path.join(d, os.path.basename(p.rstrip('\\/')))
                    if not os.path.exists(dst):
                        shutil.move(p, dst)
                        out[p] = s.make(dst)
                except Exception as e:
                    log.warning('move failed: %s', e)
            return out

        def done(r):
            for x in s._items:
                if x['p'] in (r or {}):
                    x.update(r[x['p']])
            s.save()
            n = len(r or {})
            s.note.emit(f'Moved {n} item{"s" if n != 1 else ""}', d)
        later(go, done, 'move')


class eye(QObject):
    """Watches a folder for new files. Listing it and waiting for changes both happen on its own thread, because Downloads and
    Pictures are often kept in the cloud or on a slow drive."""
    new = Signal(list)

    def __init__(s, where, want, pause, name):
        super().__init__()
        s.where, s.want, s.pause, s.name = where, want, pause, name
        s.off = threading.Event()

    def start(s):
        threading.Thread(target=s.run, name=s.name, daemon=True).start()

    def stop(s):
        s.off.set()

    def scan(s, d):
        with os.scandir(d) as it:
            return {x.name for x in it if s.want(x.name.lower())}

    def run(s):
        told = False
        while not s.off.is_set():
            try:
                d = s.where()
                if not os.path.isdir(d):
                    raise OSError(f'no folder at {d}')
                if not told:
                    log.info('watching %s', d)
                told = False
                s.follow(d)
            except Exception as e:
                if not told:
                    log.info('%s: %s', s.name, e)
                    told = True
            s.off.wait(20)

    def follow(s, d):
        old = s.scan(d)
        for _ in win.changes(d, s.off):
            if s.off.wait(s.pause):
                return
            cur = s.scan(d)
            fresh = sorted(cur - old)
            old = cur
            if fresh:
                s.new.emit([os.path.join(d, n) for n in fresh])


class drops(QObject):
    note = Signal(str)

    def __init__(s):
        super().__init__()
        s.live = False
        s.eye = eye(lambda: os.path.join(os.path.expanduser('~'), 'Downloads'), lambda n: not n.endswith(partial), 1.5, 'downloads')
        s.eye.new.connect(s.diff)
        s.eye.start()

    def stop(s):
        s.eye.stop()

    def diff(s, ps):
        if s.live:
            s.note.emit(os.path.basename(ps[0]) if len(ps) == 1 else f'{len(ps)} files')


class shots(QObject):
    note = Signal(str, str, str)
    made = Signal(str, str)

    def __init__(s, d):
        super().__init__()
        s.tmp = os.path.join(d, 'shots')
        s.live = True
        s.last = None
        s.lastfile = 0.0
        s.n = 0
        s.eye = eye(lambda: win.known('{b7bede81-df94-4682-a7d8-57a52620b86f}') or os.path.join(os.path.expanduser('~'), 'Pictures', 'Screenshots'), lambda n: n.endswith(pics), .45, 'screenshots')
        s.eye.new.connect(s.diff)
        s.drop = QTimer(s, interval=90000, singleShot=True, timeout=s.forget)
        s.made.connect(s.done)

    def start(s):
        def go():
            os.makedirs(s.tmp, exist_ok=True)
            for n in os.listdir(s.tmp):
                os.remove(os.path.join(s.tmp, n))
        disk.put(s.tmp, go)
        s.eye.start()

    def stop(s):
        s.eye.stop()
        s.forget()

    def diff(s, ps):
        if s.live:
            threading.Thread(target=s.settle, args=(ps[-1], len(ps)), name='shotfile', daemon=True).start()

    def settle(s, p, count):
        size = -1
        for _ in range(12):
            try:
                cur = os.path.getsize(p)
            except OSError:
                cur = -1
            if cur > 0 and cur == size:
                rd = QImageReader(p)
                if rd.canRead():
                    break
            size = cur
            time.sleep(.2)
        else:
            log.debug('screenshot file never settled: %s', p)
            return
        s.made.emit(p, 'Click to show' if count == 1 else f'{count} new')

    def done(s, p, sub):
        s.lastfile = time.monotonic()
        s.note.emit('Screenshot saved', sub, QUrl.fromLocalFile(p).toString())

    def seen(s, img):
        if not s.live or time.monotonic() - s.lastfile < 3:
            return
        try:
            full = any(abs(img.width() - sc.size().width() * sc.devicePixelRatio()) < 3 and abs(img.height() - sc.size().height() * sc.devicePixelRatio()) < 3
                       for sc in QGuiApplication.screens())
            vg = QGuiApplication.primaryScreen().virtualGeometry() if QGuiApplication.primaryScreen() else None
            wide = bool(vg) and len(QGuiApplication.screens()) > 1 and img.width() >= vg.width() and img.height() >= vg.height()
            s.n += 1
            f = os.path.join(s.tmp, f'clipshot-{s.n % 4}.png')
            th = img.scaled(QSize(360, 240), Qt.KeepAspectRatio, Qt.SmoothTransformation)
            s.last = img
            s.drop.start()
            k = s.n

            def go():
                os.makedirs(s.tmp, exist_ok=True)
                return th.save(f, 'PNG')
            later(go, lambda ok: ok and s.note.emit('Screenshot copied' if full or wide else 'Image copied', 'Click to save', QUrl.fromLocalFile(f).toString() + f'?{k}'), 'preview')
        except Exception as e:
            log.debug('clipboard image preview failed: %s', e)

    def forget(s):
        s.last = None

    def keep(s, done):
        """Saves the copied picture and hands its place to done, or '' when that did not work."""
        img = s.last
        if img is None:
            done('')
            return

        def go():
            d = folder('Pictures', 'Screenshots')
            os.makedirs(d, exist_ok=True)
            p = os.path.join(d, time.strftime('clip-%Y%m%d-%H%M%S.png'))
            if not img.save(p, 'PNG'):
                raise OSError(f'could not write {p}')
            return p
        later(go, lambda p: done(p or ''), 'keep')
