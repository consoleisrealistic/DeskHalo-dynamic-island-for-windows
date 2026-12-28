import re
import json
import time
import logging
import threading
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta

from PySide6.QtCore import QObject, Signal, Slot, Property, QTimer, QUrl
from PySide6.QtGui import QDesktopServices

from . import ics
from .base import prop
from . import lang
from .lang import day as day_, tr

log = logging.getLogger('island.meet')
authurl = 'https://accounts.google.com/o/oauth2/v2/auth?'
tokurl = 'https://oauth2.googleapis.com/token'
evurl = 'https://www.googleapis.com/calendar/v3/calendars/primary/events?'
scope = 'https://www.googleapis.com/auth/calendar.readonly'
links = (('gmeet', re.compile(r'https://meet\.google\.com/[a-z0-9\-]+', re.I)), ('zoom', re.compile(r'https://[\w.\-]*zoom\.us/(?:j|my|w)/[^\s"<>]+', re.I)),
         ('teams', re.compile(r'https://teams\.(?:microsoft|live)\.com/[^\s"<>]+', re.I)))
names = dict(gmeet='Google Meet', zoom='Zoom', teams='Teams')
done = b'<html><body style="font-family:sans-serif;background:#111;color:#eee;text-align:center;padding-top:20vh"><h2>Calendar connected</h2><p>You can close this tab.</p></body></html>'


def stamp(x):
    if not x:
        return 0.0
    if x.get('dateTime'):
        return datetime.fromisoformat(x['dateTime'].replace('Z', '+00:00')).timestamp()
    return 0.0


class meet(QObject):
    chg = Signal()
    due = Signal(str, str, str)
    got = Signal(str, object)

    linked = Property(bool, lambda s: s._linked or bool(s.links), notify=chg)
    google = prop(bool, 'linked', chg)
    feeds = prop('QVariantList', 'feeds', chg)
    adding = prop(bool, 'adding', chg)
    addmsg = prop(str, 'addmsg', chg)
    have = prop(bool, 'have', chg)
    busy = prop(bool, 'busy', chg)
    msg = prop(str, 'msg', chg)
    items = prop('QVariantList', 'items', chg)
    live = prop(str, 'live', chg)
    since = prop(float, 'since', chg)

    def __init__(s, vt, cfg):
        super().__init__()
        s.vt = vt
        s.cfg = cfg
        s._linked = bool(vt.get('gref'))
        # Calendar links are kept with the passwords: whoever has a private link can read the calendar.
        s.links = [list(x) for x in (vt.get('ics') or []) if isinstance(x, (list, tuple)) and len(x) == 2 and ics.address(x[0])]
        s._feeds, s._adding, s._addmsg = [], False, ''
        s.irows, s.iat, s.ibad, s.ibusy = {}, 0.0, {}, False
        s.label2()
        s._have = bool(vt.get('gid') and vt.get('gsecret'))
        s._busy = False
        s._msg = ''
        s._items = []
        s._live = ''
        s._since = 0.0
        s.rows, s.grows = [], []
        s.tok = ''
        s.exp = 0.0
        s.at = 0.0
        s.rang = {}
        s.use = True
        s.got.connect(s.take)
        s.tm = QTimer(s, interval=20000, timeout=s.tick)

    def start(s):
        s.tm.start()
        s.tick()

    def post(s, **kv):
        data = urllib.parse.urlencode(dict(client_id=s.vt.get('gid'), client_secret=s.vt.get('gsecret'), **kv)).encode()
        with urllib.request.urlopen(urllib.request.Request(tokurl, data=data), timeout=12) as r:
            return json.load(r)

    def grant(s):
        if s.tok and time.time() < s.exp - 60:
            return s.tok
        r = s.post(grant_type='refresh_token', refresh_token=s.vt.get('gref'))
        s.tok, s.exp = r['access_token'], time.time() + int(r.get('expires_in', 3000))
        return s.tok

    def sign(s):
        import base64
        import hashlib
        import secrets
        from http.server import BaseHTTPRequestHandler, HTTPServer
        try:
            box = {}

            class hand(BaseHTTPRequestHandler):
                def do_GET(h):
                    box.update({k: v[0] for k, v in urllib.parse.parse_qs(urllib.parse.urlparse(h.path).query).items()})
                    h.send_response(200)
                    h.send_header('Content-Type', 'text/html')
                    h.end_headers()
                    h.wfile.write(done)

                def log_message(h, *a):
                    pass

            srv = HTTPServer(('127.0.0.1', 0), hand)
            srv.timeout = 1
            uri = f'http://127.0.0.1:{srv.server_port}'
            ver = secrets.token_urlsafe(48)
            ch = base64.urlsafe_b64encode(hashlib.sha256(ver.encode()).digest()).rstrip(b'=').decode()
            state = secrets.token_urlsafe(16)
            q = dict(client_id=s.vt.get('gid'), redirect_uri=uri, response_type='code', scope=scope, access_type='offline', prompt='consent', code_challenge=ch, code_challenge_method='S256', state=state)
            s.got.emit('open', authurl + urllib.parse.urlencode(q))
            end = time.time() + 180
            while time.time() < end and 'code' not in box and 'error' not in box:
                srv.handle_request()
            srv.server_close()
            if box.get('state') != state or 'code' not in box:
                raise OSError(box.get('error', 'sign-in was not completed'))
            r = s.post(grant_type='authorization_code', code=box['code'], code_verifier=ver, redirect_uri=uri)
            if not r.get('refresh_token'):
                raise OSError('Google returned no refresh token')
            s.vt.put(gref=r['refresh_token'])
            s.tok, s.exp = r['access_token'], time.time() + int(r.get('expires_in', 3000))
            s.got.emit('linked', None)
            s.load()
        except Exception as e:
            log.warning('calendar sign-in failed: %s', e)
            s.got.emit('err', f'Sign-in failed: {str(e)[:70]}')

    def link(s, ev):
        vid = next((p.get('uri') for p in (ev.get('conferenceData') or {}).get('entryPoints', []) if p.get('entryPointType') == 'video'), '')
        text = ' '.join(str(x) for x in (vid, ev.get('hangoutLink', ''), ev.get('location', ''), ev.get('description', '')))
        for k, rx in links:
            m = rx.search(text)
            if m:
                return k, m.group(0).rstrip('.,)')
        return '', ''

    def load(s):
        try:
            now = datetime.now().astimezone()
            q = dict(timeMin=now.isoformat(), timeMax=datetime.fromtimestamp(time.time() + 7 * 86400).astimezone().isoformat(), singleEvents='true', orderBy='startTime', maxResults=25)
            rq = urllib.request.Request(evurl + urllib.parse.urlencode(q), headers={'Authorization': 'Bearer ' + s.grant()})
            with urllib.request.urlopen(rq, timeout=12) as r:
                js = json.load(r)
            rows = []
            for ev in js.get('items', []):
                st, en = stamp(ev.get('start')), stamp(ev.get('end'))
                if not st or ev.get('status') == 'cancelled':
                    continue
                plat, url = s.link(ev)
                org = ev.get('organizer') or {}
                rows.append(dict(id=ev.get('id', ''), t=ev.get('summary') or 'Untitled event', s=st, e=en, url=url, plat=plat, who=org.get('displayName') or org.get('email', ''), n=len(ev.get('attendees') or [])))
            s.got.emit('rows', rows)
        except urllib.error.HTTPError as e:
            log.warning('calendar sync failed: %s', e)
            if e.code in (400, 401):
                s.got.emit('expired', None)
            else:
                s.got.emit('err', f'Calendar sync failed ({e.code})')
        except Exception as e:
            log.warning('calendar sync failed: %s', e)
            s.got.emit('err', 'Calendar sync failed, will retry')

    def take(s, k, v):
        s._busy = False
        if k == 'open':
            s._busy = True
            s._msg = 'Finish signing in with Google in your browser'
            QDesktopServices.openUrl(QUrl(v))
        elif k == 'linked':
            s._linked, s._msg = True, ''
        elif k == 'rows':
            s.grows, s.at, s._msg = v, time.time(), ''
            s.mix()
        elif k == 'ics':
            s.ibusy = False
            for u, (rows, err) in v.items():
                if rows is not None:
                    s.irows[u] = rows
                s.ibad[u] = err
            s.label2()
            s.mix()
        elif k == 'added':
            u, rows, name, err = v
            s._adding, s._addmsg = False, err
            if not err:
                s.links.append([u, name])
                s.vt.put(ics=s.links)
                s.irows[u], s.ibad[u] = rows, ''
                s.label2()
                s.mix()
        elif k == 'expired':
            s.vt.put(gref='')
            s._linked, s.tok, s._msg = False, '', 'Google sign-in expired, connect again'
        elif k == 'err':
            s._msg = v
            s.at = time.time() - 240
        s.chg.emit()

    def mix(s):
        s.rows = sorted(s.grows + [r for u, _ in s.links for r in s.irows.get(u, [])], key=lambda r: r['s'])
        s.show()

    def label2(s):
        s._feeds = [dict(u=u, n=n, err=s.ibad.get(u, ''), c=len(s.irows.get(u, []))) for u, n in s.links]

    def readics(s, u):
        now = time.time()
        t = ics.fetch(u)
        rows = []
        for e in ics.events(t, now - 45 * 86400, now + 120 * 86400)[:3000]:
            plat, url = s.link(dict(description=e['info']))
            rows.append(dict(id=e['id'], t=e['t'], s=e['s'], e=max(e['e'], e['s'] + 60), url=url, plat=plat, who=e['loc'], n=0, ad=e['ad']))
        m = re.search(r'^X-WR-CALNAME[^:\r\n]*:(.+)$', t, re.M)
        return rows, ics.text(m.group(1))[:60] if m else ''

    def loadics(s, us):
        out = {}
        for u in us:
            try:
                out[u] = (s.readics(u)[0], '')
            except Exception as e:
                log.info('calendar link failed: %s', type(e).__name__)
                out[u] = (None, 'Could not be read, will retry')
        s.got.emit('ics', out)

    @Slot(str)
    def addics(s, u):
        u = ics.address(u)
        if s._adding:
            return
        if not u:
            s._addmsg = 'This is not a calendar link'
        elif any(x == u for x, _ in s.links):
            s._addmsg = 'This calendar is already here'
        elif len(s.links) >= 8:
            s._addmsg = 'Eight calendars is the limit'
        else:
            s._adding, s._addmsg = True, ''

            def work():
                try:
                    rows, name = s.readics(u)
                    s.got.emit('added', (u, rows, name or urllib.parse.urlparse(u).hostname or 'Calendar', ''))
                except ValueError as e:
                    s.got.emit('added', (u, None, '', str(e)[:80]))
                except Exception as e:
                    log.info('calendar link refused: %s', type(e).__name__)
                    s.got.emit('added', (u, None, '', 'The link could not be opened'))
            threading.Thread(target=work, name='ics-add', daemon=True).start()
        s.chg.emit()

    @Slot(str)
    def cutics(s, u):
        s.links = [x for x in s.links if x[0] != u]
        s.irows.pop(u, None)
        s.vt.put(ics=s.links)
        s.label2()
        s.mix()
        s.chg.emit()

    @Slot(int, int, result='QVariantMap')
    def month(s, y, m):
        """How many events each day of a month has, by day number."""
        out = {}
        for r in s.rows:
            a, last = datetime.fromtimestamp(r['s']), datetime.fromtimestamp(max(r['s'], r['e'] - 1))
            while a.date() <= last.date():
                if (a.year, a.month) == (y, m):
                    out[str(a.day)] = out.get(str(a.day), 0) + 1
                a += timedelta(days=1)
                if (a.year, a.month) > (y, m):
                    break
        return out

    @Slot(int, int, int, result='QVariantList')
    def dayof(s, y, m, d):
        a = datetime(y, m, d).timestamp()
        b = (datetime(y, m, d) + timedelta(days=1)).timestamp()
        return [dict(t=r['t'], s=r['s'], e=r['e'], ad=bool(r.get('ad')), who=r['who'], plat=r['plat'], url=r['url'], id=r['id']) for r in s.rows if r['s'] < b and r['e'] > a][:40]

    def label(s, st):
        lt, now = time.localtime(st), time.localtime()
        day = tr('Today') if lt.tm_yday == now.tm_yday and lt.tm_year == now.tm_year else day_('%a %d %b', lt)
        return f'{day} {lang.hm(lt)}'

    def show(s):
        now = time.time()
        ok = [k for k in ('gmeet', 'zoom', 'teams') if s.cfg.value('m' + k)]
        s._items = [dict(r, w=s.label(r['s']), pn=names.get(r['plat'], ''), url=r['url'] if r['plat'] in ok else '') for r in s.rows if r['e'] > now and not r.get('ad') and r['s'] < now + 7 * 86400][:12]
        if s._live and not any(r['id'] == s._live for r in s._items):
            s._live = ''

    def tick(s):
        if not s.use or not s.linked:
            return
        now = time.time()
        if s.links and now - s.iat > 900 and not s.ibusy:
            s.iat, s.ibusy = now, True
            threading.Thread(target=s.loadics, args=([u for u, _ in s.links],), name='ics', daemon=True).start()
        if s._linked and now - s.at > 300 and not s._busy:
            s.at = now
            threading.Thread(target=s.load, name='meet', daemon=True).start()
        lead = int(s.cfg.value('mlead')) * 60
        n = len(s._items)
        s.show()
        for r in s._items:
            if r['url'] and r['id'] != s._live and r['s'] - now <= lead and now < min(r['e'], r['s'] + 900) and s.rang.get(r['id'], 0) < now:
                s.rang[r['id']] = r['e']
                s.due.emit(r['id'], r['t'], f'{r["pn"]} · starts {lang.hm(r["s"])}')
        if n != len(s._items):
            s.chg.emit()

    @Slot(str, str)
    def creds(s, cid, secret):
        cid, secret = cid.strip(), secret.strip()
        if cid != s.vt.get('gid') or (secret and secret != s.vt.get('gsecret')):
            s.vt.put(gid=cid, gsecret=secret or s.vt.get('gsecret'), gref='')
            s._linked, s.tok = False, ''
        s._have = bool(s.vt.get('gid') and s.vt.get('gsecret'))
        s.chg.emit()

    @Slot(result=str)
    def appid(s):
        return s.vt.get('gid')

    @Slot()
    def signin(s):
        if s._have and not s._busy:
            s._busy = True
            s._msg = 'Opening Google sign-in'
            s.chg.emit()
            threading.Thread(target=s.sign, name='meet-auth', daemon=True).start()

    @Slot()
    def cut(s):
        s.vt.put(gref='')
        s._linked, s.tok, s.grows, s._msg, s._live = False, '', [], '', ''
        s.mix()
        s.chg.emit()

    @Slot()
    def refresh(s):
        s.at = s.iat = 0.0
        s.tick()

    @Slot(str)
    def join(s, i):
        r = next((x for x in s._items if x['id'] == i), None)
        if r and r['url']:
            QDesktopServices.openUrl(QUrl(r['url']))
            s._live, s._since = i, time.time()
            s.chg.emit()

    @Slot(str, int)
    def snooze(s, i, mins):
        s.rang[i] = time.time() + mins * 60 - 1

    @Slot()
    def hang(s):
        s._live = ''
        s.chg.emit()
