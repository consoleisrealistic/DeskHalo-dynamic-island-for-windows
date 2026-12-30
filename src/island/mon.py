import os
import sys
import json
import time
import socket
import logging
import threading
import subprocess

from PySide6.QtCore import QObject, Signal, Slot, QTimer, Property

from . import win
from .base import prop, later

log = logging.getLogger('island.mon')
keep = 40
low = 20
smi = ['nvidia-smi', '--query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,fan.speed', '--format=csv,noheader,nounits']


def pace(b):
    if b >= 1048576:
        v = b / 1048576
        return f'{v:.1f} MB/s' if v < 100 else f'{v:.0f} MB/s'
    if b >= 1024:
        return f'{b / 1024:.0f} KB/s'
    return '0 KB/s'


class mon(QObject):
    chg = Signal()
    deepd = Signal()
    netd = Signal()
    fpsd = Signal()
    gotfps = Signal(int, float)
    permd = Signal()
    gotperm = Signal(int)
    gotnet = Signal(bool, int, str)
    gothp = Signal(int)
    beat = Signal()
    raw = Signal(str, str, str, str)
    note = Signal(str, str, str, str)
    got = Signal(object, object)

    cpu = prop(float, 'cpu', chg)
    ram = prop(float, 'ram', chg)
    ramu = prop(float, 'ramu', chg)
    ramt = prop(float, 'ramt', chg)
    swap = prop(float, 'swap', chg)
    freq = prop(float, 'freq', chg)
    disk = prop(float, 'disk', chg)
    up = prop(float, 'up', chg)
    down = prop(float, 'down', chg)
    nd = prop(str, 'nd', chg)
    nu = prop(str, 'nu', chg)
    nlow = prop(bool, 'nlow', chg)
    rd = prop(float, 'rd', chg)
    wr = prop(float, 'wr', chg)
    bat = prop(int, 'bat', chg)
    plug = prop(bool, 'plug', chg)
    age = prop(str, 'age', chg)
    own = prop(str, 'own', chg)
    left = prop(str, 'left', chg)
    health = prop(int, 'health', chg)
    online = prop(bool, 'online', netd)
    ping = prop(int, 'ping', netd)
    ssid = prop(str, 'ssid', netd)
    hc = prop('QVariantList', 'hc', chg)
    hr = prop('QVariantList', 'hr', chg)
    hn = prop('QVariantList', 'hn', chg)
    cores = prop('QVariantList', 'cores', chg)
    drives = prop('QVariantList', 'drives', deepd)
    procs = prop('QVariantList', 'procs', deepd)
    gpu = prop('QVariantList', 'gpu', deepd)
    sens = prop('QVariantMap', 'sens', deepd)
    count = prop(int, 'count', deepd)
    hg = prop('QVariantList', 'hg', deepd)
    loss = prop(int, 'loss', netd)
    fps = prop(int, 'fps', fpsd)
    ft = prop(float, 'ft', fpsd)
    perm = prop(int, 'perm', permd)

    def __init__(s):
        super().__init__()
        s._cpu = s._ram = s._disk = s._up = s._down = s._rd = s._wr = 0.0
        s._ramu = s._ramt = s._swap = s._freq = 0.0
        s._bat = -1
        s._plug = True
        s._age = ''
        s._own = ''
        s.me = None
        s.asked = 0.0
        s.calm = None
        s.calmmb = 0.0
        s.ticks = 0
        s._left = ''
        s._health = -1
        s._online = True
        s._ping = -1
        s._ssid = ''
        s._sens = {}
        s.netlive = True
        s.hot = False
        s.gpid = 0
        s.gp = None
        s._fps = -1
        s._perm = 1
        s.fc = None
        s.fpid = 0
        s.fbad = 0
        s.flive = -9.0
        s._ft = 0.0
        s.quiet = True
        s.quick = False
        s.probes = []
        s._loss = 0
        s._hg = [0.0] * keep
        s.warm = 0.0
        s.fails = 0
        s.full = False
        s.trail = []
        s._count = 0
        s._hc, s._hr, s._hn = [0.0] * keep, [0.0] * keep, [0.0] * keep
        s._cores, s._drives, s._procs, s._gpu = [], [], [], []
        s.net = None
        s.nett = 0.0
        s.sd = s.su = 0.0
        s._nd = s._nu = ''
        s._nlow = True
        s.net1 = False
        s.io = None
        s.warned = False
        s.n = 0
        s.ps = None
        s.on = True
        s.deep = False
        s.nv = True
        s.root = os.environ.get('SystemDrive', 'C:') + '\\' if sys.platform == 'win32' else '/'
        s.beat.connect(s.chg)
        s.pr = None
        s.need = False
        s.desk = False
        s.pup = False
        s.kt = QTimer(s, interval=12000, singleShot=True, timeout=lambda: s.helper(False))
        s.raw.connect(s.pass_)
        s.got.connect(s.take)
        s.gotnet.connect(s.link)
        s.gothp.connect(s.heal)
        s.gotfps.connect(s.frames)
        s.gotperm.connect(s.allow)

    def start(s):
        try:
            import psutil
            s.ps = psutil
            psutil.cpu_percent(None)
            if sys.platform == 'win32':
                s._perm = 1 if win.tracer() else 0
            psutil.cpu_percent(None, percpu=True)
            threading.Thread(target=s.pulse, name='pulse', daemon=True).start()
            threading.Thread(target=s.spin, name='stats', daemon=True).start()
            threading.Thread(target=s.wear, name='battery', daemon=True).start()
        except Exception as e:
            log.warning('stats unavailable: %s', e)

    def stop(s):
        s.on = False
        s.fpsrun(0)
        for pr in (s.pr, s.gp):
            if pr is not None:
                try:
                    pr.kill()
                except OSError:
                    pass

    # Set by the pages that show a game: readings come more often then.
    fast = Property(bool, lambda s: s.quick, lambda s, v: setattr(s, 'quick', bool(v)))

    @Slot(bool)
    def watch(s, v):
        s.deep = v
        if v:
            s.helper(True)
        else:
            s.kt.start()

    @Slot(bool)
    def speed(s, v):
        s.net1 = bool(v)

    @Slot(bool)
    def want(s, v):
        s.need = v
        if v:
            s.chg.emit()

    def take(s, d, g):
        if d:
            s._procs, s._count, s._drives = d['procs'], d['count'], d['drives']
            s._sens = d.get('sens') or {}
        s._gpu = g
        if g:
            s._hg = s._hg[1:] + [g[1]]
            if g[2] >= 85 and time.time() - s.warm > 300:
                s.warm = time.time()
                s.note.emit('temp', 'GPU running hot', f'{round(g[2])}°C', '#ff453a')
        s.deepd.emit()

    def frames(s, f, t):
        if f != s._fps:
            s._fps, s._ft = f, t
            s.fpsd.emit()

    @Slot(bool)
    def idle(s, v):
        s.quiet = v

    def stream(s, pr):
        try:
            for ln in pr.stdout:
                from .probe import gline
                g = gline(ln.strip())
                if g:
                    s.got.emit(None, g)
        except Exception as e:
            log.debug('gpu stream ended: %s', e)

    def flow(s, v):
        if v and s.gp is None and s.nv:
            try:
                s.gp = subprocess.Popen(smi + ['-l', '2'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL, text=True,
                                        creationflags=0x08000000 | 0x00004000 if sys.platform == 'win32' else 0)
                threading.Thread(target=s.stream, args=(s.gp,), name='gpu', daemon=True).start()
            except FileNotFoundError:
                s.nv = False
            except Exception as e:
                log.debug('gpu stream did not start: %s', e)
        elif not v and s.gp is not None:
            try:
                s.gp.kill()
            except OSError:
                pass
            s.gp = None

    def heal(s, v):
        s._health = v
        s.chg.emit()

    def wear(s):
        if sys.platform != 'win32':
            return
        try:
            from .hw import shell
            out = shell('(Get-CimInstance -Namespace root\\wmi -ClassName BatteryFullChargedCapacity).FullChargedCapacity; (Get-CimInstance -Namespace root\\wmi -ClassName BatteryStaticData).DesignedCapacity', 20).split()
            full, made = int(out[0]), int(out[1])
            if made > 0:
                s.gothp.emit(min(100, round(full * 100 / made)))
        except Exception as e:
            log.debug('battery health unavailable: %s', e)

    def link(s, ok, ms, ssid):
        was = s._online
        s._loss = round(100 * s.probes.count(False) / len(s.probes)) if s.probes else 0
        s._online, s._ping, s._ssid = ok, ms, ssid or s._ssid
        s.netd.emit()
        if ok != was:
            s.note.emit('wifi', 'Back online' if ok else 'No internet', s._ssid if ok else 'Disconnected', '#30d158' if ok else '#ff453a')

    def reach(s):
        for host, port in (('1.1.1.1', 443), ('8.8.8.8', 53)):
            try:
                t = time.perf_counter()
                socket.create_connection((host, port), 1.5).close()
                return int((time.perf_counter() - t) * 1000)
            except OSError:
                continue
        return -1

    def name(s):
        if time.time() - s.asked < (30 if s.deep else 600 if s._ssid else 300):
            return ''
        s.asked = time.time()
        return s.wifi()

    def wifi(s):
        if sys.platform != 'win32':
            return ''
        try:
            out = subprocess.run(['netsh', 'wlan', 'show', 'interfaces'], capture_output=True, text=True, timeout=4, creationflags=0x08000000).stdout
            for ln in out.splitlines():
                k, _, v = ln.partition(':')
                if k.strip().upper() == 'SSID' and v.strip():
                    return v.strip()
        except Exception as e:
            log.debug('wifi name unavailable: %s', e)
        return ''

    def card(s):
        if not s.nv:
            return []
        try:
            r = subprocess.run(smi, capture_output=True, text=True, timeout=4, creationflags=0x08000000 if sys.platform == 'win32' else 0)
            from .probe import gline
            return gline(r.stdout.strip().splitlines()[0])
        except FileNotFoundError:
            s.nv = False
        except Exception as e:
            log.debug('gpu query failed: %s', e)
        return []

    def spin(s):
        tk = 0
        while s.on:
            tk += 1
            if (s.netlive or s.deep) and tk % (2 if s.quick else 5 if s.deep else 12) == 1:
                try:
                    ms = s.reach()
                    s.probes = (s.probes + [ms >= 0])[-20:]
                    s.fails = 0 if ms >= 0 else s.fails + 1
                    if ms >= 0 or s.fails >= 2:
                        s.gotnet.emit(ms >= 0, ms, s.name())
                except Exception as e:
                    log.debug('net check failed: %s', e)
            s.flow(s.hot and not s.deep)
            if s.hot:
                s.fpsrun(s.gpid)
                if time.monotonic() - s.flive > 3:
                    f = win.rtss(s.gpid)
                    s.gotfps.emit(round(f[0]) if f else -1, f[1] if f else 0.0)
            else:
                s.fpsrun(0)
                if s._fps != -1:
                    s.gotfps.emit(-1, 0.0)
            time.sleep(1)

    def feed(s, pr):
        try:
            for ln in pr.stdout:
                try:
                    d = json.loads(ln)
                    s.got.emit(d, d.get('gpu') or [])
                except ValueError:
                    continue
        except Exception as e:
            log.debug('stats helper stream ended: %s', e)

    def child(s, name, *a, pipe=False):
        exe = sys.executable
        if getattr(sys, 'frozen', False):
            cmd = [exe, '--helper', os.path.splitext(name)[0]]
        else:
            con = os.path.join(os.path.dirname(exe), 'python.exe')
            if os.path.basename(exe).lower().startswith('pythonw') and os.path.exists(con):
                exe = con
            cmd = [exe, os.path.join(os.path.dirname(os.path.abspath(__file__)), name)]
        return subprocess.Popen(cmd + [str(x) for x in a], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                stdin=subprocess.PIPE if pipe else subprocess.DEVNULL, text=True, creationflags=0x08000000 | 0x00004000 if sys.platform == 'win32' else 0)

    def fpsrun(s, pid):
        pr = s.fc
        if pr is not None and (pid != s.fpid or pr.poll() is not None):
            try:
                pr.stdin.close()
            except Exception:
                pass
            s.fc, s.fpid = None, 0
        if not pid or s.fc is not None or s.fbad > 2 or s._perm != 1 or sys.platform != 'win32':
            return
        try:
            s.fc, s.fpid = s.child('fps.py', pid, os.getpid(), pipe=True), pid
            threading.Thread(target=s.tally, args=(s.fc,), name='fps', daemon=True).start()
            log.info('frame counter started for pid %s', pid)
        except Exception as e:
            s.fbad += 1
            log.warning('frame counter did not start: %s', e)

    def tally(s, pr):
        t0, ok = time.monotonic(), False
        try:
            for ln in pr.stdout:
                k, _, v = ln.strip().partition(' ')
                if k == 'fps':
                    ok = True
                    f = float(v)
                    if f >= 1:
                        s.flive = time.monotonic()
                        s.gotfps.emit(round(f), 1000 / f)
                elif k == 'denied':
                    log.warning('frame counter needs the Performance Log Users permission')
                    s.gotperm.emit(0)
                elif k == 'error':
                    log.warning('frame counter: %s', v)
                elif k == 'ready':
                    log.info('frame counter ready')
        except Exception as e:
            log.debug('frame counter read failed: %s', e)
        if not ok and time.monotonic() - t0 < 10:
            s.fbad += 1

    def allow(s, v):
        if v != s._perm:
            s._perm = v
            s.permd.emit()

    @Slot()
    def permit(s):
        if win.permit():
            s.allow(2)

    def helper(s, v):
        if v and s.pr is None and not s.pup:
            s.pup = True

            def done(pr):
                s.pup = False
                if pr is None:
                    log.warning('stats helper did not start')
                elif not s.on:
                    pr.kill()
                else:
                    s.pr = pr
                    threading.Thread(target=s.feed, args=(pr,), name='probe', daemon=True).start()
                    if not s.deep:
                        s.kt.start()
            # Starting a process can take seconds while a virus scanner looks at it.
            later(lambda: s.child('probe.py', os.getpid()), done, 'probestart')
        elif not v and s.pr is not None and not s.deep:
            try:
                s.pr.kill()
            except OSError:
                pass
            s.pr = None

    def span(s, sec):
        d, r = divmod(int(sec), 86400)
        h, r = divmod(r, 3600)
        return (f'{d}d ' if d else '') + f'{h}h {r // 60}m'

    def pass_(s, i, t, u, c):
        s.note.emit(i, t, u, c)

    def used(s):
        # The number Task Manager shows. psutil would go through every page, which takes longer than the rest of this readout.
        return win.pws() or s.me.memory_info().rss

    def pulse(s):
        first = True
        while s.on:
            s.poll(first)
            first = False
            time.sleep(1 if s.deep or s.net1 or (s.need and not s.quiet) else 2 if s.need or s.desk else 5)

    def poll(s, first=False):
        ps = s.ps
        force = False
        try:
            if s.me is None:
                s.me = ps.Process()
                s.me.cpu_percent(None)
            else:
                use = s.me.cpu_percent(None) / (ps.cpu_count() or 1)
                s.ticks += 1
                if not s.quiet:
                    rest = f'   ·   collapsed avg {s.calm:.1f}% · {s.calmmb:.0f} MB' if s.calm is not None and s.calmmb else ''
                    s._own = f'now {use:.1f}% CPU · {s.used() / 1048576:.0f} MB{rest}'
                    s.ticks = 0
                elif s.ticks > 2:
                    s.calm = use if s.calm is None else s.calm * 0.85 + use * 0.15
                    if s.ticks % 10 == 3:
                        s.calmmb = s.used() / 1048576
            s._cpu = float(ps.cpu_percent(None))
            vm = ps.virtual_memory()
            s._ram, s._ramu, s._ramt = float(vm.percent), (vm.total - vm.available) / 1073741824, vm.total / 1073741824
            io = win.netio()
            now = time.monotonic()
            if s.net and now - s.nett > .2:
                dt = now - s.nett
                s._up = max(0.0, float(io[0] - s.net[0])) / dt
                s._down = max(0.0, float(io[1] - s.net[1])) / dt
                k = .55 if dt < 1.5 else .8
                s.sd += (s._down - s.sd) * k
                s.su += (s._up - s.su) * k
                s._nd, s._nu = pace(s.sd), pace(s.su)
                s._nlow = s.sd < 2048 and s.su < 2048
            s.net, s.nett = io, now
            if s.deep or first:
                s._cores = [float(x) for x in ps.cpu_percent(None, percpu=True)]
                s._swap = float(ps.swap_memory().percent)
                fq = ps.cpu_freq()
                s._freq = float(fq.current) if fq else 0.0
                dio = ps.disk_io_counters()
                if dio and s.io:
                    s._rd = max(0.0, float(dio.read_bytes - s.io.read_bytes))
                    s._wr = max(0.0, float(dio.write_bytes - s.io.write_bytes))
                s.io = dio
                s._age = s.span(time.time() - ps.boot_time())
            else:
                s.io = None
            if s.n % 30 == 0:
                s._disk = float(ps.disk_usage(s.root).percent)
            s.n += 1
            s._hc = s._hc[1:] + [s._cpu]
            s._hr = s._hr[1:] + [s._ram]
            s._hn = s._hn[1:] + [s._down]
            b = ps.sensors_battery()
            if b is not None:
                pct, plug = int(round(b.percent)), bool(b.power_plugged)
                if plug != s._plug:
                    force = True
                if not first and plug != s._plug:
                    if plug:
                        s.raw.emit('bolt', 'Charging', f'{pct}%', '#30d158')
                    else:
                        s.raw.emit('bat', 'On battery', f'{pct}%', '#ffffff')
                if not plug and pct <= low and not s.warned:
                    s.warned = True
                    s.raw.emit('bat', 'Low battery', f'{pct}%', '#ff453a')
                if plug or pct > low:
                    s.warned = False
                if plug and pct >= 100 and not s.full and not first:
                    s.raw.emit('bolt', 'Fully charged', '100%', '#30d158')
                s.full = plug and pct >= 100
                if plug != s._plug or not s.trail:
                    s.trail = [(time.time(), pct)]
                elif pct != s.trail[-1][1]:
                    s.trail = (s.trail + [(time.time(), pct)])[-6:]
                if not plug and b.secsleft and b.secsleft > 0:
                    s._left = s.span(b.secsleft) + ' left'
                elif plug and pct < 100 and len(s.trail) >= 2 and s.trail[-1][1] > s.trail[0][1]:
                    rate = (s.trail[-1][0] - s.trail[0][0]) / (s.trail[-1][1] - s.trail[0][1])
                    s._left = s.span(rate * (100 - pct)) + ' to full'
                else:
                    s._left = 'Full' if plug and pct >= 100 else 'Estimating' if s._bat >= 0 else ''
                s._bat, s._plug = pct, plug
            if s.need or s.desk or first or force:
                s.beat.emit()
        except Exception as e:
            log.debug('stats poll failed: %s', e)
