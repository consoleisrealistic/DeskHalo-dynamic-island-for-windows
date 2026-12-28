import json
import logging
import os
import re
import shutil
import struct
import sys
import threading
import time
import zipfile

from PySide6.QtCore import QTimer, QObject, Signal, Slot, Property, QByteArray, QRectF, QUrl, Qt
from PySide6.QtGui import QImage, QPainter
from PySide6.QtSvg import QSvgRenderer

from . import cart
from .base import later

log = logging.getLogger('island.curs')
on = sys.platform == 'win32'
if on:
    import ctypes
    import winreg

key = r'Control Panel\Cursors'
_pk = []


def boxed():
    if not _pk:
        try:
            n = ctypes.c_uint32(0)
            _pk.append(on and ctypes.windll.kernel32.GetCurrentPackageFullName(ctypes.byref(n), None) == 122)
        except Exception:
            _pk.append(False)
    return _pk[0]
acc = r'Software\Microsoft\Accessibility'
sizes = (32, 48, 64, 96, 128, 256)
asizes = (32, 48, 64, 96, 128)
rate = 3
gen = 4
words = [
    ('Help', ('help', 'question')),
    ('AppStarting', ('working', 'appstarting', 'background', 'progress', 'half')),
    ('Wait', ('busy', 'wait', 'loading', 'hourglass')),
    ('Crosshair', ('precision', 'cross', 'crosshair')),
    ('IBeam', ('text', 'ibeam', 'beam', 'select text')),
    ('NWPen', ('handwriting', 'pen', 'nwpen', 'write')),
    ('No', ('unavailable', 'unavail', 'no', 'not allowed', 'forbidden')),
    ('SizeNS', ('vertical', 'vert', 'ns', 'size ns', 'sizens')),
    ('SizeWE', ('horizontal', 'horz', 'horiz', 'we', 'size we', 'sizewe')),
    ('SizeNWSE', ('diagonal1', 'dgn1', 'nwse', 'diag1')),
    ('SizeNESW', ('diagonal2', 'dgn2', 'nesw', 'diag2')),
    ('SizeAll', ('move', 'sizeall', 'all')),
    ('UpArrow', ('alternate', 'alt', 'up', 'uparrow')),
    ('Hand', ('link', 'hand', 'finger')),
    ('Pin', ('pin', 'location')),
    ('Person', ('person', 'people')),
    ('Arrow', ('normal', 'arrow', 'pointer', 'default', 'select')),
]


def render(svg, n):
    r = QSvgRenderer(QByteArray(svg.encode()))
    im = QImage(n, n, QImage.Format.Format_ARGB32)
    im.fill(0)
    p = QPainter(im)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
    r.render(p, QRectF(0, 0, n, n))
    p.end()
    return im


def dib(im):
    n = im.width()
    im = im.convertToFormat(QImage.Format.Format_ARGB32)
    rows = [bytes(im.constScanLine(y))[:n * 4] for y in range(n - 1, -1, -1)]
    mask = b'\0' * (((n + 31) // 32) * 4 * n)
    head = struct.pack('<IiiHHIIiiII', 40, n, n * 2, 1, 32, 0, n * n * 4 + len(mask), 0, 0, 0, 0)
    return head + b''.join(rows) + mask


def cur(ims, hot):
    blobs = [dib(im) for im in ims]
    out = struct.pack('<HHH', 0, 2, len(ims))
    off = 6 + 16 * len(ims)
    for im, b in zip(ims, blobs):
        n = im.width()
        out += struct.pack('<BBBBHHII', n % 256, n % 256, 0, 0, round(hot[0] * n / 128), round(hot[1] * n / 128), len(b), off)
        off += len(b)
    return out + b''.join(blobs)


def chunk(tag, data):
    return tag + struct.pack('<I', len(data)) + data + (b'\0' if len(data) % 2 else b'')


def ani(frames, title):
    head = struct.pack('<9I', 36, len(frames), len(frames), 0, 0, 0, 0, rate, 1)
    info = b'LIST' + struct.pack('<I', 4 + len(chunk(b'INAM', title.encode() + b'\0')) + len(chunk(b'IART', b'DeskHalo\0'))) + b'INFO' + chunk(b'INAM', title.encode() + b'\0') + chunk(b'IART', b'DeskHalo\0')
    fr = b''.join(chunk(b'icon', f) for f in frames)
    body = b'ACON' + info + chunk(b'anih', head) + b'LIST' + struct.pack('<I', 4 + len(fr)) + b'fram' + fr
    return b'RIFF' + struct.pack('<I', len(body)) + body


def build(pk, out):
    os.makedirs(out, exist_ok=True)
    files = {}
    for role in cart.roles:
        name = cart.names[role]
        if role in cart.anim:
            frames = []
            for i in range(cart.frames):
                svg, hot = cart.art(pk, role, i / cart.frames)
                frames.append(cur([render(svg, n) for n in asizes], hot))
            path = os.path.join(out, name + '.ani')
            data = ani(frames, f'{pk.name} {name}')
        else:
            svg, hot = cart.art(pk, role)
            path = os.path.join(out, name + '.cur')
            data = cur([render(svg, n) for n in sizes], hot)
        with open(path + '.tmp', 'wb') as f:
            f.write(data)
        os.replace(path + '.tmp', path)
        files[role] = path
    with open(os.path.join(out, 'pack.json'), 'w', encoding='utf-8') as f:
        json.dump(dict(gen=gen, files=files), f)
    return files


def preview(pk, path):
    w, n = 312, 96
    im = QImage(w, n, QImage.Format.Format_ARGB32)
    im.fill(0)
    p = QPainter(im)
    for i, role in enumerate(('Arrow', 'Hand', 'IBeam')):
        svg, _ = cart.art(pk, role)
        p.drawImage(i * 108, 0, render(svg, n))
    p.end()
    im.save(path)
    svg, _ = cart.art(pk, 'Wait', 0.0)
    render(svg, 96).save(path.replace('.png', '-busy.png'))


xnames = dict(Arrow=('left_ptr', 'default', 'arrow', 'top_left_arrow'), Hand=('pointer', 'hand2', 'hand1', 'pointing_hand', 'hand'), IBeam=('text', 'xterm', 'ibeam'),
              Wait=('watch', 'wait'), AppStarting=('left_ptr_watch', 'progress', 'half-busy'), Crosshair=('crosshair', 'cross', 'tcross'),
              No=('not-allowed', 'crossed_circle', 'forbidden', 'no-drop', 'circle'), Help=('help', 'question_arrow', 'whats_this', 'left_ptr_help'),
              SizeAll=('fleur', 'move', 'all-scroll', 'size_all'), SizeNS=('size_ver', 'sb_v_double_arrow', 'ns-resize', 'v_double_arrow', 'row-resize'),
              SizeWE=('size_hor', 'sb_h_double_arrow', 'ew-resize', 'h_double_arrow', 'col-resize'), SizeNWSE=('size_fdiag', 'nwse-resize', 'bd_double_arrow'),
              SizeNESW=('size_bdiag', 'nesw-resize', 'fd_double_arrow'), NWPen=('pencil', 'draft'), UpArrow=('center_ptr', 'up-arrow', 'sb_up_arrow'))


def isx(path):
    try:
        with open(path, 'rb') as f:
            return f.read(4) == b'Xcur'
    except OSError:
        return False


def xread(path):
    with open(path, 'rb') as f:
        b = f.read(32_000_000)
    if b[:4] != b'Xcur':
        return []
    hl, _, n = struct.unpack_from('<III', b, 4)
    out = []
    for i in range(n):
        typ, sub, pos = struct.unpack_from('<III', b, hl + i * 12)
        if typ != 0xfffd0002:
            continue
        _, _, _, _, w, h, xh, yh, dl = struct.unpack_from('<IIIIIIIII', b, pos)
        px = b[pos + 36:pos + 36 + w * h * 4]
        if len(px) < w * h * 4 or w > 512 or h > 512:
            continue
        im = QImage(px, w, h, w * 4, QImage.Format.Format_ARGB32_Premultiplied).copy()
        out.append((sub, im, xh, yh, dl))
    return out


def xconv(path, role):
    imgs = xread(path)
    if not imgs:
        return None
    best = max(s for s, *_ in imgs)
    pick = [x for x in imgs if x[0] == best] or imgs
    def frame(i):
        _, im, xh, yh, _ = pick[i]
        side = max(im.width(), im.height())
        sq = QImage(side, side, QImage.Format.Format_ARGB32)
        sq.fill(0)
        pa = QPainter(sq)
        pa.drawImage(0, 0, im.convertToFormat(QImage.Format.Format_ARGB32))
        pa.end()
        hot = (xh * 128 / side, yh * 128 / side)
        return cur([sq.scaled(n, n, Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation) for n in (32, 48, 64, 96, 128) if n <= max(side, 32) * 2], hot)
    if len(pick) > 1:
        fr = [frame(i) for i in range(min(len(pick), 60))]
        return ani(fr, os.path.basename(path)), '.ani'
    return frame(0), '.cur'


def guess(name):
    n = re.sub(r'[_\-.]+', ' ', os.path.splitext(os.path.basename(name))[0].lower()).strip()
    for role, ws in words:
        for w in ws:
            if n == w or re.search(r'(^|\s)' + re.escape(w) + r'($|\s)', n):
                return role
    for role, ws in words:
        for w in ws:
            if len(w) > 3 and w in n.replace(' ', ''):
                return role
    return None


def readinf(path):
    try:
        t = open(path, encoding='utf-8-sig', errors='replace').read()
    except OSError:
        return {}
    strings = {}
    sec = ''
    for ln in t.splitlines():
        s = ln.strip()
        if s.startswith('['):
            sec = s.strip('[]').lower()
            continue
        if sec == 'strings' and '=' in s:
            a, b = s.split('=', 1)
            strings[a.strip().lower()] = b.strip().strip('"')
    out = {}
    for a, b in strings.items():
        if not b.lower().endswith(('.cur', '.ani')):
            continue
        role = guess(a) or guess(b)
        if role and role not in out:
            out[role] = os.path.basename(b)
    return out


class curs(QObject):
    chg = Signal()
    done = Signal(str, str)

    def __init__(s, d, cfg):
        super().__init__()
        s.cfg = cfg
        s.d = os.path.join(d, 'cursors')
        s.bk = os.path.join(s.d, 'backup.json')
        s._busy = ''
        s._msg = ''
        s.message_timer = QTimer(s, interval=3500, singleShot=True, timeout=lambda: s.say(''))
        s._mine = []
        s.again = ''
        os.makedirs(s.d, exist_ok=True)
        s.done.connect(s.fin)
        s.pics = set()
        s.peek()
        s.scan()
        s.check()
        s.preview_cancel = threading.Event()
        s.preview_thread = threading.Thread(
            target=s.previews, args=(s.d, s.preview_cancel), daemon=True, name='cursor-previews')
        s.preview_timer = QTimer(s, interval=150, timeout=s.check_previews)
        # Drawing previews holds Python's lock, so on a first run it waits until start-up has settled
        # instead of competing with the island and Settings for it.
        QTimer.singleShot(20000, s.start_previews)

    def start_previews(s):
        if s.preview_thread.ident is None and not s.preview_cancel.is_set():
            s.preview_thread.start()
            s.preview_timer.start()

    def url(s, p):
        return QUrl.fromLocalFile(p).toString()

    @staticmethod
    def previews(directory, cancel):
        pv = os.path.join(directory, 'preview')
        os.makedirs(pv, exist_ok=True)
        for pk in cart.packs:
            if cancel.is_set():
                return
            p = os.path.join(pv, f'{pk.id}-{gen}.png')
            if not os.path.exists(p) or not os.path.exists(p.replace('.png', '-busy.png')):
                try:
                    preview(pk, p)
                except Exception as e:
                    log.warning('preview %s failed: %s', pk.id, e)
                time.sleep(0.05)

    def check_previews(s):
        if not s.preview_thread.is_alive():
            s.preview_timer.stop()
            s.peek()

    def peek(s):
        """Which preview pictures are ready."""
        pv = os.path.join(s.d, 'preview')

        def done(r):
            s.pics = r or set()
            s.chg.emit()
        later(lambda: set(os.listdir(pv)) if os.path.isdir(pv) else set(), done, 'curspics')

    def stop_previews(s):
        s.preview_cancel.set()
        s.preview_timer.stop()

    def scan(s):
        def done(r):
            s._mine = r or []
            s.chg.emit()
        later(s.own, done, 'cursorpacks')

    def own(s):
        mine = []
        root = os.path.join(s.d, 'user')
        if os.path.isdir(root):
            for n in sorted(os.listdir(root)):
                j = os.path.join(root, n, 'pack.json')
                try:
                    m = json.load(open(j, encoding='utf-8'))
                    mine.append(dict(id='user:' + n, name=m.get('name', n), files=m['files'], dir=os.path.join(root, n)))
                except (OSError, ValueError, KeyError):
                    pass
        return mine

    @Property('QVariantList', notify=chg)
    def packs(s):
        pv = os.path.join(s.d, 'preview')
        out = []
        for pk in cart.packs:
            p = os.path.join(pv, f'{pk.id}-{gen}.png')
            out.append(dict(id=pk.id, name=pk.name, tag=pk.tag, img=s.url(p) if os.path.basename(p) in s.pics else '', busy=s.url(p.replace('.png', '-busy.png')) if os.path.basename(p) in s.pics else '', tone=pk.p.glow, mine=False))
        for m in s._mine:
            f = m['files']
            out.append(dict(id=m['id'], name=m['name'], tag=f'{len(f)} of 17 pointers', img=s.url(f['Arrow']) if f.get('Arrow', '').lower().endswith('.cur') else '', busy='',
                            hand=s.url(f['Hand']) if f.get('Hand', '').lower().endswith('.cur') else '', tone='#8e8e93', mine=True))
        return out

    @Property(str, notify=chg)
    def busy(s):
        return s._busy

    @Property(str, notify=chg)
    def msg(s):
        return s._msg

    @Property(bool, constant=True)
    def live(s):
        return on

    def say(s, m, temporary=False):
        s.message_timer.stop()
        s._msg = m
        if temporary:
            s.message_timer.start()
        s.chg.emit()

    def reg(s):
        out = {}
        if not on:
            return out
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as h:
                i = 0
                while True:
                    try:
                        n, v, t = winreg.EnumValue(h, i)
                    except OSError:
                        break
                    out[n] = [v, t]
                    i += 1
        except OSError as e:
            log.warning('reading cursors failed: %s', e)
        return out

    def backup(s):
        if os.path.exists(s.bk):
            return
        cur0 = s.reg()
        if str(cur0.get('', ['', 0])[0]).startswith(('Island ', 'DeskHalo ')):
            return
        cur0 = {n: cur0[n] for n in names() if n in cur0}
        cur0['_acc'] = {} if boxed() else accs()
        with open(s.bk, 'w', encoding='utf-8') as f:
            json.dump(cur0, f)

    def write(s, files, title, size):
        if not on:
            return
        if not boxed():
            try:
                with winreg.CreateKey(winreg.HKEY_CURRENT_USER, acc) as h:
                    winreg.SetValueEx(h, 'CursorType', 0, winreg.REG_DWORD, 0)
            except OSError:
                pass
        sizeit(size)
        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key) as h:
            for role in cart.roles:
                winreg.SetValueEx(h, role, 0, winreg.REG_EXPAND_SZ, files.get(role, ''))
            winreg.SetValueEx(h, '', 0, winreg.REG_SZ, title)
            winreg.SetValueEx(h, 'Scheme Source', 0, winreg.REG_DWORD, 1)
        if not boxed():
            try:
                with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key + r'\Schemes') as h:
                    winreg.SetValueEx(h, title, 0, winreg.REG_EXPAND_SZ, ','.join(files.get(r, '') for r in cart.roles))
            except OSError:
                pass
        reload()

    def park(s):
        if boxed() and s.cfg.value('curpack'):
            sysback()

    def mine(s):
        if not on:
            return True
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as h:
                return str(winreg.QueryValueEx(h, '')[0]).startswith(('Island ', 'DeskHalo '))
        except OSError:
            return False

    @Slot()
    def check(s):
        if boxed():
            return
        if s.cfg.value('curpack') and not s._busy and not s.mine():
            s.cfg.insert('curpack', '')
            s.say('Windows or another app changed your pointer, so DeskHalo let go of its pack')

    @Slot(str)
    def apply(s, pid):
        if s._busy:
            s.again = pid
            return
        s._busy = pid
        s.say('')
        size = int(s.cfg.value('cursize') or 32)

        def go():
            try:
                if pid.startswith('user:'):
                    m = next((x for x in s._mine if x['id'] == pid), None)
                    if not m:
                        raise ValueError('That pack is gone')
                    files, title = m['files'], 'DeskHalo ' + m['name']
                else:
                    pk = cart.byid[pid]
                    out = os.path.join(s.d, pk.id)
                    files = None
                    try:
                        j = json.load(open(os.path.join(out, 'pack.json'), encoding='utf-8'))
                        if j.get('gen') == gen and all(os.path.exists(f) for f in j['files'].values()):
                            files = j['files']
                    except (OSError, ValueError, KeyError):
                        pass
                    files = files or build(pk, out)
                    title = 'DeskHalo ' + pk.name
                if boxed():
                    n = sysset(files, size)
                    if not n:
                        raise ValueError('Windows did not accept the pointers')
                    log.info('cursor pack %s on as system cursors (%d pointers)', pid, n)
                else:
                    s.backup()
                    s.write(files, title, size)
                s.done.emit(pid, '')
            except Exception as e:
                log.exception('applying cursors failed')
                s.done.emit('', f'Could not change the cursor: {e}')
        threading.Thread(target=go, daemon=True, name='cursors').start()

    def fin(s, pid, err):
        s._busy = ''
        nxt, s.again = s.again, ''
        if pid:
            s.cfg.insert('curpack', pid)
        s.say('' if pid else err)
        if nxt:
            s.apply(nxt)

    @Slot()
    def resize(s):
        pid = s.cfg.value('curpack') or ''
        if pid:
            s.apply(pid)
        elif on and not boxed():
            z = int(s.cfg.value('cursize') or 32)
            later(lambda: (sizeit(z), reload()), None, 'cursors')

    @Slot()
    def restore(s):
        later(sysback if boxed() else lambda: restore(s.d), None, 'cursors')
        s.cfg.insert('curpack', '')
        s.say('Windows cursors are back', temporary=True)

    @Slot(str)
    def bring(s, path):
        path = QUrl(path).toLocalFile() if path.startswith('file:') else path
        if not path:
            return

        def go():
            if not os.path.exists(path):
                return ''
            try:
                return f'Added {s.take(path)}'
            except Exception as e:
                log.warning('import failed: %s', e)
                return str(e)

        def done(r):
            if r:
                s.scan()
                s.say(r)
        later(go, done, 'cursorimport')

    @Slot()
    def pickfile(s):
        from PySide6.QtWidgets import QFileDialog
        p, _ = QFileDialog.getOpenFileName(None, 'Add a cursor pack', os.path.expanduser('~/Downloads'), 'Cursor packs (*.zip *.inf *.cur *.ani *.png);;All files (*)')
        if p:
            s.bring(p)

    @Slot()
    def pickdir(s):
        from PySide6.QtWidgets import QFileDialog
        p = QFileDialog.getExistingDirectory(None, 'Choose a folder of cursors', os.path.expanduser('~/Downloads'))
        if p:
            s.bring(p)

    def take(s, path):
        root = os.path.join(s.d, 'user')
        os.makedirs(root, exist_ok=True)
        base = re.sub(r'[^\w\- ]+', '', os.path.splitext(os.path.basename(path.rstrip('/\\')))[0]).strip()[:40] or 'My cursors'
        name, i = base, 2
        while os.path.exists(os.path.join(root, name)):
            name, i = f'{base} {i}', i + 1
        dst = os.path.join(root, name)
        os.makedirs(dst)
        try:
            src = []
            low = path.lower()
            if os.path.isdir(path):
                src = [os.path.join(a, f) for a, _, fs in os.walk(path) for f in fs]
            elif low.endswith('.zip'):
                with zipfile.ZipFile(path) as z:
                    for zi in z.infolist():
                        n = os.path.basename(zi.filename)
                        if zi.is_dir() or zi.file_size > 8_000_000:
                            continue
                        if not n.lower().endswith(('.cur', '.ani', '.inf', '.png')):
                            with z.open(zi) as a:
                                if a.read(4) != b'Xcur':
                                    continue
                        parts = [re.sub(r'[\\:*?"<>|]', '_', x) for x in re.split(r'[\\/]', zi.filename) if x not in ('', '.', '..')]
                        t = os.path.join(dst, '_in', *parts)
                        os.makedirs(os.path.dirname(t), exist_ok=True)
                        with z.open(zi) as a, open(t, 'wb') as b:
                            shutil.copyfileobj(a, b)
                        src.append(t)
            elif low.endswith('.inf'):
                src = [os.path.join(os.path.dirname(path), f) for f in os.listdir(os.path.dirname(path))]
            else:
                src = [path]
            files = s.map(src, dst)
            if not files:
                raise ValueError('No .cur, .ani, .png or Linux cursors were found there')
            shutil.rmtree(os.path.join(dst, '_in'), ignore_errors=True)
            with open(os.path.join(dst, 'pack.json'), 'w', encoding='utf-8') as f:
                json.dump(dict(name=name, files=files), f)
            return name
        except Exception:
            shutil.rmtree(dst, ignore_errors=True)
            raise

    def map(s, src, dst):
        xs = [p for p in src if not os.path.splitext(p)[1] or not p.lower().endswith(('.cur', '.ani', '.inf', '.png', '.json', '.txt', '.md'))]
        xs = [p for p in xs if os.path.isfile(p) and isx(p)]
        if xs:
            files = {}
            by = {os.path.basename(p).lower(): p for p in xs}
            for role, ns in xnames.items():
                p = next((by[x] for x in ns if x in by), None)
                if not p:
                    continue
                try:
                    got = xconv(p, role)
                except Exception as e:
                    log.debug('xcursor %s failed: %s', p, e)
                    got = None
                if got:
                    t = os.path.join(dst, cart.names[role] + got[1])
                    with open(t, 'wb') as f:
                        f.write(got[0])
                    files[role] = t
            if files:
                return files
        curs_ = [p for p in src if p.lower().endswith(('.cur', '.ani'))]
        pngs = [p for p in src if p.lower().endswith('.png')]
        infs = [p for p in src if p.lower().endswith('.inf')]
        chosen = {}
        for inf in infs:
            for role, fn in readinf(inf).items():
                hit = next((p for p in curs_ if os.path.basename(p).lower() == fn.lower()), None)
                if hit and role not in chosen:
                    chosen[role] = hit
        for p in curs_:
            r = guess(p)
            if r and r not in chosen:
                chosen[r] = p
        if not chosen and len(curs_) == 1:
            chosen['Arrow'] = curs_[0]
        if not chosen and pngs:
            for p in pngs:
                r = guess(p) or ('Arrow' if 'Arrow' not in chosen else None)
                if r and r not in chosen:
                    chosen[r] = p
        files = {}
        for role, p in chosen.items():
            if p.lower().endswith('.png'):
                im = QImage(p)
                if im.isNull():
                    continue
                side = max(im.width(), im.height())
                sq = QImage(side, side, QImage.Format.Format_ARGB32)
                sq.fill(0)
                pa = QPainter(sq)
                pa.drawImage(0, 0, im)
                pa.end()
                hot = (64, 64) if role in ('Wait', 'Crosshair', 'IBeam', 'SizeAll', 'SizeNS', 'SizeWE', 'SizeNWSE', 'SizeNESW', 'No') else (0, 0)
                data = cur([sq.scaled(n, n, Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation) for n in sizes], hot)
                t = os.path.join(dst, cart.names[role] + '.cur')
                with open(t, 'wb') as f:
                    f.write(data)
            else:
                t = os.path.join(dst, cart.names[role] + os.path.splitext(p)[1].lower())
                shutil.copyfile(p, t)
            files[role] = t
        return files

    @Slot(str)
    def drop(s, pid):
        m = next((x for x in s._mine if x['id'] == pid), None)
        if not m:
            return
        if s.cfg.value('curpack') == pid:
            s.restore()
        s._mine = [x for x in s._mine if x is not m]
        s.chg.emit()
        later(lambda: shutil.rmtree(m['dir'], ignore_errors=True), lambda _: s.scan(), 'cursors')


def accs():
    out = {}
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, acc) as h:
            for n in ('CursorType', 'CursorSize'):
                try:
                    out[n] = list(winreg.QueryValueEx(h, n))
                except OSError:
                    pass
    except OSError:
        pass
    return out


def sizeit(n):
    if not on:
        return
    n = max(32, min(256, int(n)))
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key) as h:
        winreg.SetValueEx(h, 'CursorBaseSize', 0, winreg.REG_DWORD, n)
    if not boxed():
        try:
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, acc) as h:
                winreg.SetValueEx(h, 'CursorSize', 0, winreg.REG_DWORD, max(1, min(15, n // 16 - 1)))
        except OSError:
            pass
    ctypes.windll.user32.SystemParametersInfoW(0x2029, 0, ctypes.c_void_p(n), 0x02 if boxed() else 0x01)


class pt(ctypes.Structure if on else object):
    _fields_ = [('x', ctypes.c_long), ('y', ctypes.c_long)] if on else []


def reload():
    if not on:
        return
    u = ctypes.windll.user32
    u.SystemParametersInfoW(0x57, 0, None, 0x02 if boxed() else 0x03)
    p = pt()
    if u.GetCursorPos(ctypes.byref(p)):
        u.SetCursorPos(p.x + 1, p.y)
        u.SetCursorPos(p.x, p.y)


ocr = dict(Arrow=32512, IBeam=32513, Wait=32514, Crosshair=32515, UpArrow=32516, NWPen=32631, SizeNWSE=32642, SizeNESW=32643, SizeWE=32644, SizeNS=32645,
           SizeAll=32646, No=32648, Hand=32649, AppStarting=32650, Help=32651, Pin=32671, Person=32672)


def sysset(files, size):
    if not on:
        return 0
    u = ctypes.windll.user32
    u.LoadImageW.restype = ctypes.c_void_p
    u.LoadImageW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_uint, ctypes.c_int, ctypes.c_int, ctypes.c_uint]
    u.LoadCursorFromFileW.restype = ctypes.c_void_p
    u.LoadCursorFromFileW.argtypes = [ctypes.c_wchar_p]
    u.SetSystemCursor.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    n = 0
    for role, f in files.items():
        i = ocr.get(role)
        if not i or not f or not os.path.exists(f):
            continue
        h = u.LoadImageW(None, f, 2, size, size, 0x10) or u.LoadCursorFromFileW(f)
        if h and u.SetSystemCursor(h, i):
            n += 1
    return n


def sysback():
    if on:
        ctypes.windll.user32.SystemParametersInfoW(0x57, 0, None, 0)


def names():
    return list(cart.roles) + ['', 'Scheme Source', 'CursorBaseSize']


def restore(d):
    if not on:
        return
    bk = os.path.join(d, 'backup.json')
    old = None
    try:
        old = json.load(open(bk, encoding='utf-8'))
    except (OSError, ValueError):
        pass
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key) as h:
        if old and not str(old.get('', [''])[0]).startswith(('Island ', 'DeskHalo ')):
            for n in names():
                v = old.get(n)
                try:
                    if v:
                        winreg.SetValueEx(h, n, 0, v[1], v[0])
                    else:
                        winreg.DeleteValue(h, n)
                except (OSError, TypeError, ValueError):
                    pass
        else:
            for role in cart.roles:
                winreg.SetValueEx(h, role, 0, winreg.REG_EXPAND_SZ, '')
            winreg.SetValueEx(h, '', 0, winreg.REG_SZ, 'Windows Default')
            winreg.SetValueEx(h, 'Scheme Source', 0, winreg.REG_DWORD, 2)
    if not boxed() and old is not None:
        a = old.get('_acc') or {}
        try:
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, acc) as h:
                for n in ('CursorType', 'CursorSize'):
                    try:
                        if n in a:
                            winreg.SetValueEx(h, n, 0, a[n][1], a[n][0])
                        else:
                            winreg.DeleteValue(h, n)
                    except OSError:
                        pass
        except OSError:
            pass
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key + r'\Schemes', 0, winreg.KEY_READ | winreg.KEY_SET_VALUE) as h:
                i = 0
                gone = []
                while True:
                    try:
                        n = winreg.EnumValue(h, i)[0]
                    except OSError:
                        break
                    if n.startswith(('Island ', 'DeskHalo ')):
                        gone.append(n)
                    i += 1
                for n in gone:
                    winreg.DeleteValue(h, n)
        except OSError:
            pass
    base = (old or {}).get('CursorBaseSize')
    if base:
        ctypes.windll.user32.SystemParametersInfoW(0x2029, 0, ctypes.c_void_p(int(base[0])), 0x02 if boxed() else 0x01)
    try:
        os.remove(bk)
    except OSError:
        pass
    reload()


def main():
    d = os.path.join(os.environ.get('APPDATA', os.path.expanduser('~')), 'island')
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as h:
            if str(winreg.QueryValueEx(h, '')[0]).startswith(('Island ', 'DeskHalo ')):
                restore(os.path.join(d, 'cursors'))
    except OSError:
        pass
    return 0
