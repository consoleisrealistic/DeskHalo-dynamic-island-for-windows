"""OBS Studio: recording and streaming, over the WebSocket server that comes with OBS. Only talks to this PC."""
import os
import json
import time
import base64
import hashlib
import logging
import secrets
import socket
import struct
import threading

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop

log = logging.getLogger('island.obs')
guid = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11'


class wsock:
    """As much of a WebSocket client as OBS needs: text messages, both ways, on one connection."""

    def __init__(s, port, wait=3.0):
        s.s = socket.create_connection(('127.0.0.1', port), wait)
        s.buf = b''
        key = base64.b64encode(secrets.token_bytes(16)).decode()
        s.s.sendall((f'GET / HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\n'
                     'Sec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: obswebsocket.json\r\n\r\n').encode())
        while b'\r\n\r\n' not in s.buf:
            s.more()
            if len(s.buf) > 16384:
                raise OSError('not a WebSocket server')
        head, _, s.buf = s.buf.partition(b'\r\n\r\n')
        good = base64.b64encode(hashlib.sha1((key + guid).encode()).digest()).decode()
        if b' 101 ' not in head.split(b'\r\n')[0] or good.encode() not in head:
            raise OSError('not a WebSocket server')

    def more(s):
        b = s.s.recv(65536)
        if not b:
            raise OSError('closed')
        s.buf += b

    def take(s, n, rest=True):
        """n bytes. Inside a message a pause is waited out, so its parts never get mixed up; only between messages it is reported."""
        late = 0
        while len(s.buf) < n:
            try:
                s.more()
            except TimeoutError:
                late += 1
                if (not rest and not s.buf) or late > 3:
                    raise
        b, s.buf = s.buf[:n], s.buf[n:]
        return b

    def send(s, op, b):
        m = secrets.token_bytes(4)
        n = len(b)
        head = bytes([0x80 | op]) + (bytes([0x80 | n]) if n < 126 else bytes([0x80 | 126]) + struct.pack('!H', n) if n < 65536 else bytes([0x80 | 127]) + struct.pack('!Q', n))
        s.s.sendall(head + m + bytes(x ^ m[i % 4] for i, x in enumerate(b)))

    def say(s, o):
        s.send(1, json.dumps(o).encode())

    def hear(s):
        whole = b''
        while True:
            a, b = s.take(2, bool(whole))
            n = b & 127
            if n == 126:
                n = struct.unpack('!H', s.take(2))[0]
            elif n == 127:
                n = struct.unpack('!Q', s.take(8))[0]
            if n > 4_000_000:
                raise OSError('message too big')
            d = s.take(n)
            op = a & 15
            if op == 8:
                raise OSError('closed %s' % (struct.unpack('!H', d[:2])[0] if len(d) > 1 else ''))
            if op == 9:
                s.send(10, d)
            elif op in (0, 1, 2):
                whole += d
                if a & 0x80:
                    return json.loads(whole.decode('utf-8', 'replace'))

    def close(s):
        try:
            s.s.close()
        except OSError:
            pass


def setup():
    """Port and password that OBS itself saved, so nothing has to be typed. None while its server is switched off."""
    f = os.path.join(os.environ.get('APPDATA', ''), 'obs-studio', 'plugin_config', 'obs-websocket', 'config.json')
    try:
        with open(f, encoding='utf-8-sig') as h:
            j = json.load(h)
        if not j.get('server_enabled'):
            return None
        return int(j.get('server_port') or 4455), str(j.get('server_password') or '') if j.get('auth_required', True) else ''
    except (OSError, ValueError, AttributeError):
        return None


def proof(pw, a):
    x = base64.b64encode(hashlib.sha256((pw + a['salt']).encode()).digest()).decode()
    return base64.b64encode(hashlib.sha256((x + a['challenge']).encode()).digest()).decode()


class obs(QObject):
    chg = Signal()
    later = Signal(object)

    ok = prop(bool, 'ok', chg)
    rec = prop(bool, 'rec', chg)
    paused = prop(bool, 'paused', chg)
    air = prop(bool, 'air', chg)
    secs = prop(int, 'secs', chg)
    drops = prop(float, 'drops', chg)
    state = prop(str, 'state', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._ok = s._rec = s._paused = s._air = False
        s._secs, s._drops, s._state = 0, 0.0, ''
        s.run, s.ws, s.th = False, None, None
        s.conf = setup
        s.wake = threading.Event()
        s.lock = threading.Lock()
        s.later.connect(lambda f: f())
        s.tm = QTimer(s, interval=1000, timeout=s.beat)
        s.t0 = 0.0
        h.cfg.valueChanged.connect(lambda k, v: s.start() if k == 'obson' else None)

    def start(s):
        on = bool(s.h.cfg.value('obson')) and not s.demo
        if on and not s.run:
            s.run = True
            s.wake.clear()
            s.th = threading.Thread(target=s.loop, args=(s.wake,), name='obs', daemon=True)
            s.th.start()
        elif not on and s.run:
            s.stop()
            s.put(ok=False, rec=False, paused=False, air=False, secs=0, state='')

    def stop(s):
        s.run = False
        s.wake.set()
        s.wake = threading.Event()
        w = s.ws
        if w:
            w.close()

    def put(s, **kv):
        was = (s._rec, s._air)
        if all(getattr(s, '_' + k) == v for k, v in kv.items()):
            return
        for k, v in kv.items():
            setattr(s, '_' + k, v)
        (s.tm.start if (s._rec and not s._paused) or s._air else s.tm.stop)()
        if was != (s._rec, s._air):
            log.info('obs recording %s, live %s', s._rec, s._air)
        s.chg.emit()

    def clock(s, n):
        s.t0 = time.monotonic() - n
        s.put(secs=int(n))

    def beat(s):
        if not s._paused or s._air:
            s._secs = int(time.monotonic() - s.t0)
            s.chg.emit()

    def loop(s, wake):
        while not wake.is_set():
            c = s.conf()
            if c is None:
                s.later.emit(lambda: s.run and s.put(ok=False, rec=False, paused=False, air=False, state='off'))
            else:
                try:
                    s.talk(wsock(c[0]), c[1], wake)
                except Exception as e:
                    st = 'pass' if '4009' in str(e) else 'wait'
                    log.debug('obs: %s', e)
                    s.later.emit(lambda st=st: s.run and s.put(ok=False, rec=False, paused=False, air=False, state=st))
            wake.wait(6)

    def talk(s, ws, pw, wake):
        s.ws = ws
        try:
            hi = ws.hear()['d']
            d = dict(rpcVersion=1, eventSubscriptions=64)
            if hi.get('authentication'):
                d['authentication'] = proof(pw, hi['authentication'])
            ws.say(dict(op=1, d=d))
            if ws.hear().get('op') != 2:
                raise OSError('refused')
            s.later.emit(lambda: s.put(ok=True, state='on'))
            s.ask('GetRecordStatus')
            s.ask('GetStreamStatus')
            ws.s.settimeout(5)
            while not wake.is_set():
                try:
                    m = ws.hear()
                except TimeoutError:
                    s.ask('GetRecordStatus')
                    s.ask('GetStreamStatus')
                    continue
                s.later.emit(lambda m=m: s.run and s.got(m))
        finally:
            s.ws = None
            ws.close()

    def ask(s, what):
        w = s.ws
        if not w:
            return
        try:
            with s.lock:
                w.say(dict(op=6, d=dict(requestType=what, requestId=what)))
        except OSError as e:
            log.debug('obs request: %s', e)

    def got(s, m):
        d = m.get('d') or {}
        if m.get('op') == 5:
            t, e = d.get('eventType'), d.get('eventData') or {}
            st = str(e.get('outputState', ''))
            if t == 'RecordStateChanged':
                if st.endswith('_STOPPED'):
                    s.put(rec=False, paused=False)
                    p = str(e.get('outputPath') or '')
                    if p:
                        s.h.say('shot', 'rec', 'Recording saved', os.path.basename(p), -1.0, '#ff453a', f'{os.path.basename(p)}\x1fShow in folder=show:{p};Open=open:{p}')
                else:
                    s.ask('GetRecordStatus')
            elif t == 'StreamStateChanged':
                s.ask('GetStreamStatus')
        elif m.get('op') == 7:
            r, k = d.get('responseData') or {}, d.get('requestType')
            if k == 'GetRecordStatus':
                s.put(rec=bool(r.get('outputActive')), paused=bool(r.get('outputPaused')))
                if s._rec and not s._air:
                    s.clock(float(r.get('outputDuration') or 0) / 1000)
            elif k == 'GetStreamStatus':
                s.put(air=bool(r.get('outputActive')))
                if s._air:
                    s.clock(float(r.get('outputDuration') or 0) / 1000)
                    n = float(r.get('outputTotalFrames') or 0)
                    s.put(drops=round(float(r.get('outputSkippedFrames') or 0) / n * 100, 1) if n else 0.0)

    @Slot()
    def pause(s):
        if s.demo:
            s.put(paused=not s._paused)
        s.ask('ToggleRecordPause')

    @Slot()
    def finish(s):
        if s.demo:
            s.put(rec=False)
        s.ask('StopRecord')
