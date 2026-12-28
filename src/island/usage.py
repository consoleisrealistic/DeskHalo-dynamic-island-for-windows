import datetime
import json
import logging
import os
import re
import time

from PySide6.QtCore import QObject, Signal, Slot, Property, QTimer, QUrl

from . import win
from .base import disk, later, write
from .lang import day as day_

log = logging.getLogger('island.usage')

cats = [
    ('dev', 'Development', '#5e7bff'),
    ('web', 'Browsing', '#2fc7a0'),
    ('chat', 'Social', '#ff9f43'),
    ('play', 'Entertainment', '#ff5c8a'),
    ('game', 'Games', '#b06cff'),
    ('make', 'Creative', '#ffcc33'),
    ('work', 'Productivity', '#3fb8ff'),
    ('sys', 'System', '#8e8e98'),
    ('etc', 'Other', '#5c5c66'),
]
ci = {c[0]: i for i, c in enumerate(cats)}
rules = [
    ('game', r'steamapps|epic games|riot games|xboxgames|gog games|battle\.net\\.*\\|ubisoft game|ea games|\\games\\'),
    ('dev', r'^(code|code - insiders|cursor|windsurf|zed|devenv|pycharm.*|idea.*|webstorm.*|rider.*|clion.*|goland.*|datagrip.*|studio64|sublime_text|notepad\+\+|windowsterminal|wt|cmd|powershell|pwsh|conhost|git-bash|mintty|githubdesktop|postman|insomnia|docker desktop|dbeaver|unity|godot.*|heidisql|wsl|alacritty|wezterm-gui|warp|claude|chatgpt|codex)$'),
    ('web', r'^(chrome|msedge|firefox|brave|opera|opera_gx|vivaldi|arc|zen|iexplore|safari|librewolf|waterfox|thorium|floorp)$'),
    ('chat', r'^(discord|slack|teams|ms-teams|zoom|telegram|whatsapp|signal|skype|outlook|olk|hxoutlook|thunderbird|messenger|element|viber|wechat|line|instagram)$'),
    ('play', r'^(spotify|vlc|netflix|primevideo|music\.ui|applemusic|itunes|mpc-hc.*|potplayer.*|wmplayer|video\.ui|plex|stremio|mpv|tidal|deezer|youtube music|disney\+|crunchyroll|amazon music)$'),
    ('game', r'^(steam|steamwebhelper|epicgameslauncher|riotclientservices|leagueclient|battle\.net|xbox|gamebar|minecraft.*|javaw|robloxplayerbeta|valorant.*|cs2|dota2|fortnite.*|gta5|rdr2|eldenring|osu!)$'),
    ('make', r'^(figma|photoshop|illustrator|afterfx|adobe premiere pro|premiere.*|resolve|blender|krita|gimp.*|canva|obs64|obs|clipchamp|capcut|davinci.*|lightroom.*|inkscape|paint\.net|mspaint|audacity|fl64|fl|ableton.*|reaper)$'),
    ('work', r'^(winword|excel|powerpnt|onenote|onenotem|notion|obsidian|acrobat|acrord32|evernote|todoist|ticktick|notepad|wordpad|calc|calculatorapp|libreoffice.*|soffice.*|zotero|anki|trello|linear|clickup|miro)$'),
    ('sys', r'^(explorer|taskmgr|systemsettings|control|mmc|regedit|searchhost|searchapp|startmenuexperiencehost|shellexperiencehost|lockapp|applicationframehost|textinputhost|snippingtool|screenclippinghost|island|python|pythonw|dllhost|rundll32|msiexec|setup|installer)$'),
]
names = {'code': 'Visual Studio Code', 'msedge': 'Microsoft Edge', 'chrome': 'Google Chrome', 'explorer': 'File Explorer', 'windowsterminal': 'Terminal', 'wt': 'Terminal',
         'winword': 'Word', 'excel': 'Excel', 'powerpnt': 'PowerPoint', 'devenv': 'Visual Studio', 'olk': 'Outlook', 'ms-teams': 'Microsoft Teams', 'steamwebhelper': 'Steam',
         'systemsettings': 'Settings', 'taskmgr': 'Task Manager', 'searchhost': 'Search', 'applicationframehost': 'Windows app', 'python': 'DeskHalo', 'pythonw': 'DeskHalo',
         'island': 'DeskHalo', 'obs64': 'OBS Studio', 'afterfx': 'After Effects', 'resolve': 'DaVinci Resolve', 'studio64': 'Android Studio', 'firefox': 'Firefox',
         'brave': 'Brave', 'spotify': 'Spotify', 'discord': 'Discord', 'slack': 'Slack', 'figma': 'Figma', 'cursor': 'Cursor', 'notepad': 'Notepad'}


def called(path, title=''):
    """The short name of the program a copy came from. Reads the program's file, so never on the window's thread."""
    exe = os.path.splitext(re.split(r'[\\/]', path or '')[-1].lower())[0]
    if exe == 'applicationframehost':
        return re.split(r'\s[-–—]\s', title)[-1].strip()[:28]
    n = short.get(exe) or names.get(exe) or (win.describe(path) if path else '') or exe.replace('_', ' ').replace('-', ' ').title()
    return re.sub(r'\s*(\(\d+-bit\)|executable|application|launcher)$', '', n, flags=re.I).strip()[:28]


short = {'code': 'VS Code', 'chrome': 'Chrome', 'msedge': 'Edge', 'cmd': 'Command Prompt', 'powershell': 'PowerShell', 'pwsh': 'PowerShell', 'openconsole': 'Terminal', 'conhost': 'Terminal'}
tick = 2.0
skip = ('lockapp', 'logonui', 'screensaver')
mine = ('island', 'islandsetup')


def kind(exe, path):
    low = (path or '').lower()
    for c, rx in rules:
        if rx.startswith('^'):
            if re.match(rx, exe):
                return c
        elif re.search(rx, low):
            return c
    return 'etc'


def day(d=None):
    return (d or datetime.date.today()).isoformat()


def midnight(d):
    return datetime.datetime.combine(d, datetime.time()).timestamp()


def fmt(sec):
    m = int(round(sec / 60))
    return f'{m // 60}h {m % 60:02d}m' if m >= 60 else f'{m}m'


class usage(QObject):
    chg = Signal()

    def __init__(s, d, cfg, media=None):
        super().__init__()
        s.cfg, s.media = cfg, media
        s.d = os.path.join(d, 'usage')
        s.ic = os.path.join(s.d, 'icons')
        os.makedirs(s.ic, exist_ok=True)
        # What is on the disk is read once, in the background, and then kept here.
        s.pics, s.book, s.names, s.wait = set(), {}, set(), set()
        s.today = datetime.date.today()
        s.data = s.read(s.today)
        s.apps = s.load_apps()
        s.last = None
        s.dirty = 0
        s._rev = 0
        s._now = {}
        s.cache = {}
        s.t = QTimer(s)
        s.t.setInterval(int(tick * 1000))
        s.t.timeout.connect(s.step)
        s.prev = time.time()

    def start(s):
        s.t.start()
        later(s.survey, s.surveyed, 'usage')

    def stop(s):
        s.t.stop()
        s.save()

    def path(s, d):
        return os.path.join(s.d, d.isoformat() + '.json')

    def survey(s):
        s.prune()
        days = {n[:-5] for n in os.listdir(s.d) if re.match(r'\d{4}-\d{2}-\d{2}\.json$', n)}
        # Two weeks are enough for the first look at Screen Time and the weekly recap.
        got = {}
        for i in range(1, 15):
            d = s.today - datetime.timedelta(days=i)
            got[d.isoformat()] = s.read(d) if d.isoformat() in days else dict(s=[])
            time.sleep(.01)
        return set(os.listdir(s.ic)), days, got

    def surveyed(s, r):
        if r:
            s.pics |= r[0]
            s.names |= r[1]
            for k, v in r[2].items():
                s.book.setdefault(k, v)
            s.cache.clear()
            s._rev += 1
            s.chg.emit()

    def load(s, d):
        """A day from memory. One that is not there yet counts as empty until it has been read, then the page is told."""
        k = d.isoformat()
        if k in s.book:
            return s.book[k]
        if s.names and k not in s.names:
            return dict(s=[])
        if k not in s.wait:
            s.wait.add(k)
            if len(s.wait) == 1:
                QTimer.singleShot(0, s, s.fetch)
        return dict(s=[])

    def fetch(s):
        ks = [k for k in s.wait if k not in s.book]
        s.wait.clear()
        if not ks:
            return

        def done(r):
            s.book.update(r or {k: dict(s=[]) for k in ks})
            s.cache.clear()
            s._rev += 1
            s.chg.emit()
        later(lambda: {k: s.read(datetime.date.fromisoformat(k)) for k in ks}, done, 'usage')

    def read(s, d):
        try:
            with open(s.path(d), encoding='utf-8') as f:
                j = json.load(f)
            if not isinstance(j, dict) or not isinstance(j.setdefault('s', []), list):
                return dict(s=[])
            return j
        except (OSError, ValueError):
            return dict(s=[])

    def load_apps(s):
        try:
            with open(os.path.join(s.d, 'apps.json'), encoding='utf-8') as f:
                j = json.load(f)
            return {k: v for k, v in j.items() if isinstance(v, dict) and 'n' in v} if isinstance(j, dict) else {}
        except (OSError, ValueError):
            return {}

    def save(s):
        s.dirty = 0
        for p, v in ((s.path(s.today), s.data), (os.path.join(s.d, 'apps.json'), s.apps)):
            t = json.dumps(v, separators=(',', ':')).encode('utf-8')
            disk.put(p, lambda p=p, t=t: write(p, t))
        s.names.add(s.today.isoformat())

    def prune(s):
        keep = int(s.cfg.value('stkeep') or 90)
        cut = datetime.date.today() - datetime.timedelta(days=keep)
        for n in os.listdir(s.d):
            m = re.match(r'(\d{4}-\d{2}-\d{2})\.json$', n)
            if m and m.group(1) < cut.isoformat():
                try:
                    os.remove(os.path.join(s.d, n))
                except OSError:
                    pass

    def app(s, path):
        exe = os.path.splitext(os.path.basename(path or ''))[0].lower() or 'unknown'
        k = exe
        a = s.apps.get(k)
        if a is None:
            nm = names.get(exe) or exe.replace('_', ' ').replace('-', ' ').title()
            a = dict(n=s.trim(nm, exe), c=kind(exe, path), p=path)
            s.apps[k] = a
            # The program's own name and picture are inside its file, which can be on a slow or sleeping drive.
            later(lambda: s.meet(k, exe, path), lambda r: s.met(k, r), 'usageicon')
        return k

    def trim(s, nm, exe):
        return re.sub(r'\s*(\(\d+-bit\)|executable|application|launcher)$', '', nm, flags=re.I).strip()[:40] or exe

    def meet(s, k, exe, path):
        nm = '' if exe in names else win.describe(path) or ''
        f = s.pic(k)
        out = os.path.join(s.ic, f)
        ok = os.path.exists(out)
        if not ok and win.on and path and os.path.exists(path):
            from .apps import snap
            img = snap(path)
            ok = img is not None and not img.isNull() and img.save(out, 'PNG')
        return s.trim(nm, exe) if nm else '', f if ok else ''

    def met(s, k, r):
        if not r:
            return
        if r[0] and k in s.apps:
            s.apps[k]['n'] = r[0]
            s.dirty += 1
        if r[1]:
            s.pics.add(r[1])
        s.cache.clear()
        s._rev += 1
        s.chg.emit()

    def pic(s, k):
        return re.sub(r'[^\w.-]', '_', k) + '.png'

    def step(s):
        now = time.time()
        gap = now - s.prev
        s.prev = now
        d = datetime.date.today()
        if d != s.today:
            s.save()
            s.book[s.today.isoformat()] = s.data
            s.today = d
            s.data = s.read(d) if d.isoformat() in s.names else dict(s=[])
            s.last = None
            s.cache.clear()
        if not s.cfg.value('sttrack'):
            s.last = None
            return
        if gap > tick * 6:
            s.last = None
        f = win.active()
        if not f or not f.get('path'):
            s.last = None
            s._now = {}
            return
        exe = os.path.splitext(os.path.basename(f['path']))[0].lower()
        if exe in skip:
            s.last = None
            s._now = {}
            return
        idle = win.idlems() / 1000.0
        limit = float(s.cfg.value('stidle') or 2) * 60
        playing = bool(s.media and s.media.property('play'))
        st = 'a' if idle < limit else ('p' if playing or f.get('full') else 'i')
        if f.get('own') or exe in mine:
            ss = s.data['s']
            if s.last is None or not ss or ss[-1][2] in mine:
                return
            k = ss[-1][2]
        else:
            k = s.app(f['path'])
        t0 = now - midnight(d)
        t0 = max(0.0, t0)
        ss = s.data['s']
        if s.last is not None and ss and ss[-1][2] == k and ss[-1][3] == st and t0 - ss[-1][1] <= tick * 3:
            ss[-1][1] = round(t0, 1)
        else:
            beg = round(max(0.0, t0 - tick), 1)
            if ss and ss[-1][1] > beg:
                beg = ss[-1][1]
            ss.append([beg, round(t0, 1), k, st])
        s.last = k
        s._now = dict(k=k, st=st, since=s.since(ss))
        s.dirty += 1
        if s.dirty >= 15:
            s.save()
        s.cache.pop(s.today.isoformat(), None)
        s._rev += 1
        if s._rev % 3 == 0:
            s.chg.emit()

    def since(s, ss):
        k = ss[-1][2]
        b = ss[-1][0]
        for x in reversed(ss[:-1]):
            if x[2] != k or b - x[1] > 30:
                break
            b = x[0]
        return b

    @Property(int, notify=chg)
    def rev(s):
        return s._rev

    def iconurl(s, k):
        f = s.pic(k)
        return QUrl.fromLocalFile(os.path.join(s.ic, f)).toString() if f in s.pics else ''

    def meta(s, k):
        a = s.apps.get(k) or dict(n=k, c='etc')
        c = cats[ci.get(a.get('c'), len(cats) - 1)]
        return dict(k=k, name=a.get('n', k), cat=c[0], catname=c[1], col=c[2], icon=s.iconurl(k))

    @Property('QVariantMap', notify=chg)
    def live(s):
        if not s._now:
            return {}
        m = s.meta(s._now['k'])
        m.update(st=s._now['st'], since=s._now['since'], secs=max(0, time.time() - midnight(s.today) - s._now['since']))
        return m

    @Property('QVariantList', constant=True)
    def kinds(s):
        return [dict(id=c[0], name=c[1], col=c[2]) for c in cats]

    @Slot(str, result='QVariantMap')
    def stats(s, iso):
        try:
            d = datetime.date.fromisoformat(iso) if iso else s.today
        except ValueError:
            d = s.today
        key = d.isoformat()
        if key in s.cache:
            return s.cache[key]
        data = s.data if d == s.today else s.load(d)
        out = s.crunch(d, data)
        if not s.wait:
            s.cache[key] = out
        if len(s.cache) > 20:
            s.cache.pop(next(iter(s.cache)))
        return out

    def total(s, d):
        data = s.data if d == s.today else s.load(d)
        a = p = 0.0
        for b, e, k, st in data['s']:
            if k in mine:
                continue
            if st == 'a':
                a += e - b
            elif st == 'p':
                p += e - b
        return a + p

    def crunch(s, d, data):
        ss = [x for x in data['s'] if x[2] not in mine]
        a_ = p_ = i_ = 0.0
        per, hours, catt = {}, [dict(a=0.0, p=0.0, i=0.0, cats=[0.0] * len(cats), apps={}) for _ in range(24)], [0.0] * len(cats)
        first = last = None
        switches = 0
        prevk = None
        for b, e, k, st in ss:
            dur = max(0.0, e - b)
            if st == 'i':
                i_ += dur
            else:
                if st == 'a':
                    a_ += dur
                else:
                    p_ += dur
                first = b if first is None else first
                last = e
                m = s.meta(k)
                x = per.setdefault(k, dict(m, t=0.0, a=0.0, n=0, first=b, last=e, longest=0.0))
                x['t'] += dur
                if st == 'a':
                    x['a'] += dur
                x['last'] = e
                catt[ci.get(m['cat'], len(cats) - 1)] += dur
            if k != prevk and st != 'i':
                switches += 1
                if k in per:
                    per[k]['n'] += 1
                prevk = k
            h0 = b
            while h0 < e:
                h = min(23, int(h0 // 3600))
                h1 = min(e, (h + 1) * 3600)
                seg = h1 - h0
                if seg <= 0:
                    break
                hh = hours[h]
                hh[st] += seg
                if st != 'i':
                    cidx = ci.get(s.meta(k)['cat'], len(cats) - 1)
                    hh['cats'][cidx] += seg
                    hh['apps'][k] = hh['apps'].get(k, 0.0) + seg
                h0 = h1
        blocks = []
        for b, e, k, st in ss:
            if blocks and blocks[-1]['k'] == k and blocks[-1]['st'] == st and b - blocks[-1]['e'] <= 45:
                blocks[-1]['e'] = e
            else:
                blocks.append(dict(b=b, e=e, k=k, st=st))
        focus = dict(t=0.0, k='', b=0.0)
        for bl in blocks:
            if bl['st'] == 'a' and bl['k'] in per:
                dur = bl['e'] - bl['b']
                per[bl['k']]['longest'] = max(per[bl['k']]['longest'], dur)
                if dur > focus['t']:
                    focus = dict(t=dur, k=bl['k'], b=bl['b'])
        tl = []
        for bl in blocks:
            if bl['st'] == 'i' or bl['e'] - bl['b'] < 60:
                continue
            m = per.get(bl['k']) or s.meta(bl['k'])
            if tl and tl[-1]['k'] == bl['k'] and bl['b'] - tl[-1]['e'] <= 180:
                tl[-1]['e'] = bl['e']
                continue
            tl.append(dict(k=bl['k'], b=bl['b'], e=bl['e'], name=m['name'], col=m['col'], icon=m['icon'], cat=m['catname'], pas=bl['st'] == 'p'))
        for x in tl:
            x['d'] = x['e'] - x['b']
        rib = []
        for bl in blocks:
            if bl['e'] - bl['b'] < 4:
                continue
            m = per.get(bl['k']) or s.meta(bl['k'])
            rib.append(dict(b=bl['b'], e=bl['e'], col=m['col'] if bl['st'] != 'i' else '#2a2a30', name=m['name'], st=bl['st'], icon=m['icon']))
        hl = []
        for h in hours:
            top = sorted(h['apps'].items(), key=lambda kv: -kv[1])[:4]
            hl.append(dict(a=h['a'], p=h['p'], i=h['i'], t=h['a'] + h['p'], cats=h['cats'], top=[dict(s.meta(k), t=v) for k, v in top]))
        apps = sorted(per.values(), key=lambda x: -x['t'])
        tot = a_ + p_
        y = s.total(d - datetime.timedelta(days=1))
        peak = max(range(24), key=lambda i: hl[i]['t']) if tot else -1
        week = []
        for j in range(6, -1, -1):
            dd = d - datetime.timedelta(days=j)
            if dd == d:
                cs, tt = catt, tot
            else:
                dt = s.load(dd)
                cs = [0.0] * len(cats)
                tt = 0.0
                for b, e, k, st in dt['s']:
                    if st != 'i' and k not in mine:
                        cs[ci.get(s.meta(k)['cat'], len(cats) - 1)] += e - b
                        tt += e - b
            week.append(dict(iso=dd.isoformat(), day=day_('%a', dd), date=dd.day, t=tt, cats=cs, me=dd == d))
        days = sorted(s.names)
        return dict(iso=d.isoformat(), label=day_('%A, %d %B', d), today=d == datetime.date.today(), tot=tot, active=a_, passive=p_, idle=i_, yesterday=y,
                    first=first if first is not None else -1, last=last if last is not None else -1, switches=switches, peak=peak,
                    focus=dict(t=focus['t'], b=focus['b'], name=s.meta(focus['k'])['name'] if focus['k'] else '', icon=s.iconurl(focus['k']) if focus['k'] else ''),
                    cats=[dict(id=c[0], name=c[1], col=c[2], t=catt[i]) for i, c in enumerate(cats)], hours=hl, apps=apps[:60], tl=tl, rib=rib, week=week,
                    days=days, prev=s.near(days, d.isoformat(), -1), next=s.near(days, d.isoformat(), 1) if d < datetime.date.today() else '')

    def near(s, days, iso, step):
        if step < 0:
            older = [x for x in days if x < iso]
            return older[-1] if older else ''
        newer = [x for x in days if x > iso]
        return newer[0] if newer else (datetime.date.today().isoformat() if iso < datetime.date.today().isoformat() else '')

    @Slot()
    def clear(s):
        def go():
            for n in os.listdir(s.d):
                if n.endswith('.json'):
                    try:
                        os.remove(os.path.join(s.d, n))
                    except OSError:
                        pass
        disk.put(s.d, go)
        s.book, s.names = {}, set()
        s.data = dict(s=[])
        s.apps = {}
        s.cache.clear()
        s.last = None
        s._rev += 1
        s.chg.emit()

    def demo(s):
        rnd = __import__('random').Random(7)
        plan = [(8.2, 'code', 'dev'), (9.6, 'chrome', 'web'), (10.1, 'code', 'dev'), (11.9, 'slack', 'chat'), (12.3, 'figma', 'make'), (13.0, 'idle', ''), (13.8, 'code', 'dev'),
                (15.4, 'chrome', 'web'), (16.0, 'spotify', 'play'), (16.2, 'code', 'dev'), (17.5, 'discord', 'chat'), (18.1, 'winword', 'work'), (19.0, 'idle', ''),
                (20.5, 'steam', 'game'), (22.3, 'chrome', 'web'), (23.1, 'end', '')]
        ss = []
        for i in range(len(plan) - 1):
            h, k, c = plan[i]
            b, e = h * 3600, plan[i + 1][0] * 3600
            if k == 'idle':
                ss.append([b, b + 900, 'code', 'i'])
                continue
            s.apps.setdefault(k, dict(n=names.get(k, k.title()), c=c, p=''))
            t = b
            while t < e:
                n = min(e, t + rnd.uniform(300, 2400))
                if rnd.random() < .22 and k != 'chrome':
                    s.apps.setdefault('chrome', dict(n='Google Chrome', c='web', p=''))
                    ss.append([t, t + 120, 'chrome', 'a'])
                    t += 120
                ss.append([t, n, k, 'p' if k == 'spotify' else 'a'])
                t = n
        s.data = dict(s=ss)
        s.today = datetime.date.today()
        for j, scale in ((1, 1.1), (2, .8), (3, 1.3), (4, .6), (5, 1.0), (6, .9)):
            dd = s.today - datetime.timedelta(days=j)
            s.book[dd.isoformat()] = dict(s=[[b * 1, b + (e - b) * scale, k, st] for b, e, k, st in ss if b + (e - b) * scale < 86400])
            s.names.add(dd.isoformat())
        s._now = dict(k='code', st='a', since=16.2 * 3600)
        s.cache.clear()
        s._rev += 1
        s.chg.emit()
