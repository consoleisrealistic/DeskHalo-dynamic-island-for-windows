import os
import sys
import hashlib
import logging
import threading
import time

from PySide6.QtCore import QObject, Signal, Slot, QUrl
from PySide6.QtGui import QImage

from . import calc, pc, start, win
from .base import prop, later

log = logging.getLogger('island.apps')
recmax = 12


def snap(path, size=64):
    import ctypes
    from ctypes import wintypes

    u = ctypes.windll.user32
    u.DestroyIcon.argtypes = [wintypes.HANDLE]
    src = path
    if not path.lower().endswith('.exe'):
        # A shortcut can have a picture of its own, and a Store app has no file to take one from.
        try:
            img = start.picture(path)
            if img is not None:
                return img
        except Exception as e:
            log.debug('picture of %s failed: %s', path, e)
    if path.lower().startswith('shell:'):
        return None
    if path.lower().endswith('.lnk'):
        x = start.link(path)[0]
        if x and x.lower().endswith('.exe') and os.path.isfile(x):
            src = x
    if src.lower().endswith(('.exe', '.dll', '.ico')):
        try:
            h = (wintypes.HANDLE * 1)()
            i = (wintypes.UINT * 1)()
            u.PrivateExtractIconsW.argtypes = [wintypes.LPCWSTR, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p, wintypes.UINT, wintypes.UINT]
            n = u.PrivateExtractIconsW(src, 0, size, size, h, i, 1, 0)
            if n and n != 0xFFFFFFFF and h[0]:
                try:
                    img = QImage.fromHICON(h[0])
                    if not img.isNull() and img.width() >= 32:
                        return clean(img)
                finally:
                    u.DestroyIcon(h[0])
        except Exception as e:
            log.debug('extract icon %s failed: %s', src, e)

    class info(ctypes.Structure):
        _fields_ = [('icon', wintypes.HANDLE), ('index', ctypes.c_int), ('attr', wintypes.DWORD), ('name', wintypes.WCHAR * 260), ('kind', wintypes.WCHAR * 80)]

    sh = ctypes.windll.shell32
    sh.SHGetFileInfoW.restype = ctypes.c_void_p
    sh.SHGetFileInfoW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, ctypes.c_void_p, wintypes.UINT, wintypes.UINT]
    fi = info()
    if not sh.SHGetFileInfoW(path, 0, ctypes.byref(fi), ctypes.sizeof(fi), 0x100) or not fi.icon:
        return None
    try:
        img = QImage.fromHICON(fi.icon)
        return None if img.isNull() else clean(img)
    finally:
        u.DestroyIcon(fi.icon)


def clean(img):
    img = img.convertToFormat(QImage.Format_ARGB32)
    w, h = img.width(), img.height()
    if not img.hasAlphaChannel() or all(img.pixelColor(x, y).alpha() == 255 for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1))):
        c = img.pixelColor(0, 0)
        if all(img.pixelColor(x, y) == c for x, y in ((w - 1, 0), (0, h - 1), (w - 1, h - 1))) and (c.lightness() < 8 or c.lightness() > 248):
            # One pass over the raw pixels: setting them one by one through Qt held Python's lock long
            # enough to stutter the island while hundreds of icons were cached.
            import array
            k = c.rgba()
            a = array.array('I', bytes(img.constBits())[:w * h * 4])
            b = array.array('I', (0 if v == k else v for v in a)).tobytes()
            img = QImage(b, w, h, w * 4, QImage.Format_ARGB32).copy()
    return img


nice = {'chrome.exe': 'Google Chrome', 'msedge.exe': 'Microsoft Edge', 'brave.exe': 'Brave', 'firefox.exe': 'Firefox', 'opera.exe': 'Opera', 'vivaldi.exe': 'Vivaldi',
        'arc.exe': 'Arc', 'zen.exe': 'Zen Browser', 'code.exe': 'Visual Studio Code', 'cursor.exe': 'Cursor', 'explorer.exe': 'File Explorer',
        'windowsterminal.exe': 'Windows Terminal', 'notepad.exe': 'Notepad', 'discord.exe': 'Discord', 'spotify.exe': 'Spotify', 'slack.exe': 'Slack',
        'teams.exe': 'Microsoft Teams', 'ms-teams.exe': 'Microsoft Teams', 'winword.exe': 'Word', 'excel.exe': 'Excel', 'powerpnt.exe': 'PowerPoint',
        'outlook.exe': 'Outlook', 'olk.exe': 'Outlook', 'obsidian.exe': 'Obsidian', 'notion.exe': 'Notion', 'figma.exe': 'Figma', 'claude.exe': 'Claude',
        'devenv.exe': 'Visual Studio', 'idea64.exe': 'IntelliJ IDEA', 'pycharm64.exe': 'PyCharm', 'telegram.exe': 'Telegram', 'whatsapp.exe': 'WhatsApp'}


sites = {'chrome.exe': 'google.com/chrome', 'msedge.exe': 'microsoft.com/edge', 'brave.exe': 'brave.com', 'firefox.exe': 'firefox.com', 'opera.exe': 'opera.com', 'vivaldi.exe': 'vivaldi.com',
         'arc.exe': 'arc.net', 'zen.exe': 'zen-browser.app', 'code.exe': 'code.visualstudio.com', 'cursor.exe': 'cursor.com', 'discord.exe': 'discord.com', 'spotify.exe': 'spotify.com',
         'slack.exe': 'slack.com', 'obsidian.exe': 'obsidian.md', 'notion.exe': 'notion.so', 'figma.exe': 'figma.com', 'telegram.exe': 'telegram.org', 'whatsapp.exe': 'whatsapp.com',
         'claude.exe': 'claude.ai', 'windsurf.exe': 'windsurf.com', 'zed.exe': 'zed.dev', 'idea64.exe': 'jetbrains.com/idea', 'pycharm64.exe': 'jetbrains.com/pycharm'}
homes = {'cursor.exe': [r'%LOCALAPPDATA%\Programs\cursor\Cursor.exe'], 'code.exe': [r'%LOCALAPPDATA%\Programs\Microsoft VS Code\Code.exe', r'%ProgramFiles%\Microsoft VS Code\Code.exe'],
         'windowsterminal.exe': [r'%LOCALAPPDATA%\Microsoft\WindowsApps\wt.exe'], 'explorer.exe': [r'%WINDIR%\explorer.exe'], 'notepad.exe': [r'%WINDIR%\System32\notepad.exe', r'%LOCALAPPDATA%\Microsoft\WindowsApps\notepad.exe'],
         'chrome.exe': [r'%ProgramFiles%\Google\Chrome\Application\chrome.exe', r'%LOCALAPPDATA%\Google\Chrome\Application\chrome.exe'], 'msedge.exe': [r'%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe'],
         'brave.exe': [r'%ProgramFiles%\BraveSoftware\Brave-Browser\Application\brave.exe', r'%LOCALAPPDATA%\BraveSoftware\Brave-Browser\Application\brave.exe'], 'firefox.exe': [r'%ProgramFiles%\Mozilla Firefox\firefox.exe'],
         'opera.exe': [r'%LOCALAPPDATA%\Programs\Opera\opera.exe', r'%LOCALAPPDATA%\Programs\Opera GX\opera.exe'], 'vivaldi.exe': [r'%LOCALAPPDATA%\Vivaldi\Application\vivaldi.exe', r'%ProgramFiles%\Vivaldi\Application\vivaldi.exe'],
         'zen.exe': [r'%ProgramFiles%\Zen Browser\zen.exe'], 'discord.exe': [r'%LOCALAPPDATA%\Discord\Update.exe'], 'spotify.exe': [r'%APPDATA%\Spotify\Spotify.exe']}


class apps(QObject):
    chg = Signal()
    got = Signal(object)
    inked = Signal()
    rated = Signal()
    ran = Signal()

    pins = prop('QVariantList', 'pins', chg)
    recent = prop('QVariantList', 'recent', chg)
    count = prop(int, 'count', chg)
    live = prop('QVariantMap', 'live', ran)
    hidden = prop('QVariantList', 'hidden', chg)
    reading = prop(bool, 'busyidx', chg)
    rev = prop(int, 'rev', chg)

    def __init__(s, st):
        super().__init__()
        s.st = st
        s.dir = os.path.join(st.d, 'icons')
        os.makedirs(s.dir, exist_ok=True)
        # What the page shows, the tools that only a search finds, and every row of the Start menu by its path.
        s.all, s.tools, s.rows = [], [], {}
        s._hidden, s._live, s._busyidx, s.peeking, s.read = [], {}, False, False, 0.0
        s.scanning = threading.Lock()
        s.exes = {}
        s.names = {}
        s.paths = dict(st.get('exepaths', {}) or {})
        s.asked = set()
        s.queue = []
        s.busy = False
        s._count = 0
        s._rev = 0
        s.book = calc.rates(st, s.rated.emit)
        s.rated.connect(s.bump)
        sv = st.get('apps', {})
        # Pictures that are ready, by file name. Looking each one up on the disk again made the launcher slow to open.
        s.have, s.spots = set(), {}
        s.hide, s.show = set(sv.get('hide', [])), set(sv.get('show', []))
        s.sort(st.get('appindex', []))
        s._pins = [s.make(p) for p in sv.get('pins', []) if isinstance(p, str)]
        s._recent = [s.make(p) for p in sv.get('recent', []) if isinstance(p, str)]
        old = {x['p'] for x in s._pins + s._recent}
        later(lambda: (set(os.listdir(s.dir)), {p for p in old if not p.startswith('shell:') and not os.path.exists(p)}), s.known, 'appicons')
        s.got.connect(s.take)
        s.inked.connect(s.fresh)
        from PySide6.QtCore import QTimer
        s.qt = QTimer(s, interval=60, singleShot=True, timeout=s.pull)
        s.lt = QTimer(s, interval=2500, timeout=s.peek)

    def known(s, r):
        if r:
            s.have |= r[0]
            s._pins = [x for x in s._pins if x['p'] not in r[1]]
            s._recent = [x for x in s._recent if x['p'] not in r[1]]
            s.fresh()

    def pic(s, f):
        return QUrl.fromLocalFile(f).toString() if f and os.path.basename(f) in s.have else ''

    def file(s, p):
        return os.path.join(s.dir, 'v3-' + hashlib.md5(p.lower().encode('utf-8')).hexdigest()[:16] + '.png')

    def make(s, p):
        r = s.rows.get(p) or {}
        return dict(n=r.get('n') or os.path.splitext(os.path.basename(p))[0], p=p, i=s.pic(s.file(p)), c=r.get('c', 'apps'))

    def start(s):
        # Indexing and caching icons is background work, so it waits until start-up has settled.
        from PySide6.QtCore import QTimer
        QTimer.singleShot(12000, lambda: threading.Thread(target=s.scan, name='apps', daemon=True).start())

    def scan(s):
        if not s.scanning.acquire(blocking=False):
            return
        try:
            if sys.platform == 'win32':
                import ctypes
                ctypes.windll.ole32.CoInitialize(None)
            rows = start.scan()
            ex = {}
            for r in rows:
                k = r['x']
                if not k:
                    continue
                x = start.link(r['p'])[0]
                if k in ex:
                    if k not in nice and k not in s.names and sys.platform == 'win32':
                        s.names[k] = win.describe(x) or ''
                    if s.names.get(k) or k in nice:
                        ex[k] = (nice.get(k) or s.names[k], ex[k][1], ex[k][2])
                    continue
                ex[k] = (nice.get(k, r['n']), r['p'], x)
            s.exes = ex
            s.got.emit(rows)
            for f in [f for f in list(s.have) if f.startswith('v2-')]:
                # Pictures from before, smaller and sometimes of the wrong app.
                try:
                    os.remove(os.path.join(s.dir, f))
                except OSError:
                    pass
                s.have.discard(f)
            s.paint([r['p'] for r in rows if not r['t']] + [r['p'] for r in rows if r['t']])
        except Exception:
            log.exception('listing the apps failed')
            s.got.emit(None)
        finally:
            s.scanning.release()

    @Slot()
    def refresh(s):
        """Reads the Start menu again."""
        if not s._busyidx:
            s._busyidx = True
            s.chg.emit()
            threading.Thread(target=s.scan, name='apps', daemon=True).start()

    @Slot(bool)
    def watch(s, v):
        """While the page is open: which apps have a window, and the list again when it is old."""
        if v:
            s.lt.start()
            s.peek()
            if s.read and time.time() - s.read > 300 or not s.rows:
                s.refresh()
        else:
            s.lt.stop()

    def peek(s):
        if s.peeking:
            return
        s.peeking = True
        rows = list(s.rows.values())

        def done(r):
            s.peeking = False
            if r is not None and r != s._live:
                s._live = r
                s.ran.emit()
        later(lambda: start.live(rows, pc.windows(True)), done, 'appwindows')

    def paint(s, rows):
        if sys.platform != 'win32' or not hasattr(QImage, 'fromHICON'):
            log.info('launcher icons unavailable on this build')
            return
        try:
            import ctypes
            ctypes.windll.ole32.CoInitialize(None)
        except Exception as e:
            log.debug('com init failed: %s', e)
        made = 0
        for p in rows:
            f = s.file(p)
            if os.path.basename(f) in s.have:
                continue
            try:
                img = snap(p)
                if img is not None and img.save(f, 'PNG'):
                    s.have.add(os.path.basename(f))
                    made += 1
                    if made % 16 == 0:
                        s.inked.emit()
            except Exception as e:
                log.debug('icon for %s failed: %s', p, e)
            time.sleep(0.015)
        if made:
            log.info('launcher cached %s new icons', made)
            s.inked.emit()

    def fresh(s):
        s._rev += 1
        s.all, s.tools, s._hidden = ([s.make(x['p']) for x in xs] for xs in (s.all, s.tools, s._hidden))
        s._pins = [s.make(x['p']) for x in s._pins]
        s._recent = [s.make(x['p']) for x in s._recent]
        s.chg.emit()

    def take(s, rows):
        s._busyidx = False
        s.read = time.time()
        if rows is None:
            s.chg.emit()
            return
        s.st.put('appindex', rows)
        s.sort(rows)
        s.fresh()
        log.info('launcher indexed %s apps and %s tools', s._count, len(s.rows) - s._count)

    def sort(s, rows):
        """Shares the rows out between the page and what stays out of it. The person's own choice comes first."""
        s.rows = {r['p']: r for r in rows}
        out = lambda r: r['p'] in s.hide or r['t'] and r['p'] not in s.show
        s.all = [s.make(r['p']) for r in rows if not out(r)]
        s.tools = [s.make(r['p']) for r in rows if out(r) and r['p'] not in s.hide]
        s._hidden = [s.make(r['p']) for r in rows if out(r)]
        s._count = len(s.all)

    def wide(s):
        """For a search by name: the tools too, after the apps."""
        return s.all + s.tools

    @Slot(str, bool)
    def veil(s, p, v):
        """Takes an app off the page, or brings it back."""
        (s.hide.add if v else s.hide.discard)(p)
        (s.show.discard if v else s.show.add)(p)
        if v:
            s._pins = [x for x in s._pins if x['p'] != p]
            s._recent = [x for x in s._recent if x['p'] != p]
        s.sort(list(s.rows.values()))
        s.save()

    @Slot(str)
    def front(s, p):
        """Brings the window of an app that is open to the front, or starts the app."""
        h = s._live.get(p)
        if not h:
            s.run(p)
            return
        threading.Thread(target=pc.wact, args=(int(h), 'focus'), name='appfront', daemon=True).start()

    @Slot(str)
    def reveal(s, p):
        """Shows where the program is, not where its shortcut is."""
        later(lambda: start.link(p)[0] if p.lower().endswith('.lnk') else '', lambda x: win.reveal(x or p), 'appreveal')

    def save(s):
        s.st.put('apps', dict(pins=[x['p'] for x in s._pins], recent=[x['p'] for x in s._recent], hide=sorted(s.hide), show=sorted(s.show)))
        s.chg.emit()

    def where(s, x):
        """Where a program is. The first time it is looked for in the background, and rev says when that is done."""
        if x in s.exes:
            return s.exes[x][2]
        if x not in s.spots:
            s.spots[x] = None

            def done(p):
                s.spots[x] = p or ''
                s.bump()
            later(lambda: s.track(x), done, 'appfind')
        return s.spots[x] or ''

    def track(s, x):
        p = s.paths.get(x, '')
        if p and os.path.isfile(p):
            return p
        if sys.platform != 'win32':
            return ''
        for c in homes.get(x, []):
            c = os.path.expandvars(c)
            if '%' not in c and os.path.isfile(c):
                return c
        try:
            import winreg
            for root in (winreg.HKEY_CURRENT_USER, winreg.HKEY_LOCAL_MACHINE):
                try:
                    with winreg.OpenKey(root, 'Software\\Microsoft\\Windows\\CurrentVersion\\App Paths\\' + x) as k:
                        v = os.path.expandvars(str(winreg.QueryValueEx(k, '')[0]).strip('"'))
                        if os.path.isfile(v):
                            return v
                except OSError:
                    pass
        except Exception:
            pass
        import shutil
        return shutil.which(x) or ''

    def remember(s, x, p):
        if p and s.paths.get(x) != p:
            s.paths[x] = p
            s.spots.pop(x, None)
            s.st.put('exepaths', dict(list(s.paths.items())[-200:]))

    def want(s, x, p):
        if x in s.asked:
            return
        s.asked.add(x)
        s.queue.append((x, p))
        if not s.qt.isActive():
            s.qt.start()

    def pull(s):
        q, s.queue = s.queue, []
        if q:
            threading.Thread(target=s.ink2, args=(q,), name='appicons', daemon=True).start()

    def ink2(s, q):
        made = False
        ps = [p for x, p in q if p]
        if ps:
            try:
                s.paint(ps)
            except Exception as e:
                log.debug('exe icons failed: %s', e)
        for x, p in q:
            if p and s.pic(s.file(p)):
                continue
            d = sites.get(x)
            f = s.file('web:' + x)
            if not d or s.pic(f):
                continue
            try:
                import urllib.request
                rq = urllib.request.Request(f'https://www.google.com/s2/favicons?domain={d.split("/")[0]}&sz=128', headers={'User-Agent': 'DeskHalo'})
                b = urllib.request.urlopen(rq, timeout=8).read()
                img = QImage.fromData(b)
                if not img.isNull() and img.width() >= 32:
                    os.makedirs(s.dir, exist_ok=True)
                    if img.save(f, 'PNG'):
                        s.have.add(os.path.basename(f))
                        made = True
            except Exception as e:
                log.debug('web icon for %s failed: %s', x, e)
        if made:
            s.inked.emit()

    def look(s, x, p=''):
        if x in s.exes:
            n, lp, _ = s.exes[x]
            f = s.file(lp)
        else:
            n = nice.get(x) or s.names.get(x) or ''
            f = s.file(p) if p else ''
            if not n and p and sys.platform == 'win32' and x not in s.names:
                s.names[x] = ''
                s.tell(x, p)
            if not n:
                n = os.path.splitext(x)[0].replace('_', ' ').replace('-', ' ').title()
            n = nice.get(x, n)
        return dict(x=x, n=n, i=s.pic(f) or s.pic(s.file('web:' + x)), p=p)

    def tell(s, x, p):
        """The name a program gives itself. It is read from the program's file."""
        def done(n):
            if n:
                s.names[x] = n
                s.bump()
        later(lambda: win.describe(p), done, 'appname')

    @Slot(result='QVariantList')
    def picks(s):
        rows, need = {}, []
        for p in (win.running() if sys.platform == 'win32' else []) or []:
            x = os.path.basename(p).lower()
            if x in rows or x in ('applicationframehost.exe', 'textinputhost.exe', 'systemsettings.exe', 'searchhost.exe', 'shellexperiencehost.exe', 'startmenuexperiencehost.exe', 'lockapp.exe'):
                continue
            s.remember(x, p)
            r = s.look(x, p)
            r['run'] = True
            rows[x] = r
            if not r['i'] and x not in s.exes:
                need.append(p)
        for x, (n, lp, tp) in sorted(s.exes.items(), key=lambda kv: kv[1][0].lower()):
            if x not in rows:
                r = s.look(x, tp)
                r['run'] = False
                rows[x] = r
        if need and not s.busy:
            s.busy = True
            threading.Thread(target=s.inkexe, args=(need,), name='exeicons', daemon=True).start()
        return sorted(rows.values(), key=lambda r: (not r['run'], r['n'].lower()))

    def inkexe(s, ps):
        try:
            s.paint(ps)
        finally:
            s.busy = False

    @Slot(str, result='QVariantMap')
    def meta(s, x):
        x = x.strip().lower()
        if x and not x.endswith('.exe'):
            x += '.exe'
        p = s.where(x)
        r = s.look(x, p)
        looking = bool(x) and s.spots.get(x, '') is None
        r['ok'] = bool(p) or x in s.exes or x in s.paths or looking
        if not r['i'] and x and not looking:
            s.want(x, p if x not in s.exes else '')
        return r

    @Slot(result='QStringList')
    def browseexe(s):
        from PySide6.QtWidgets import QFileDialog
        fs, _ = QFileDialog.getOpenFileNames(None, 'Choose apps', os.environ.get('ProgramFiles', ''), 'Apps (*.exe)')
        out = []
        for f in fs:
            x = os.path.basename(f).lower()
            s.remember(x, os.path.normpath(f))
            if x not in s.exes and not s.names.get(x):
                s.names[x] = ''
                s.tell(x, f)
            out.append(x)
        return out

    @Slot(str, result='QVariantList')
    def home_catalog(s, query):
        query = query.strip().lower()
        rows = [row for row in (s.wide() if query else s.all) if os.path.splitext(row['p'])[1].lower()
                in ('.exe', '.lnk', '.appref-ms') and query in row['n'].lower()]
        if query:
            rows.sort(key=lambda row: not row['n'].lower().startswith(query))
        return rows

    @Slot(str, result='QVariantMap')
    def shortcut(s, path):
        return s.make(path)

    @Slot(str, result=bool)
    def open_shortcut(s, path):
        if (not os.path.isabs(path) or os.path.splitext(path)[1].lower() not in
                ('.exe', '.lnk', '.appref-ms')):
            return False
        return bool(s.run(path))

    @Slot(str, result='QVariantList')
    def find(s, q):
        q = q.strip().lower()
        if not q:
            return s.all
        head = [x for x in s.all if x['n'].lower().startswith(q)]
        return (head + [x for x in s.all if q in x['n'].lower() and x not in head])[:60]

    def bump(s):
        s._rev += 1
        s.chg.emit()

    @Slot(str, result='QVariantMap')
    def calc(s, q):
        try:
            return calc.solve(q, s.book) or {}
        except Exception as e:
            log.debug('calculator failed on %r: %s', q, e)
            return {}

    @Slot(str, result=bool)
    def pinned(s, p):
        return any(x['p'] == p for x in s._pins)

    @Slot(str)
    def run(s, p):
        if not win.run(p):
            return False
        s._recent = ([s.make(p)] + [x for x in s._recent if x['p'] != p])[:recmax]
        s.save()
        return True

    @Slot(str)
    def pin(s, p):
        if s.pinned(p):
            s._pins = [x for x in s._pins if x['p'] != p]
        else:
            s._pins.append(s.make(p))
        s.save()
