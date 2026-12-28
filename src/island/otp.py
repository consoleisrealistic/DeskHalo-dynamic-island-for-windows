"""Two-step sign-in codes (2FA). The keys are encrypted by Windows for this user, stay on this PC, and leave memory when the page locks."""
import os
import re
import hmac
import json
import time
import base64
import struct
import hashlib
import logging
import secrets
import threading
import urllib.parse

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QMimeData, QByteArray
from PySide6.QtGui import QGuiApplication, QImage

from . import win, wrt
from .base import prop, later, disk
from .lang import tr

log = logging.getLogger('island.otp')
algos = {'SHA1': hashlib.sha1, 'SHA256': hashlib.sha256, 'SHA512': hashlib.sha512}
steam = '23456789BCDFGHJKMNPQRTVWXY'
cols = ('#5e7bff', '#ff7a59', '#30d158', '#ff9f0a', '#bf5af2', '#40c8e0', '#ff375f', '#ffd60a')
binday = 7 * 86400


def clean(t):
    """A setup key as sites print it, with spaces and dashes, as plain base32. Raises when it is not one."""
    t = re.sub(r'[\s\-_=]', '', t or '').upper()
    if not re.fullmatch(r'[A-Z2-7]{8,}', t):
        raise ValueError('That is not a setup key')
    raw(t)
    return t


def raw(t):
    return base64.b32decode(t + '=' * (-len(t) % 8))


def code(x, now=None, ahead=0):
    """The code of an entry at a moment."""
    n = x['ct'] if x['k'] == 'hotp' else int((now or time.time()) // x['p']) + ahead
    d = hmac.new(raw(x['s']), struct.pack('>Q', n), algos[x['h']]).digest()
    o = d[-1] & 15
    v = struct.unpack('>I', d[o:o + 4])[0] & 0x7FFFFFFF
    if x['k'] == 'steam':
        out = ''
        for _ in range(5):
            v, r = divmod(v, 26)
            out += steam[r]
        return out
    return str(v % 10 ** x['d']).zfill(x['d'])


def make(s, n='', a='', k='totp', d=6, p=30, h='SHA1', ct=0):
    s, h = clean(s), str(h or 'SHA1').upper().replace('-', '')
    d, p, ct = int(d), int(p), int(ct)
    if h not in algos or not 4 <= d <= 10 or not 5 <= p <= 600 or ct < 0 or k not in ('totp', 'hotp', 'steam'):
        raise ValueError('This kind of code is not supported')
    return dict(s=s, n=str(n).strip()[:60], a=str(a).strip()[:120], k=k, d=5 if k == 'steam' else d, p=p, h=h, ct=ct)


def uri(t):
    """Reads an otpauth:// link."""
    u = urllib.parse.urlsplit(t.strip())
    if u.scheme.lower() != 'otpauth':
        raise ValueError('That is not a sign-in code')
    q = {k.lower(): v[0] for k, v in urllib.parse.parse_qs(u.query).items()}
    name = urllib.parse.unquote(u.path.lstrip('/'))
    iss, _, acc = name.rpartition(':')
    iss = q.get('issuer') or iss
    k = u.netloc.lower()
    if k == 'steam' or iss.lower() == 'steam':
        k = 'steam'
    return make(q.get('secret', ''), iss, acc, k, q.get('digits', 6), q.get('period', 30), q.get('algorithm', 'SHA1'), q.get('counter', 0))


def link(x):
    q = dict(secret=x['s'])
    if x['n']:
        q['issuer'] = x['n']
    if x['h'] != 'SHA1':
        q['algorithm'] = x['h']
    if x['d'] != 6 and x['k'] != 'steam':
        q['digits'] = x['d']
    if x['k'] == 'hotp':
        q['counter'] = x['ct']
    elif x['p'] != 30:
        q['period'] = x['p']
    lab = urllib.parse.quote((x['n'] + ':' if x['n'] else '') + x['a'], safe=':@')
    return f"otpauth://{x['k']}/{lab}?{urllib.parse.urlencode(q, quote_via=urllib.parse.quote)}"


def fields(b):
    """Protocol buffer fields: (number, value)."""
    i, out = 0, []

    def num():
        nonlocal i
        v = z = 0
        while True:
            c = b[i]
            i += 1
            v |= (c & 127) << z
            z += 7
            if c < 128:
                return v
    while i < len(b):
        t = num()
        if t & 7 == 0:
            out.append((t >> 3, num()))
        elif t & 7 == 2:
            n = num()
            out.append((t >> 3, b[i:i + n]))
            i += n
        else:
            raise ValueError('That export cannot be read')
    return out


def moved(t):
    """Accounts in a QR code made by "Transfer accounts" in Google Authenticator."""
    d = urllib.parse.parse_qs(urllib.parse.urlsplit(t).query).get('data', [''])[0].replace(' ', '+')
    out = []
    for k, v in fields(base64.b64decode(d + '=' * (-len(d) % 4))):
        if k == 1:
            f = dict(fields(v))
            name, iss = f.get(2, b'').decode('utf-8', 'replace'), f.get(3, b'').decode('utf-8', 'replace')
            if not iss and ':' in name:
                iss, name = name.split(':', 1)
            elif iss and name.startswith(iss + ':'):
                name = name[len(iss) + 1:]
            out.append(make(base64.b32encode(f.get(1, b'')).decode().rstrip('='), iss, name, 'hotp' if f.get(6) == 1 else 'totp', 8 if f.get(5) == 2 else 6, 30, {2: 'SHA256', 3: 'SHA512'}.get(f.get(4), 'SHA1'), f.get(7, 0)))
    return out


def every(t):
    """All accounts in a piece of text."""
    out = []
    for m in re.findall(r'otpauth(?:-migration)?://[^\s"\'<>\\]+', t):
        try:
            out += moved(m) if m.startswith('otpauth-m') else [uri(m)]
        except (ValueError, IndexError, KeyError) as e:
            log.info('an account could not be read: %s', type(e).__name__)
    return out


def seal(data, pw):
    from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
    salt, iv = secrets.token_bytes(16), secrets.token_bytes(12)
    key = hashlib.scrypt(pw.encode(), salt=salt, n=32768, r=8, p=1, maxmem=80_000_000, dklen=32)
    e = Cipher(algorithms.AES(key), modes.GCM(iv)).encryptor()
    e.authenticate_additional_data(b'deskhalo codes 1')
    ct = e.update(data) + e.finalize()
    return json.dumps(dict(app='DeskHalo codes', v=1, salt=salt.hex(), iv=iv.hex(), tag=e.tag.hex(), data=base64.b64encode(ct).decode())).encode()


def unseal(blob, pw):
    from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
    j = json.loads(blob)
    key = hashlib.scrypt(pw.encode(), salt=bytes.fromhex(j['salt']), n=32768, r=8, p=1, maxmem=80_000_000, dklen=32)
    e = Cipher(algorithms.AES(key), modes.GCM(bytes.fromhex(j['iv']), bytes.fromhex(j['tag']))).decryptor()
    e.authenticate_additional_data(b'deskhalo codes 1')
    return e.update(base64.b64decode(j['data'])) + e.finalize()


class otp(QObject):
    chg = Signal()
    tick = Signal()
    later = Signal(object)

    open = prop(bool, 'open', chg)
    count = prop(int, 'count', chg)
    busy = prop(str, 'busy', chg)
    msg = prop(str, 'msg', chg)
    bad = prop(bool, 'bad', chg)
    rows = prop('QVariantList', 'rows', chg)
    bin = prop('QVariantList', 'bin', chg)
    found = prop('QVariantList', 'found', chg)
    key = prop('QVariantMap', 'key', chg)
    copied = prop(str, 'copied', chg)
    hello = prop(bool, 'hello', chg)
    codes = prop('QVariantMap', 'codes', tick)
    now = prop(float, 'now', tick)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s.p = os.path.join(h.st.d, 'codes.bin')
        s._open, s._count, s._busy, s._msg, s._bad = False, 0, '', '', False
        s._rows, s._bin, s._found, s._key, s._copied, s._codes, s._now = [], [], [], {}, '', {}, time.time()
        s._hello = False
        s.xs, s.new, s.broken, s.file = [], [], False, b''
        # new_ is what is still on its way to the disk; turn changes with every lock, so a slow answer cannot open the page again.
        s.new_, s.opening, s.turn = None, False, 0
        # A Windows dialog is in front: the page may close behind it, but nothing locks meanwhile.
        s.dlg = False
        s.wid = lambda: 0
        s.later.connect(lambda f: f())
        s.tm = QTimer(s, interval=1000, timeout=s.beat)
        s.off = QTimer(s, singleShot=True, timeout=s.lock)
        s.wipe = QTimer(s, singleShot=True, interval=30000, timeout=s.clear)
        s.mt = QTimer(s, singleShot=True, interval=5000, timeout=s.hush)
        s.kt = QTimer(s, singleShot=True, interval=60000, timeout=s.unkey)
        s._count = int(h.st.get('codes', {}).get('n', 0) or 0)

    # Storage

    def load(s):
        t = s.new_
        try:
            if t is None:
                with open(s.p, 'rb') as f:
                    t = win.crypt(f.read(), False)
        except FileNotFoundError:
            return []
        old = time.time() - binday
        return [x for x in json.loads(t.decode('utf-8'))['x'] if not x.get('gone') or x['gone'] > old]

    def save(s):
        if s.broken:
            s.say(tr('The codes could not be read, so nothing is saved over them'), True)
            return False
        t = s.new_ = json.dumps(dict(v=1, x=s.xs)).encode('utf-8')

        def go():
            data = win.crypt(t, True)
            with open(s.p + '.tmp', 'wb') as f:
                f.write(data)
                f.flush()
                os.fsync(f.fileno())
            if os.path.exists(s.p):
                os.replace(s.p, s.p + '.bak')
            os.replace(s.p + '.tmp', s.p)
            if s.new_ is t:
                s.new_ = None

        def safe():
            try:
                go()
            except Exception as e:
                log.error('codes were not saved: %s', type(e).__name__)
                s.later.emit(lambda: s.say(tr('Could not save. Check the free space on your drive'), True))
        disk.put(s.p, safe)
        s._count = sum(1 for x in s.xs if not x.get('gone'))
        s.h.st.put('codes', dict(s.h.st.get('codes', {}), n=s._count))
        return True

    # Lock and unlock

    def say(s, t, bad=False):
        s._msg, s._bad = t, bad
        s.mt.start()
        s.chg.emit()

    def hush(s):
        s._msg = ''
        s.chg.emit()

    @Slot()
    def warm(s):
        """The page is on screen: find out whether Windows Hello can be asked."""
        if not s._hello and not s.demo:
            threading.Thread(target=lambda: (lambda v: s.later.emit(lambda: s.sethello(v)))(wrt.canhello()), name='hello', daemon=True).start()

    def sethello(s, v):
        s._hello = v
        s.chg.emit()

    def ask(s, why, then, page=True):
        """Runs `then` once Windows Hello says yes, or right away when it is off."""
        if s._busy:
            return
        # The saved mark counts too, so changing the setting some other way does not open the door.
        if s.demo or not (s.h.cfg.value('codeshello') or s.h.st.get('codes', {}).get('hello')):
            then()
            return
        s._busy, s.dlg = 'hello', True
        s.chg.emit()
        hw = int(s.wid() or 0)

        def go():
            try:
                yes = wrt.askhello(hw, why) if wrt.canhello() else None
            except Exception as e:
                yes = False
                log.warning('windows hello: %s', e)

            def back():
                s._busy, s.dlg = '', False
                if page:
                    s.h.islandpage.emit('codes')
                if yes:
                    s._hello = True
                    then()
                elif yes is None:
                    # Hello is not set up here. The keys are still locked to this Windows account.
                    s._hello = False
                    if s._count and s.h.st.get('codes', {}).get('hello'):
                        s.say(tr('Windows Hello is not available now, so the codes stay locked'), True)
                    else:
                        then()
                else:
                    s.say(tr('Windows did not confirm it is you'), True)
                s.chg.emit()
            s.later.emit(back)
        threading.Thread(target=go, name='hello', daemon=True).start()

    @Slot()
    def unlock(s):
        if not s._open:
            s.ask(tr('Show your sign-in codes'), s.enter)

    def enter(s):
        if s._open or s.opening:
            return
        s.opening = True
        turn = s.turn

        def go():
            try:
                return s.load(), ''
            except Exception as e:
                return [], type(e).__name__

        def done(r):
            s.opening = False
            if turn == s.turn and r:
                s.opened(*r)
        later(go, done, 'codes')

    def opened(s, xs, bad):
        s.xs, s.broken = xs, bool(bad)
        if bad:
            log.error('codes unreadable: %s', bad)
            s.say(tr('The codes cannot be opened. They only open in the Windows account that saved them'), True)
            return
        s._open = True
        if s.h.cfg.value('codeshello') and s._hello:
            s.h.st.put('codes', dict(n=s._count, hello=True))
        s.touch()
        s.tm.start()
        s.fill()

    @Slot(bool)
    def guard(s, v):
        """Windows Hello on or off. Turning it off needs one more yes."""
        def done():
            s.h.st.put('codes', dict(n=s._count, hello=False))
            s.h.put('codeshello', False)
        if v:
            s.h.put('codeshello', True)
        else:
            s.ask(tr('Turn off Windows Hello for codes'), done, False)

    @Slot()
    def lock(s):
        s.turn += 1
        s.tm.stop()
        s.off.stop()
        s.xs, s.new, s.file = [], [], b''
        s._msg = ''
        s._open, s._rows, s._bin, s._found, s._key, s._codes = False, [], [], [], {}, {}
        s.tick.emit()
        s.chg.emit()

    @Slot()
    def touch(s):
        """Someone is using the page: the time until it locks starts again."""
        s.off.start(max(1, int(s.h.cfg.value('codesmin') or 2)) * 60000)

    @Slot(bool)
    def seen(s, v):
        """The page came on screen or left it. Hidden, it locks after half a minute."""
        if v:
            s.warm()
            # With nothing saved there is nothing to protect: go straight to adding.
            if not s._open and not s._count:
                later(lambda: not os.path.exists(s.p), lambda free: free and not s._count and s.enter(), 'codes')
            if s._open:
                s.touch()
                s.tm.start()
                s.beat()
        elif not s.dlg:
            s.tm.stop()
            s.unkey()
            if s._open:
                s.off.start(30000)

    # What the page shows

    def fill(s):
        live = sorted((x for x in s.xs if not x.get('gone')), key=lambda x: not x.get('fav'))
        s._rows = [dict(id=x['id'], n=x['n'], a=x['a'], k=x['k'], d=x['d'], p=x['p'], h=x['h'], col=x.get('col') or cols[0], fav=bool(x.get('fav')), g=x.get('g', ''), note=x.get('note', '')) for x in live]
        s._bin = [dict(id=x['id'], n=x['n'], a=x['a'], days=max(1, round((x['gone'] + binday - time.time()) / 86400))) for x in s.xs if x.get('gone')]
        s._count = len(live)
        s.beat()
        s.chg.emit()

    def beat(s):
        s._now = time.time()
        s._codes = {x['id']: dict(c=code(x, s._now), n='' if x['k'] == 'hotp' else code(x, s._now, 1), left=0 if x['k'] == 'hotp' else x['p'] - s._now % x['p']) for x in s.xs if not x.get('gone')}
        s.tick.emit()

    def at(s, i):
        return next((x for x in s.xs if x['id'] == i), None)

    # Adding

    def hold(s, rows, none):
        have = {x['s'] for x in s.xs if not x.get('gone')}
        s.new = [x for x in rows]
        s._found = [dict(n=x['n'], a=x['a'], dup=x['s'] in have) for x in rows]
        if rows:
            s._msg = ''
            s.chg.emit()
        else:
            s.say(none, True)

    @Slot()
    def scan(s):
        """Looks for a QR code on every screen."""
        if s._busy or not s._open:
            return
        s._busy = 'scan'
        s.chg.emit()
        s.touch()
        pics = [x.grabWindow(0).toImage() for x in QGuiApplication.screens()]
        s.look(pics, tr('No sign-in QR code on your screen. Open the page that shows it and try again'))

    def look(s, pics, none):
        def go():
            from . import qrread
            rows, any_ = [], False
            for p in pics:
                try:
                    ts = qrread.read(p)
                except Exception as e:
                    log.warning('qr search failed: %s', type(e).__name__)
                    ts = []
                any_ = any_ or bool(ts)
                rows += every('\n'.join(ts))
            s.later.emit(lambda: (setattr(s, '_busy', ''), s.hold(rows, tr('That QR code is not for sign-in codes') if any_ else none)))
        threading.Thread(target=go, name='qr', daemon=True).start()

    @Slot(str)
    def file_(s, url):
        """A picture with a QR code, a DeskHalo backup, or a text file with otpauth links."""
        from PySide6.QtCore import QUrl
        p = QUrl(url).toLocalFile() if url.startswith('file:') else url
        if not s._open or not p:
            return
        s.touch()
        def go():
            img = QImage(p)
            if not img.isNull():
                return img, b''
            if os.path.getsize(p) > 5_000_000:
                raise OSError('too big')
            with open(p, 'rb') as f:
                return None, f.read()
        later(go, s.fed, 'codesfile')

    def fed(s, r):
        if not s._open:
            return
        if r is None:
            s.say(tr('That file cannot be read'), True)
            return
        img, b = r
        if img is not None:
            s._busy = 'scan'
            s.chg.emit()
            s.look([img], tr('No QR code in this picture'))
            return
        if b'"DeskHalo codes"' in b[:200]:
            s.file = b
            s._key = dict(ask='import')
            s.chg.emit()
            return
        s.hold(every(b.decode('utf-8', 'replace')), tr('No sign-in codes in this file'))

    @Slot(result=str)
    def pick(s):
        from PySide6.QtWidgets import QFileDialog
        s.dlg = True
        s.off.stop()
        p, _ = QFileDialog.getOpenFileName(None, tr('Open a QR picture or a backup'), '', 'QR, backup (*.png *.jpg *.jpeg *.webp *.bmp *.dhcodes *.txt *.json);;All (*.*)')
        s.dlg = False
        s.h.islandpage.emit('codes')
        if p:
            s.file_(p)
        return p

    @Slot('QVariantMap', result=bool)
    def add(s, m):
        """By hand: a setup key, or a whole otpauth link in its place."""
        if not s._open:
            return False
        s.touch()
        t = str(m.get('s', '')).strip()
        try:
            if t.lower().startswith('otpauth'):
                rows = every(t)
                if not rows:
                    raise ValueError('That is not a sign-in code')
                s.hold(rows, '')
                return True
            x = make(t, m.get('n', ''), m.get('a', ''), str(m.get('k') or 'totp'), m.get('d') or 6, m.get('p') or 30, m.get('h') or 'SHA1', m.get('ct') or 0)
        except (ValueError, TypeError, base64.binascii.Error) as e:
            s.say(tr(str(e)) if str(e).startswith(('That', 'This')) else tr('That is not a setup key'), True)
            return False
        s.new = [x]
        return s.keep()

    @Slot(result=bool)
    def keep(s):
        """Saves what was found."""
        if not s._open or not s.new:
            return False
        have = {x['s'] for x in s.xs if not x.get('gone')}
        n = 0
        for x in s.new:
            if x['s'] in have:
                continue
            x.update(id=secrets.token_hex(6), col=cols[sum((x['n'] or x['a']).encode()) % len(cols)], at=time.time())
            s.xs.append(x)
            have.add(x['s'])
            n += 1
        s.new, s._found = [], []
        ok = s.save() if n else True
        if n and ok:
            s.say('')
        elif not n:
            s.say(tr('You already have this one'), True)
        s.fill()
        return ok

    @Slot()
    def cancel(s):
        s.new, s._found, s.file = [], [], b''
        s.unkey()

    # Changing

    @Slot(str, 'QVariantMap')
    def edit(s, i, m):
        x = s.at(i)
        if not s._open or not x:
            return
        s.touch()
        for k, n in (('n', 60), ('a', 120), ('g', 30), ('note', 300)):
            if k in m:
                x[k] = str(m[k]).strip()[:n]
        if 'fav' in m:
            x['fav'] = bool(m['fav'])
        if 'col' in m and re.fullmatch(r'#[0-9a-fA-F]{6}', str(m['col'])):
            x['col'] = str(m['col'])
        if x['k'] == 'totp':
            if int(m.get('d') or 0) in (6, 7, 8):
                x['d'] = int(m['d'])
            if int(m.get('p') or 0) in (15, 30, 60, 90):
                x['p'] = int(m['p'])
            if m.get('h') in algos:
                x['h'] = m['h']
        s.save()
        s.fill()

    @Slot(str, int)
    def move(s, i, d):
        live = [x for x in s.xs if not x.get('gone')]
        a = next((k for k, x in enumerate(live) if x['id'] == i), -1)
        if a < 0 or not 0 <= a + d < len(live):
            return
        live.insert(a + d, live.pop(a))
        s.xs = live + [x for x in s.xs if x.get('gone')]
        s.save()
        s.fill()

    @Slot(str)
    def remove(s, i):
        x = s.at(i)
        if x:
            x['gone'] = time.time()
            s.touch()
            s.save()
            s.fill()

    @Slot(str)
    def restore(s, i):
        x = s.at(i)
        if x:
            x.pop('gone', None)
            s.save()
            s.fill()

    @Slot(str)
    def purge(s, i):
        """Deletes for good, from the spare copy too."""
        s.xs = [x for x in s.xs if x['id'] != i or not x.get('gone')]
        if s.save():
            disk.put(s.p + '.bak', lambda: os.path.exists(s.p + '.bak') and os.remove(s.p + '.bak'))
        s.fill()

    @Slot(str)
    def next(s, i):
        """Counter codes move on only when asked."""
        x = s.at(i)
        if x and x['k'] == 'hotp':
            x['ct'] += 1
            s.save()
            s.fill()

    # Using

    @Slot(str)
    def copy(s, i):
        x = s.at(i)
        if not s._open or not x:
            return
        s.touch()
        t = code(x)
        s.h.clip.skip = t
        if not win.hush(t):
            m = QMimeData()
            m.setText(t)
            # Windows leaves this out of Win + V and out of the cloud clipboard.
            for k in ('ExcludeClipboardContentFromMonitorProcessing', 'CanIncludeInClipboardHistory', 'CanUploadToCloudClipboard'):
                m.setData(f'application/x-qt-windows-mime;value="{k}"', QByteArray(b'\0\0\0\0'))
            QGuiApplication.clipboard().setMimeData(m)
        s.last = t
        s._copied = i
        s.wipe.start()
        s.chg.emit()

    def clear(s):
        cb = QGuiApplication.clipboard()
        if getattr(s, 'last', '') and cb.text() == s.last:
            cb.clear()
        s.last, s._copied = '', ''
        s.chg.emit()

    @Slot(str)
    def reveal(s, i):
        """Shows the setup key and its QR code, to put the account on a phone too. Always asks first."""
        x = s.at(i)
        if s._open and x:
            s.touch()
            s.ask(tr('Show the setup key'), lambda: s.setkey(dict(id=i, s=' '.join(x['s'][k:k + 4] for k in range(0, len(x['s']), 4)), qr=s.h.link.code(link(x)))))

    def setkey(s, d):
        s._key = d
        s.kt.start()
        s.chg.emit()

    @Slot()
    def unkey(s):
        if s._key:
            s._key = {}
            s.chg.emit()

    # Backup

    @Slot()
    def backup(s):
        if s._open and s._count:
            s.ask(tr('Make a backup of your codes'), lambda: s.setkey(dict(ask='export')))

    @Slot(str)
    def password(s, pw):
        """The password for the backup that is being made or opened."""
        what = s._key.get('ask')
        if not s._open or s._busy or not what:
            return
        if what == 'export':
            if len(pw) < 8:
                s.say(tr('Use at least 8 characters'), True)
                return
            from PySide6.QtWidgets import QFileDialog
            s.dlg = True
            s.off.stop()
            p, _ = QFileDialog.getSaveFileName(None, tr('Save the backup'), f'DeskHalo codes {time.strftime("%Y-%m-%d")}.dhcodes', 'DeskHalo codes (*.dhcodes)')
            s.dlg = False
            s.touch()
            s.h.islandpage.emit('codes')
            if p:
                s.write(p, pw)
            return
        b = s.file
        s._busy = 'open'
        s.chg.emit()

        def go():
            try:
                rows = [make(x['s'], x['n'], x['a'], x['k'], x['d'], x['p'], x['h'], x['ct']) | {k: x[k] for k in ('col', 'g', 'fav', 'note') if k in x} for x in json.loads(unseal(b, pw))]
            except Exception as e:
                log.info('backup not opened: %s', type(e).__name__)
                rows = None

            def back():
                s._busy = ''
                if rows is None:
                    s.say(tr('Wrong password, or the file is damaged'), True)
                else:
                    s._key, s.file = {}, b''
                    s.hold(rows, tr('No sign-in codes in this file'))
            s.later.emit(back)
        threading.Thread(target=go, name='unseal', daemon=True).start()

    def write(s, p, pw):
        rows = [{k: v for k, v in x.items() if k not in ('id', 'at', 'gone')} for x in s.xs if not x.get('gone')]
        s._busy = 'save'
        s.chg.emit()

        def go():
            try:
                with open(p, 'wb') as f:
                    f.write(seal(json.dumps(rows).encode(), pw))
                ok = True
            except Exception as e:
                log.warning('backup not written: %s', type(e).__name__)
                ok = False
            s.later.emit(lambda: (setattr(s, '_busy', ''), setattr(s, '_key', {}) if ok else None, s.say(tr('Backup saved. Keep the password safe, nobody can open it without it') if ok else tr('The backup could not be saved'), not ok)))
        threading.Thread(target=go, name='seal', daemon=True).start()
