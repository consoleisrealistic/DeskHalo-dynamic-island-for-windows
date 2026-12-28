import os
import sys
import math
import time
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot

from .base import prop

log = logging.getLogger('island.audio')


def loud():
    """The programs that make a sound right now, by name without .exe. Call it from a thread that has COM set up."""
    from pycaw.pycaw import AudioUtilities, IAudioMeterInformation
    out = set()
    for i in range(4):
        for x in AudioUtilities.GetAllSessions():
            try:
                if x.ProcessId in (0, os.getpid()) or not x.Process or x.SimpleAudioVolume.GetMute():
                    continue
                if float(x._ctl.QueryInterface(IAudioMeterInformation).GetPeakValue()) > .002:
                    out.add(os.path.splitext(x.Process.name())[0].lower())
            except Exception:
                continue
        time.sleep(.12)
    return out


class audio(QObject):
    chg = Signal()
    bump = Signal(float, bool)
    dev = Signal(str)
    got = Signal(float, bool, str, bool)
    mixed = Signal(list)
    lists = Signal(object)
    plug = Signal(str, str, bool)
    devd = Signal()
    voice = Signal(bool)

    v = prop(float, 'v', chg)
    mute = prop(bool, 'mute', chg)
    name = prop(str, 'name', chg)
    ok = prop(bool, 'ok', chg)
    mic = prop(bool, 'mic', chg)
    outs = prop('QVariantList', 'outs', devd)
    ins = prop('QVariantList', 'ins', devd)

    def __init__(s, demo=False):
        super().__init__()
        s.demo = demo or sys.platform != 'win32'
        s._v = 0.6 if s.demo else 0.0
        s._mute = False
        s._mic = False
        s._name = ''
        s._ok = s.demo
        s.on = True
        s.q = []
        s.ql = threading.Lock()
        s.mine = 0.0
        s.first = True
        s._outs = [dict(id='a', n='Speakers (Realtek Audio)', on=True), dict(id='b', n='Headphones (ZEB-Silencio)', on=False)] if s.demo else []
        s._ins = [dict(id='c', n='Microphone (Realtek Audio)', on=True)] if s.demo else []
        s.known = None
        s.chat = False
        s.talking = False
        s.heard = None
        s.runs = 0
        s.fresh = True
        s.hear = 0
        s.ears = 0
        s.lv = s.kick = s.slow = s.prev = 0.0
        s.top = 0.05
        s.beat = 0.0
        s.real = False
        s.got.connect(s.take)
        s.lists.connect(s.fill)

    def start(s):
        if not s.demo:
            threading.Thread(target=s.spin, name='audio', daemon=True).start()

    def stop(s):
        s.on = False

    def take(s, v, m, n, mic):
        s._mic = mic
        moved = abs(v - s._v) > 0.004 or m != s._mute
        swapd = n != s._name and bool(n)
        s._v, s._mute, s._ok = v, m, True
        s._name = n or s._name
        s.chg.emit()
        if s.first:
            s.first = False
            return
        if swapd:
            s.dev.emit(n)
        elif moved and time.time() - s.mine > 0.6:
            s.bump.emit(v, m)

    def fill(s, d):
        if d['outs'] == s._outs and d['ins'] == s._ins and s.known is not None:
            return
        s._outs, s._ins = d['outs'], d['ins']
        now = {x['id']: ('out', x['n']) for x in s._outs} | {x['id']: ('in', x['n']) for x in s._ins}
        if s.known is not None:
            for k in now.keys() - s.known.keys():
                s.plug.emit(now[k][0], now[k][1], True)
            for k in s.known.keys() - now.keys():
                s.plug.emit(s.known[k][0], s.known[k][1], False)
        s.known = now
        s.devd.emit()

    def label(s, d):
        try:
            v = d.OpenPropertyStore(0).GetValue(s.fkey)
            n = v.GetValue()
            v.clear()
            return n or 'Unknown device'
        except Exception:
            return 'Unknown device'

    def main(s, flow):
        try:
            return s.en.GetDefaultAudioEndpoint(flow, 1)
        except Exception:
            return None

    def scan(s):
        out = {}
        for key, flow in (('outs', 0), ('ins', 1)):
            d = s.main(flow)
            act = d.GetId() if d is not None else ''
            col = s.en.EnumAudioEndpoints(flow, 1)
            rows = []
            for i in range(col.GetCount()):
                x = col.Item(i)
                did = x.GetId()
                rows.append(dict(id=did, n=s.label(x), on=did == act))
            out[key] = rows
        return out

    def route(s, i):
        from pycaw.pycaw import AudioUtilities
        from pycaw.constants import ERole
        AudioUtilities.SetDefaultDevice(i, roles=[ERole.eConsole, ERole.eMultimedia, ERole.eCommunications])

    def call(s):
        import psutil
        from comtypes import CLSCTX_ALL
        from pycaw.pycaw import IAudioSessionManager2, IAudioSessionControl2
        col = s.en.EnumAudioEndpoints(1, 1)
        for i in range(col.GetCount()):
            try:
                mg = col.Item(i).Activate(IAudioSessionManager2._iid_, CLSCTX_ALL, None).QueryInterface(IAudioSessionManager2)
                en = mg.GetSessionEnumerator()
                for j in range(en.GetCount()):
                    c = en.GetSession(j).QueryInterface(IAudioSessionControl2)
                    if c.GetState() == 1:
                        pid = c.GetProcessId()
                        if pid and psutil.Process(pid).name().lower().startswith('discord'):
                            return True
            except Exception:
                continue
        return False

    def listen(s):
        now = s.call()
        s.runs = s.runs + 1 if now == s.heard else 1
        s.heard = now
        if s.runs == 2 and now != s.talking:
            s.talking = now
            s.voice.emit(now)

    def mixer(s, k, a):
        from pycaw.pycaw import AudioUtilities
        ss = AudioUtilities.GetAllSessions()
        if k == 'mx':
            out = {}
            for x in ss:
                try:
                    pid = x.ProcessId
                    n = 'System sounds' if not pid else os.path.splitext(x.Process.name())[0] if x.Process else ''
                    if not n:
                        continue
                    sv = x.SimpleAudioVolume
                    key = n.lower()
                    if key not in out:
                        out[key] = dict(n=n[:1].upper() + n[1:], k=key, v=round(float(sv.GetMasterVolume()), 2), m=bool(sv.GetMute()), act=x.State == 1)
                    elif x.State == 1:
                        out[key]['act'] = True
                except Exception:
                    continue
            s.mixed.emit(sorted(out.values(), key=lambda x: (not x['act'], x['k'] == 'system sounds', x['k'])))
            return
        key, v = a
        for x in ss:
            try:
                pid = x.ProcessId
                n = 'system sounds' if not pid else os.path.splitext(x.Process.name())[0].lower() if x.Process else ''
                if n != key:
                    continue
                sv = x.SimpleAudioVolume
                if k == 'sv':
                    sv.SetMasterVolume(min(max(float(v), 0.0), 1.0), None)
                    if v > 0 and sv.GetMute():
                        sv.SetMute(0, None)
                else:
                    sv.SetMute(0 if sv.GetMute() else 1, None)
            except Exception:
                continue
        s.q.append(('mx', None))

    def open(s, d):
        from comtypes import CLSCTX_ALL
        from pycaw.pycaw import IAudioEndpointVolume
        return d.Activate(IAudioEndpointVolume._iid_, CLSCTX_ALL, None).QueryInterface(IAudioEndpointVolume)

    def spin(s):
        try:
            import comtypes
            from comtypes import GUID
            from pycaw.pycaw import AudioUtilities
            from pycaw.api.mmdeviceapi.depend.structures import PROPERTYKEY
            comtypes.CoInitialize()
            s.en = AudioUtilities.GetDeviceEnumerator()
            s.fkey = PROPERTYKEY()
            s.fkey.fmtid = GUID('{a45c254e-df1c-4efd-8020-67d146a850e0}')
            s.fkey.pid = 14
        except Exception as e:
            log.warning('audio unavailable: %s', e)
            return
        ep, n, mp, i, last = None, '', None, 0, None
        oid = mid = None
        while s.on:
            try:
                if ep is None or i % 12 == 0:
                    d = s.main(0)
                    did = d.GetId() if d is not None else ''
                    if did != oid or ep is None:
                        oid = did
                        ep = s.open(d) if d is not None else None
                        n = s.label(d) if d is not None else ''
                    m = s.main(1)
                    did = m.GetId() if m is not None else ''
                    if did != mid:
                        mid = did
                        mp = s.open(m) if m is not None else None
                if s.chat and i % 20 == 10:
                    try:
                        s.listen()
                    except Exception as e:
                        log.debug('voice check failed: %s', e)
                if s.fresh or i % 240 == 0:
                    s.fresh = False
                    try:
                        s.lists.emit(s.scan())
                    except Exception as e:
                        log.debug('device list failed: %s', e)
                i += 1
                if ep is None:
                    time.sleep(2)
                    continue
                while s.q:
                    with s.ql:
                        if not s.q:
                            break
                        k, a = s.q.pop(0)
                    if k == 'v':
                        ep.SetMasterVolumeLevelScalar(a, None)
                        if a > 0 and ep.GetMute():
                            ep.SetMute(0, None)
                    elif k == 'm':
                        ep.SetMute(0 if ep.GetMute() else 1, None)
                    elif k == 'r':
                        try:
                            s.route(a)
                        except Exception as e:
                            log.warning('could not switch device: %s', e)
                        ep, oid, mid, i = None, None, None, 0
                        s.fresh = True
                        break
                    elif k in ('mx', 'sv', 'sm'):
                        try:
                            s.mixer(k, a)
                        except Exception as e:
                            log.debug('mixer: %s', e)
                    elif mp is not None:
                        mp.SetMute(0 if mp.GetMute() else 1, None)
                if ep is None:
                    continue
                cur = (round(float(ep.GetMasterVolumeLevelScalar()), 3), bool(ep.GetMute()), n, bool(mp.GetMute()) if mp is not None else False)
                if cur != last:
                    last = cur
                    s.got.emit(*cur)
                time.sleep(0.25)
            except Exception as e:
                log.debug('audio poll failed: %s', e)
                ep, oid = None, None
                time.sleep(2)

    def feed(s, p):
        now = time.monotonic()
        s.top = max(p, s.top * 0.9994, 0.03)
        x = min(1.0, p / s.top)
        s.lv += (x - s.lv) * (0.5 if x > s.lv else 0.1)
        s.slow += (x - s.slow) * 0.025
        if x > s.slow * 1.14 + 0.05 and x - s.prev > 0.03 and now - s.beat > 0.17:
            s.kick, s.beat = 1.0, now
        else:
            s.kick *= 0.955
        s.prev = x

    def ear(s, gen):
        try:
            import comtypes
            from comtypes import CLSCTX_ALL
            from pycaw.pycaw import AudioUtilities, IAudioMeterInformation
            comtypes.CoInitialize()
            en = AudioUtilities.GetDeviceEnumerator()
        except Exception as e:
            log.warning('level meter unavailable: %s', e)
            return
        m, did, i, bad = None, None, 0, 0
        log.info('level meter on')
        while s.on and s.hear == gen:
            try:
                if m is None or i % 180 == 0:
                    d = en.GetDefaultAudioEndpoint(0, 1)
                    nid = d.GetId()
                    if nid != did or m is None:
                        did = nid
                        m = d.Activate(IAudioMeterInformation._iid_, CLSCTX_ALL, None).QueryInterface(IAudioMeterInformation)
                i += 1
                s.feed(float(m.GetPeakValue()))
                s.real = True
                bad = 0
                time.sleep(0.011)
            except Exception as e:
                bad += 1
                if bad == 1:
                    log.warning('level meter read failed: %s', e)
                m = None
                s.real = False
                time.sleep(1.5)
        s.real = False
        s.lv = s.kick = 0.0
        try:
            comtypes.CoUninitialize()
        except Exception:
            pass
        log.info('level meter off')

    @Slot(bool)
    def tap(s, v):
        s.ears += 1
        s.hear = s.ears if v else 0
        if v and not s.demo:
            threading.Thread(target=s.ear, args=(s.hear,), name='meter', daemon=True).start()

    @Slot(result=float)
    def lvl(s):
        if s.real:
            return s.lv
        t = time.monotonic()
        return 0.5 + 0.2 * math.sin(t * 1.7) + 0.12 * math.sin(t * 4.3) if s.demo else 0.42 + 0.14 * math.sin(t * 0.9)

    @Slot(result=float)
    def hit(s):
        if s.real:
            return s.kick
        return math.exp(-((time.monotonic() * 2.0) % 1.0) * 5.0) if s.demo else 0.0

    @Slot()
    def peek(s):
        s.fresh = True

    @Slot(float)
    def set(s, v):
        v = min(max(v, 0.0), 1.0)
        s.mine = time.time()
        s._v = v
        if v > 0:
            s._mute = False
        s.chg.emit()
        with s.ql:
            s.q[:] = [x for x in s.q if x[0] != 'v'] + [('v', v)]

    @Slot(str)
    def use(s, i):
        for rows in (s._outs, s._ins):
            if any(x['id'] == i for x in rows):
                for x in rows:
                    x['on'] = x['id'] == i
        s.devd.emit()
        s.q.append(('r', i))

    @Slot()
    def hush(s):
        s._mic = not s._mic
        s.chg.emit()
        s.q.append(('c', None))

    @Slot()
    def tog(s):
        s.mine = time.time()
        s._mute = not s._mute
        s.chg.emit()
        s.q.append(('m', None))
