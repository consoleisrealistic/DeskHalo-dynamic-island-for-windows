"""One search for everything: apps, files, clipboard, notes, tasks, pages, settings, emoji and sums."""
import os
import re
import gzip
import json
import time
import logging
import threading
import unicodedata

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QUrl, QStandardPaths
from PySide6.QtGui import QDesktopServices, QGuiApplication

from . import win
from .base import prop, later
from .lang import tr

log = logging.getLogger('island.seek')
here = os.path.dirname(os.path.abspath(__file__))
most, depth, fresh, drop = 60000, 9, 300, 900
junk = {'node_modules', '__pycache__', 'appdata', '$recycle.bin', 'system volume information', 'venv', 'site-packages', 'obj', '.git', 'desktop.ini', 'thumbs.db'}
sorts = {'img': 'jpg jpeg png gif webp bmp svg heic ico psd', 'vid': 'mp4 mkv mov avi webm wmv', 'aud': 'mp3 wav flac m4a ogg aac', 'doc': 'pdf doc docx txt md rtf odt', 'tab': 'xls xlsx csv ods',
         'pre': 'ppt pptx odp key', 'zip': 'zip rar 7z tar gz', 'code': 'py js ts html css json cpp c h cs java go rs php sh ps1 qml xml yml yaml', 'app': 'exe msi lnk bat apk'}
sort = {e: k for k, v in sorts.items() for e in v.split()}
tint = dict(img='#30d158', vid='#ff375f', aud='#ff9f0a', doc='#ff6961', tab='#34c759', pre='#ff8c42', zip='#c9a25e', code='#64a8ff', app='#a78bfa', dir='#ffc94d', etc='#8e8e96')
# Page or settings section, its name, and other words people use for it.
pages = (('home', 'Home', 'start music'), ('ask', 'Ask AI', 'gemini chat translate summary'), ('agents', 'Agents', 'claude code codex cursor'), ('time', 'Screen Time', 'usage apps hours'), ('recap', 'Weekly recap', 'week wrapped report'), ('wins', 'Windows', 'switch snap layout alt tab arrange'), ('song', 'Song finder', 'shazam music recognition detect gaana what song is this name'), ('codes', 'Authenticator', 'sign-in codes 2fa otp authenticator totp two step'),
         ('pet', 'Pet', 'cat dog panda hamster animal tamagotchi'), ('meet', 'Meetings', 'zoom teams calendar join'), ('wx', 'Weather', 'rain temperature forecast'), ('ctl', 'Controls', 'volume brightness wifi bluetooth night light'), ('apps', 'Apps', 'launcher programs'),
         ('timer', 'Timers', 'pomodoro stopwatch focus'), ('conv', 'Converter', 'image pdf convert'), ('speed', 'Speed Test', 'internet ping'), ('shot', 'Screenshot', 'capture'), ('phone', 'Phone', 'send file qr'),
         ('clip', 'Clipboard', 'copied paste'), ('shelf', 'Shelf', 'files drop'), ('notes', 'Notes', 'write'), ('prompt', 'Teleprompter', 'script'), ('stats', 'System', 'cpu ram gpu battery'), ('cal', 'Calendar', 'holidays agenda month prayer'),
         ('feed', 'Notifications', 'alerts'), ('live', 'Live', 'scores news stocks crypto flights'), ('github', 'GitHub', 'issues'), ('todo', 'Tasks', 'to do list'), ('rem', 'Reminders', 'remind'), ('water', 'Water', 'drink'))
secs = (('general', 'General', 'start with windows language tray display monitor backup'), ('shortcuts', 'Shortcuts', 'keyboard keys hotkey'), ('look', 'Appearance', 'theme colour size shape notch'), ('idleLayout', 'Idle bar', 'collapsed pill clock'),
        ('homeLayout', 'Home layout', 'cards'), ('tabOrder', 'Tab order', 'pages bar'), ('widgets', 'Widgets', 'lyrics music pages on off wallpaper video'), ('desk', 'Desktop widgets', 'clock desktop'), ('ask', 'Ask & Translate', 'gemini key ocr'),
        ('voice', 'Voice & text', 'typing snippets'), ('agents', 'AI Agents', 'claude codex'), ('shots', 'Screenshots', 'format folder'), ('live', 'Live', 'scores news obs prayer'), ('phone', 'Phone link', 'remote'), ('time', 'Screen Time', 'tracking'),
        ('cursors', 'Cursors', 'mouse pointer'), ('game', 'Gaming', 'fps hud'), ('glow', 'Glow', 'light edge'), ('alerts', 'Notifications', 'pop-up sound do not disturb'), ('link', 'Connect', 'github weather calendar google ics'),
        ('updates', 'Updates', 'version'), ('give', 'Donate', 'support crypto'))

# Things that start right away.
acts = (('song', 'Name this song', 'shazam detect recognize music gaana kaunsa what is playing', 'song'), ('circle', 'Circle and ask', 'circle to search what is this image translate', 'region'), ('reel', 'Lyric video', 'reel story instagram status song', 'cam'), ('ambient', 'Fullscreen lyrics', 'ambient music visualizer', 'lines'),
        ('musiclock', 'Music lock', 'lock cover song', 'lock'))


def fold(t):
    """Lower case and without accents, so "cafe" finds "Café"."""
    t = t.lower()
    return t if t.isascii() else ''.join(c for c in unicodedata.normalize('NFKD', t) if not ('\u0300' <= c <= '\u036f'))


def score(q, words, name):
    """How well a name answers what was typed; 0 when a word of it is missing."""
    if not all(w in name for w in words):
        return 0
    if name == q:
        return 100
    if name.startswith(q):
        return 80 - min(20, len(name) - len(q)) * .5
    if re.search(r'(?:^|[\s_\-.(])' + re.escape(q), name):
        return 60 - min(20, len(name) - len(q)) * .3
    return 40 - min(30, len(name)) * .2


def roots():
    p = QStandardPaths
    out = []
    for k in (p.DesktopLocation, p.DocumentsLocation, p.DownloadLocation, p.PicturesLocation, p.MoviesLocation, p.MusicLocation):
        d = os.path.normpath(p.writableLocation(k) or '')
        if d and d != '.' and os.path.isdir(d) and os.path.normcase(d) != os.path.normcase(os.path.expanduser('~')):
            out.append(d)
    out = sorted(set(out), key=len)
    return [d for d in out if not any(d != o and d.startswith(o + os.sep) for o in out)]


def crawl(tops, cap=most):
    """Files and folders under the user's own folders: (folded name, path, folder?). Newest folders are not special; links are not followed."""
    out, todo = [], [(d, 0) for d in tops]
    while todo and len(out) < cap:
        d, n = todo.pop(0)
        try:
            with os.scandir(d) as it:
                for e in it:
                    low = e.name.lower()
                    if low in junk or low.startswith(('.', '~$')):
                        continue
                    try:
                        isdir = e.is_dir(follow_symlinks=False)
                    except OSError:
                        continue
                    try:
                        st = e.stat(follow_symlinks=False)
                        size, when = st.st_size, st.st_mtime
                    except OSError:
                        size, when = 0, 0.0
                    out.append((fold(e.name), e.path, isdir, size, when))
                    if isdir and n < depth and not e.is_symlink():
                        todo.append((e.path, n + 1))
                    if len(out) >= cap:
                        break
        except OSError:
            continue
    return out


class seek(QObject):
    chg = Signal()
    later = Signal(object)
    go = Signal(str, str)

    rows = prop('QVariantList', 'rows', chg)
    busy = prop(bool, 'busy', chg)
    text = prop(str, 'text', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._rows, s._busy, s._text = [], False, ''
        s.files, s.at, s.emo = [], 0.0, None
        s.later.connect(lambda f: f())
        s.bin = QTimer(s, singleShot=True, interval=drop * 1000, timeout=s.free)
        s.tops = None

    def free(s):
        s.files, s.at, s.emo = [], 0.0, None

    @Slot()
    def warm(s):
        """The page was opened: read the file names now, so the first letters already find them."""
        s.bin.start()
        if s._busy or time.time() - s.at < fresh or not s.h.cfg.value('ffiles'):
            return
        s._busy = True
        s.chg.emit()

        def work():
            got = []
            try:
                got = crawl(s.tops or roots())
            except Exception as e:
                log.warning('file list failed: %s', e)
            s.later.emit(lambda: s.take(got))
        threading.Thread(target=work, name='seek', daemon=True).start()

    def take(s, got):
        s.files, s.at, s._busy = got, time.time(), False
        s.chg.emit()
        if s._text:
            s.find(s._text)

    def emojis(s):
        if s.emo is None:
            try:
                with gzip.open(os.path.join(here, 'assets', 'emoji.json.gz'), 'rt', encoding='utf-8') as f:
                    s.emo = json.load(f)
            except (OSError, ValueError) as e:
                log.warning('emoji list: %s', e)
                s.emo = []
        return s.emo

    def emoji(s, q, n=16):
        q = fold(q.strip(': '))
        if not q:
            return []
        ws, out = q.split(), []
        for i, (c, name, tags, hi) in enumerate(s.emojis()):
            pts = 0
            if name == q:
                pts = 100
            elif all(re.search(r'(?:^|\s)' + re.escape(w), name) for w in ws):
                pts = 70 - len(name) * .2
            elif q in tags.split() or q in hi.split():
                pts = 60
            elif all(w in name or w in tags or w in hi for w in ws) and len(q) > 2:
                pts = 30
            if pts:
                out.append((-pts, i, c, name))
        return [dict(e=c, n=name) for _, _, c, name in sorted(out)[:n]]

    def docs(s, q, ws, n):
        got = []
        for name, p, isdir, size, when in s.files:
            if ws[0] in name:
                k = score(q, ws, name)
                if k:
                    got.append((-(k + (4 if isdir else 0)), len(p), p, isdir, size, when))
        out = []
        for _, _, p, isdir, size, when in sorted(got)[:n]:
            ext = os.path.splitext(p)[1].lstrip('.').lower()
            k = 'dir' if isdir else sort.get(ext, 'etc')
            home = os.path.expanduser('~')
            d = os.path.dirname(p)
            out.append(dict(k='file', t=os.path.basename(p), d=d.replace(home, '~', 1) if d.startswith(home) else d, a=p, tag='' if isdir else ext[:4].upper(), c=tint[k], ic='folder' if isdir else 'file',
                            pic=QUrl.fromLocalFile(p).toString() if k == 'img' and ext not in ('psd', 'heic', 'svg') and size < 12_000_000 else '', at=when))
        return out

    @Slot(str)
    def find(s, text):
        s.look(text, 'all')

    @Slot(str, str)
    def look(s, text, only):
        s._text = text
        raw = text.strip()
        q = fold(raw)
        if not q:
            s._rows = []
            s.chg.emit()
            return
        if raw.startswith(':') and only == 'all':
            only = 'emoji'
        ws, out = q.split(), []
        every = only == 'all'

        def add(head, rows):
            if rows:
                out.append(dict(k='head', t=head))
                out.extend(rows)
        if every:
            try:
                r = s.h.apps.calc(raw)
            except Exception:
                r = {}
            if r.get('copy'):
                out.append(dict(k='sum', t=str(r.get('text', '')), d=str(r.get('sub', '')), a=str(r['copy']), ic='calc', c='#0a84ff'))
        if every or only == 'apps':
            got = []
            for x in s.h.apps.wide():
                k = score(q, ws, fold(x['n']))
                if k:
                    got.append((-k - (8 if any(p['p'] == x['p'] for p in s.h.apps._recent) else 0), x['n'], x))
            add('Apps', [dict(k='app', t=n, d='', a=x['p'], pic=x['i'], ic='apps', c='#3a3a40') for _, n, x in sorted(got, key=lambda g: g[:2])[:5 if every else 40]])
        order = s.h.doer.hint(raw) if every and len(raw.split()) > 1 or raw.lower() in ('mute', 'unmute') else ''
        if order:
            out.insert(0, dict(k='do', t=order, d='Press Enter and DeskHalo does it', loc=True, a=raw, ic='wand', c='#0a84ff'))
        if every:
            pg = []
            for table, k, ic in ((pages, 'page', ''), (secs, 'set', 'set')):
                for key, name, more in table:
                    if key == 'give' and s.h.pkg:
                        continue
                    pts = max(score(q, ws, fold(tr(name))), score(q, ws, name.lower()), 25 if len(q) > 2 and all(re.search(r'\b' + re.escape(w), more) for w in ws) else 0)
                    if pts:
                        pg.append((-pts, dict(k=k, t=name, d='Open the page' if k == 'page' else 'Open in Settings', a=key, ic=ic or key, c='#3a3a40', loc=True)))
            for key, name, more, ic in acts:
                if key == 'song' and not s.h.cfg.value('wsong'):
                    continue
                pts = max(score(q, ws, fold(tr(name))), score(q, ws, name.lower()), 25 if len(q) > 2 and all(re.search(r'\b' + re.escape(w), more) for w in ws) else 0)
                if pts:
                    pg.append((-pts, dict(k='act', t=name, d='Start it', a=key, ic=ic, c='#3a3a40', loc=True)))
            pg = [x for _, x in sorted(pg, key=lambda g: g[0])[:4]]
            add('DeskHalo', pg)
        if (every or only == 'files') and s.h.cfg.value('ffiles'):
            add('Files', s.docs(q, ws, 6 if every else 40))
        if (every or only == 'text') and s.h.cfg.value('wtodo'):
            add('Tasks', [dict(k='task', t=x['t'], d='Done' if x['done'] else 'Open', loc=True, a=x['id'], ic='todo', c='#ff9f0a') for x in s.h.todo.items if all(w in fold(x['t']) for w in ws)][:4])
        if (every or only == 'text') and s.h.cfg.value('wnotes'):
            nt = []
            for x in s.h.notes._items:
                body = re.sub(r'\s+', ' ', x['body'])
                if all(w in fold(x['title'] + ' ' + body) for w in ws):
                    nt.append(dict(k='note', t=x['title'] or body[:60] or 'Note', d=body[:90], a=x['id'], ic='notes', c='#ffd60a'))
            add('Notes', nt[:4])
        if (every or only == 'text') and s.h.cfg.value('wclip'):
            add('Clipboard', [dict(k='clip', t=re.sub(r'\s+', ' ', x['t'])[:140], d='', a=x['t'], ic='clip', c='#30d158') for x in s.h.clip._items if not x['t'].startswith('img:') and all(w in fold(x['t'][:5000]) for w in ws)][:4 if every else 20])
        if every or only == 'emoji':
            em = s.emoji(raw, 12 if every else 72)
            if em:
                out.append(dict(k='head', t='Emoji'))
                w = 12
                out.extend(dict(k='emoji', t='', es=em[i:i + w], a='') for i in range(0, len(em), w))
        if every:
            add('More', ([dict(k='do', t=raw, d='Let DeskHalo work out the steps', loc=True, a=raw, ic='wand', c='#0a84ff')] if not order and s.h.doer.could(raw) else []) + [dict(k='web', t=raw, d='Search the web', loc=True, a=raw, ic='globe', c='#0a84ff')] + ([dict(k='add', t=raw, d='Add as a task', loc=True, a=raw, ic='todo', c='#ff9f0a')] if s.h.cfg.value('wtodo') else []))
        s._rows = out
        s.chg.emit()

    @Slot('QVariant', bool, result=bool)
    def run(s, r, alt=False):
        """Opens a result. alt is the second action: show in folder. Says whether the island may close."""
        r = r.toVariant() if hasattr(r, 'toVariant') else dict(r)
        k, a = r.get('k'), str(r.get('a') or '')
        if k == 'app' and alt:
            s.h.apps.pin(a)
            on = s.h.apps.pinned(a)
            s.h.say('copy', 'pin', r.get('t', ''), 'Pinned to Apps' if on else 'Unpinned', -1.0, '#30d158' if on else '#98989f', '')
            return False
        if k == 'act':
            # The island closes first, so it is not in the picture.
            QTimer.singleShot(520, lambda: s.h.act(a))
            return True
        if k == 'do':
            s.h.doer.tell(a)
            return False
        if k == 'app':
            return bool(s.h.apps.run(a))
        if k == 'file':
            def done(there):
                if not there:
                    s.h.say('copy', 'file', 'This file is gone', os.path.basename(a), -1.0, '#ff9f0a', '')
                elif alt:
                    win.reveal(a)
                else:
                    win.run(a) if win.on else QDesktopServices.openUrl(QUrl.fromLocalFile(a))
            later(lambda: os.path.exists(a), done, 'openfile')
        elif k == 'sum':
            s.h.clip.copy(a)
            s.h.say('copy', 'check', 'Copied', a, -1.0, '#30d158', '')
        elif k == 'clip':
            s.h.clip.copy(a)
            s.h.say('copy', 'check', 'Copied', 'Clipboard', -1.0, '#30d158', '')
        elif k == 'web':
            QDesktopServices.openUrl(QUrl('https://www.google.com/search?q=' + bytes(QUrl.toPercentEncoding(a)).decode()))
        elif k == 'add':
            if s.h.todo.add(a):
                s.h.say('copy', 'check', 'Task added', a, -1.0, '#30d158', '')
        elif k in ('page', 'set', 'note', 'task'):
            s.go.emit(k, a)
            return k == 'set'
        else:
            return False
        return True

    @Slot(str)
    def pick(s, e):
        """An emoji was clicked: it goes to the clipboard without filling its history."""
        s.h.clip.skip = e
        QGuiApplication.clipboard().setText(e)
        s.h.say('copy', 'check', 'Copied', e, -1.0, '#30d158', '')
