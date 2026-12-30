import os
import re
import sys
import json
import time
import uuid
import wave
import array
import random
import socket
import logging
import threading
import subprocess
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from PySide6.QtCore import QObject, Signal, Slot, Property, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QDesktopServices

from . import lang, pics, win
from .base import later as off, oneshell

log = logging.getLogger('island.live')
on = sys.platform == 'win32'
hidewin = 0x08000000 if on else 0
ua = {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'}
cs = {'$': 'USD', 'us$': 'USD', 'usd': 'USD', '€': 'EUR', 'eur': 'EUR', '£': 'GBP', 'gbp': 'GBP', '¥': 'JPY', 'jpy': 'JPY', '₹': 'INR', 'inr': 'INR', 'rs': 'INR', 'rs.': 'INR',
      'aed': 'AED', 'cad': 'CAD', 'aud': 'AUD', 'sgd': 'SGD', '₩': 'KRW', 'krw': 'KRW', 'cny': 'CNY', 'rmb': 'CNY', 'chf': 'CHF', '₽': 'RUB', 'rub': 'RUB', 'btc': 'BTC'}
sym = {'INR': '₹', 'USD': '$', 'EUR': '€', 'GBP': '£', 'JPY': '¥', 'KRW': '₩', 'RUB': '₽'}
parts = ('.crdownload', '.part', '.download', '.opdownload', '.partial')


def get(url, t=12, raw=False):
    rq = urllib.request.Request(url, headers=ua)
    with urllib.request.urlopen(rq, timeout=t) as r:
        b = r.read()
    return b if raw else json.loads(b.decode('utf-8', 'replace'))


def nice(n):
    for u in ('B', 'KB', 'MB', 'GB'):
        if n < 1024 or u == 'GB':
            return f'{n:.0f} {u}' if u in ('B', 'KB') else f'{n:.1f} {u}'
        n /= 1024


def money(v, c):
    s = sym.get(c, c + ' ')
    if c == 'INR':
        w = f'{v:,.2f}'.rstrip('0').rstrip('.')
        i, _, f = w.partition('.')
        if len(i.replace(',', '')) > 3:
            d = i.replace(',', '')
            h, t = d[:-3], d[-3:]
            g = []
            while len(h) > 2:
                g.insert(0, h[-2:])
                h = h[:-2]
            if h:
                g.insert(0, h)
            i = ','.join(g) + ',' + t
        return s + i + ('.' + f if f else '')
    return s + (f'{v:,.2f}'.rstrip('0').rstrip('.'))


def mci(cmd):
    if not on:
        return ''
    import ctypes
    b = ctypes.create_unicode_buffer(256)
    ctypes.windll.winmm.mciSendStringW(cmd, b, 255, 0)
    return b.value


def noise(p, kind):
    rate, n = 22050, 22050 * 12
    a = array.array('h')
    last, b0, b1, b2 = 0.0, 0.0, 0.0, 0.0
    rnd = random.Random(7)
    drops = 0.0
    for i in range(n):
        w = rnd.uniform(-1, 1)
        if kind == 'white':
            v = w * .25
        elif kind == 'brown':
            last = (last + .02 * w) / 1.02
            v = last * 3.2
        else:
            b0 = .99765 * b0 + w * .0990460
            b1 = .96300 * b1 + w * .2965164
            b2 = .57000 * b2 + w * 1.0526913
            v = (b0 + b1 + b2 + w * .1848) * .07
            if rnd.random() < .0009:
                drops = rnd.uniform(.25, .6)
            drops *= .992
            v += w * drops * .5
        f = min(1.0, i / 2205, (n - i) / 2205)
        a.append(int(max(-1, min(1, v * f)) * 30000))
    with wave.open(p, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(a.tobytes())



def arith(e):
    # Small calculator for copied sums: numbers, + - * / // % and small powers only, so a copied
    # "9^9^9" can never lock up the app building a number with millions of digits.
    import ast
    import operator as op
    ops = {ast.Add: op.add, ast.Sub: op.sub, ast.Mult: op.mul, ast.Div: op.truediv, ast.FloorDiv: op.floordiv, ast.Mod: op.mod}

    def big(v):
        if isinstance(v, int) and v.bit_length() > 4000:
            raise ValueError('too big')
        return v

    def ev(n):
        if isinstance(n, ast.Expression):
            return ev(n.body)
        if isinstance(n, ast.Constant) and isinstance(n.value, (int, float)) and not isinstance(n.value, bool):
            return n.value
        if isinstance(n, ast.UnaryOp) and isinstance(n.op, (ast.USub, ast.UAdd)):
            v = ev(n.operand)
            return -v if isinstance(n.op, ast.USub) else v
        if isinstance(n, ast.BinOp):
            a, b = ev(n.left), ev(n.right)
            if isinstance(n.op, ast.Pow):
                if abs(b) > 64 or (abs(a) > 1e6 and abs(b) > 4):
                    raise ValueError('power too large')
                return big(a ** b)
            f = ops.get(type(n.op))
            if f is None:
                raise ValueError('operator')
            return big(f(a, b))
        raise ValueError('not arithmetic')
    return ev(ast.parse(e, mode='eval'))

class nearsrv(BaseHTTPRequestHandler):
    L = None

    def log_message(s, *a):
        pass

    def send(s, code, body=b'', ct='application/json'):
        if isinstance(body, (dict, list)):
            body = json.dumps(body).encode()
        s.send_response(code)
        s.send_header('Content-Type', ct)
        s.send_header('Content-Length', str(len(body)))
        s.end_headers()
        s.wfile.write(body)

    def do_GET(s):
        L = s.L
        p = s.path.split('?')[0]
        if p.startswith('/offer/'):
            o = L.offers.get(p[7:])
            s.send(200, {'st': o['st'] if o else 'gone'})
        elif p == '/hi':
            s.send(200, {'n': L.me, 'id': L.uid})
        else:
            s.send(404)

    def do_POST(s):
        L = s.L
        p, _, q = s.path.partition('?')
        q = urllib.parse.parse_qs(q)
        try:
            n = max(0, int(s.headers.get('Content-Length') or 0))
        except ValueError:
            n = 0
        if p == '/offer':
            try:
                b = json.loads(s.rfile.read(min(n, 65536)) or b'{}')
                b = dict(b, files=[dict(n=f.get('n', 'file'), s=int(f.get('s', 0))) for f in b.get('files', [])[:50]])
            except (ValueError, TypeError, AttributeError):
                s.send(400)
                return
            # One question at a time from each PC, and not many in all.
            wait = [o for o in list(L.offers.values()) if o['st'] == 'wait' and time.time() - o['t'] < 60]
            if len(wait) >= 5 or any(o['ip'] == s.client_address[0] for o in wait):
                s.send(429)
                return
            i = uuid.uuid4().hex[:12]
            L.offers[i] = dict(st='wait', frm=str(b.get('from', 'PC'))[:40], files=[(str(f.get('n', 'file'))[:120], int(f.get('s', 0))) for f in b.get('files', [])[:50]], t=time.time(),
                               ip=s.client_address[0])
            L.later.emit(lambda: L.incoming(i))
            s.send(200, {'id': i})
        elif p.startswith('/up/'):
            o = L.offers.get(p[4:])
            if not o or o['st'] != 'ok' or o['ip'] != s.client_address[0]:
                s.send(403)
                return
            clean = lambda v: re.sub(r'[<>:"/\\|?*\x00-\x1f]', '_', os.path.basename(v).strip() or 'file')[:150]
            name = clean(q.get('name', ['file'])[0])
            todo = o.setdefault('todo', [(clean(fn), fs) for fn, fs in o['files']])
            hit = next((x for x in todo if x[0] == name), None)
            if hit is None:
                s.send(403)
                return
            if n <= 0 or (hit[1] > 0 and n > hit[1] + 4096) or n > 8 << 30:
                s.send(413)
                return
            todo.remove(hit)
            os.makedirs(L.inbox, exist_ok=True)
            out = os.path.join(L.inbox, name)
            base, ext = os.path.splitext(out)
            k = 1
            while os.path.exists(out):
                out = f'{base} ({k}){ext}'
                k += 1
            left = n
            try:
                with open(out + '.part', 'wb') as f:
                    while left > 0:
                        c = s.rfile.read(min(1 << 20, left))
                        if not c:
                            raise OSError('connection closed before the file was complete')
                        f.write(c)
                        left -= len(c)
                os.replace(out + '.part', out)
            except OSError as e:
                log.warning('nearby receive failed: %s', e)
                todo.append(hit)
                try:
                    os.remove(out + '.part')
                except OSError:
                    pass
                s.send(500)
                return
            L.later.emit(lambda: L.got(out, o['frm']))
            s.send(200, {'ok': True})
        else:
            s.send(404)


class live(QObject):
    chg = Signal()
    later = Signal(object)
    pv = Signal()
    sc = Signal()
    dl = Signal()
    cd = Signal()
    tk = Signal()
    fc = Signal()
    vc = Signal()
    pr = Signal()
    rl = Signal()

    def __init__(s, cfg, st, d, h):
        super().__init__()
        s.cfg, s.st, s.d, s.h = cfg, st, d, h
        s.later.connect(lambda f: f())
        s.pics = pics.pics(d)
        s._cam, s._mic = [], []
        s._scores, s._pin = [], st.get('scorepin', '')
        s._dls = []
        s._cds = st.get('cds', [])
        s._ticks = []
        s._tickbad = []
        s._tickbusy = False
        s.tickev = threading.Event()
        s.scoreev = threading.Event()
        s.shown = False
        s.ondesk = lambda: bool(s.h.dk) and any(d.get('k') == 'score' for d in s.h.dk.items)
        s._focus = s.idle()
        s._voice = dict(on=False, t0=0, secs=0, busy=False)
        s._peers = []
        s.offers, s.peerseen = {}, {}
        s.me = os.environ.get('COMPUTERNAME', 'PC').title()
        s.uid = uuid.uuid4().hex[:10]
        s.inbox = os.path.join(os.path.expanduser('~'), 'Downloads', 'DeskHalo')
        s.privseen = set()
        s.outn = None
        s.lastsc = {}
        s.tickbase = st.get('tickbase', {})
        s.cdone = set(st.get('cdone', []))
        s.run = True
        s.sec = QTimer(interval=1000, timeout=s.second)
        s.vgen = 0
        s.blocked = 0

    def c(s, k, d=True):
        v = s.cfg.value(k)
        return d if v is None else v

    def say(s, kind, i, t, u, c, b='', v=-1.0):
        s.h.say(kind, i, t, u, v, c, b)

    def start(s):
        s.sec.start()
        for f, n in ((s.privloop, 'priv'), (s.scoreloop, 'scores'), (s.dlloop, 'downloads'), (s.tickloop, 'tickers'), (s.nearloop, 'nearby')):
            threading.Thread(target=f, name='live-' + n, daemon=True).start()

    def stop(s):
        s.run = False
        s.scoreev.set()
        if s._focus['on']:
            mci('close dhfx')
        if s._voice['on']:
            s.vgen += 1

    @Property('QVariantList', notify=pv)
    def cam(s):
        return s._cam

    @Property('QVariantList', notify=pv)
    def mic(s):
        return s._mic

    @Property('QVariantList', notify=sc)
    def scores(s):
        return s._scores

    @Property(str, notify=sc)
    def pin(s):
        return s._pin

    @Property('QVariantMap', notify=sc)
    def pinned(s):
        return next((x for x in s._scores if x['id'] == s._pin), {})

    @Property('QVariantList', notify=dl)
    def dls(s):
        return s._dls

    @Property('QVariantList', notify=cd)
    def cds(s):
        now = time.time()
        return sorted([dict(c, left=c['t'] - now) for c in s._cds], key=lambda c: c['t'])

    @Property('QVariantList', notify=tk)
    def ticks(s):
        return s._ticks

    @Property('QVariantList', notify=tk)
    def tickbad(s):
        return s._tickbad

    @Property(bool, notify=tk)
    def tickbusy(s):
        return s._tickbusy

    @Slot(str)
    def tickrm(s, x):
        s._ticks = [t for t in s._ticks if t['s'].upper() != x.upper()]
        s._tickbad = [t for t in s._tickbad if t.upper() != x.upper()]
        s.tk.emit()
        s.rl.emit()
        s.tickev.set()

    @Property('QVariantMap', notify=fc)
    def focus(s):
        return s._focus

    @Property('QVariantMap', notify=vc)
    def voice(s):
        return s._voice

    @Property('QVariantList', notify=pr)
    def peers(s):
        return s._peers

    @Property(str, notify=rl)
    def roll(s):
        out = []
        if s.c('lcd'):
            for c in sorted(s._cds, key=lambda c: c['t']):
                l = c['t'] - time.time()
                if l > 0:
                    out.append(f'<font color="#98989f">{c["n"][:14]}</font> {s.span(l)}')
                    break
        if s.c('ltick'):
            for t in s._ticks[:4]:
                col = '#30d158' if t['c'] >= 0 else '#ff453a'
                out.append(f'<font color="#98989f">{t["n"][:8]}</font> <font color="{col}">{t["c"]:+.1f}%</font>')
        return '\x1f'.join(out)

    def span(s, l):
        d, h, m = int(l // 86400), int(l % 86400 // 3600), int(l % 3600 // 60)
        return f'{d}d {h}h' if d else f'{h}h {m}m' if h else f'{m}m'

    def every(s):
        for g in (s.pv, s.sc, s.dl, s.cd, s.tk, s.fc, s.vc, s.pr, s.rl):
            g.emit()

    def second(s):
        f = s._focus
        if f['on'] and not f['paused']:
            f['left'] = max(0, f['end'] - time.time())
            if f['left'] <= 0:
                s.phase()
            elif f['ph'] == 'focus' and s.c('focusblock', '') and int(f['left']) % 3 == 0:
                threading.Thread(target=s.block, daemon=True).start()
            s.fc.emit()
        v = s._voice
        if v['on']:
            v['secs'] = int(time.time() - v['t0'])
            if v['secs'] >= 120:
                s.voicenote()
            s.vc.emit()
        now = time.time()
        for c in s._cds:
            k = f'{c["n"]}|{int(c["t"])}'
            if c['t'] <= now and k not in s.cdone and now - c['t'] < 86400:
                s.cdone.add(k)
                s.st.put('cdone', list(s.cdone)[-50:])
                s.say('note', 'spark', c['n'], 'It’s here', '#ffd60a', 'Countdown finished')
                s.cd.emit()
                s.rl.emit()
        if int(now) % 60 == 0:
            s.cd.emit()
            s.rl.emit()

    def privloop(s):
        if not on:
            return
        import winreg
        base = r'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore'
        me = os.path.basename(sys.executable).lower()

        def scan(cap):
            out = []
            try:
                k = winreg.OpenKey(winreg.HKEY_CURRENT_USER, base + '\\' + cap)
            except OSError:
                return out
            subs = []
            i = 0
            while True:
                try:
                    n = winreg.EnumKey(k, i)
                except OSError:
                    break
                i += 1
                if n == 'NonPackaged':
                    try:
                        nk = winreg.OpenKey(k, n)
                        j = 0
                        while True:
                            try:
                                subs.append((winreg.OpenKey(nk, winreg.EnumKey(nk, j)), winreg.EnumKey(nk, j), False))
                            except OSError:
                                break
                            j += 1
                    except OSError:
                        pass
                else:
                    try:
                        subs.append((winreg.OpenKey(k, n), n, True))
                    except OSError:
                        pass
            for sk, n, pk in subs:
                try:
                    a = winreg.QueryValueEx(sk, 'LastUsedTimeStart')[0]
                    b = winreg.QueryValueEx(sk, 'LastUsedTimeStop')[0]
                except OSError:
                    continue
                if a and not b:
                    if pk:
                        nm = n.split('_')[0].split('.')[-1]
                    else:
                        ex = n.split('#')[-1]
                        if ex.lower() == me:
                            continue
                        nm = os.path.splitext(ex)[0]
                    nm = re.sub(r'(?<=[a-z])(?=[A-Z])', ' ', nm).replace('-', ' ').strip()
                    nm = nm[:1].upper() + nm[1:]
                    if nm and nm not in out:
                        out.append(nm)
            return out
        com = False
        try:
            import comtypes
            comtypes.CoInitialize()
            com = True
        except Exception:
            pass

        def owner(pid):
            """The program a sound belongs to. WhatsApp and Teams play it through a helper, so look at who started that."""
            import psutil
            try:
                p = psutil.Process(pid)
                for _ in range(6):
                    nm = os.path.splitext(p.name())[0]
                    if nm.lower() != 'msedgewebview2':
                        return nm
                    p = p.parent()
                    if p is None:
                        break
            except Exception:
                pass
            return ''

        def talking(names):
            """Of the programs using the microphone, those that play sound too: a call, not a voice message."""
            from pycaw.pycaw import AudioUtilities
            loud = set()
            for x in AudioUtilities.GetAllSessions():
                try:
                    if x.State == 1 and x.ProcessId:
                        loud.add(owner(x.ProcessId).lower())
                except Exception:
                    continue
            return [n for n in names if n.lower() in loud]

        def cap():
            from comtypes import CLSCTX_ALL
            from pycaw.pycaw import AudioUtilities, IAudioSessionManager2, IAudioSessionControl2
            dev = AudioUtilities.GetMicrophone()
            dev = getattr(dev, '_dev', dev)
            if dev is None:
                return []
            mg = dev.Activate(IAudioSessionManager2._iid_, CLSCTX_ALL, None).QueryInterface(IAudioSessionManager2)
            en = mg.GetSessionEnumerator()
            out, mine = [], os.getpid()
            for i in range(en.GetCount()):
                c = en.GetSession(i)
                if c.GetState() != 1:
                    del c
                    continue
                c2 = c.QueryInterface(IAudioSessionControl2)
                pid = c2.GetProcessId()
                del c2, c
                if not pid or pid == mine:
                    continue
                nm = owner(pid)
                if not nm:
                    continue
                nm = nm[:1].upper() + nm[1:]
                if nm not in out:
                    out.append(nm)
            del en, mg, dev
            return out
        while s.run:
            try:
                calls = s.h.calls if s.c('tcall') else None
                if s.c('lpriv') or calls is not None:
                    c = scan('webcam') if s.c('lpriv') else []
                    try:
                        m = cap() if com else scan('microphone')
                    except Exception as e:
                        log.debug('mic sessions: %s', e)
                        m = scan('microphone')
                    if calls is not None:
                        try:
                            t = talking(m) if m and com else m
                        except Exception as e:
                            log.debug('call sessions: %s', e)
                            t = m
                        if t or calls._on or calls.hits or calls.cut:
                            s.later.emit(lambda t=t: calls.seen(t))
                    if not s.c('lpriv'):
                        c = m = []
                    if c != s._cam or m != s._mic:
                        s.later.emit(lambda c=c, m=m: s.privset(c, m))
                elif s._cam or s._mic:
                    s.later.emit(lambda: s.privset([], []))
            except Exception as e:
                log.debug('privacy scan: %s', e)
            time.sleep(2)

    def privset(s, c, m):
        new = [('cam', x) for x in c if ('cam', x) not in s.privseen] + [('mic', x) for x in m if ('mic', x) not in s.privseen]
        s.privseen = {('cam', x) for x in c} | {('mic', x) for x in m}
        s._cam, s._mic = c, m
        s.pv.emit()
        if s.c('lpriv') and s.c('lprivtoast') and new:
            k, n = new[0]
            s.say('copy', 'cam' if k == 'cam' else 'mic', ('Camera' if k == 'cam' else 'Microphone') + ' in use', n, '#30d158' if k == 'cam' else '#ff9f0a', n)

    def outdev(s, name):
        if s.outn is None:
            s.outn = name
            return
        if name and name != s.outn:
            s.outn = name
            if s.c('lbuds'):
                QTimer.singleShot(2500, lambda: threading.Thread(target=s.buds, args=(name,), daemon=True).start())
        s.outn = name

    def buds(s, out):
        if not on:
            return
        ps = ("Get-PnpDevice -Class Bluetooth -PresentOnly -EA SilentlyContinue | ForEach-Object { $p = Get-PnpDeviceProperty -InstanceId $_.InstanceId "
              "-KeyName '{104EA319-6EE2-4701-BD47-8DDBF425BBE5} 2' -EA SilentlyContinue; if ($p -and $p.Data -ne $null) { $_.FriendlyName + '|' + $p.Data } }")
        try:
            with oneshell:
                r = subprocess.run(['powershell', '-NoProfile', '-NonInteractive', '-Command', ps], capture_output=True, timeout=25, creationflags=hidewin)
            rows = [l.rsplit('|', 1) for l in r.stdout.decode('utf-8', 'replace').splitlines() if '|' in l]
        except Exception as e:
            log.debug('bluetooth battery: %s', e)
            return
        lo = out.lower()
        best = None
        for n, b in rows:
            n = re.sub(r'\s+(Avrcp Transport|Hands-Free.*|Stereo)$', '', n.strip(), flags=re.I)
            try:
                b = int(b)
            except ValueError:
                continue
            if n.lower() in lo or any(w in lo for w in n.lower().split() if len(w) > 3):
                best = (n, b)
                break
        if best:
            n, b = best
            s.later.emit(lambda: s.say('hw', 'head', n, f'{b}%', '#30d158' if b > 20 else '#ff453a', 'Connected', b / 100))

    def espn(s, sp):
        j = get(f'https://site.web.api.espn.com/apis/v2/scoreboard/header?sport={sp}&lang=en&region=in', 12)
        out = []
        for spo in j.get('sports', []):
            for lg in spo.get('leagues', []):
                for e in lg.get('events', [])[:30]:
                    cp = e.get('competitors') or []
                    if len(cp) < 2:
                        continue
                    stt = (e.get('fullStatus') or {}).get('type') or {}
                    state = stt.get('state') or e.get('status') or 'pre'
                    if sp == 'soccer':
                        cp = sorted(cp, key=lambda x: 0 if x.get('homeAway') == 'home' else 1)
                    a, b = cp[0], cp[1]
                    sa, sb, xa = str(a.get('score') or ''), str(b.get('score') or ''), ''
                    for k in ('sa', 'sb'):
                        v = sa if k == 'sa' else sb
                        m = re.match(r'\s*([^()]*?)\s*\((.+)\)\s*$', v)
                        if m:
                            v, xa = m.group(1), m.group(2) if state == 'in' else xa
                            if k == 'sa':
                                sa = v
                            else:
                                sb = v
                    out.append(dict(id=f'{sp}:{e.get("id")}', sp=sp, lg=lg.get('abbreviation') or lg.get('name') or '', a=a.get('abbreviation') or a.get('displayName', '')[:4],
                                    b=b.get('abbreviation') or b.get('displayName', '')[:4], an=a.get('displayName', ''), bn=b.get('displayName', ''),
                                    sa=sa, sb=sb, st=state, d=(xa if xa and (stt.get('shortDetail') or e.get('summary') or 'Live') in ('Live', '') else '') or stt.get('shortDetail') or e.get('summary') or e.get('statusText') or '',
                                    sum=e.get('summary') or '', t=e.get('date') or '', ua=pics.team(sp, a.get('id'), a.get('logo')), ub=pics.team(sp, b.get('id'), b.get('logo')), la='', lb='', ga='', gb=''))
        return out

    def crests(s, rows, find):
        """Puts the team logos into the matches. find is pics.have (only what is here) or pics.want (downloads)."""
        us = list({tuple(x['u' + k]) for x in rows for k in 'ab'})
        with ThreadPoolExecutor(6) as p:
            at = dict(zip(us, p.map(find, us)))
        return [dict(x, la=at[tuple(x['ua'])][0], ga=at[tuple(x['ua'])][1], lb=at[tuple(x['ub'])][0], gb=at[tuple(x['ub'])][1]) for x in rows]

    @Slot(bool)
    def look(s, on):
        """The Live page opened or closed."""
        s.shown = on
        if on:
            s.scoreev.set()

    def watched(s):
        return s.shown or bool(s._pin) or s.ondesk()

    def scoreloop(s):
        while s.run:
            wait = 120
            t0, seen = time.monotonic(), s.watched()
            if s.c('lscore'):
                got = []
                for sp in ('cricket', 'soccer'):
                    if s.c('lscore' + sp):
                        try:
                            got += s.espn(sp)
                        except Exception as e:
                            log.debug('%s scores: %s', sp, e)
                got.sort(key=lambda x: {'in': 0, 'pre': 1, 'post': 2}.get(x['st'], 3))
                pin = [x for x in got[24:] if x['id'] == s._pin]
                got = s.crests(got[:24] + pin, s.pics.have)
                s.later.emit(lambda g=got: s.scoreset(g))
                if seen and any(not x['la'] or not x['lb'] for x in got):
                    more = s.crests(got, s.pics.want)
                    if more != got:
                        s.later.emit(lambda g=more: s.scoreset(g))
                wait = 25 if any(x['st'] == 'in' for x in got) else 180
            # Each answer holds every match there is, so it is asked for often only while somebody follows one.
            while s.run and time.monotonic() - t0 < (wait if s.watched() else 180) and (seen or not s.watched()):
                s.scoreev.wait(2)
                s.scoreev.clear()

    def wk(s, x):
        m = re.match(r'\s*(\d+)\s*/\s*(\d+)', x or '')
        return (int(m.group(1)), int(m.group(2))) if m else None

    def scoreset(s, g):
        old = {x['id']: x for x in s._scores}
        s._scores = g
        p = next((x for x in g if x['id'] == s._pin), None)
        if p and p['id'] in old and s.c('lscorealert'):
            o = old[p['id']]
            if p['sp'] == 'soccer':
                for side, k in (('a', 'sa'), ('b', 'sb')):
                    try:
                        if int(p[k] or 0) > int(o[k] or 0):
                            s.say('copy', 'ball', 'GOAL! ' + p[side + 'n'], f'{p["a"]} {p["sa"]} - {p["sb"]} {p["b"]}', '#30d158', p['d'])
                    except ValueError:
                        pass
            else:
                for side, k in (('a', 'sa'), ('b', 'sb')):
                    n, m = s.wk(p[k]), s.wk(o[k])
                    if n and m and n[1] > m[1]:
                        s.say('copy', 'ball', 'WICKET! ' + p[side + 'n'], f'{p[side]} {p[k]}', '#ff453a', p['d'])
            if o['st'] != 'post' and p['st'] == 'post':
                s.say('copy', 'ball', 'Full time' if p['sp'] == 'soccer' else 'Match over', p['sum'] or f'{p["a"]} {p["sa"]} - {p["sb"]} {p["b"]}', '#ffd60a', p['d'])
        s.sc.emit()

    @Slot(str)
    def pinscore(s, i):
        s._pin = '' if s._pin == i else i
        s.st.put('scorepin', s._pin)
        s.sc.emit()

    def dlloop(s):
        track = {}
        while s.run:
            if not s.c('ldl'):
                if s._dls:
                    s.later.emit(lambda: s.dlset([]))
                time.sleep(3)
                continue
            dirs = {os.path.join(os.path.expanduser('~'), 'Downloads')}
            if s.c('ldldir', ''):
                dirs.add(str(s.cfg.value('ldldir')))
            mt = {}
            for dd in dirs:
                try:
                    mt[dd] = os.stat(dd).st_mtime_ns
                except OSError:
                    mt[dd] = 0
            if not track and mt == s.__dict__.get('dlmt'):
                time.sleep(2)
                continue
            s.dlmt = mt
            seen = {}
            for dd in dirs:
                try:
                    for e in os.scandir(dd):
                        if e.is_file() and e.name.lower().endswith(parts):
                            seen[e.path] = e.stat().st_size
                except OSError:
                    pass
            now = time.monotonic()
            for p, sz in seen.items():
                t = track.get(p)
                if t is None:
                    track[p] = dict(sz=sz, t=now, sp=0.0, t0=now, st=sz)
                else:
                    dt = now - t['t']
                    if dt > 0:
                        t['sp'] = t['sp'] * .6 + .4 * max(0, sz - t['sz']) / dt
                    t['sz'], t['t'] = sz, now
            for p in [p for p in track if p not in seen]:
                t = track.pop(p)
                if now - t['t0'] > 2:
                    base = os.path.dirname(p)
                    fin = None
                    try:
                        cand = sorted((e for e in os.scandir(base) if e.is_file() and not e.name.lower().endswith(parts)), key=lambda e: e.stat().st_mtime, reverse=True)[:3]
                        stem = os.path.basename(p)
                        for e in cand:
                            if stem.startswith(e.name) or time.time() - e.stat().st_mtime < 8:
                                fin = e.path
                                break
                    except OSError:
                        pass
                    if fin:
                        s.later.emit(lambda f=fin: s.dldone(f))
            rows = [dict(p=p, n=re.sub(r'\.(crdownload|part|download|opdownload|partial)$', '', os.path.basename(p), flags=re.I), sz=nice(t['sz']), sp=nice(t['sp']) + '/s',
                         b=t['sz'], s=t['sp']) for p, t in track.items() if now - t['t0'] > 1.5]
            if rows != s._dls:
                s.later.emit(lambda r=rows: s.dlset(r))
            time.sleep(1)

    def dlset(s, r):
        s._dls = r
        s.dl.emit()

    def dldone(s, f):
        n = os.path.basename(f)
        if n.lower().startswith('unconfirmed'):
            return
        try:
            sz = nice(os.path.getsize(f))
        except OSError:
            sz = ''
        s.say('copy', 'down', 'Downloaded', n, '#30d158', f'{n} · {sz}\x1fOpen=open:{f};Show in folder=show:{f}')

    alias = {'BTC': 'BTC-USD', 'ETH': 'ETH-USD', 'SOL': 'SOL-USD', 'DOGE': 'DOGE-USD', 'XRP': 'XRP-USD', 'BNB': 'BNB-USD', 'NIFTY': '^NSEI', 'NIFTY50': '^NSEI',
             'SENSEX': '^BSESN', 'BANKNIFTY': '^NSEBANK', 'GOLD': 'GC=F', 'SILVER': 'SI=F', 'OIL': 'CL=F', 'CRUDE': 'CL=F', 'USDINR': 'INR=X', 'DOLLAR': 'INR=X',
             'NASDAQ': '^IXIC', 'SP500': '^GSPC', 'S&P': '^GSPC', 'DOW': '^DJI'}
    label = {'^NSEI': 'NIFTY 50', '^BSESN': 'SENSEX', '^NSEBANK': 'BANK NIFTY', 'GC=F': 'GOLD', 'SI=F': 'SILVER', 'CL=F': 'CRUDE', 'INR=X': 'USD/INR',
             '^IXIC': 'NASDAQ', '^GSPC': 'S&P 500', '^DJI': 'DOW'}

    def yahoo(s, x):
        q = urllib.parse.quote(x)
        err = None
        for h in ('query1', 'query2'):
            try:
                j = get(f'https://{h}.finance.yahoo.com/v8/finance/chart/{q}?range=1d&interval=15m', 10)
                res = (j.get('chart') or {}).get('result') or []
                if res and res[0].get('meta', {}).get('regularMarketPrice'):
                    return res[0]
                err = 'no data'
            except Exception as e:
                err = e
        raise ValueError(err)

    def binance(s, x):
        b = x.split('-')[0]
        q = x.split('-')[1] if '-' in x else 'USD'
        pair = b + ('USDT' if q == 'USD' else q)
        j = get(f'https://api.binance.com/api/v3/ticker/24hr?symbol={pair}', 10)
        k = get(f'https://api.binance.com/api/v3/klines?symbol={pair}&interval=30m&limit=48', 10)
        p = float(j['lastPrice'])
        pc = float(j['openPrice']) or p
        return dict(meta=dict(regularMarketPrice=p, chartPreviousClose=pc, currency='USD' if q == 'USD' else q), indicators=dict(quote=[dict(close=[float(c[4]) for c in k])]))

    def quote(s, raw):
        x = raw.strip().upper().replace(' ', '')
        x = s.alias.get(x, x)
        tries = [x]
        if not any(c in x for c in '.^=-'):
            tries += [x + '.NS', x + '-USD']
        for y in tries:
            try:
                r = s.yahoo(y)
                return y, r
            except Exception as e:
                log.debug('yahoo %s: %s', y, e)
            if y.endswith('-USD') or y.endswith('-INR') or y.endswith('-USDT'):
                try:
                    return y, s.binance(y)
                except Exception as e:
                    log.debug('binance %s: %s', y, e)
        raise ValueError('not found')

    @Slot()
    def tickpoke(s):
        s._tickbusy = True
        s.tk.emit()
        s.rl.emit()
        s.tickev.set()

    def tickloop(s):
        while s.run:
            s.tickev.clear()
            ss = []
            for x in str(s.c('ticksyms', '') or '').split(','):
                if x.strip() and x.strip().upper() not in ss:
                    ss.append(x.strip().upper())
            ss = ss[:12]
            if s.c('ltick', True) and ss:
                out, bad = [], []
                for x in ss:
                    try:
                        y, r = s.quote(x)
                        m = r['meta']
                        p = float(m.get('regularMarketPrice') or 0)
                        pc = float(m.get('chartPreviousClose') or m.get('previousClose') or p or 1)
                        try:
                            cl = [float(v) for v in r['indicators']['quote'][0]['close'] if v is not None]
                        except Exception:
                            cl = []
                        st = max(1, len(cl) // 40)
                        n = s.label.get(y) or y.replace('-USD', '').replace('-INR', '').replace('.NS', '').replace('.BO', '').replace('^', '')
                        out.append(dict(s=x, n=n, p=p, c=(p - pc) / pc * 100 if pc else 0.0, cur=m.get('currency') or '', ps=money(p, m.get('currency') or 'USD'),
                                        pts=cl[::st] + ([p] if cl else []), pc=pc, **s.badge(y, m.get('instrumentType') or '')))
                    except Exception as e:
                        log.info('ticker %s failed: %s', x, e)
                        bad.append(x)
                s.later.emit(lambda o=out, b=bad: s.tickset(o, b))
            elif s._ticks or s._tickbad or s._tickbusy:
                s.later.emit(lambda: s.tickset([], []))
            s.tickev.wait(90)

    def badge(s, y, kind):
        f, us, how, letters, col = pics.ticker(y, kind)
        if f:
            return dict(ic=QUrl.fromLocalFile(f).toString(), bg='full', sy='', co='')
        u, bg = s.pics.want(us)
        return dict(ic=u, bg=how or bg, sy=letters, co=col)

    def tickset(s, o, bad=()):
        s._ticks = o
        s._tickbad = list(bad)
        s._tickbusy = False
        day = time.strftime('%Y-%m-%d')
        th = float(s.c('tickalert', 3) or 3)
        for t in o:
            k = f'{day}|{t["s"]}'
            last = s.tickbase.get(k, 0.0)
            if abs(t['c']) >= th and abs(t['c'] - last) >= th:
                s.tickbase[k] = t['c']
                s.st.put('tickbase', {a: b for a, b in s.tickbase.items() if a.startswith(day)})
                up = t['c'] > 0
                s.say('copy', 'up' if up else 'down', f'{t["n"]} {"up" if up else "down"} {abs(t["c"]):.1f}%', t['ps'], '#30d158' if up else '#ff453a', 'Today')
        s.tk.emit()
        s.rl.emit()

    @Slot(str, float)
    def addcd(s, n, t):
        n = n.strip()[:40]
        if n and t > time.time():
            s._cds = [c for c in s._cds if c['n'] != n] + [dict(n=n, t=float(t))]
            s.st.put('cds', s._cds)
            s.cd.emit()
            s.rl.emit()

    @Slot(str)
    def delcd(s, n):
        s._cds = [c for c in s._cds if c['n'] != n]
        s.st.put('cds', s._cds)
        s.cd.emit()
        s.rl.emit()

    def idle(s):
        day = time.strftime('%Y-%m-%d')
        return dict(on=False, ph='focus', end=0, total=0, left=0, paused=False, cycle=1, n=int(s.c('pcycles', 4) or 4), sound=s._focus.get('sound', '') if hasattr(s, '_focus') else '',
                    today=int((s.st.get('pomoday', {}) or {}).get(day, 0)))

    def plen(s, ph):
        return int(float(s.c({'focus': 'pfocus', 'break': 'pbreak', 'long': 'plong'}[ph], {'focus': 25, 'break': 5, 'long': 15}[ph]) or 1) * 60)

    def enter(s, ph, cycle, run=True):
        f = s._focus
        tot = s.plen(ph)
        f.update(on=True, ph=ph, total=tot, left=tot, end=time.time() + tot, paused=not run, cycle=cycle, n=int(s.c('pcycles', 4) or 4))
        mci('close dhfx')
        if ph == 'focus' and f['sound'] and run:
            threading.Thread(target=s.play, args=(f['sound'],), daemon=True).start()
        s.fc.emit()

    def phase(s):
        f = s._focus
        auto = bool(s.c('pauto', True))
        if f['ph'] == 'focus':
            day = time.strftime('%Y-%m-%d')
            f['today'] += 1
            s.st.put('pomoday', {day: f['today']})
            long = f['cycle'] >= f['n']
            s.say('copy', 'spark', 'Focus done', f'{"Long break" if long else "Break"} · {s.plen("long" if long else "break") // 60} min', '#bf5af2', f'{f["today"]} done today')
            win_beep(s.h)
            s.enter('long' if long else 'break', f['cycle'], auto)
        else:
            nxt = 1 if f['ph'] == 'long' else f['cycle'] + 1
            s.say('copy', 'timer', 'Back to focus', f'Session {nxt} of {f["n"]}', '#bf5af2', '')
            win_beep(s.h)
            s.enter('focus', nxt, auto)

    @Slot(int, str)
    def focuson(s, mins, sound):
        if mins:
            s.cfg.insert('pfocus', int(mins))
        s._focus = s.idle()
        s._focus['sound'] = sound
        s.enter('focus', 1)

    @Slot()
    def pomotog(s):
        f = s._focus
        if not f['on']:
            s.focuson(0, f.get('sound', ''))
            return
        if f['paused']:
            f['paused'] = False
            f['end'] = time.time() + f['left']
            if f['ph'] == 'focus' and f['sound']:
                threading.Thread(target=s.play, args=(f['sound'],), daemon=True).start()
        else:
            f['paused'] = True
            f['left'] = max(0, f['end'] - time.time())
            mci('close dhfx')
        s.fc.emit()

    @Slot()
    def pomoskip(s):
        if s._focus['on']:
            s.phase()

    @Slot()
    def pomoreset(s):
        f = s._focus
        if f['on']:
            s.enter(f['ph'], f['cycle'], not f['paused'])

    @Slot(str)
    def focussound(s, sound):
        s._focus['sound'] = sound
        mci('close dhfx')
        if sound and s._focus['on'] and not s._focus['paused'] and s._focus['ph'] == 'focus':
            threading.Thread(target=s.play, args=(sound,), daemon=True).start()
        s.fc.emit()

    def play(s, sound):
        p = os.path.join(s.d, 'sounds', sound + '.wav')
        try:
            if not os.path.exists(p):
                os.makedirs(os.path.dirname(p), exist_ok=True)
                noise(p + '.tmp', sound)
                os.replace(p + '.tmp', p)
            s.later.emit(lambda: (mci('close dhfx'), mci(f'open "{p}" type mpegvideo alias dhfx'), mci('setaudio dhfx volume to 350'), mci('play dhfx repeat')))
        except Exception as e:
            log.warning('focus sound: %s', e)

    @Slot()
    def focusoff(s):
        mci('close dhfx')
        snd = s._focus.get('sound', '')
        s._focus = s.idle()
        s._focus['sound'] = snd
        s.fc.emit()

    def block(s):
        try:
            import psutil
            names = {x.strip().lower() for x in str(s.c('focusblock', '')).split(',') if x.strip()}
            names = {n if n.endswith('.exe') else n + '.exe' for n in names} - {'explorer.exe', 'python.exe', 'pythonw.exe', 'deskhalo.exe', 'svchost.exe'}
            for p in psutil.process_iter(['name']):
                if (p.info['name'] or '').lower() in names:
                    try:
                        p.terminate()
                        s.blocked += 1
                        s.later.emit(lambda n=p.info['name']: s.say('copy', 'timer', 'Closed ' + os.path.splitext(n)[0], 'You’re in focus mode', '#bf5af2', ''))
                    except Exception:
                        pass
        except Exception as e:
            log.debug('focus block: %s', e)

    @Slot()
    def voicenote(s):
        v = s._voice
        if v['busy']:
            return
        if not v['on']:
            s.vgen += 1
            s._voice = dict(on=True, t0=time.time(), secs=0, busy=False)
            g = s.vgen
            threading.Thread(target=s.rec, args=(g,), daemon=True).start()
        else:
            s._voice = dict(on=False, t0=0, secs=0, busy=True)
            s.vgen += 1
        s.vc.emit()

    def rec(s, g):
        os.makedirs(os.path.join(s.d, 'voice'), exist_ok=True)
        p = os.path.join(s.d, 'voice', time.strftime('Voice %Y-%m-%d %H-%M-%S.wav'))
        if not on:
            return
        mci('close dhvn')
        mci('open new type waveaudio alias dhvn')
        mci('set dhvn bitspersample 16 channels 1 samplespersec 16000')
        mci('record dhvn')
        while s.vgen == g:
            time.sleep(.1)
        mci('stop dhvn')
        mci(f'save dhvn "{p}"')
        mci('close dhvn')
        text = ''
        if os.path.exists(p) and os.path.getsize(p) > 2000:
            try:
                gm = s.h.ask.gem()
                if gm is not None:
                    import base64
                    from .talk import script
                    with open(p, 'rb') as f:
                        b64 = base64.b64encode(f.read()).decode()
                    text = gm.once({'contents': [{'role': 'user', 'parts': [{'text': 'This is a voice note. Write down what is said. ' + script(str(s.cfg.value('dmode') or 'auto'), str(s.cfg.value('dfrom') or 'auto')) + ' Reply with only that text.'},
                                                                             {'inline_data': {'mime_type': 'audio/wav', 'data': b64}}]}]}, 90).strip()
            except Exception as e:
                log.info('voice transcription: %s', e)
        s.later.emit(lambda: s.voiced(p, text))

    def voiced(s, p, text):
        import html
        s._voice = dict(on=False, t0=0, secs=0, busy=False)
        s.vc.emit()
        if not os.path.exists(p):
            s.say('copy', 'mic', 'Voice note failed', 'Check your microphone', '#ff453a', '')
            return
        i = s.h.notes.make()
        u = QUrl.fromLocalFile(p).toString()
        title = (text.split('\n')[0][:60] if text else time.strftime('Voice note %d %b, ') + lang.hm())
        body = ''.join(f'<p>{html.escape(x)}</p>' for x in text.split('\n') if x.strip()) if text else '<p>No transcript (add a Gemini key in Ask to get one).</p>'
        s.h.notes.put(i, title, body + f'<p><a href="{u}">▶ Play recording</a></p>')
        s.say('copy', 'mic', 'Voice note saved', title, '#ff375f', (text[:120] if text else 'Saved to Notes') + f'\x1fPlay=open:{p}')

    def smart(s, t):
        if not s.c('lsmart') or not t:
            return False
        x = t.strip()
        if len(x) > 4000:
            return False
        if re.fullmatch(r'https?://\S+', x):
            dom = urllib.parse.urlparse(x).netloc.replace('www.', '')
            s.say('copy', 'link', 'Link copied', dom, '#0a84ff', f'{x[:80]}\x1fOpen=open:{x};QR code=qr:{x}')
            return True
        m = re.fullmatch(r'(?i)(us\$|rs\.?|[$€£¥₹₩₽]|usd|eur|gbp|jpy|inr|aed|cad|aud|sgd|krw|cny|rmb|chf|rub)\s?([\d,]+(?:\.\d+)?)\s?(k|m|bn)?|([\d,]+(?:\.\d+)?)\s?(k|m|bn)?\s?(usd|eur|gbp|jpy|inr|aed|cad|aud|sgd|krw|cny|rmb|chf|rub|dollars?|euros?|pounds?)', x)
        if m:
            c = (m.group(1) or m.group(6) or '').lower()
            c = {'dollar': 'usd', 'dollars': 'usd', 'euro': 'eur', 'euros': 'eur', 'pound': 'gbp', 'pounds': 'gbp'}.get(c, c)
            src = cs.get(c)
            try:
                v = float((m.group(2) or m.group(4)).replace(',', '')) * {'k': 1e3, 'm': 1e6, 'bn': 1e9}.get((m.group(3) or m.group(5) or '').lower(), 1)
            except ValueError:
                src = None
            to = str(s.c('lcur', 'INR') or 'INR').upper()
            if src and src != to:
                threading.Thread(target=s.convert, args=(v, src, to), daemon=True).start()
                return True
        if x[:1] in '{[' and x[-1:] in '}]':
            try:
                json.loads(x)
                s.say('copy', 'code', 'JSON copied', f'{len(x)} characters', '#ff9f0a', 'Valid JSON\x1fFormat=json:fmt;Minify=json:min')
                s.pending = x
                return True
            except ValueError:
                pass
        m = re.fullmatch(r'#?([0-9a-fA-F]{6}|[0-9a-fA-F]{3})', x)
        mr = re.fullmatch(r'(?i)rgba?\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*(?:,\s*[\d.]+\s*)?\)', x)
        if (m and (x.startswith('#') or re.search('[a-fA-F]', x))) or mr:
            if mr:
                r, g, b = (min(255, int(mr.group(i))) for i in (1, 2, 3))
            else:
                h = m.group(1)
                h = ''.join(c * 2 for c in h) if len(h) == 3 else h
                r, g, b = int(h[:2], 16), int(h[2:4], 16), int(h[4:], 16)
            hx = f'#{r:02X}{g:02X}{b:02X}'
            s.say('copy', 'drop', hx, f'rgb({r}, {g}, {b})', hx, f'Colour\x1fCopy HEX=copy:{hx};Copy RGB=copy:rgb({r}, {g}, {b})')
            return True
        if re.fullmatch(r'[\d\s.+\-*/x×÷()%^]+', x) and re.search(r'\d\s*[+\-*/x×÷^%]\s*\d', x):
            try:
                e = x.replace('×', '*').replace('x', '*').replace('÷', '/').replace('^', '**')
                if len(e) < 120:
                    v = arith(e)
                    r = f'{v:,.6f}'.rstrip('0').rstrip('.') if isinstance(v, float) else f'{v:,}'
                    s.say('copy', 'calc', '= ' + r, x[:40], '#30d158', f'Calculated\x1fCopy result={"copy:" + r.replace(",", "")}')
                    return True
            except Exception:
                pass
        letters = [ch for ch in x if ch.isalpha()]
        if s.c('ltrans') and len(letters) >= 3 and sum(1 for ch in letters if ord(ch) > 0x24F) / len(letters) > .5 and len(x) < 1500:
            threading.Thread(target=s.translate, args=(x,), daemon=True).start()
            return True
        return False

    def convert(s, v, src, to):
        try:
            j = get(f'https://query1.finance.yahoo.com/v8/finance/chart/{src}{to}=X?range=1d&interval=1d', 8)
            r = float(j['chart']['result'][0]['meta']['regularMarketPrice'])
            out = money(v * r, to)
            s.later.emit(lambda: s.say('copy', 'swap', f'{money(v, src)} ≈ {out}', f'1 {src} = {r:,.2f} {to}', '#30d158', f'Converted\x1fCopy {out}=copy:{v * r:.2f}'))
        except Exception as e:
            log.debug('currency: %s', e)

    def translate(s, x):
        to = str(s.c('ltranslang', 'en') or 'en')
        try:
            j = get('https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=' + to + '&dt=t&q=' + urllib.parse.quote(x), 10)
            out = ''.join(p[0] for p in j[0] if p and p[0])
            src = j[2] if len(j) > 2 and isinstance(j[2], str) else ''
            if out and out.strip() != x.strip():
                s.later.emit(lambda: s.say('copy', 'globe', out[:80], f'Translated from {src.upper()}' if src else 'Translated', '#5e5ce6', out[:300] + f'\x1fCopy translation=copy:{out[:2000]}'))
        except Exception as e:
            log.debug('translate: %s', e)

    @Slot(str)
    def act(s, cmd):
        k, _, v = cmd.partition(':')
        cb = QGuiApplication.clipboard()
        if k == 'open':
            QDesktopServices.openUrl(QUrl(v) if re.match(r'^https?://', v) else QUrl.fromLocalFile(v))
        elif k == 'show' and on:
            win.reveal(v)
        elif k == 'copy':
            s.h.clip.skip = v
            cb.setText(v)
        elif k == 'json' and getattr(s, 'pending', ''):
            try:
                o = json.loads(s.pending)
                out = json.dumps(o, indent=2, ensure_ascii=False) if v == 'fmt' else json.dumps(o, separators=(',', ':'), ensure_ascii=False)
                s.h.clip.skip = out
                cb.setText(out)
                s.say('copy', 'code', 'Formatted JSON copied' if v == 'fmt' else 'Minified JSON copied', '', '#ff9f0a')
            except ValueError:
                pass
        elif k == 'qr':
            try:
                p = os.path.join(s.d, 'qr.png')

                def go():
                    import segno
                    from PySide6.QtGui import QImage
                    segno.make(v, error='m').save(p, scale=12, border=2)
                    return QImage(p)

                def done(img):
                    if img is None or img.isNull():
                        return
                    s.h.clip.mute = time.monotonic() + 3
                    cb.setImage(img)
                    s.h.shelf.add([p])
                    s.say('copy', 'link', 'QR code copied', 'Also on your shelf', '#0a84ff', '')
                off(go, done, 'qr')
            except Exception as e:
                log.warning('qr: %s', e)
        elif k == 'page':
            s.h.islandpage.emit(v)
        elif k == 'wish':
            s.h.bday.choose(v)
            s.h.islandpage.emit('cal')
        elif k == 'said':
            cb.setText(getattr(s.h, 'said', ''))
        elif k == 'near':
            a, _, i = v.partition(':')
            o = s.offers.get(i)
            if o and o['st'] == 'wait':
                o['st'] = 'ok' if a == 'ok' else 'no'
        elif k == 'focus':
            s.focusoff()
        elif k == 'voice':
            s.voicenote()

    def meetpeer(s, j, ip):
        """Remembers a PC that said hello. Anything on the network can send here, so odd messages are dropped."""
        if not isinstance(j, dict) or j.get('dh') != 1:
            return
        i, p = j.get('id'), j.get('p', 47851)
        if not isinstance(i, str) or not i or i == s.uid or not isinstance(p, int) or not 1024 <= p <= 65535:
            return
        i = i[:40]
        if i in s.peerseen or len(s.peerseen) < 40:
            s.peerseen[i] = dict(id=i, n=str(j.get('n', 'PC'))[:30], ip=ip, p=p, t=time.time())

    def nearloop(s):
        srv = None
        sk = None
        while s.run:
            if not s.c('lnear'):
                if srv:
                    srv.shutdown()
                    srv.server_close()
                    srv = None
                if sk:
                    sk.close()
                    sk = None
                if s._peers:
                    s.later.emit(lambda: s.peerset([]))
                time.sleep(3)
                continue
            if srv is None:
                for port in range(47851, 47861):
                    try:
                        nearsrv.L = s
                        srv = ThreadingHTTPServer(('0.0.0.0', port), nearsrv)
                        srv.daemon_threads = True
                        s.port = port
                        threading.Thread(target=srv.serve_forever, daemon=True).start()
                        break
                    except OSError:
                        srv = None
                if srv is None:
                    time.sleep(30)
                    continue
                try:
                    sk = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    sk.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                    sk.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
                    sk.bind(('', 47850))
                    sk.settimeout(1.0)
                except OSError as e:
                    log.warning('nearby discovery off: %s', e)
                    sk = None
            msg = json.dumps({'dh': 1, 'n': s.me, 'id': s.uid, 'p': s.port}).encode()
            if sk:
                try:
                    sk.sendto(msg, ('255.255.255.255', 47850))
                except OSError:
                    pass
                t0 = time.time()
                while time.time() - t0 < 3:
                    try:
                        b, a = sk.recvfrom(2048)
                        j = json.loads(b)
                        s.meetpeer(j, a[0])
                    except socket.timeout:
                        pass
                    except (ValueError, TypeError, RecursionError):
                        pass
                    except OSError:
                        time.sleep(.25)
            else:
                time.sleep(3)
            s.peerseen = {k: v for k, v in s.peerseen.items() if time.time() - v['t'] < 10}
            ps = sorted([dict(id=x['id'], n=x['n'], ip=x['ip'], p=x['p']) for x in s.peerseen.values() if time.time() - x['t'] < 10], key=lambda x: x['n'])
            if ps != s._peers:
                s.later.emit(lambda q=ps: s.peerset(q))
            for i in [i for i, o in list(s.offers.items()) if time.time() - o['t'] > 600]:
                s.offers.pop(i, None)

    def peerset(s, q):
        s._peers = q
        s.pr.emit()

    def incoming(s, i):
        o = s.offers[i]
        n = len(o['files'])
        what = o['files'][0][0] if n == 1 else f'{n} files'
        tot = sum(f[1] for f in o['files'])
        s.say('rem', 'nearby', f'{o["frm"]} wants to send', what, '#0a84ff', f'{nice(tot)}\x1fAccept=near:ok:{i};Decline=near:no:{i}')
        QTimer.singleShot(60000, lambda: o.update(st='no') if o['st'] == 'wait' else None)

    def got(s, p, frm):
        s.h.shelf.add([p])
        s.say('copy', 'nearby', 'Received from ' + frm, os.path.basename(p), '#0a84ff', f'Saved to Downloads › DeskHalo\x1fOpen=open:{p};Show in folder=show:{p}')

    @Slot(str)
    def send(s, pid):
        peer = next((x for x in s._peers if x['id'] == pid), None)
        files = [x['p'] for x in s.h.shelf._items if not x['d']]
        if not peer or not files:
            s.say('copy', 'nearby', 'Nothing to send', 'Drop files on the Shelf first', '#ff9f0a', '')
            return
        s.say('copy', 'nearby', 'Waiting for ' + peer['n'], f'{len(files)} file{"s" if len(files) > 1 else ""}', '#0a84ff', 'They need to accept')
        threading.Thread(target=s.push, args=(peer, files), daemon=True).start()

    def push(s, peer, files):
        base = f'http://{peer["ip"]}:{peer["p"]}'
        try:
            body = json.dumps({'from': s.me, 'files': [{'n': os.path.basename(f), 's': os.path.getsize(f)} for f in files]}).encode()
            rq = urllib.request.Request(base + '/offer', data=body, headers={'Content-Type': 'application/json'}, method='POST')
            with urllib.request.urlopen(rq, timeout=8) as r:
                i = json.loads(r.read())['id']
            st = 'wait'
            t0 = time.time()
            while st == 'wait' and time.time() - t0 < 62:
                time.sleep(1)
                with urllib.request.urlopen(base + '/offer/' + i, timeout=5) as r:
                    st = json.loads(r.read())['st']
            if st != 'ok':
                s.later.emit(lambda: s.say('copy', 'nearby', peer['n'] + ' declined', '', '#ff453a'))
                return
            for f in files:
                with open(f, 'rb') as fh:
                    rq = urllib.request.Request(base + f'/up/{i}?name=' + urllib.parse.quote(os.path.basename(f)), data=fh, headers={'Content-Length': str(os.path.getsize(f))}, method='POST')
                    urllib.request.urlopen(rq, timeout=600).read()
            s.later.emit(lambda: s.say('copy', 'nearby', 'Sent to ' + peer['n'], f'{len(files)} file{"s" if len(files) > 1 else ""}', '#30d158'))
        except Exception as e:
            log.warning('nearby send: %s', e)
            m = str(e)[:60]
            s.later.emit(lambda: s.say('copy', 'nearby', 'Could not send', m, '#ff453a'))


def win_beep(h):
    try:
        from . import win
        win.beep(h.wav)
    except Exception:
        pass
