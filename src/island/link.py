import os
import math
import re
import json
import time
import socket
import secrets
import logging
import threading
import mimetypes
import urllib.parse
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop

log = logging.getLogger('island.link')
here = os.path.dirname(os.path.abspath(__file__))


def lan():
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as k:
            k.connect(('10.255.255.255', 1))
            return k.getsockname()[0]
    except OSError:
        return '127.0.0.1'


def safe(n):
    n = os.path.basename(n.replace('\\', '/')).strip().strip('.')
    n = re.sub(r'[<>:"/\\|?*\x00-\x1f]', '_', n)[:150]
    return n or 'file'


namelock = threading.Lock()


def unique(d, n):
    # Also skips names another upload is still writing, and reserves the .part file before returning.
    b, e = os.path.splitext(n)
    with namelock:
        p, i = os.path.join(d, n), 1
        while os.path.exists(p) or os.path.exists(p + '.part'):
            p = os.path.join(d, f'{b} ({i}){e}')
            i += 1
        try:
            open(p + '.part', 'xb').close()
        except OSError:
            pass
        return p


def pick(xs, q):
    """The entry a request asks for. Without a number, or below 0, there is none."""
    i = int(q.get('i', ['-1'])[0])
    if i < 0:
        raise IndexError(i)
    return xs[i]


class srv(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = False


class hand(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    timeout = 60

    def log_message(s, *a):
        pass

    def send(s, code, body=b'', kind='application/json', extra=None):
        if isinstance(body, (dict, list)):
            body = json.dumps(body).encode()
        elif isinstance(body, str):
            body = body.encode()
        s.send_response(code)
        s.send_header('Content-Type', kind)
        s.send_header('Content-Length', str(len(body)))
        s.send_header('Cache-Control', 'no-store')
        s.send_header('X-Content-Type-Options', 'nosniff')
        s.send_header('Referrer-Policy', 'no-referrer')
        for k, v in (extra or {}).items():
            s.send_header(k, v)
        s.end_headers()
        if s.command != 'HEAD':
            s.wfile.write(body)

    def route(s):
        L = s.server.link
        u = urllib.parse.urlsplit(s.path)
        parts = u.path.strip('/').split('/')
        if not parts or not secrets.compare_digest(parts[0], L.tok):
            s.close_connection = True
            s.send(404, b'', 'text/plain', {'Connection': 'close'})
            return None, None, None
        p = '/'.join(parts[1:])
        if p not in ('', 'index.html', 'api/manifest', 'api/logo', 'api/pair', 'api/pairstart', 'api/paired') and not L.okpair(s.headers.get('Cookie', '')):
            s.close_connection = True
            s.send(401, {'pair': True}, 'application/json', {'Connection': 'close'})
            return None, None, None
        if p not in ('', 'index.html', 'api/manifest', 'api/logo', 'api/pair', 'api/pairstart', 'api/paired'):
            L.seen(s.client_address[0], s.headers.get('User-Agent', ''))
        return p, urllib.parse.parse_qs(u.query), L

    def do_GET(s):
        p, q, L = s.route()
        if L is None:
            return
        if p in ('', 'index.html'):
            s.send(200, L.page(), 'text/html; charset=utf-8', {'Content-Security-Policy': "default-src 'self' 'unsafe-inline' data: blob:"})
        elif p == 'api/paired':
            s.send(200, {'ok': L.okpair(s.headers.get('Cookie', '')), 'need': L.needpin()})
        elif p == 'api/wins':
            if not L.snap.get('ctl'):
                s.send(403, {'ok': False})
                return
            from . import pc
            ws = pc.windows()
            L.wpaths = {w['p'] for w in ws if w['p']}
            s.send(200, [dict(h=w['h'], t=w['t'], a=w['a'], min=w['min'], fg=w['fg'], p=urllib.parse.quote(w['p'])) for w in ws])
        elif p == 'api/wicon':
            f = urllib.parse.unquote(q.get('p', [''])[0])
            b = L.icon(f) if f in L.wpaths else b''
            if b:
                s.send(200, b, 'image/png', {'Cache-Control': 'max-age=86400'})
            else:
                s.send(404, b'', 'text/plain')
        elif p == 'api/state':
            s.send(200, {k: v for k, v in L.snap.items() if not k.startswith('_')})
        elif p == 'api/art':
            f = L.snap.get('_art', '')
            if f and os.path.isfile(f):
                with open(f, 'rb') as fh:
                    s.send(200, fh.read(), mimetypes.guess_type(f)[0] or 'image/jpeg')
            else:
                s.send(404, b'', 'text/plain')
        elif p == 'api/screen':
            if not L.snap.get('scr'):
                s.send(403, b'', 'text/plain')
                return
            try:
                w = min(max(int(q.get('w', ['720'])[0]), 200), 1600)
            except ValueError:
                w = 720
            b = L.screen(w)
            if b:
                s.send(200, b, 'image/jpeg')
            else:
                s.send(503, b'', 'text/plain')
        elif p == 'api/icon':
            try:
                f = pick(L.snap.get('_apps', []), q)[1]
            except (ValueError, IndexError):
                f = ''
            if f and os.path.isfile(f):
                with open(f, 'rb') as fh:
                    s.send(200, fh.read(), 'image/png', {'Cache-Control': 'max-age=3600'})
            else:
                s.send(404, b'', 'text/plain')
        elif p == 'api/manifest':
            s.send(200, {'name': 'DeskHalo Remote', 'short_name': 'DeskHalo', 'display': 'standalone', 'background_color': '#07070a', 'theme_color': '#07070a',
                         'start_url': f'/{L.tok}/', 'icons': [{'src': f'/{L.tok}/api/logo', 'sizes': '192x192', 'type': 'image/svg+xml'}]}, 'application/manifest+json')
        elif p == 'api/logo':
            s.send(200, logo, 'image/svg+xml', {'Cache-Control': 'max-age=86400'})
        elif p == 'api/lyrics':
            s.send(200, L.snap.get('_lyr') or {'k': '', 'l': [], 's': []})
        elif p == 'api/get':
            try:
                f = pick(L.files(), q)['p']
            except (ValueError, IndexError, KeyError):
                s.send(404, b'', 'text/plain')
                return
            s.file(f)
        else:
            s.send(404, b'', 'text/plain')

    def file(s, f):
        try:
            n = os.path.getsize(f)
            s.send_response(200)
            s.send_header('Content-Type', mimetypes.guess_type(f)[0] or 'application/octet-stream')
            s.send_header('Content-Length', str(n))
            s.send_header('Content-Disposition', "attachment; filename*=UTF-8''" + urllib.parse.quote(os.path.basename(f)))
            s.end_headers()
            with open(f, 'rb') as fh:
                while True:
                    b = fh.read(1 << 20)
                    if not b:
                        break
                    s.wfile.write(b)
        except OSError as e:
            log.debug('send file: %s', e)

    def do_POST(s):
        p, q, L = s.route()
        if L is None:
            return
        try:
            n = max(0, int(s.headers.get('Content-Length') or 0))
        except ValueError:
            n = 0
        if p == 'api/up':
            if n <= 0 or n > L.cap:
                s.send(413, {'ok': False})
                return
            name = safe(urllib.parse.unquote(q.get('name', ['file'])[0]))
            d = L.inbox()
            path = unique(d, name)
            tmp = path + '.part'
            left = n
            try:
                with open(tmp, 'wb') as fh:
                    while left > 0:
                        b = s.rfile.read(min(1 << 20, left))
                        if not b:
                            raise OSError('connection closed')
                        fh.write(b)
                        left -= len(b)
                os.replace(tmp, path)
            except OSError as e:
                try:
                    os.remove(tmp)
                except OSError:
                    pass
                log.warning('phone upload failed: %s', e)
                s.send(500, {'ok': False})
                return
            L.got.emit(path)
            if q.get('clip', ['0'])[0] == '1':
                L.act.emit('clipimg', path)
            s.send(200, {'ok': True, 'name': os.path.basename(path)})
            return
        if n > 1 << 20:
            s.send(413, {'ok': False})
            return
        try:
            body = json.loads(s.rfile.read(n) or b'{}')
        except ValueError:
            s.send(400, {'ok': False})
            return
        if p == 'api/pairstart':
            L.newpin()
            s.send(200, {'ok': not L.pinwait(), 'wait': L.pinwait()})
            return
        if p == 'api/pair' and isinstance(body, dict):
            k = L.trypin(str(body.get('pin', '')))
            if k:
                s.send(200, {'ok': True}, 'application/json', {'Set-Cookie': f'dhk={k}; Path=/; Max-Age=31536000; SameSite=Strict; HttpOnly'})
            else:
                s.send(200, {'ok': False, 'left': 5 - L.miss % 5 if L.pin and not L.pinwait() else 0, 'wait': L.pinwait()})
            return
        if p == 'api/in' and isinstance(body, dict):
            if not L.snap.get('ctl'):
                s.send(403, {'ok': False})
                return
            L.input(body)
            s.send(200, {'ok': True})
            return
        if p == 'api/do' and isinstance(body, dict) and isinstance(body.get('a'), str):
            if body['a'] == 'bat':
                try:
                    L.bat[s.client_address[0]] = int(body.get('v'))
                    L.newpeer.emit()
                except (TypeError, ValueError):
                    pass
            else:
                L.act.emit(body['a'], body.get('v'))
            s.send(200, {'ok': True})
        else:
            s.send(404, {'ok': False})


logo = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 192 192"><rect width="192" height="192" rx="44" fill="#07070a"/>'
        '<rect x="36" y="78" width="120" height="36" rx="18" fill="#fff"/><circle cx="136" cy="96" r="8" fill="#30d158"/></svg>')


def L_scr(s):
    return bool(s.snap.get('scr'))


class link(QObject):
    chg = Signal()
    act = Signal(str, 'QVariant')
    got = Signal(str)
    newpeer = Signal()
    live = prop(bool, 'live', chg)
    url = prop(str, 'url', chg)
    qr = prop(str, 'qr', chg)
    peers = prop('QVariantList', 'peers', chg)
    err = prop(str, 'err', chg)
    pincode = prop(str, 'pincode', chg)
    pinend = prop(float, 'pinend', chg)

    def __init__(s, cfg, d):
        super().__init__()
        s.cfg, s.d = cfg, d
        s._live, s._url, s._qr, s._peers, s._err = False, '', '', [], ''
        s._pincode, s._pinend = '', 0.0
        s.tok = ''
        s.http = None
        s.snap = {}
        s.cap = 8 << 30
        s.who = {}
        s.ringn = 0
        s.bat = {}
        s.shot = threading.Semaphore(2)
        s.pin = None
        s.miss, s.block, s.told = 0, 0.0, 0.0
        s.pinlock = threading.Lock()
        s.pushes = []
        s.wpaths = set()
        s.icons = {}
        try:
            with open(os.path.join(d, 'paired.json'), encoding='utf-8') as f:
                s.paired = dict.fromkeys(json.load(f))
        except (OSError, ValueError):
            s.paired = {}
        s.share = lambda: []
        s.read = lambda: {}
        s.tm = QTimer(interval=700, timeout=s.pull)
        s.newpeer.connect(s.peer)
        s.idle = QTimer(interval=60000, timeout=s.sleep)

    def inbox(s):
        d = s.cfg.value('linkdir') or ''
        if not d:
            dl = os.path.join(os.path.expanduser('~'), 'Downloads')
            d = os.path.join(dl if os.path.isdir(dl) else os.path.expanduser('~'), 'DeskHalo')
        os.makedirs(d, exist_ok=True)
        return d

    def files(s):
        return s.snap.get('_files', [])

    def needpin(s):
        v = s.cfg.value('linkpin')
        return True if v is None else bool(v)

    def okpair(s, ck):
        if not s.needpin():
            return True
        m = re.search(r'(?:^|;\s*)dhk=([A-Za-z0-9_\-]+)', ck or '')
        return bool(m) and m.group(1) in s.paired

    def pinwait(s):
        """Seconds until codes work again. After five wrong tries it takes 30 s, then twice as long each time, up to an hour."""
        return max(0, math.ceil(s.block - time.monotonic()))

    def newpin(s):
        with s.pinlock:
            if s.pinwait():
                return
            now = time.monotonic()
            old = s.pin and time.time() < s.pin[1]
            if old and now - s.told < 3:
                return
            s.told = now
            if not old:
                s.pin = [f'{secrets.randbelow(1000000):06d}', time.time() + 180]
                s._pincode, s._pinend = s.pin
            code = s.pin[0]
        if not old:
            s.chg.emit()
        s.act.emit('pin', code)

    def trypin(s, v):
        with s.pinlock:
            if s.pinwait() or not s.pin or time.time() > s.pin[1]:
                return ''
            good = secrets.compare_digest(v.strip().encode(), s.pin[0].encode())
            if good:
                s.miss = 0
            else:
                s.miss += 1
                if s.miss % 5:
                    return ''
                s.block = time.monotonic() + min(3600, 30 * 2 ** (s.miss // 5 - 1))
                log.warning('%d wrong phone codes, pairing waits %d s', s.miss, s.pinwait())
            s.pin = None
            s._pincode = ''
            if good:
                k = secrets.token_urlsafe(18)
                s.paired[k] = True
                s.savepair()
        s.chg.emit()
        if not good:
            return ''
        s.act.emit('paired', '')
        return k

    def savepair(s):
        try:
            with open(os.path.join(s.d, 'paired.json'), 'w', encoding='utf-8') as f:
                json.dump(list(s.paired)[-20:], f)
        except OSError:
            pass

    @Slot()
    def forget(s):
        s.paired = {}
        s.savepair()
        s.who = {}
        s.peer()

    def icon(s, f):
        if f in s.icons:
            return s.icons[f]
        b = b''
        try:
            from .apps import snap
            from PySide6.QtCore import QBuffer, QByteArray, QIODevice
            img = snap(f)
            if img is not None:
                ba = QByteArray()
                bf = QBuffer(ba)
                bf.open(QIODevice.WriteOnly)
                img.save(bf, 'PNG')
                bf.close()
                b = bytes(ba.data())
        except Exception as e:
            log.debug('window icon: %s', e)
        s.icons[f] = b
        return b

    @Slot(str)
    def push(s, t):
        t = (t or '').strip()
        if t:
            s.pushes = (s.pushes + [dict(id=secrets.token_hex(4), t=t[:4000])])[-10:]
            s.pull()

    def pull(s):
        try:
            st = s.read()
            fl = [x for x in s.share() if os.path.isfile(x.get('p', ''))][:40]
            st['files'] = [dict(n=os.path.basename(x['p']), mb=round(os.path.getsize(x['p']) / 1048576, 1), i=i, k=x.get('k', '')) for i, x in enumerate(fl)]
            st['_files'] = fl
            st['peers'] = len(s._peers)
            st['ring'] = s.ringn
            st['push'] = s.pushes[-1] if s.pushes else None
            s.snap = st
        except Exception as e:
            log.debug('phone state: %s', e)

    def seen(s, ip, ua):
        new = ip not in s.who
        s.who[ip] = (time.time(), ua)
        if new:
            s.newpeer.emit()

    def peer(s):
        s._peers = [dict(ip=ip, ua=s.kind(ua), bat=s.bat.get(ip, -1)) for ip, (t, ua) in s.who.items()]
        s.chg.emit()
        if s._peers:
            s.act.emit('joined', s._peers[-1]['ua'])

    @Slot()
    def ring(s):
        s.ringn += 1

    def kind(s, ua):
        u = ua.lower()
        return 'iPhone' if 'iphone' in u else 'iPad' if 'ipad' in u else 'Android phone' if 'android' in u else 'Phone'

    def sleep(s):
        if s._live and time.time() - max([t for t, _ in s.who.values()] + [s.t0]) > 60 * int(s.cfg.value('linkidle') or 30):
            log.info('phone link closed after being idle')
            s.toggle(False)

    @Slot(bool)
    def toggle(s, v):
        if v and not s._live:
            try:
                s.tok = secrets.token_urlsafe(12)
                s.http = None
                for port in list(range(47810, 47830)) + [0]:
                    try:
                        s.http = srv(('0.0.0.0', port), hand)
                        break
                    except OSError:
                        continue
                s.http.link = s
                threading.Thread(target=s.http.serve_forever, kwargs={'poll_interval': 0.5}, name='phone-link', daemon=True).start()
                ip = lan()
                s._url = f'http://{ip}:{s.http.server_address[1]}/{s.tok}/'
                s._qr = s.code(s._url)
                s._live, s._err, s.who, s._peers = True, '', {}, []
                s.t0 = time.time()
                s.pull()
                s.tm.start()
                s.idle.start()
                log.info('phone link on at %s:%d', ip, s.http.server_address[1])
            except Exception as e:
                log.warning('phone link failed: %s', e)
                s._err = f'Could not start: {e}'
                s._live = False
        elif not v and s._live:
            s.tm.stop()
            s.idle.stop()
            h, s.http = s.http, None
            s.tok = secrets.token_urlsafe(24)
            if h is not None:
                threading.Thread(target=lambda: (h.shutdown(), h.server_close()), name='phone-link-stop', daemon=True).start()
            s._live, s._url, s._qr, s._peers, s.who = False, '', '', [], {}
        s.chg.emit()

    def code(s, text):
        try:
            import segno
            import io
            b = io.BytesIO()
            segno.make(text, error='h').save(b, kind='svg', scale=8, border=2, dark='#000000', light='#ffffff')
            import base64
            return 'data:image/svg+xml;base64,' + base64.b64encode(b.getvalue()).decode()
        except Exception as e:
            log.warning('qr code failed: %s', e)
            return ''

    def stop(s):
        if s._live:
            s.toggle(False)

    def input(s, b):
        from . import win
        t = b.get('t')
        try:
            if t == 'm':
                win.mouse(dx=max(-4000, min(4000, float(b.get('x', 0)))), dy=max(-4000, min(4000, float(b.get('y', 0)))))
            elif t == 'c' and b.get('b') in ('left', 'right', 'middle', 'leftdown', 'leftup'):
                win.mouse(btn=b['b'])
            elif t == 'a':
                x, y = min(max(float(b.get('x', 0)), 0.0), 1.0), min(max(float(b.get('y', 0)), 0.0), 1.0)
                if L_scr(s):
                    win.mouse(ax=x, ay=y, btn=b.get('b', '') if b.get('b') in ('left', 'right', 'leftdown', 'leftup', '') else '')
            elif t == 'w':
                win.mouse(wheel=max(-2400, min(2400, int(b.get('y', 0)))), hw=max(-2400, min(2400, int(b.get('x', 0)))))
            elif t == 'k' and isinstance(b.get('k'), str):
                win.typed(key=b['k'][:40])
            elif t == 's' and isinstance(b.get('s'), str):
                win.typed(text=b['s'][:2000])
        except (TypeError, ValueError) as e:
            log.debug('phone input: %s', e)

    def screen(s, w):
        if not s.shot.acquire(timeout=2):
            return b''
        try:
            from . import win
            from PySide6.QtCore import QBuffer, QByteArray, QIODevice
            img = win.grab(w)
            if img is None:
                return b''
            ba = QByteArray()
            buf = QBuffer(ba)
            buf.open(QIODevice.WriteOnly)
            img.save(buf, 'JPG', 62)
            buf.close()
            return bytes(ba.data())
        except Exception as e:
            log.debug('phone screen: %s', e)
            return b''
        finally:
            s.shot.release()

    def page(s):
        with open(os.path.join(here, 'assets', 'phone.html'), encoding='utf-8') as f:
            return f.read()
