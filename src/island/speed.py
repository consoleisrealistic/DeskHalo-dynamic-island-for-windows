import ssl
import time
import math
import socket
import logging
import threading
import http.client
import urllib.parse

from PySide6.QtCore import QObject, Signal, Slot

from .base import prop
from .lang import day as day_, tr, trn

log = logging.getLogger('island.speed')
agent = 'DeskHalo/1.0 (DeskHalo for Windows)'
span = 9.0
ramp = 1.8
big = 1_000_000_000
pool = (
    dict(n='Cloudflare', h='speed.cloudflare.com', d='/__down?bytes={n}', u='/__up', cap=100_000_000),
    dict(n='Hetzner Singapore', h='sin-speed.hetzner.com', d='/1GB.bin'),
    dict(n='Hetzner Falkenstein', h='fsn1-speed.hetzner.com', d='/1GB.bin'),
    dict(n='Hetzner Nuremberg', h='nbg1-speed.hetzner.com', d='/1GB.bin'),
    dict(n='Hetzner Helsinki', h='hel1-speed.hetzner.com', d='/1GB.bin'),
    dict(n='Hetzner Ashburn', h='ash-speed.hetzner.com', d='/1GB.bin'),
    dict(n='Hetzner Hillsboro', h='hil-speed.hetzner.com', d='/1GB.bin'),
    dict(n='OVH', h='proof.ovh.net', d='/files/10Gb.dat'),
    dict(n='Linode Mumbai', h='speedtest.mumbai1.linode.com', d='/100MB-mumbai1.bin'),
    dict(n='Linode Singapore', h='speedtest.singapore.linode.com', d='/100MB-singapore.bin'),
    dict(n='Linode Frankfurt', h='speedtest.frankfurt.linode.com', d='/100MB-frankfurt.bin'),
)


class nope(Exception):
    def __init__(s, code, wait=0.0):
        super().__init__(f'server said {code}')
        s.code = code
        s.wait = wait


def mine(url):
    u = urllib.parse.urlsplit(url.strip() if '://' in url else 'http://' + url.strip())
    if not u.hostname:
        return None
    base = u.path.rstrip('/')
    return dict(n='Your server', h=u.hostname, port=u.port or (443 if u.scheme == 'https' else 80), tls=u.scheme == 'https',
                d=base + '/down?bytes={n}', u=base + '/up', cap=big, own=True)


def wait(r):
    try:
        return min(30.0, float(r.getheader('retry-after') or 0))
    except ValueError:
        return 0.0


class speed(QObject):
    chg = Signal()
    beat = Signal()
    upd = Signal(str, float, float, int)
    fin = Signal(object)

    state = prop(str, 'state', chg)
    ping = prop(float, 'ping', chg)
    jit = prop(float, 'jit', chg)
    loss = prop(float, 'loss', chg)
    load = prop(float, 'load', chg)
    down = prop(float, 'down', chg)
    up = prop(float, 'up', chg)
    where = prop(str, 'where', chg)
    when = prop(str, 'when', chg)
    err = prop(str, 'err', chg)
    warn = prop(str, 'warn', chg)
    live = prop(float, 'live', beat)
    prog = prop(float, 'prog', beat)
    trail = prop('QVariantList', 'trail', beat)
    hist = prop('QVariantList', 'hist', chg)

    def __init__(s, st, cfg=None, demo=False):
        super().__init__()
        s.st = st
        s.cfg = cfg
        s.demo = demo
        d = st.get('speed', {})
        num = lambda k: float(d[k]) if isinstance(d.get(k), (int, float)) else -1.0
        s._state = 'idle'
        s._ping, s._jit, s._down, s._up = num('ping'), num('jit'), num('down'), num('up')
        s._loss, s._load = num('loss'), num('load')
        s._where = d.get('where') if isinstance(d.get('where'), str) else ''
        s.at = num('at')
        s._hist = [h for h in st.get('speedhist', []) if isinstance(h, dict) and 'down' in h][-20:]
        s._when = s._err = s._warn = ''
        s._live = s._prog = 0.0
        s._trail = []
        s.spot = ''
        s.gen = 0
        s.lk = threading.Lock()
        s.upd.connect(s.take)
        s.fin.connect(s.done)
        s.stamp()

    def stamp(s):
        if s.at <= 0:
            s._when = ''
            return
        m = (time.time() - s.at) / 60
        s._when = tr('just now') if m < 2 else trn(f'{int(m)} min ago') if m < 60 else trn(f'{int(m / 60)} h ago') if m < 1440 else day_('%d %b', time.localtime(s.at))

    @Slot()
    def fresh(s):
        s.stamp()
        s.chg.emit()

    @Slot()
    def go(s):
        if s._state in ('find', 'ping', 'down', 'up'):
            return
        s.gen += 1
        s._state, s._err, s._warn = 'find', '', ''
        s._ping = s._jit = s._down = s._up = s._loss = s._load = -1.0
        s._live = s._prog = 0.0
        s._trail = []
        s.chg.emit()
        s.beat.emit()
        own = mine(str(s.cfg.value('spdurl') or '')) if s.cfg is not None and s.cfg.value('spdurl') else None
        s.upd.emit('find', 0.0, 0.0, s.gen)
        threading.Thread(target=s.fake if s.demo else s.run, args=(s.gen, own), name='speedtest', daemon=True).start()

    @Slot()
    def wipe(s):
        s._hist = []
        s.st.put('speedhist', [])
        s.chg.emit()

    @Slot(result=str)
    def summary(s):
        if s._down < 0:
            return ''
        out = f'Download {s._down:.1f} Mbps · Upload {s._up:.1f} Mbps · Ping {s._ping:.0f} ms'
        if s._jit >= 0:
            out += f' · Jitter {s._jit:.1f} ms'
        if s._where:
            out += f' · {s._where}'
        return out + ' (DeskHalo speed test)'

    @Slot()
    def stop(s):
        if s._state in ('find', 'ping', 'down', 'up'):
            s.gen += 1
            s._state = 'idle'
            s._live = s._prog = 0.0
            s._trail = []
            s.chg.emit()
            s.beat.emit()

    def take(s, k, a, b, gen=-1):
        if gen != s.gen:
            return
        if k in ('find', 'ping', 'down', 'up') and s._state != k:
            s._state = k
            s._trail = []
            s.chg.emit()
        if k == 'where':
            s._where = s.spot
            s.chg.emit()
        if k == 'live':
            s._live, s._prog = a, b
            s._trail = (s._trail + [a])[-60:]
            s.beat.emit()
        elif k == 'pinged':
            s._ping, s._jit = a, b
            s.chg.emit()
        elif k == 'lost':
            s._loss = a
            s.chg.emit()
        elif k == 'loaded':
            s._load = a
            s.chg.emit()
        elif k == 'downed':
            s._down = a
            s.chg.emit()
        elif k == 'upped':
            s._up = a
            s.chg.emit()

    def done(s, r):
        gen, err, where, warn = r
        if gen != s.gen:
            return
        s._where = where or s._where
        s._warn = warn
        if err:
            s._state, s._err = 'fail', err
            log.warning('speed test failed: %s', err)
        else:
            s._state = 'done'
            s.at = time.time()
            s.st.put('speed', dict(ping=s._ping, jit=s._jit, loss=s._loss, load=s._load, down=s._down, up=s._up, where=s._where, at=s.at))
            s._hist = (s._hist + [dict(ping=round(s._ping, 1), down=round(s._down, 1), up=round(s._up, 1), jit=round(s._jit, 1), at=s.at, where=s._where)])[-20:]
            s.st.put('speedhist', s._hist)
            log.info('speed test: ping %.1f ms (loaded %.1f), jitter %.1f, loss %.0f%%, down %.1f, up %.1f Mbps, %s%s',
                     s._ping, s._load, s._jit, max(0, s._loss), s._down, s._up, s._where, f' ({warn})' if warn else '')
        s._live = s._prog = 0.0
        s.stamp()
        s.chg.emit()
        s.beat.emit()

    def port(s, v):
        return v.get('port', 443 if v.get('tls', True) else 80)

    def link(s, v, t=10):
        if v.get('tls', True):
            return http.client.HTTPSConnection(v['h'], s.port(v), timeout=t, context=ssl.create_default_context())
        return http.client.HTTPConnection(v['h'], s.port(v), timeout=t)

    def knock(s, v, t=2.5):
        t0 = time.perf_counter()
        k = socket.create_connection((v['h'], s.port(v)), timeout=t)
        ms = (time.perf_counter() - t0) * 1000
        k.close()
        return ms

    def near(s, gen, own):
        found = {}
        cand = ([own] if own else []) + list(pool)

        def try_(v):
            best = None
            for _ in range(2):
                try:
                    socket.getaddrinfo(v['h'], s.port(v))
                    ms = s.knock(v)
                    best = ms if best is None else min(best, ms)
                except OSError:
                    pass
            if best is not None:
                found[v['h']] = best

        ths = [threading.Thread(target=try_, args=(v,), daemon=True) for v in cand]
        for t in ths:
            t.start()
        t0 = time.monotonic()
        for t in ths:
            t.join(max(0.1, 6 - (time.monotonic() - t0)))
        if gen != s.gen:
            return None
        live = [dict(v, rtt=found[v['h']]) for v in cand if v['h'] in found]
        live.sort(key=lambda v: (not v.get('own'), v['rtt']))
        log.info('speed servers: %s', ', '.join(f"{v['n']} {v['rtt']:.0f} ms" for v in live) or 'none reachable')
        return live

    def check(s, v):
        c = s.link(v, 8)
        try:
            path = v['d'].format(n=1000)
            c.request('GET', path, headers={'User-Agent': agent, 'Range': 'bytes=0-999', 'Accept-Encoding': 'identity'})
            r = c.getresponse()
            r.read(2000)
            if r.status not in (200, 206):
                raise nope(r.status, wait(r))
        finally:
            c.close()

    def echo(s, gen, v):
        out, bad = [], 0
        for i in range(16):
            if gen != s.gen:
                return None
            try:
                ms = s.knock(v)
                if i:
                    out.append(ms)
                    s.upd.emit('live', ms, i / 15, gen)
            except OSError:
                if i:
                    bad += 1
            time.sleep(0.08)
        if not out:
            return []
        s.upd.emit('lost', 100.0 * bad / 15, 0.0, gen)
        return out

    def drop(s, ring, v, why):
        with s.lk:
            if ring and ring[0] is v:
                ring.pop(0)
                log.info('server %s dropped (%s), moving on', v['n'], why)

    def pull(s, gen, cnt, i, bad, halt, ring):
        miss = 0
        while gen == s.gen and not halt.is_set():
            with s.lk:
                if not ring:
                    return
                v = ring[0]
            c = s.link(v)
            try:
                c.request('GET', v['d'].format(n=v.get('cap', big)), headers={'User-Agent': agent, 'Accept-Encoding': 'identity'})
                r = c.getresponse()
                if r.status != 200:
                    raise nope(r.status, wait(r))
                miss = 0
                while gen == s.gen and not halt.is_set():
                    b = r.read(131072)
                    if not b:
                        break
                    cnt[i] += len(b)
            except nope as e:
                bad.append(f"{v['n']}: {e}")
                s.drop(ring, v, e.code)
            except Exception as e:
                bad.append(f"{v['n']}: {e}")
                miss += 1
                if miss >= 3:
                    s.drop(ring, v, e)
                    miss = 0
                time.sleep(0.25)
            finally:
                c.close()

    def push(s, gen, cnt, i, bad, halt, ring):
        blob = bytes(65536)
        size = 400_000_000
        miss = 0
        while gen == s.gen and not halt.is_set():
            with s.lk:
                if not ring:
                    return
                v = ring[0]
            c = s.link(v)
            try:
                c.connect()
                try:
                    c.sock.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, 131072)
                except OSError:
                    pass
                c.putrequest('POST', v['u'], skip_accept_encoding=True)
                c.putheader('User-Agent', agent)
                c.putheader('Content-Type', 'application/octet-stream')
                c.putheader('Content-Length', str(size))
                c.endheaders()
                sent = 0
                while sent < size and gen == s.gen and not halt.is_set():
                    c.send(blob)
                    sent += len(blob)
                    cnt[i] += len(blob)
                    if sent >= 4_000_000:
                        miss = 0
            except Exception as e:
                bad.append(f"{v['n']}: {e}")
                miss += 1
                if miss >= 2:
                    s.drop(ring, v, e)
                    miss = 0
                time.sleep(0.25)
            finally:
                c.close()

    def flow(s, gen, kind, work, n, ring, pinger=None):
        cnt, bad = [0] * n, []
        halt = threading.Event()
        ths = [threading.Thread(target=work, args=(gen, cnt, i, bad, halt, ring), daemon=True) for i in range(n)]
        s.upd.emit(kind, 0.0, 0.0, gen)
        for t in ths:
            t.start()
        loads = []
        if pinger:
            def side():
                time.sleep(ramp)
                while not halt.is_set() and gen == s.gen:
                    try:
                        loads.append(s.knock(pinger, 2))
                    except OSError:
                        pass
                    time.sleep(0.35)
            threading.Thread(target=side, daemon=True).start()
        t0 = time.perf_counter()
        marks = [(t0, 0)]
        base = None
        while gen == s.gen:
            time.sleep(0.1)
            now, tot = time.perf_counter(), sum(cnt)
            marks.append((now, tot))
            old = next(m for m in marks if now - m[0] <= 0.8)
            if now > old[0]:
                s.upd.emit('live', (tot - old[1]) * 8 / 1e6 / (now - old[0]), min(1.0, (now - t0) / span), gen)
            if base is None and now - t0 >= ramp:
                base = (now, tot)
            if now - t0 >= span or not any(t.is_alive() for t in ths):
                break
        halt.set()
        now, tot = time.perf_counter(), sum(cnt)
        if gen != s.gen:
            return None, loads
        a = base or (t0, 0)
        if tot - a[1] <= 0 or now - a[0] < 0.5:
            return (bad[-1] if bad else 'no data moved'), loads
        return (tot - a[1]) * 8 / 1e6 / (now - a[0]), loads

    def run(s, gen, own):
        where, warn = '', ''
        try:
            live = s.near(gen, own)
            if live is None:
                return
            if not live:
                s.fin.emit((gen, 'No test server answered. Check your connection', '', ''))
                return
            downs = []
            for v in live:
                if gen != s.gen:
                    return
                try:
                    s.check(v)
                    downs.append(v)
                    if len(downs) >= 3:
                        break
                except nope as e:
                    log.info('download server %s refused (%s)', v['n'], e.code)
                except Exception as e:
                    log.info('download server %s unusable: %s', v['n'], e)
            if not downs:
                s.fin.emit((gen, 'Every test server refused, try again in a minute', '', ''))
                return
            lead = downs[0]
            where = f"{lead['n']} · {lead['rtt']:.0f} ms away"
            s.upd.emit('where', 0.0, 0.0, gen)
            s.spot = where
            s.upd.emit('ping', 0.0, 0.0, gen)
            ms = s.echo(gen, lead)
            if ms is None:
                return
            if not ms:
                s.fin.emit((gen, 'The test server stopped answering', where, ''))
                return
            ms.sort()
            keep = ms[:max(3, len(ms) * 3 // 4)]
            jit = sum(abs(a - b) for a, b in zip(ms, ms[1:])) / max(1, len(ms) - 1)
            s.upd.emit('pinged', keep[len(keep) // 2], jit, gen)
            v, loads = s.flow(gen, 'down', s.pull, 6, list(downs), lead)
            if v is None:
                return
            if isinstance(v, str):
                s.fin.emit((gen, f'Download test failed ({v})', where, ''))
                return
            s.upd.emit('downed', v, 0.0, gen)
            if loads:
                loads.sort()
                s.upd.emit('loaded', loads[len(loads) // 2], 0.0, gen)
            time.sleep(0.3)
            ups = [x for x in live if x.get('u')]
            got = []
            for x in ups:
                if gen != s.gen:
                    return
                for _ in range(2):
                    try:
                        s.poke(x)
                        got.append(x)
                        break
                    except nope as e:
                        if e.code == 429 and e.wait <= 8:
                            log.info('upload server %s busy, waiting %.0f s', x['n'], e.wait or 3)
                            s.upd.emit('up', 0.0, 0.0, gen)
                            time.sleep(e.wait or 3)
                            continue
                        log.info('upload server %s refused (%s)', x['n'], e.code)
                        break
                    except Exception as e:
                        log.info('upload server %s unusable: %s', x['n'], e)
                        break
            if not got:
                s.fin.emit((gen, '', where, 'Upload server is rate limiting, try again in a minute' if ups else 'No upload server reachable'))
                return
            v, _ = s.flow(gen, 'up', s.push, 4, got)
            if v is None:
                return
            if isinstance(v, str):
                warn = f'Upload test failed ({v})'
            else:
                s.upd.emit('upped', v, 0.0, gen)
            s.fin.emit((gen, '', where, warn))
        except Exception as e:
            log.exception('speed test crashed')
            s.fin.emit((gen, str(e), where, ''))

    def poke(s, v):
        c = s.link(v, 8)
        try:
            body = bytes(1000)
            c.request('POST', v['u'], body=body, headers={'User-Agent': agent, 'Content-Type': 'application/octet-stream'})
            r = c.getresponse()
            r.read(4096)
            if r.status >= 400:
                raise nope(r.status, wait(r))
        finally:
            c.close()

    def fake(s, gen, own):
        s.upd.emit('find', 0.0, 0.0, gen)
        time.sleep(0.5)
        for i in range(15):
            if gen != s.gen:
                return
            s.upd.emit('ping', 0.0, 0.0, gen)
            s.upd.emit('live', 14 + 3 * math.sin(i), i / 14, gen)
            time.sleep(0.07)
        s.upd.emit('pinged', 14.0, 1.8, gen)
        s.upd.emit('lost', 0.0, 0.0, gen)
        for kind, top, key in (('down', 186.0, 'downed'), ('up', 42.0, 'upped')):
            s.upd.emit(kind, 0.0, 0.0, gen)
            for i in range(40):
                if gen != s.gen:
                    return
                k = i / 39
                s.upd.emit('live', top * (1 - math.exp(-k * 7)) * (1 + 0.05 * math.sin(i * 1.3)), k, gen)
                time.sleep(0.09)
            s.upd.emit(key, top, 0.0, gen)
            if kind == 'down':
                s.upd.emit('loaded', 31.0, 0.0, gen)
            time.sleep(0.3)
        s.fin.emit((gen, '', 'Cloudflare · 9 ms away', ''))
