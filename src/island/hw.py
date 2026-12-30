import re
import sys
import json
import time
import logging
import threading
import subprocess

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop, oneshell

log = logging.getLogger('island.hw')
nowin = 0x08000000 if sys.platform == 'win32' else 0
pnp = 'Get-PnpDevice -PresentOnly | Select-Object Class,FriendlyName,InstanceId | ConvertTo-Json -Compress'
dull = re.compile(r'hid-compliant|usb input device|composite|generic|root hub|host controller|hid keyboard|enumerator|mass storage|hub$', re.I)
kinds = [('Bluetooth', 'bt', 'Bluetooth device'), ('Camera', 'cam', 'Camera'), ('Image', 'cam', 'Camera'), ('Keyboard', 'keyb', 'Keyboard'),
         ('Mouse', 'mouse', 'Mouse'), ('WPD', 'usb', 'Portable device')]
vid = re.compile(r'VID_[0-9A-F]{4}&PID_[0-9A-F]{4}', re.I)
plain = {'mouse': 'Mouse', 'keyb': 'Keyboard', 'cam': 'Camera', 'bt': 'Bluetooth adapter', 'usb': 'USB device'}
desc = "(Get-PnpDeviceProperty -InstanceId '{}' -KeyName DEVPKEY_Device_BusReportedDeviceDesc -ErrorAction SilentlyContinue).Data"


def shell(cmd, wait=12):
    with oneshell:
        r = subprocess.run(['powershell', '-NoProfile', '-NonInteractive', '-Command', cmd], capture_output=True, text=True, timeout=wait, creationflags=nowin)
    return r.stdout.strip()


class bright(QObject):
    chg = Signal()
    bump = Signal(int)
    got = Signal(int)

    v = prop(int, 'v', chg)
    ok = prop(bool, 'ok', chg)

    def __init__(s, demo=False):
        super().__init__()
        s.demo = demo or sys.platform != 'win32'
        s._v = 70 if s.demo else -1
        s._ok = s.demo
        s.on = True
        s.live = True
        s.want = None
        s.mine = 0.0
        s.first = True
        s.got.connect(s.take)

    def start(s):
        if not s.demo:
            threading.Thread(target=s.spin, name='bright', daemon=True).start()

    def stop(s):
        s.on = False

    def take(s, v):
        moved = v != s._v
        s._v, s._ok = v, v >= 0
        s.chg.emit()
        if moved and v >= 0 and not s.first and time.time() - s.mine > 1.5:
            s.bump.emit(v)
        s.first = False

    def panel(s):
        import pythoncom
        import wmi
        pythoncom.CoInitialize()
        c = wmi.WMI(namespace='wmi')
        c.WmiMonitorBrightness()[0].CurrentBrightness
        watch = None
        try:
            watch = c.WmiMonitorBrightnessEvent.watch_for()
        except Exception as e:
            log.debug('brightness events unavailable: %s', e)
        return (lambda: int(c.WmiMonitorBrightness()[0].CurrentBrightness)), (lambda v: c.WmiMonitorBrightnessMethods()[0].WmiSetBrightness(v, 0)), watch, wmi.x_wmi_timed_out

    def other(s):
        import screen_brightness_control as sbc
        logging.getLogger('screen_brightness_control').setLevel(logging.CRITICAL)
        v = [x for x in sbc.get_brightness() if x is not None]
        if not v:
            raise OSError('no display reports brightness')
        return (lambda: int([x for x in sbc.get_brightness() if x is not None][0])), sbc.set_brightness, None, TimeoutError

    def spin(s):
        src = None
        for make in (s.panel, s.other):
            try:
                src = make()
                break
            except Exception as e:
                log.debug('brightness source %s unavailable: %s', make.__name__, e)
        if src is None:
            log.info('no display here supports brightness control')
            s.got.emit(-1)
            return
        read, write, watch, quiet = src
        try:
            s.got.emit(read())
        except Exception as e:
            log.debug('brightness read failed: %s', e)
        n = 0
        while s.on:
            try:
                n += 1
                if s.want is not None:
                    w, s.want = s.want, None
                    write(w)
                elif watch is not None:
                    try:
                        s.got.emit(int(watch(timeout_ms=600).Brightness))
                    except quiet:
                        pass
                else:
                    time.sleep(0.5)
                    if s.live and n % 60 == 0:
                        s.got.emit(read())
            except Exception as e:
                log.debug('brightness failed: %s', e)
                watch = None
                time.sleep(5)

    @Slot(float)
    def set(s, f):
        v = int(round(min(max(f, 0.0), 1.0) * 100))
        s.mine = time.time()
        s._v = v
        s.chg.emit()
        s.want = v


class plugs(QObject):
    note = Signal(str, str, str, str)
    got = Signal(object, object, object)

    def __init__(s, demo=False):
        super().__init__()
        s.demo = demo or sys.platform != 'win32'
        s.live = True
        s.told = {}
        s.names = {}
        s.diskat = -99.0
        s.devs = None
        s.vols = None
        s.busy = False
        s.tm = QTimer(s, interval=1800, singleShot=True, timeout=s.scan)
        s.got.connect(s.take)

    def start(s):
        if not s.demo:
            s.scan()

    def poke(s):
        if not s.demo and s.live:
            s.tm.start()

    def scan(s):
        if s.busy:
            s.tm.start()
            return
        s.busy = True
        threading.Thread(target=s.work, name='plugs', daemon=True).start()

    def work(s):
        devs, vols, evs = None, None, []
        try:
            js = json.loads(shell(pnp) or '[]')
            devs = {d['InstanceId']: (d.get('Class') or '', d.get('FriendlyName') or '') for d in (js if isinstance(js, list) else [js]) if d.get('InstanceId')}
        except Exception as e:
            log.debug('device scan failed: %s', e)
        try:
            import psutil
            vols = {p.device.rstrip('\\') for p in psutil.disk_partitions() if 'removable' in p.opts}
        except Exception as e:
            log.debug('drive scan failed: %s', e)
        try:
            if devs is not None and s.devs is not None:
                evs = s.diff(s.devs, devs, True) + s.diff(devs, s.devs, False)
        except Exception as e:
            log.warning('device compare failed: %s', e)
        s.got.emit(devs, vols, evs)

    def named(s, key):
        try:
            return shell(desc.format(key.replace("'", "''")), 6).splitlines()[0].strip()
        except Exception as e:
            log.debug('device name lookup failed: %s', e)
            return ''

    def best(s, rows):
        for cls, ic, text in kinds:
            hit = [n for c, n in rows if c == cls]
            if hit:
                good = [n for n in hit if n and not dull.search(n)]
                return ic, good[0] if good else text
        return None

    def kind(s, cs, name):
        if cs & {'Camera', 'Image'}:
            return 'cam'
        m, k = 'Mouse' in cs, 'Keyboard' in cs
        if m and k:
            low = name.lower()
            return 'mouse' if 'mouse' in low or 'mice' in low else 'keyb' if 'keyboard' in low else 'usb'
        return 'mouse' if m else 'keyb' if k else 'bt' if 'Bluetooth' in cs else 'usb'

    def diff(s, old, new, on):
        rows = {k: new[k] for k in new.keys() - old.keys()}
        if not rows:
            return []
        groups, rest = {}, []
        for k, (c, n) in rows.items():
            m = vid.search(k)
            if m and k.split('\\')[0].upper() in ('USB', 'HID'):
                groups.setdefault(m.group(0).upper(), []).append((k, c, n))
            else:
                rest.append((c, n))
        disk = [n for c, n in rest if c == 'DiskDrive']
        store = bool(disk) or any(c == 'WPD' for c, n in rest)
        now, out = time.monotonic(), []
        for g, rs in sorted(groups.items()):
            cs = {c for k, c, n in rs}
            if cs & {'MEDIA', 'AudioEndpoint'}:
                continue
            if store and not cs & {'Mouse', 'Keyboard', 'Camera', 'Image'}:
                continue
            last = s.told.get(g)
            s.told[g] = (now, on)
            if last and last[1] == on and now - last[0] < 20:
                continue
            name = s.names.get(g, '')
            top = next((k for k, c, n in rs if k.upper().startswith('USB\\') and '&MI_' not in k.upper()), None)
            if not name and top:
                name = s.named(top)
            if not name or dull.search(name):
                good = [n for k, c, n in rs if n and not dull.search(n)]
                name = good[0] if good else ''
            ic = s.kind(cs, name)
            if name:
                s.names[g] = name
            log.info('usb %s %s: %s %s', 'added' if on else 'removed', g, name or '?', sorted(cs))
            out.append((ic, name or plain[ic], on, False))
        if store:
            good = [n for n in disk if n and not dull.search(n)]
            name = re.sub(r'\s*USB Device$', '', good[0], flags=re.I) if good else ''
            if not name:
                b = s.best(rest)
                name = b[1] if b else 'USB drive'
            out.append(('usb', name, on, True))
        elif not out and not groups:
            b = s.best(rest)
            if b:
                out.append((b[0], b[1], on, False))
        return out

    def take(s, devs, vols, evs):
        s.busy = False
        new, gone = [], []
        if vols is not None:
            if s.vols is not None:
                new, gone = sorted(vols - s.vols), sorted(s.vols - vols)
            s.vols = vols
        if devs is not None:
            s.devs = devs
        if not s.live:
            return
        now = time.monotonic()
        for ic, name, on, drv in evs[:3]:
            tail = ''
            if drv:
                s.diskat = now
                ls = new if on else gone
                tail = ' · ' + ' '.join(ls) if ls else ''
            s.note.emit(ic, name, ('Connected' if on else 'Disconnected') + tail, '#30d158' if on else '#98989f')
        if now - s.diskat > 20:
            for v in new:
                s.note.emit('usb', f'Drive {v}', 'Inserted', '#30d158')
            for v in gone:
                s.note.emit('usb', f'Drive {v}', 'Ejected', '#98989f')
