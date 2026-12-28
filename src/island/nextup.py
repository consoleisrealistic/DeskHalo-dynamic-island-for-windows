"""What plays next on Spotify. Uses the person's own Spotify app id; the sign-in is kept in the encrypted vault."""
import re
import json
import time
import logging
import threading
import urllib.error
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QUrl
from PySide6.QtGui import QDesktopServices

from .base import prop
from .lang import tr

log = logging.getLogger('island.nextup')
api, acc, port = 'https://api.spotify.com/v1', 'https://accounts.spotify.com', 8898
back = f'http://127.0.0.1:{port}/callback'
scope = 'user-read-playback-state user-modify-playback-state user-read-currently-playing'
done = ('<!doctype html><meta charset=utf-8><title>DeskHalo</title><body style="background:#0b0b0d;color:#f2f2f4;font:16px Segoe UI,sans-serif;display:grid;place-items:center;height:100vh;margin:0">'
        '<div style="text-align:center"><h2>%s</h2><p style="color:#a4a4ab">You can close this tab and go back to DeskHalo.</p></div>')


def where(u):
    """Host and port to listen on for a redirect address, or None when it is not on this PC."""
    p = urllib.parse.urlparse(u)
    try:
        return ('127.0.0.1', p.port or 80) if p.scheme == 'http' and p.hostname in ('127.0.0.1', 'localhost') else None
    except ValueError:
        return None


class nope(OSError):
    def __init__(s, code, text=''):
        super().__init__(f'{code} {text}'.strip())
        s.code = code


def song(x):
    """A track or an episode, as the list shows it."""
    im = (x.get('album') or {}).get('images') or x.get('images') or []
    im = sorted((i for i in im if i.get('url')), key=lambda i: abs((i.get('width') or 300) - 160))
    by = ', '.join(a.get('name', '') for a in x.get('artists') or []) or (x.get('show') or {}).get('name', '')
    return dict(id=x.get('uri') or x.get('name', ''), t=x.get('name') or '', a=by, d=int((x.get('duration_ms') or 0) / 1000), u=im[0]['url'] if im else '')


class nextup(QObject):
    chg = Signal()
    got = Signal(object)

    rows = prop('QVariantList', 'rows', chg)
    linked = prop(bool, 'linked', chg)
    have = prop(bool, 'have', chg)
    busy = prop(bool, 'busy', chg)
    msg = prop(str, 'msg', chg)
    mine = prop(bool, 'mine', chg)
    uri = prop(str, 'uri', chg)
    stuck = prop(bool, 'stuck', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._rows, s._busy, s._msg, s._uri, s._stuck, s.box = [], False, '', h.vt.get('spback') or back, False, None
        s._have = bool(h.vt.get('spid'))
        s._linked = bool(h.vt.get('spref')) or demo
        s._mine = False
        s.tok, s.exp, s.want, s.gen, s.rest = '', 0.0, set(), 0, 0.0
        s.lock, s.quit = threading.Lock(), threading.Event()
        s.got.connect(lambda f: f())
        s.tm = QTimer(s, interval=20000, timeout=s.load)
        s.soon = QTimer(s, singleShot=True, interval=900, timeout=s.load)
        h.media.swap.connect(s.moved)
        h.media.chg.connect(s.who)

    def who(s):
        v = s.demo or 'spotify' in getattr(s.h.media, 'app', '')
        if v != s._mine:
            s._mine = v
            s.chg.emit()
            if v and s.want:
                s.soon.start()

    def moved(s):
        """The song changed: the first row leaves right away, the real list follows."""
        s.who()
        if s._rows and s._rows[0]['t'] == s.h.media._title:
            s._rows = s._rows[1:]
            s.chg.emit()
        if s.want:
            s.soon.start()

    @Slot(str, bool)
    def look(s, who, v):
        """Something that shows the list came on screen or left it."""
        (s.want.add if v else s.want.discard)(who)
        s.who()
        if s.want and not s.tm.isActive():
            s.tm.start()
            s.load()
        elif not s.want:
            s.tm.stop()

    # Talking to Spotify

    def post(s, **kv):
        rq = urllib.request.Request(acc + '/api/token', data=urllib.parse.urlencode(dict(kv, client_id=s.h.vt.get('spid'))).encode(), headers={'Content-Type': 'application/x-www-form-urlencoded'})
        with urllib.request.urlopen(rq, timeout=12) as r:
            return json.loads(r.read())

    def grant(s):
        with s.lock:
            if s.tok and time.time() < s.exp - 60:
                return s.tok
            try:
                r = s.post(grant_type='refresh_token', refresh_token=s.h.vt.get('spref'))
            except urllib.error.HTTPError as e:
                if e.code in (400, 401):
                    raise nope(401, 'signed out')
                raise
            s.tok, s.exp = r['access_token'], time.time() + int(r.get('expires_in', 3600))
            if r.get('refresh_token'):
                s.got.emit(lambda v=r['refresh_token']: s.h.vt.put(spref=v))
            return s.tok

    def call(s, way, path, **q):
        if time.time() < s.rest:
            raise nope(429)
        u = api + path + ('?' + urllib.parse.urlencode(q) if q else '')
        rq = urllib.request.Request(u, method=way, data=b'' if way != 'GET' else None, headers={'Authorization': 'Bearer ' + s.grant()})
        try:
            with urllib.request.urlopen(rq, timeout=10) as r:
                b = r.read()
                return json.loads(b) if b.strip().startswith(b'{') else {}
        except urllib.error.HTTPError as e:
            if e.code == 429:
                s.rest = time.time() + min(600, int(e.headers.get('Retry-After') or 30))
            if e.code == 401:
                s.tok = ''
            raise nope(e.code, e.read(200).decode('utf-8', 'replace'))

    def why(s, e):
        c = getattr(e, 'code', 0)
        if c == 401:
            return tr('Spotify signed you out. Connect again')
        if c == 403:
            return tr('Spotify allows this only with Premium, for people added to your Spotify app')
        if c == 404:
            return tr('Play something on Spotify first')
        if c == 429:
            return tr('Spotify asked for a short break')
        return tr('Could not reach Spotify')

    @Slot()
    def load(s):
        if s.demo:
            s.fake()
            return
        if not s._linked or not s._mine:
            return
        s.gen += 1
        gen = s.gen

        def go():
            rows, err = None, ''
            try:
                rows = [song(x) for x in s.call('GET', '/me/player/queue').get('queue') or [] if x]
                # Spotify fills a short queue by repeating the same song.
                seen, out = set(), []
                for x in rows:
                    if x['id'] not in seen:
                        seen.add(x['id'])
                        out.append(x)
                rows = out[:20]
                pics = s.h.live.pics
                for x in rows:
                    x['p'] = pics.have([x['u']])[0] if x['u'] else ''
                s.got.emit(lambda: s.show(gen, [dict(x) for x in rows], ''))
                miss = [x for x in rows if x['u'] and not x['p']]
                for x in miss:
                    x['p'] = pics.want([x['u']])[0]
                if not miss:
                    return
            except Exception as e:
                log.info('queue: %s', str(e)[:120])
                err = s.why(e)
                if getattr(e, 'code', 0) == 401:
                    s.got.emit(s.cut)
            s.got.emit(lambda: s.show(gen, rows, err))
        threading.Thread(target=go, name='nextup', daemon=True).start()

    def show(s, gen, rows, err):
        if gen != s.gen:
            return
        if rows is not None:
            s._rows = rows
        s._msg = err
        s.chg.emit()

    def fake(s):
        from . import media
        n = len(media.fake)
        if not s._rows:
            s._rows = [dict(id=f'demo{k}', t=t, a=a, d=int(d), p='', u='') for k, (t, a, d, c) in ((k, media.fake[k % n]) for k in range(s.h.media.idx + 1, s.h.media.idx + 9))]
        s.chg.emit()

    def run(s, fn):
        def go():
            try:
                fn()
                s.got.emit(s.soon.start)
            except Exception as e:
                log.info('spotify: %s', str(e)[:120])
                s.got.emit(lambda w=s.why(e): (setattr(s, '_msg', w), s.chg.emit()))
        threading.Thread(target=go, name='nextup', daemon=True).start()

    @Slot(int)
    def jump(s, i):
        """Goes to a song in the list, the way pressing next that many times would."""
        if not 0 <= i < len(s._rows):
            return
        s._rows = s._rows[i + 1:]
        s.chg.emit()
        if s.demo:
            s.h.media.load(s.h.media.idx + i + 1)
            return

        def go():
            for _ in range(i + 1):
                s.call('POST', '/me/player/next')
                time.sleep(.12)
        s.run(go)

    @Slot(int)
    def top(s, i):
        """Plays a song right after this one."""
        if not 0 < i < len(s._rows):
            return
        r = list(s._rows)
        x = r.pop(i)
        s._rows = [x] + r
        s.chg.emit()
        if not s.demo:
            s.run(lambda: s.call('POST', '/me/player/queue', uri=x['id']))

    # Signing in

    @Slot(str)
    def creds(s, cid):
        cid = cid.strip()
        if cid != s.h.vt.get('spid'):
            s.h.vt.put(spid=cid, spref='')
            s._linked, s.tok = False, ''
        s._have = bool(cid)
        s._msg = ''
        s.chg.emit()

    @Slot(result=str)
    def appid(s):
        return s.h.vt.get('spid')

    @Slot()
    def signin(s):
        if s._busy:
            s.quit.set()
        elif s._have:
            s.quit.clear()
            s._busy, s._stuck, s._msg = True, False, ''
            s.chg.emit()
            threading.Thread(target=s.sign, name='spotify-auth', daemon=True).start()

    @Slot()
    def dash(s):
        """The settings of the person's own Spotify app, where the address goes."""
        cid = s.h.vt.get('spid')
        QDesktopServices.openUrl(QUrl('https://developer.spotify.com/dashboard' + (f'/{cid}/settings' if re.fullmatch(r'\w{32}', cid or '') else '')))

    @Slot(str)
    def setback(s, v):
        """The address as it stands in the person's Spotify app. Spotify compares it letter by letter, so theirs is the one to use."""
        v = v.strip()
        s.h.vt.put(spback='' if v == back or not v else v)
        s._uri, s._msg = s.address(), ''
        if v and not where(v):
            # Nothing here can answer an address of another kind, so the sign-in ends by pasting the page it led to.
            s._msg = tr('Spotify will open that address. Copy the whole address of the page it ends on and paste it below')
        s.chg.emit()

    def address(s):
        return s.h.vt.get('spback') or back

    @Slot(str)
    def paste(s, u):
        """The page Spotify ended on, pasted by hand."""
        q = {k: v[0] for k, v in urllib.parse.parse_qs(urllib.parse.urlparse(u.strip()).query).items()}
        if s._busy and s.box is not None and ('code' in q or 'error' in q):
            s.box.update(q)
        elif s._busy:
            s._msg = tr('That address has no answer from Spotify in it. Copy it from the address bar after you agreed')
            s.chg.emit()

    def sign(s):
        import base64
        import hashlib
        import secrets
        from http.server import BaseHTTPRequestHandler, HTTPServer
        err = ''
        try:
            box = s.box = {}

            class hand(BaseHTTPRequestHandler):
                def do_GET(h):
                    p = urllib.parse.urlparse(h.path)
                    q = urllib.parse.parse_qs(p.query)
                    hit = 'state' in q and ('code' in q or 'error' in q)
                    if hit:
                        box.update({k: v[0] for k, v in q.items()})
                    h.send_response(200 if hit else 404)
                    h.send_header('Content-Type', 'text/html; charset=utf-8')
                    h.end_headers()
                    if hit:
                        h.wfile.write((done % ('Spotify is connected' if 'code' in box else 'Spotify was not connected')).encode())

                def log_message(h, *a):
                    pass
            to = s.address()
            at = where(to)
            srv = HTTPServer(at, hand) if at else None
            if srv is not None:
                srv.timeout = 1
            ver, state = secrets.token_urlsafe(48), secrets.token_urlsafe(16)
            ch = base64.urlsafe_b64encode(hashlib.sha256(ver.encode()).digest()).rstrip(b'=').decode()
            u = acc + '/authorize?' + urllib.parse.urlencode(dict(client_id=s.h.vt.get('spid'), response_type='code', redirect_uri=to, scope=scope, state=state, code_challenge_method='S256', code_challenge=ch))
            s.got.emit(lambda: QDesktopServices.openUrl(QUrl(u)))
            s.got.emit(lambda: s.wait(True))
            t0, told = time.time(), False
            while time.time() < t0 + 300 and not s.quit.is_set() and not ('code' in box or 'error' in box):
                if srv is not None:
                    srv.handle_request()
                else:
                    time.sleep(.2)
                if not told and time.time() > t0 + 12:
                    # Spotify shows its error only in the browser and tells nobody else, so the help comes on its own.
                    told = True
                    s.got.emit(lambda: s.wait(False))
            if srv is not None:
                srv.server_close()
            if box.get('state') != state or 'code' not in box:
                raise OSError(box.get('error', 'not completed'))
            r = s.post(grant_type='authorization_code', code=box['code'], redirect_uri=to, code_verifier=ver)
            s.tok, s.exp = r['access_token'], time.time() + int(r.get('expires_in', 3600))
        except Exception as e:
            log.warning('spotify sign-in failed: %s', str(e)[:120])
            busy = isinstance(e, OSError) and getattr(e, 'winerror', 0) in (10048, 10013) or getattr(e, 'errno', 0) == 98
            err, r = tr('Another program is using the port of the address. Close it, or use another number in both places') if busy else tr('Spotify was not connected. Check the client ID and the redirect address'), {}
            if s.quit.is_set():
                err = ''

        def end():
            s._busy, s._stuck, s.box, s._msg = False, bool(err), None, err
            if r.get('refresh_token'):
                s.h.vt.put(spref=r['refresh_token'])
                s._linked = True
                s.load()
            s.chg.emit()
        s.got.emit(end)

    def wait(s, first):
        if not s._busy:
            return
        s._stuck = not first
        s._msg = tr('Say yes on the Spotify page that just opened') if first else tr('Does the page say redirect_uri: Not matching configuration? Then follow step 3 below. This keeps waiting')
        s.chg.emit()

    @Slot()
    def cut(s):
        s.h.vt.put(spref='')
        s._linked, s.tok, s._rows = False, '', []
        s.chg.emit()
