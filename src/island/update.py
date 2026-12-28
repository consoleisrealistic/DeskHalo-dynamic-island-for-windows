import os
import re
import sys
import json
import time
import shutil
import hashlib
import logging
import tempfile
import threading
import subprocess
import urllib.error
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QUrl
from PySide6.QtGui import QDesktopServices, QGuiApplication

from . import ver
from .base import prop
from . import lang
from .lang import day as day_, tr

log = logging.getLogger('island.update')

repo = 'consoleisrealistic/DeskHalo-dynamic-island-for-windows'
# The repository had this name up to 1.7.0. DeskHalo 1.7.0 and older accept only this one, so version.json keeps naming it.
former = 'consoleisrealistic/dynamic-island-for-windows'
feed = f'https://raw.githubusercontent.com/{repo}/main/version.json'
page = f'https://github.com/{repo}/releases/latest'
asset = 'IslandSetup.exe'
wingetid = 'consoleisrealistic.Island'
publisher = ''
hosts = {'github.com', 'raw.githubusercontent.com', 'objects.githubusercontent.com', 'release-assets.githubusercontent.com'}
every = 8 * 3600
maxsize = 300 * 1024 * 1024
semver = re.compile(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$')
agent = f'DeskHalo/{ver} (+https://github.com/{repo})'


def parse(v):
    m = semver.match(str(v).strip()) if v else None
    if not m:
        return None
    pre = m.group(4)
    tail = tuple((0, int(p), '') if p.isdigit() else (1, 0, p) for p in pre.split('.')) if pre else None
    return int(m.group(1)), int(m.group(2)), int(m.group(3)), tail


def newer(a, b):
    x, y = parse(a), parse(b)
    if not x or not y:
        return False
    if x[:3] != y[:3]:
        return x[:3] > y[:3]
    if x[3] == y[3]:
        return False
    if x[3] is None:
        return True
    if y[3] is None:
        return False
    return x[3] > y[3]


def packaged():
    if sys.platform != 'win32':
        return False
    try:
        import ctypes
        n = ctypes.c_uint32(0)
        return ctypes.windll.kernel32.GetCurrentPackageFullName(ctypes.byref(n), None) == 122
    except Exception:
        return False


def channel():
    if packaged():
        try:
            from winrt.windows.applicationmodel import Package
            return 'store' if int(Package.current.signature_kind) == 3 else 'msix'
        except Exception as e:
            log.debug('package signature unreadable: %s', e)
            return 'msix'
    if not getattr(sys, 'frozen', False):
        return 'dev'
    try:
        with open(os.path.join(os.path.dirname(sys.executable), 'channel.txt'), encoding='utf-8') as f:
            c = f.read().strip().lower()
        return c if c in ('exe', 'winget') else 'exe'
    except FileNotFoundError:
        return 'portable'
    except Exception as e:
        log.debug('channel marker unreadable: %s', e)
        return 'exe'


def safeurl(u):
    p = urllib.parse.urlparse(u)
    return p.scheme == 'https' and p.hostname in hosts


class guard(urllib.request.HTTPRedirectHandler):
    def redirect_request(s, req, fp, code, msg, headers, newurl):
        if not safeurl(newurl):
            raise urllib.error.URLError(f'refused redirect to {urllib.parse.urlparse(newurl).hostname}')
        return super().redirect_request(req, fp, code, msg, headers, newurl)


opener = urllib.request.build_opener(guard)


def fetch(url, timeout=15):
    if not safeurl(url):
        raise ValueError('refused url')
    rq = urllib.request.Request(url, headers={'User-Agent': agent, 'Cache-Control': 'no-cache'})
    return opener.open(rq, timeout=timeout)


def check(js):
    if not isinstance(js, dict):
        raise ValueError('version file is not an object')
    v = str(js.get('version', '')).strip()
    if not parse(v):
        raise ValueError('version is not semantic')
    url = str(js.get('download_url', ''))
    if url not in [f'https://github.com/{x}/releases/download/v{v}/{asset}' for x in (repo, former)]:
        raise ValueError('download url does not point at the official release')
    sha = str(js.get('sha256', '')).lower()
    if not re.fullmatch(r'[0-9a-f]{64}', sha):
        raise ValueError('sha256 missing or malformed')
    size = int(js.get('size', 0) or 0)
    if size < 0 or size > maxsize:
        raise ValueError('size out of range')
    notes = js.get('release_notes', [])
    notes = [str(x)[:500] for x in notes][:120] if isinstance(notes, list) else []
    return dict(version=v, url=url, sha=sha, size=size, notes=notes, released=str(js.get('released', ''))[:20],
                page=f'https://github.com/{repo}/releases/tag/v{v}')


def signer(path):
    ps = ("$s = Get-AuthenticodeSignature -LiteralPath $env:ISLAND_FILE; "
          "[pscustomobject]@{s=[string]$s.Status; n=$(if ($s.SignerCertificate) { $s.SignerCertificate.Subject } else { '' })} | ConvertTo-Json -Compress")
    env = dict(os.environ, ISLAND_FILE=path)
    r = subprocess.run(['powershell.exe', '-NoProfile', '-NonInteractive', '-Command', ps], capture_output=True, text=True, timeout=60, env=env,
                       creationflags=0x08000000)
    js = json.loads(r.stdout.strip() or '{}')
    return js.get('s', ''), js.get('n', '')


def trusted(path):
    if sys.platform != 'win32':
        return True, 'not windows'
    try:
        st, who = signer(path)
    except Exception as e:
        return False, f'signature check failed: {e}'
    if publisher:
        if st != 'Valid':
            return False, f'signature is {st or "missing"}'
        if f'CN={publisher}' not in who:
            return False, 'signed by an unexpected publisher'
        return True, 'signed by ' + publisher
    if st in ('NotSigned', 'Valid'):
        return True, 'checksum verified' if st == 'NotSigned' else 'signed and checksum verified'
    return False, f'signature is {st}'


class updater(QObject):
    chg = Signal()
    got = Signal(object, str, bool)
    prog = Signal(float)
    fetched = Signal(str, str)
    leave = Signal()
    found = Signal(str)

    cur = prop(str, 'cur', chg)
    latest = prop(str, 'latest', chg)
    state = prop(str, 'state', chg)
    msg = prop(str, 'msg', chg)
    seen = prop(str, 'seen', chg)
    notes = prop('QVariantList', 'notes', chg)
    chan = prop(str, 'chan', chg)
    cmd = prop(str, 'cmd', chg)
    pct = prop(float, 'pct', chg)
    can = prop(bool, 'can', chg)

    def __init__(s, st, cfg):
        super().__init__()
        s.st, s.cfg = st, cfg
        s.rec = st.get('update', {})
        s._cur = ver
        s._latest = ''
        s._state = 'idle'
        s._msg = ''
        s._seen = s.when(s.rec.get('last', 0))
        s._notes = []
        s._chan = channel()
        s._cmd = f'winget upgrade --id {wingetid} -e' if s._chan == 'winget' else ''
        s._pct = 0.0
        s._can = s._chan in ('exe', 'winget', 'portable', 'store')
        s.info = None
        s.busy = False
        s.file = ''
        s.got.connect(s.done)
        s.prog.connect(s.step)
        s.fetched.connect(s.ready)
        s.tick = QTimer(s, interval=30 * 60 * 1000, timeout=s.auto)
        log.info('update channel: %s', s._chan)

    def when(s, t):
        return (day_('%d %b', time.localtime(t)).lstrip('0') + ', ' + lang.hm(t)) if t else tr('Never')

    def set(s, **kv):
        for k, v in kv.items():
            setattr(s, '_' + k, v)
        s.chg.emit()

    def sweep(s):
        base = tempfile.gettempdir()
        try:
            for n in os.listdir(base):
                p = os.path.join(base, n)
                if n.startswith('island-update-') and os.path.isdir(p) and time.time() - os.path.getmtime(p) > 3600:
                    shutil.rmtree(p, ignore_errors=True)
        except OSError as e:
            log.debug('temp sweep skipped: %s', e)

    def start(s):
        threading.Thread(target=s.sweep, name='update-sweep', daemon=True).start()
        s.tick.start()
        QTimer.singleShot(60 * 1000, s.auto)

    def save(s):
        s.st.put('update', s.rec)

    def auto(s):
        if s._chan in ('dev', 'store', 'msix') or not s.cfg.value('upauto') or s.busy:
            return
        if time.time() - float(s.rec.get('last', 0)) < every:
            return
        s.run(False)

    @Slot()
    def look(s):
        if not s.busy:
            s.run(True)

    def run(s, manual):
        s.busy = True
        s.set(state='checking', msg='Checking for updates…')
        threading.Thread(target=s.pull, args=(manual,), name='update-check', daemon=True).start()

    def pull(s, manual):
        try:
            with fetch(feed) as r:
                raw = r.read(64 * 1024)
            info = check(json.loads(raw.decode('utf-8')))
            s.got.emit(info, '', manual)
        except urllib.error.HTTPError as e:
            s.got.emit(None, 'No release published yet' if e.code == 404 else f'Server answered {e.code}', manual)
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            log.info('update check offline: %s', e)
            s.got.emit(None, 'Could not reach the update server. Check your connection', manual)
        except Exception as e:
            log.warning('update check rejected: %s', e)
            s.got.emit(None, 'The update information was invalid, so it was ignored', manual)

    def done(s, info, err, manual):
        s.busy = False
        s.rec['last'] = time.time()
        s.save()
        s._seen = s.when(s.rec['last'])
        if err:
            s.set(state='error', msg=err)
            return
        s.info = info
        if not newer(info['version'], ver):
            s.set(state='uptodate', latest=info['version'], notes=info['notes'], msg=f'You are on the latest version, {ver}')
            return
        snooze = s.rec.get('snooze', {})
        s.set(state='available', latest=info['version'], notes=info['notes'], msg=s.how())
        if not manual and not (snooze.get('v') == info['version'] and time.time() < float(snooze.get('until', 0))):
            s.found.emit(info['version'])

    def how(s):
        v = s.info['version']
        return {'exe': f'DeskHalo {v} is ready to download and install',
                'winget': f'DeskHalo {v} is available. Update it with WinGet',
                'store': f'DeskHalo {v} is available. The Microsoft Store installs it for you',
                'msix': f'DeskHalo {v} is available. App Installer updates it automatically',
                'portable': f'DeskHalo {v} is available. Download the new version from GitHub',
                'dev': f'DeskHalo {v} is out. You are running from source'}[s._chan]

    @Slot()
    def later(s):
        if s.info:
            s.rec['snooze'] = dict(v=s.info['version'], until=time.time() + 24 * 3600)
            s.save()
            s.set(msg='Reminder set for tomorrow')

    @Slot()
    def notesPage(s):
        QDesktopServices.openUrl(QUrl(s.info['page'] if s.info else page))

    @Slot()
    def act(s):
        if not s.info or s.busy:
            return
        c = s._chan
        if c == 'exe':
            s.get()
        elif c == 'winget':
            QGuiApplication.clipboard().setText(s._cmd)
            s.set(msg='Command copied. Paste it into Terminal to update')
        elif c == 'store':
            QDesktopServices.openUrl(QUrl('ms-windows-store://downloadsandupdates'))
        else:
            QDesktopServices.openUrl(QUrl(s.info['page']))

    @Slot()
    def wingetRun(s):
        if s._chan != 'winget' or sys.platform != 'win32':
            return
        try:
            subprocess.Popen(['cmd.exe', '/k', 'winget', 'upgrade', '--id', wingetid, '-e'], creationflags=0x00000010)
            s.set(msg='WinGet is updating DeskHalo in the new window. DeskHalo closes when the installer starts')
        except Exception as e:
            log.warning('winget launch failed: %s', e)
            s.set(msg='Could not start WinGet. Run the copied command in Terminal')

    def get(s):
        s.busy = True
        s.set(state='downloading', pct=0.0, msg='Downloading…')
        threading.Thread(target=s.down, args=(dict(s.info),), name='update-download', daemon=True).start()

    def down(s, info):
        tmp = tempfile.mkdtemp(prefix='island-update-')
        path = os.path.join(tmp, f'IslandSetup-{info["version"]}.exe')
        try:
            h = hashlib.sha256()
            n = 0
            with fetch(info['url'], timeout=30) as r, open(path, 'wb') as f:
                total = int(r.headers.get('Content-Length') or info['size'] or 0)
                if total > maxsize:
                    raise ValueError('installer is too large')
                last = 0.0
                while True:
                    b = r.read(256 * 1024)
                    if not b:
                        break
                    n += len(b)
                    if n > maxsize:
                        raise ValueError('installer is too large')
                    h.update(b)
                    f.write(b)
                    if total and time.monotonic() - last > .2:
                        last = time.monotonic()
                        s.prog.emit(min(n / total, 1.0))
            if info['size'] and n != info['size']:
                raise ValueError('download size does not match')
            if h.hexdigest() != info['sha']:
                raise ValueError('checksum does not match, the download was discarded')
            ok, why = trusted(path)
            if not ok:
                raise ValueError(why)
            log.info('update %s verified: %s', info['version'], why)
            s.fetched.emit(path, '')
        except Exception as e:
            log.warning('update download failed: %s', e)
            shutil.rmtree(tmp, ignore_errors=True)
            s.fetched.emit('', str(e) if isinstance(e, ValueError) else 'Download failed. Check your connection and try again')

    def step(s, v):
        s.set(pct=v, msg=f'Downloading… {round(v * 100)}%')

    def ready(s, path, err):
        s.busy = False
        if err:
            s.set(state='error', msg=err)
            return
        s.file = path
        s.set(state='ready', pct=1.0, msg='Verified. DeskHalo restarts after the update')
        QTimer.singleShot(1200, s.install)

    def install(s):
        if not s.file or sys.platform != 'win32':
            return
        try:
            src = os.path.dirname(s.file)
            subprocess.Popen([s.file, '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS', '/UPDATE=1', '/CHANNEL=exe',
                              f'/LOG={os.path.join(src, "setup.log")}'], close_fds=True, creationflags=0x00000008 | 0x00000200)
            s.set(state='installing', msg='Installing…')
            log.info('installer started, closing for the update')
            QTimer.singleShot(400, s.leave.emit)
        except Exception as e:
            log.error('could not start the installer: %s', e)
            s.set(state='error', msg='Could not start the installer')
