import os
import re
import json
import time
import uuid
import threading
import urllib.request
import logging
import fnmatch
from concurrent.futures import ThreadPoolExecutor

from PySide6.QtCore import QObject, Signal, Slot, Property, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QDesktopServices, QImage
from PySide6.QtNetwork import QLocalServer, QLocalSocket

from ..base import prop, later
from . import kinds, diff, proc
from .. import lang
from .hook import pipe

log = logging.getLogger('island.agents')
busy = ('working', 'thinking', 'reading', 'editing', 'running', 'perm', 'input')
said = dict(working='Working', thinking='Thinking', reading='Reading files', editing='Editing files', running='Running commands', perm='Waiting for permission',
            input='Waiting for your input', done='Completed', failed='Failed', idle='Idle', ended='Ended')
hues = dict(working='#0a84ff', thinking='#bf5af2', reading='#64d2ff', editing='#30d158', running='#ff9f0a', perm='#ffd60a', input='#ff9f0a', done='#30d158',
            failed='#ff453a', idle='#8e8e93', ended='#636366')
reads = ('read', 'view', 'cat', 'glob', 'grep', 'search', 'find', 'list', 'ls', 'open', 'codebase', 'lookup')
webs = ('fetch', 'web', 'url', 'browse', 'http')
runs = ('bash', 'shell', 'command', 'terminal', 'exec', 'powershell', 'run_')
risky = re.compile(r'(\brm\s+-[a-z]*[rf]|\brmdir\b|\bdel\s|\berase\b|remove-item|\bformat\s+[a-z]:|git\s+push\s+.*(-f\b|--force)|git\s+reset\s+--hard|git\s+clean\s+-[a-z]*f|\bsudo\b|\bchmod\s+-r|\bdd\s+if=|mkfs|drop\s+table|truncate\s+table|shutdown|reg\s+delete|curl[^|]*\|\s*(ba)?sh|iwr[^|]*\|\s*iex)', re.I)
installs = re.compile(r'\b(npm|pnpm|yarn|bun)\s+(i|install|add)\b|\bpip3?\s+install\b|\buv\s+(add|pip\s+install)\b|\bcargo\s+(add|install)\b|\bgo\s+get\b|\bwinget\s+install\b|\bchoco\s+install\b|\bscoop\s+install\b|\bapt(-get)?\s+install\b|\bbrew\s+install\b|\bgem\s+install\b|\bdotnet\s+add\b|\bcomposer\s+require\b', re.I)
scripts = re.compile(r'\b(python3?|py|node|deno|bun|ruby|perl|pwsh|powershell|bash|sh)\s+\S+\.(py|js|mjs|ts|rb|pl|ps1|sh)\b|\.(ps1|bat|cmd|sh)\b', re.I)
imp = 'package.json,requirements*.txt,pyproject.toml,setup.py,Cargo.toml,go.mod,*.lock,package-lock.json,Dockerfile,docker-compose*,.env*,*.yml,*.yaml,settings.json,tsconfig.json,Makefile,*.csproj,*.sln,.gitignore'
skip = '.git/*,node_modules/*,__pycache__/*,*.pyc,dist/*,build/*,.venv/*,venv/*'
levels = (50, 75, 90, 100)
limnames = dict(claude=('Claude Code', '#d97757'), codex=('Codex', '#10a37f'))


def epoch(v):
    if isinstance(v, (int, float)) and v > 0:
        return float(v / 1000 if v > 1e12 else v)
    if isinstance(v, str) and v:
        try:
            import datetime as dt
            return dt.datetime.fromisoformat(v.replace('Z', '+00:00')).timestamp()
        except ValueError:
            return 0.0
    return 0.0


def window(v, now):
    # One limit window as {p: percent used, r: reset time}, or None.
    if not isinstance(v, dict):
        return None
    p = v.get('used_percentage', v.get('used_percent', v.get('utilization')))
    if not isinstance(p, (int, float)):
        return None
    r = epoch(v.get('resets_at'))
    if not r and isinstance(v.get('resets_in_seconds'), (int, float)):
        r = now + float(v['resets_in_seconds'])
    return dict(p=max(0.0, min(100.0, float(p))), r=r)


def codexdir():
    return os.path.join(os.environ.get('CODEX_HOME') or os.path.join(os.path.expanduser('~'), '.codex'), 'sessions')


def codexlatest():
    # Newest rollout file under sessions/YYYY/MM/DD, looking at the last few days only.
    base = codexdir()
    best, bt = '', 0.0
    try:
        days = []
        for y in sorted((x for x in os.listdir(base) if x.isdigit()), reverse=True)[:2]:
            for m in sorted((x for x in os.listdir(os.path.join(base, y)) if x.isdigit()), reverse=True)[:2]:
                for d in sorted((x for x in os.listdir(os.path.join(base, y, m)) if x.isdigit()), reverse=True)[:3]:
                    days.append(os.path.join(base, y, m, d))
        for d in sorted(days, reverse=True)[:3]:
            for f in os.listdir(d):
                if f.endswith('.jsonl'):
                    t = os.path.getmtime(os.path.join(d, f))
                    if t > bt:
                        best, bt = os.path.join(d, f), t
    except OSError:
        pass
    return best, bt


def codexlimits(path):
    try:
        with open(path, 'rb') as f:
            f.seek(0, 2)
            n = f.tell()
            f.seek(max(0, n - 512 * 1024))
            tail = f.read()
    except OSError:
        return None
    for line in reversed(tail.split(b'\n')):
        if b'"rate_limits"' not in line or b'token_count' not in line:
            continue
        try:
            m = json.loads(line.decode('utf-8', 'replace'))
        except ValueError:
            continue
        p = m.get('payload') if isinstance(m.get('payload'), dict) else m.get('msg') if isinstance(m.get('msg'), dict) else m
        rl = p.get('rate_limits') if isinstance(p, dict) else None
        if isinstance(rl, dict) and (rl.get('primary') or rl.get('secondary')):
            return dict(rl, _at=m.get('timestamp') or (p.get('timestamp') if isinstance(p, dict) else None))
    return None


def base(t):
    return (t or '').split(':')[-1].split('__')[-1].lower()


def edits(t):
    b = base(t)
    return any(w in b for w in ('edit', 'write', 'replace', 'patch', 'create', 'delete', 'notebook', 'insert', 'move', 'rename')) and 'read' not in b


def first(v, n=140):
    v = (v or '').strip().splitlines()
    return (v[0] if v else '')[:n]


def cmdof(inp):
    if not isinstance(inp, dict):
        return ''
    for k in ('command', 'cmd', 'CommandLine', 'script', 'commandLine'):
        v = inp.get(k)
        if isinstance(v, list):
            v = ' '.join(str(x) for x in v)
        if isinstance(v, str) and v.strip():
            return v.strip()
    return ''


def ago(t):
    d = max(0, time.time() - t)
    if d < 45:
        return 'just now'
    if d < 3600:
        return f'{int(d // 60) or 1} min ago'
    if d < 86400:
        return f'{int(d // 3600)} h ago'
    return time.strftime('%d %b ', time.localtime(t)) + lang.hm(t)


def span(a, b):
    d = int(max(0, b - a))
    if d < 60:
        return f'{d}s'
    if d < 3600:
        return f'{d // 60}m {d % 60:02d}s'
    return f'{d // 3600}h {d % 3600 // 60:02d}m'


class crew(QObject):
    chg = Signal()
    got = Signal(str, object)
    note = Signal(str, str, str, str)
    asked = Signal()
    open_ = Signal(str, str)
    limgot = Signal(str, object)

    def __init__(s, st, cfg, data):
        super().__init__()
        s.st, s.cfg = st, cfg
        d = st.get('agents', {})
        s.off = set(d.get('off', []))
        s.hist = [h for h in d.get('hist', []) if isinstance(h, dict) and h.get('key')]
        s.ses = {}
        s.perm = []
        s.socks = {}
        s.waits = {}
        s.snaps = {}
        s.changes = {}
        s.order = []
        s.pool = ThreadPoolExecutor(max_workers=2, thread_name_prefix='agents')
        s.relay = kinds.relay(os.path.dirname(os.path.abspath(__file__)), data)
        s.srv = None
        s._top, s._cur, s._dv, s._prev = {}, {}, {}, {}
        s._list, s._hl, s._files, s._perms, s._kinds = [], [], [], [], []
        s._live = 0
        s._icons = {}
        s._busy = False
        s._ok = False
        s._err = ''
        s.sel = ''
        s.got.connect(s.took)
        s.tm = QTimer(s, interval=15000, timeout=s.tick)
        lm = st.get('limits', {})
        s._lims = {k: v for k, v in (lm.get('now') or {}).items() if k in limnames and isinstance(v, dict)}
        s._fired = set(tuple(x) for x in (lm.get('fired') or []) if isinstance(x, list) and len(x) == 4 and all(isinstance(y, (int, float, str)) for y in x))
        s._cx = ('', 0.0)
        s._limkind = {}
        s.lt = QTimer(s, interval=60000, timeout=s.codex)
        s.limgot.connect(s.limit)
        s.dirty = False
        s.lazy = QTimer(s, singleShot=True, interval=120, timeout=s.show)

    live = prop(int, 'live', chg)
    top = prop('QVariantMap', 'top', chg)
    cur = prop('QVariantMap', 'cur', chg)
    dv = prop('QVariantMap', 'dv', chg)
    prev = prop('QVariantMap', 'prev', chg)
    rows = prop('QVariantList', 'list', chg)
    past = prop('QVariantList', 'hl', chg)
    files = prop('QVariantList', 'files', chg)
    perms = prop('QVariantList', 'perms', chg)
    ok = prop(bool, 'ok', chg)
    err = prop(str, 'err', chg)

    @Property('QVariantMap', notify=chg)
    def limkind(s):
        return s._limkind

    @Property('QVariantList', notify=chg)
    def limits(s):
        now = time.time()
        out = []
        for k, v in s._lims.items():
            n, t = limnames[k]
            row = dict(id=k, name=n, tint=t, at=v.get('at', 0.0))
            for w in ('five', 'week'):
                x = v.get(w)
                if x:
                    row[w] = dict(p=0.0 if x['r'] and x['r'] < now else x['p'], r=x['r'])
            if 'five' in row or 'week' in row:
                out.append(row)
        return sorted(out, key=lambda x: x['id'])

    @Slot(str, object)
    def limit(s, agent, rl):
        if agent not in limnames or not isinstance(rl, dict) or not s.cfg.value('aglimits'):
            return
        now = time.time()
        base = epoch(rl.get('_at')) or now
        if agent == 'claude':
            five, week = window(rl.get('five_hour'), now), window(rl.get('seven_day'), now)
        else:
            five = week = None
            for k in ('primary', 'secondary'):
                v = rl.get(k)
                w = window(v, base)
                if w is None:
                    continue
                mins = v.get('window_minutes') if isinstance(v.get('window_minutes'), (int, float)) else (300 if k == 'primary' else 10080)
                if mins <= 720:
                    five = w
                else:
                    week = w
        if five is None and week is None:
            return
        cur = dict(s._lims.get(agent) or {})
        if five:
            cur['five'] = five
        if week:
            cur['week'] = week
        cur['at'] = now
        s._lims[agent] = cur
        for w, label in (('five', '5-hour'), ('week', 'weekly')):
            x = cur.get(w)
            if not x or not x['r'] or x['r'] < now:
                continue
            hit = [lv for lv in levels if x['p'] >= lv]
            if not hit:
                continue
            bucket = int(round((x['r'] or 0) / 600))
            new = [lv for lv in hit if (agent, w, bucket, lv) not in s._fired]
            for lv in hit:
                s._fired.add((agent, w, bucket, lv))
            if new and s.cfg.value('aglimalert'):
                lv = max(new)
                n = limnames[agent][0]
                left = s.until(x['r'])
                if lv >= 100:
                    s.note.emit('limit', f'{n} hit its {label} limit', ('Back in ' + left) if left else 'Wait for the reset', '#ff453a')
                else:
                    s.note.emit('limit', f'{n} used {lv}% of its {label} limit', ('Resets in ' + left) if left else '', '#ff453a' if lv >= 90 else '#ff9f0a' if lv >= 75 else '#0a84ff')
        s._fired = {f for f in s._fired if f[2] * 600 > now - 8 * 86400}
        s.st.put('limits', dict(now=s._lims, fired=[list(f) for f in s._fired]))
        s.chg.emit()

    @staticmethod
    def until(r):
        d = int(r - time.time()) if r else 0
        if d <= 0:
            return ''
        if d < 3600:
            return f'{max(1, d // 60)} min'
        if d < 86400:
            return f'{d // 3600} h {d % 3600 // 60} min' if d % 3600 >= 60 else f'{d // 3600} h'
        return f'{d // 86400} d {d % 86400 // 3600} h'

    def codex(s):
        now = time.time()
        if any(x and x.get('r') and x['r'] < now and x.get('p') for v in s._lims.values() for x in (v.get('five'), v.get('week'))):
            for v in s._lims.values():
                for w in ('five', 'week'):
                    x = v.get(w)
                    if x and x.get('r') and x['r'] < now:
                        x['p'] = 0.0
            s.chg.emit()
        if not s.cfg.value('aglimits') or not s.cfg.value('agon'):
            return

        def go():
            p, t = codexlatest()
            if not p or (p, t) == s._cx:
                return
            s._cx = (p, t)
            rl = codexlimits(p)
            if rl:
                s.limgot.emit('codex', rl)
        s.pool.submit(go)

    @Slot()
    def forgetlimits(s):
        s._lims = {}
        s.st.put('limits', dict(now={}, fired=[list(f) for f in s._fired]))
        s.chg.emit()

    @Property(bool, notify=chg)
    def working(s):
        return s._busy

    @Property('QVariantMap', notify=chg)
    def icons(s):
        return s._icons

    @Property('QVariantList', notify=chg)
    def agents(s):
        return s._kinds

    @Property('QVariantMap', notify=chg)
    def ask(s):
        return s._perms[0] if s._perms else {}

    def start(s):
        later(s.relay.sync, None, 'relay')
        s.listen()
        s.recheck()
        s.show()
        s.lt.start()
        QTimer.singleShot(4000, s.codex)
        threading.Thread(target=s.fetchicons, daemon=True, name='agenticons').start()

    def fetchicons(s):
        d = os.path.join(s.relay.data, 'agents', 'icons')
        os.makedirs(d, exist_ok=True)
        got = {}
        for k in kinds.every:
            p = os.path.join(d, k.id + '.png')
            fresh = os.path.exists(p) and time.time() - os.path.getmtime(p) < 14 * 86400
            if not fresh and k.site:
                for u in (f'https://www.google.com/s2/favicons?domain={k.site}&sz=128', f'https://icons.duckduckgo.com/ip3/{k.site}.ico'):
                    try:
                        rq = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0 DeskHalo'})
                        with urllib.request.urlopen(rq, timeout=10) as r:
                            b = r.read(400000)
                        img = QImage.fromData(b)
                        if img.isNull() or max(img.width(), img.height()) < 32:
                            continue
                        img.save(p + '.tmp.png', 'PNG')
                        os.replace(p + '.tmp.png', p)
                        fresh = True
                        break
                    except Exception as e:
                        log.debug('icon %s from %s: %s', k.id, u, e)
            if os.path.exists(p):
                got[k.ini] = QUrl.fromLocalFile(p).toString() + f'?v={int(os.path.getmtime(p))}'
        s.got.emit('icons', got)

    def listen(s):
        if s.srv is not None or not s.cfg.value('agon'):
            return
        n = pipe()
        QLocalServer.removeServer(n)
        v = QLocalServer(s)
        v.setSocketOptions(QLocalServer.UserAccessOption)
        v.setMaxPendingConnections(64)
        if not v.listen(n):
            s._err = 'Could not listen for agents: ' + v.errorString()
            log.warning(s._err)
            s._ok = False
            return
        v.newConnection.connect(s.accept)
        s.srv = v
        s._ok, s._err = True, ''
        log.info('listening for agents on %s', n)

    def stop(s):
        for k in list(s.waits):
            s.release(k, '')
        if s.srv is not None:
            s.srv.close()
            s.srv.deleteLater()
            s.srv = None
        s._ok = False
        s.lt.stop()
        s.save()
        s.pool.shutdown(wait=False, cancel_futures=True)

    @Slot(bool)
    def power(s, on):
        if on:
            s.listen()
        else:
            for k in list(s.waits):
                s.release(k, '')
            if s.srv is not None:
                s.srv.close()
                s.srv.deleteLater()
                s.srv = None
            s._ok = False
        s.show()

    def accept(s):
        while s.srv is not None and s.srv.hasPendingConnections():
            c = s.srv.nextPendingConnection()
            c.setProperty('buf', b'')
            c.readyRead.connect(lambda c=c: s.read(c))
            c.disconnected.connect(lambda c=c: s.lost(c))
            c.disconnected.connect(c.deleteLater)
            QTimer.singleShot(125000, c, c.abort)

    def read(s, c):
        b = bytes(c.property('buf') or b'') + bytes(c.readAll())
        if len(b) > 3_000_000:
            c.abort()
            return
        while b'\n' in b:
            line, b = b.split(b'\n', 1)
            if line.strip():
                try:
                    m = json.loads(line.decode('utf-8', 'replace'))
                except ValueError:
                    continue
                if isinstance(m, dict):
                    s.handle(m, c)
        c.setProperty('buf', b)

    def lost(s, c):
        for k, v in list(s.waits.items()):
            if v is c:
                s.waits.pop(k, None)
                p = next((x for x in s.perm if x['id'] == k), None)
                if p:
                    s.perm.remove(p)
                    x = s.ses.get(p['key'])
                    if x and x['status'] == 'perm':
                        s.state(x, 'working', 'Answered in ' + ('the terminal' if x['agent'] != 'opencode' else 'OpenCode'))
                    s.dirty = True
        s.later()

    def release(s, k, word):
        c = s.waits.pop(k, None)
        if c is None:
            return
        try:
            if word and c.state() == QLocalSocket.ConnectedState:
                c.write((word + '\n').encode())
                c.flush()
            c.disconnectFromServer()
        except RuntimeError:
            pass

    def later(s):
        if not s.lazy.isActive():
            s.lazy.start()

    def key(s, m):
        a = m.get('island_agent') or 'claude'
        return a + ':' + (str(m.get('session_id') or '') or str(m.get('cwd') or 'unknown'))

    def fresh(s, m, k):
        a = m.get('island_agent') or 'claude'
        kd = kinds.by.get(a) or kinds.kind()
        now = time.time()
        cwd = str(m.get('cwd') or '')
        return dict(key=k, agent=a, sid=str(m.get('session_id') or ''), name=kd.name or a, tint=kd.tint, ini=kd.ini, cwd=cwd,
                    project=os.path.basename(cwd.rstrip('\\/')) or cwd or 'Unknown project', task='', status='idle', act='Session started', tool='',
                    start=now, last=now, end=0.0, turn=0.0, pid=0, ptime=0.0, anc=[], console=int(m.get('island_console') or 0),
                    term=m.get('island_term') or {}, log=[], fs=[], summary='', err='', sub=0, decide=kd.decide, always=kd.always, manual=kd.manual,
                    model=str(m.get('model') or ''), tx=str(m.get('transcript_path') or ''))

    def handle(s, m, c):
        a = m.get('island_agent') or 'claude'
        w = m.get('island_wait') or ''
        if m.get('hook_event_name') == 'Limits':
            s.limit('claude', m.get('rate_limits'))
            return
        if not s.cfg.value('agon') or a in s.off:
            if w:
                c.disconnectFromServer()
            return
        k = s.key(m)
        x = s.ses.get(k)
        if x is None:
            h = next((h for h in s.hist if h['key'] == k), None)
            if h is not None and time.time() - h.get('end', 0) < 12 * 3600:
                s.hist.remove(h)
                x = dict(s.fresh(m, k), start=h.get('start', time.time()), task=h.get('task', ''), log=h.get('log', [])[-40:], fs=[])
            else:
                x = s.fresh(m, k)
            s.ses[k] = x
            pid = int(m.get('island_pid') or 0)
            if pid:
                s.pool.submit(s.walk, k, pid, a)
        if m.get('cwd') and not x['cwd']:
            x['cwd'] = str(m['cwd'])
            x['project'] = os.path.basename(x['cwd'].rstrip('\\/')) or x['cwd']
        if m.get('transcript_path'):
            x['tx'] = str(m['transcript_path'])
        if m.get('model'):
            x['model'] = str(m['model'])
        x['last'] = time.time()
        ev = m.get('hook_event_name') or ''
        tool = str(m.get('tool_name') or '')
        inp = m.get('tool_input') if isinstance(m.get('tool_input'), dict) else {}
        if ev == 'SessionStart':
            x['end'] = 0.0
            s.state(x, 'idle', 'Session started' + (f' ({m.get("source")})' if m.get('source') in ('resume', 'clear', 'compact') else ''))
        elif ev == 'UserPromptSubmit':
            was = x['status']
            p = str(m.get('prompt') or m.get('message') or '')
            if p:
                x['task'] = first(p, 200)
            x['turn'] = time.time()
            x['summary'] = ''
            x['err'] = ''
            s.state(x, 'thinking', 'Thinking')
            if was not in busy and s.cfg.value('agnstart'):
                s.note.emit('start', f'{x["name"]} started working', x['project'] + (' · ' + x['task'] if x['task'] else ''), x['tint'])
        elif ev == 'PreToolUse':
            st, t = s.label(tool, inp, x['cwd'])
            if base(tool) == 'askuserquestion':
                st, t = 'input', 'Asking you a question'
                s.input(x, t)
            s.state(x, st, t, tool)
            if w == 'ack' or (edits(tool) and s.cfg.value('agfiles')):
                s.pool.submit(s.before, k, m.get('tool_use_id') or '', diff.paths(inp, x['cwd']), id(c) if w == 'ack' else 0)
                if w == 'ack':
                    s.waits['ack' + str(id(c))] = c
                    QTimer.singleShot(2000, lambda c=c: s.release('ack' + str(id(c)), 'ok'))
        elif ev in ('PostToolUse', 'PostToolUseFailure'):
            if ev == 'PostToolUseFailure':
                e = first(str(m.get('error') or m.get('message') or 'failed'), 120)
                s.log(x, 'error', f'{tool or "Tool"} failed: {e}')
            if x['status'] in busy and x['status'] not in ('input',):
                x['status'] = 'thinking'
                x['act'] = 'Thinking'
            if edits(tool) and s.cfg.value('agfiles') and ev == 'PostToolUse':
                s.pool.submit(s.after, k, m.get('tool_use_id') or '', diff.paths(inp, x['cwd']), inp, tool)
        elif ev == 'PermissionRequest':
            s.request(x, m, c, tool, inp)
        elif ev == 'Notification':
            nt = str(m.get('notification_type') or '')
            msg = first(str(m.get('message') or ''), 200)
            if nt == 'permission_prompt' or 'permission' in msg.lower():
                if not any(p['key'] == k for p in s.perm):
                    s.state(x, 'perm', msg or 'Waiting for permission')
                    if x['manual'] or not x['decide']:
                        s.manual(x, msg)
            elif nt in ('idle_prompt', 'elicitation_dialog') or 'waiting for your input' in msg.lower():
                s.state(x, 'input', msg or 'Waiting for your input')
                s.input(x, msg)
            elif msg:
                s.log(x, 'note', msg)
        elif ev == 'Stop':
            if x['status'] == 'perm' and any(p['key'] == k for p in s.perm):
                pass
            else:
                dur = span(x['turn'], time.time()) if x['turn'] else ''
                s.state(x, 'done', 'Finished' + (f' in {dur}' if dur else ''))
                txt = str(m.get('last_assistant_message') or '')
                if txt:
                    x['summary'] = first(txt, 400)
                    s.done(x)
                elif x['tx']:
                    s.pool.submit(s.tail, k, x['tx'])
                else:
                    s.done(x)
        elif ev == 'StopFailure':
            e = first(str(m.get('error') or m.get('message') or m.get('reason') or 'The agent stopped with an error'), 200)
            x['err'] = e
            s.state(x, 'failed', e)
            if s.cfg.value('agnerr'):
                s.note.emit('error', f'{x["name"]} hit an error', x['project'] + ' · ' + e, '#ff453a')
        elif ev == 'SubagentStart':
            x['sub'] += 1
            s.log(x, 'sub', 'Started a subagent')
        elif ev == 'SubagentStop':
            x['sub'] = max(0, x['sub'] - 1)
            s.log(x, 'sub', 'A subagent finished')
        elif ev == 'SessionEnd':
            s.finish(x, 'Session ended' + (f' ({m.get("reason")})' if m.get('reason') and m.get('reason') != 'other' else ''))
        elif ev == 'Interrupt':
            s.state(x, 'idle', 'Interrupted')
        s.later()

    def label(s, tool, inp, cwd):
        b = base(tool)
        c = cmdof(inp)
        ps = diff.paths(inp, cwd)
        nm = os.path.basename(ps[0]) if ps else ''
        if b == 'todowrite' or 'todo' in b:
            return 'thinking', 'Updating its plan'
        if b in ('task', 'agent') or 'subagent' in b:
            return 'working', 'Running a subagent'
        if edits(tool):
            return 'editing', 'Editing ' + (nm or 'files') + (f' and {len(ps) - 1} more' if len(ps) > 1 else '')
        if c or any(r in b for r in runs):
            return 'running', 'Running ' + (first(c, 90) or tool)
        if any(r in b for r in webs):
            u = str(inp.get('url') or inp.get('query') or '')
            return 'working', ('Fetching ' if inp.get('url') else 'Searching the web for ') + first(u, 70)
        if any(r in b for r in reads):
            pat = str(inp.get('pattern') or inp.get('query') or '')
            return 'reading', ('Reading ' + nm) if nm else ('Searching for ' + first(pat, 60)) if pat else 'Reading files'
        if b.startswith('mcp') or '__' in tool:
            return 'working', 'Using ' + tool.replace('mcp__', '').replace('__', ' · ')
        return 'working', 'Using ' + (tool or 'a tool')

    def state(s, x, st, act, tool=''):
        x['status'] = st
        x['act'] = act
        if tool:
            x['tool'] = tool
        s.log(x, st, act)

    def log(s, x, k, t):
        lg = x['log']
        if lg and lg[-1]['t'] == t and lg[-1]['k'] == k:
            lg[-1]['at'] = time.time()
            return
        lg.append(dict(at=time.time(), k=k, t=t))
        if len(lg) > 160:
            del lg[:len(lg) - 160]

    def input(s, x, msg):
        if s.cfg.value('agninput'):
            s.note.emit('input', f'{x["name"]} needs your input', x['project'] + (' · ' + msg if msg else ''), '#ff9f0a')

    def manual(s, x, msg):
        if s.cfg.value('agnperm'):
            s.note.emit('perm', f'{x["name"]} is waiting for approval', x['project'] + ' · ' + (x['manual'] or 'Approve it in the agent'), '#ffd60a')

    def done(s, x):
        if s.cfg.value('agndone'):
            s.note.emit('done', f'{x["name"]} finished', x['project'] + ' · ' + (x['summary'] or x['task'] or x['act']), '#30d158')

    def finish(s, x, why):
        s.state(x, 'ended', why)
        x['end'] = time.time()
        for p in [p for p in s.perm if p['key'] == x['key']]:
            s.perm.remove(p)
            s.release(p['id'], '')
        s.ses.pop(x['key'], None)
        s.hist.insert(0, s.slim(x))
        del s.hist[max(10, int(s.cfg.value('aghist') or 100)):]
        s.save()

    def slim(s, x):
        fs = [dict(path=c['path'], rel=c['rel'], kind=c['kind'], add=c['add'], rem=c['rem']) for c in (s.changes.get(i) for i in x['fs']) if c]
        last = x['log'][-2]['k'] if len(x['log']) > 1 else 'done'
        fin = 'failed' if x['err'] or last == 'failed' else 'done'
        return dict(key=x['key'], agent=x['agent'], name=x['name'], tint=x['tint'], ini=x['ini'], cwd=x['cwd'], project=x['project'], task=x['task'],
                    start=x['start'], end=x['end'] or time.time(), fin=fin, summary=x['summary'], err=x['err'], log=x['log'][-40:], files=fs[-60:], model=x['model'])

    def save(s):
        s.st.put('agents', dict(off=sorted(s.off), hist=s.hist[:max(10, int(s.cfg.value('aghist') or 100))]))

    def request(s, x, m, c, tool, inp):
        b = base(tool)
        cmd = cmdof(inp)
        ps = diff.paths(inp, x['cwd'])
        danger = False
        if b == 'exitplanmode':
            op, det = 'Approve the plan', str(inp.get('plan') or '')[:1800]
        elif b == 'askuserquestion':
            qs = inp.get('questions') if isinstance(inp.get('questions'), list) else []
            op, det = 'Answer a question', '\n'.join(str(q.get('question', '')) for q in qs if isinstance(q, dict))[:800]
        elif cmd:
            danger = bool(risky.search(cmd))
            op = 'Delete files' if re.search(r'\b(rm|rmdir|del|erase|remove-item)\b', cmd, re.I) else 'Install dependencies' if installs.search(cmd) else 'Run a script' if scripts.search(cmd) else 'Run a command'
            det = cmd[:1800]
        elif edits(tool):
            ex = [p for p in ps if os.path.exists(p)]
            op = 'Delete files' if 'delete' in b or 'remove' in b else 'Create a file' if ps and not ex else 'Modify files'
            det = str(inp.get('new_string') or inp.get('content') or inp.get('patch') or inp.get('input') or '')[:1200]
            danger = 'delete' in b
        elif any(r in b for r in webs) or inp.get('url'):
            op, det = 'Access an external resource', str(inp.get('url') or inp.get('query') or '')[:600]
        elif b.startswith('mcp') or tool.startswith('mcp__'):
            op, det = 'Use an MCP tool', json.dumps(inp, indent=1)[:900]
        else:
            op, det = 'Use ' + (tool or 'a tool'), json.dumps(inp, indent=1)[:900] if inp else str(m.get('permission') or '')
        ctx = []
        for sg in m.get('permission_suggestions') or []:
            if isinstance(sg, dict) and isinstance(sg.get('rules'), list):
                for r in sg['rules'][:3]:
                    if isinstance(r, dict):
                        ctx.append(f'{r.get("toolName", "")}({r.get("ruleContent", "")})' if r.get('ruleContent') else str(r.get('toolName', '')))
        if m.get('permission'):
            ctx.append(str(m['permission'])[:160])
        if m.get('title'):
            ctx.append(str(m['title'])[:160])
        pid = uuid.uuid4().hex[:12]
        can = bool(x['decide']) and (m.get('island_wait') == 'answer')
        p = dict(id=pid, key=x['key'], agent=x['agent'], name=x['name'], tint=x['tint'], ini=x['ini'], project=x['project'], cwd=x['cwd'], tool=tool, op=op,
                 det=det, files=[dict(p=q, n=os.path.basename(q)) for q in ps[:8]], ctx=', '.join(ctx[:4]), danger=danger, can=can,
                 always=can and x['always'] and bool(m.get('permission_suggestions')) and b not in ('exitplanmode', 'askuserquestion'),
                 ask=b == 'askuserquestion', at=time.time(), manual=x['manual'] or ('Answer this in the terminal' if b == 'askuserquestion' else ''))
        s.state(x, 'input' if b == 'askuserquestion' else 'perm', op + (': ' + first(det, 80) if det else ''), tool)
        if can and b != 'askuserquestion':
            s.waits[pid] = c
            s.perm.append(p)
            QTimer.singleShot(108000, lambda pid=pid: s.expire(pid))
            s.dirty = True
            if s.cfg.value('agperm'):
                s.asked.emit()
            if s.cfg.value('agnperm'):
                s.note.emit('permq', f'{x["name"]} needs permission', op, '#ffd60a')
        else:
            c.disconnectFromServer()
            if b == 'askuserquestion':
                s.input(x, first(det, 120))
            else:
                s.manual(x, op)

    def expire(s, pid):
        p = next((x for x in s.perm if x['id'] == pid), None)
        if p:
            s.perm.remove(p)
            s.release(pid, '')
            x = s.ses.get(p['key'])
            if x:
                s.log(x, 'perm', 'No answer in time, the agent asks in its own window')
            s.later()

    @Slot(str, str)
    def answer(s, pid, word):
        if word not in ('allow', 'always', 'deny', 'ask'):
            return
        p = next((x for x in s.perm if x['id'] == pid), None)
        if not p:
            return
        if word == 'always' and not p['always']:
            return
        s.perm.remove(p)
        s.release(pid, word if word != 'ask' else '')
        x = s.ses.get(p['key'])
        if x:
            t = {'allow': 'Allowed', 'always': 'Always allowed', 'deny': 'Denied', 'ask': 'Sent back to the terminal'}[word]
            s.state(x, 'working' if word in ('allow', 'always') else 'thinking' if word == 'deny' else 'perm', f'{t}: {p["op"]}')
        s.later()

    def walk(s, k, pid, agent):
        ch = proc.chain(pid)
        own = proc.owner(ch, agent)
        s.got.emit('walk', (k, [p for p, n, t in ch[1:]], own))

    def before(s, k, tid, ps, ack):
        snap = {}
        for p in ps:
            snap[p] = diff.load(p)
        s.got.emit('before', (k, tid, snap, ack))

    def after(s, k, tid, ps, inp, tool):
        s.got.emit('after0', (k, tid, ps, inp, tool))

    def compute(s, k, tid, ps, inp, tool, old):
        out = []
        for p in ps:
            b = old.get(p, 'none')
            a = diff.load(p)
            if b == 'none':
                b = None
                if isinstance(inp.get('old_string'), str) and isinstance(inp.get('new_string'), str) and a and a.get('t') is not None:
                    ad, rm = diff.count(inp['old_string'], inp['new_string'])
                    out.append(dict(p=p, kind='modified', add=ad, rem=rm, a=inp['old_string'], b=inp['new_string'], note='Only the edited part is known'))
                    continue
            if a is None and b is None:
                continue
            kind = 'created' if b is None and a is not None else 'deleted' if a is None else 'modified'
            bt = (b or {}).get('t', '') if b else ''
            at = (a or {}).get('t', '') if a else ''
            if (b or {}).get('bin') or (a or {}).get('bin') or (b or {}).get('big') or (a or {}).get('big'):
                out.append(dict(p=p, kind=kind, add=None, rem=None, a='', b='', note='Binary or very large file, no line diff'))
                continue
            if kind == 'modified' and at == bt:
                continue
            ad, rm = diff.count(bt, at)
            out.append(dict(p=p, kind=kind, add=ad, rem=rm, a=bt, b=at, note=''))
        s.got.emit('after', (k, out, tool))

    def tail(s, k, path):
        txt = ''
        try:
            with open(path, 'rb') as f:
                f.seek(0, 2)
                n = f.tell()
                f.seek(max(0, n - 262144))
                lines = f.read().decode('utf-8', 'replace').splitlines()
            for ln in reversed(lines):
                try:
                    j = json.loads(ln)
                except ValueError:
                    continue
                msg = j.get('message') if isinstance(j.get('message'), dict) else j.get('payload') if isinstance(j.get('payload'), dict) else j
                if (j.get('type') == 'assistant' or msg.get('role') == 'assistant') and msg:
                    c = msg.get('content')
                    if isinstance(c, str) and c.strip():
                        txt = c
                    elif isinstance(c, list):
                        txt = ' '.join(str(b.get('text', '')) for b in c if isinstance(b, dict) and b.get('type') in ('text', 'output_text'))
                    if txt.strip():
                        break
        except OSError:
            pass
        s.got.emit('tail', (k, txt.strip()))

    def took(s, kind, v):
        if kind == 'walk':
            k, anc, own = v
            x = s.ses.get(k)
            if x:
                x['anc'] = anc
                x['pid'], x['ptime'] = own
        elif kind == 'before':
            k, tid, snap, ack = v
            s.snaps[(k, tid or '|'.join(sorted(snap)))] = (snap, time.time())
            if len(s.snaps) > 200:
                for q in sorted(s.snaps, key=lambda q: s.snaps[q][1])[:50]:
                    s.snaps.pop(q, None)
            if ack:
                s.release('ack' + str(ack), 'ok')
        elif kind == 'after0':
            k, tid, ps, inp, tool = v
            q = (k, tid) if tid and (k, tid) in s.snaps else (k, '|'.join(sorted(ps)))
            old = s.snaps.pop(q, (None, 0))[0]
            if old is None:
                old = {}
                for qq in [q for q in s.snaps if q[0] == k]:
                    sn = s.snaps[qq][0]
                    if any(p in sn for p in ps):
                        old = s.snaps.pop(qq)[0]
                        break
            s.pool.submit(s.compute, k, tid, ps, inp, tool, old)
        elif kind == 'after':
            k, out, tool = v
            x = s.ses.get(k)
            if not x:
                return
            imps = [p.strip() for p in (s.cfg.value('agimp') or imp).split(',') if p.strip()]
            skips = [p.strip() for p in (s.cfg.value('agskip') or skip).split(',') if p.strip()]
            for o in out:
                rel = os.path.relpath(o['p'], x['cwd']) if x['cwd'] and o['p'].lower().startswith(x['cwd'].lower()) else o['p']
                rr = rel.replace('\\', '/')
                if any(fnmatch.fnmatch(rr, g) or fnmatch.fnmatch(rr, '*/' + g) for g in skips):
                    continue
                cid = uuid.uuid4().hex[:10]
                keep = s.cfg.value('agdiff') and len(o['a']) + len(o['b']) < 1_500_000
                s.changes[cid] = dict(k=cid, key=k, agent=x['agent'], name=x['name'], tint=x['tint'], ini=x['ini'], project=x['project'], path=o['p'], rel=rr,
                                      kind=o['kind'], add=o['add'], rem=o['rem'], a=o['a'] if keep else '', b=o['b'] if keep else '', at=time.time(),
                                      note=o['note'] if keep else (o['note'] or 'Diff capture is off in Settings'), tool=tool)
                x['fs'].append(cid)
                s.order.insert(0, cid)
                verb = {'created': 'Created', 'deleted': 'Deleted', 'modified': 'Edited'}[o['kind']]
                s.log(x, 'file', f'{verb} {rr}' + (f'  +{o["add"]} -{o["rem"]}' if o['add'] is not None else ''))
                nm = os.path.basename(rr)
                if s.cfg.value('agnfile') and (o['kind'] == 'deleted' or any(fnmatch.fnmatch(nm, g) or fnmatch.fnmatch(rr, g) for g in imps)):
                    s.note.emit('file', f'{x["name"]} {verb.lower()} {nm}', x['project'] + (f' · +{o["add"]} -{o["rem"]}' if o['add'] is not None else ''), '#30d158' if o['kind'] != 'deleted' else '#ff453a')
            for cid in s.order[400:]:
                s.changes.pop(cid, None)
            del s.order[400:]
            for xs in s.ses.values():
                if len(xs['fs']) > 80:
                    for cid in xs['fs'][:-80]:
                        c = s.changes.get(cid)
                        if c:
                            c['a'] = c['b'] = ''
                            c['note'] = c['note'] or 'Older diff dropped to save memory'
                    xs['fs'] = xs['fs'][-80:]
        elif kind == 'icons':
            s._icons = v
            s.chg.emit()
            return
        elif kind == 'dv':
            cid, r, h = v
            if s._dv.get('k') == cid:
                s._dv = dict(s._dv, rows=r, hunks=h, busy=False)
                s.chg.emit()
            return
        elif kind == 'tail':
            k, txt = v
            x = s.ses.get(k)
            if x:
                if txt:
                    x['summary'] = first(txt, 400)
                s.done(x)
        s.later()

    def tick(s):
        now = time.time()
        idle = max(1, int(s.cfg.value('agidle') or 10)) * 60
        for x in list(s.ses.values()):
            if x['pid'] and s.cfg.value('agauto') and not proc.alive(x['pid'], x['ptime']):
                s.finish(x, 'Agent closed')
                continue
            if x['status'] in ('working', 'thinking', 'reading', 'editing', 'running') and now - x['last'] > idle:
                s.state(x, 'idle', 'No activity for a while')
            elif not x['pid'] and now - x['last'] > 4 * 3600:
                s.finish(x, 'No activity for hours')
        for q in [q for q, v in s.snaps.items() if now - v[1] > 900]:
            s.snaps.pop(q, None)
        cut = now - 3600
        for cid in list(s.order):
            c = s.changes.get(cid)
            if c and c['at'] < cut and c['key'] not in s.ses and (c['a'] or c['b']):
                c['a'] = c['b'] = ''
                c['note'] = 'Diff forgotten an hour after the session ended'
        s.later()

    def pub(s, x):
        now = time.time()
        return dict(key=x['key'], agent=x['agent'], name=x['name'], tint=x['tint'], ini=x['ini'], cwd=x['cwd'], project=x['project'], task=x['task'],
                    status=x['status'], label=said.get(x['status'], x['status']), hue=hues.get(x['status'], '#8e8e93'), act=x['act'], busy=x['status'] in busy,
                    dur=span(x['start'], now), last=ago(x['last']), lastt=x['last'], start=x['start'], summary=x['summary'], err=x['err'], sub=x['sub'],
                    nfiles=len(x['fs']), add=sum((s.changes.get(c) or {}).get('add') or 0 for c in x['fs']), rem=sum((s.changes.get(c) or {}).get('rem') or 0 for c in x['fs']),
                    manual=x['manual'], decide=x['decide'], live=True, model=x['model'], perm=any(p['key'] == x['key'] for p in s.perm))

    def pubh(s, h):
        return dict(key=h['key'], agent=h['agent'], name=h['name'], tint=h['tint'], ini=h['ini'], cwd=h['cwd'], project=h['project'], task=h.get('task', ''),
                    status=h.get('fin', 'done'), label='Failed' if h.get('fin') == 'failed' else 'Completed', hue=hues['failed' if h.get('fin') == 'failed' else 'done'],
                    act=(h.get('log') or [{}])[-1].get('t', ''), busy=False, dur=span(h['start'], h['end']), last=ago(h['end']), lastt=h['end'], start=h['start'],
                    summary=h.get('summary', ''), err=h.get('err', ''), sub=0, nfiles=len(h.get('files', [])), add=sum(f.get('add') or 0 for f in h.get('files', [])),
                    rem=sum(f.get('rem') or 0 for f in h.get('files', [])), manual='', decide=False, live=False, model=h.get('model', ''), perm=False)

    def show(s):
        rank = dict(perm=0, input=1, running=2, editing=2, reading=3, thinking=3, working=3, failed=4, done=5, idle=6)
        xs = sorted(s.ses.values(), key=lambda x: (rank.get(x['status'], 9), -x['last']))
        s._list = [s.pub(x) for x in xs]
        s._hl = [s.pubh(h) for h in s.hist]
        b = [x for x in xs if x['status'] in busy]
        s._live = len(b)
        s._busy = bool(b) or bool(s.perm)
        t = b[0] if b else None
        s._top = dict(s.pub(t), count=len(b)) if t else {}
        s._perms = [{k: v for k, v in p.items()} for p in s.perm]
        s._files = [s.fpub(s.changes[c]) for c in s.order[:40] if c in s.changes]
        if s.sel:
            x = s.ses.get(s.sel)
            if x:
                s._cur = dict(s.pub(x), log=list(reversed(x['log'][-120:])), files=[s.fpub(s.changes[c]) for c in reversed(x['fs']) if c in s.changes],
                              perms=[p for p in s._perms if p['key'] == x['key']])
            else:
                h = next((h for h in s.hist if h['key'] == s.sel), None)
                s._cur = dict(s.pubh(h), log=list(reversed(h.get('log', []))), files=[dict(k='', path=f['path'], rel=f['rel'], kind=f['kind'], add=f.get('add'), rem=f.get('rem'), ago='', note='Diff not kept after the session ended', has=False) for f in reversed(h.get('files', []))], perms=[]) if h else {}
        else:
            s._cur = {}
        has = bool(s.ses) and s.cfg.value('agon')
        if has and not s.tm.isActive():
            s.tm.start()
        elif not has and s.tm.isActive():
            s.tm.stop()
        s.dirty = False
        s.chg.emit()

    def fpub(s, c):
        return dict(k=c['k'], key=c['key'], agent=c['agent'], name=c['name'], tint=c['tint'], ini=c['ini'], project=c['project'], path=c['path'], rel=c['rel'],
                    kind=c['kind'], add=c['add'], rem=c['rem'], ago=ago(c['at']), note=c['note'], has=bool(c['a'] or c['b']))

    @Slot(str)
    def pick(s, k):
        s.sel = k
        s.show()

    @Slot(str, str)
    def focus(s, k, f):
        s.open_.emit(k, f)

    @Slot(str)
    def diff(s, cid):
        c = s.changes.get(cid)
        if not c:
            s._dv = {}
            s.chg.emit()
            return
        s._dv = dict(k=cid, path=c['path'], rel=c['rel'], kind=c['kind'], add=c['add'], rem=c['rem'], note=c['note'], rows=[], hunks=[], busy=True, name=c['name'], project=c['project'])
        s.chg.emit()
        if not (c['a'] or c['b']):
            s._dv['busy'] = False
            return

        def go():
            r, h = diff.rows(c['a'], c['b'], c['rel'])
            s.got.emit('dv', (cid, r, h))
        s.pool.submit(go)

    @Slot()
    def undiff(s):
        s._dv = {}
        s.chg.emit()

    @Slot(str, result=bool)
    def copydiff(s, cid):
        c = s.changes.get(cid)
        if not c or not (c['a'] or c['b']):
            return False
        QGuiApplication.clipboard().setText(diff.unified(c['a'], c['b'], c['rel']))
        return True

    @Slot(str, int, result=bool)
    def code(s, path, line):
        if not path:
            return False
        if not os.path.exists(path):
            return proc.edit(os.path.dirname(path)) if os.path.isdir(os.path.dirname(path)) else False
        return proc.edit(path, line)

    @Slot(str, result=str)
    def term(s, k):
        x = s.ses.get(k)
        if not x:
            return 'This session has ended'
        if proc.focus(x['anc'], x['console'], x['cwd']):
            return ''
        if x['cwd'] and os.path.isdir(x['cwd']) and proc.edit(x['cwd']):
            return 'Could not find its window, opened the project in VS Code instead'
        return 'Could not find the window this session runs in'

    @Slot(str)
    def folder(s, k):
        x = s.ses.get(k) or next((h for h in s.hist if h['key'] == k), None)
        if x and x['cwd'] and os.path.isdir(x['cwd']):
            QDesktopServices.openUrl(QUrl.fromLocalFile(x['cwd']))

    @Slot(str)
    def copy(s, k):
        x = s.ses.get(k)
        p = s.pub(x) if x else next((s.pubh(h) for h in s.hist if h['key'] == k), None)
        if not p:
            return
        fs = [s.changes[c] for c in x['fs'] if c in s.changes] if x else next((h.get('files', []) for h in s.hist if h['key'] == k), [])
        lines = [f'{p["name"]} session', f'Project: {p["project"]}', f'Folder: {p["cwd"]}', f'Status: {p["label"]}', f'Duration: {p["dur"]}']
        if p['task']:
            lines.append(f'Task: {p["task"]}')
        if p['summary']:
            lines.append(f'Result: {p["summary"]}')
        if p['err']:
            lines.append(f'Error: {p["err"]}')
        if p['model']:
            lines.append(f'Model: {p["model"]}')
        if fs:
            lines.append('Files:')
            lines += [f'  {f.get("kind", "")} {f.get("rel", "")}' + (f'  +{f.get("add")} -{f.get("rem")}' if f.get('add') is not None else '') for f in fs[-60:]]
        lines.append('Session: ' + k.split(':', 1)[-1])
        QGuiApplication.clipboard().setText('\n'.join(lines))

    @Slot(str)
    def forget(s, k):
        s.hist = [h for h in s.hist if h['key'] != k]
        if s.sel == k:
            s.sel = ''
        s.save()
        s.show()

    @Slot()
    def wipe(s):
        s.hist = []
        s.save()
        s.show()

    @Slot(str)
    def dismiss(s, k):
        x = s.ses.get(k)
        if x and x['status'] not in busy:
            s.finish(x, 'Dismissed')
            s.show()

    @Slot()
    def recheck(s):
        s.round = getattr(s, 'round', 0) + 1
        n = s.round

        def done(r):
            if r and n == s.round:
                s._kinds, s._limkind = r
                s.chg.emit()
        later(s.look, done, 'agentscheck')

    def look(s):
        """Which agents are installed and connected. Asks the disk for many files."""
        out = []
        for k in kinds.every:
            try:
                ln = k.linked()
            except Exception:
                ln = False
            out.append(dict(id=k.id, name=k.name, tint=k.tint, ini=k.ini, present=k.present(), linked=ln, decide=k.decide, always=k.always, manual=k.manual,
                            note=k.note, on=k.id not in s.off, files='\n'.join(k.files()), shared=isinstance(k, kinds.desktop), lim=False))
        k = kinds.lim
        try:
            ln = k.linked()
        except Exception:
            ln = False
        lim = dict(id=k.id, name=k.name, tint=k.tint, ini=k.ini, present=k.present(), linked=ln, decide=False, always=False, manual='', note=k.note,
                          on=True, files='\n'.join(k.files()), shared=False, lim=True)
        return out, lim

    @Slot(str, bool)
    def enable(s, i, on):
        if on:
            s.off.discard(i)
        else:
            s.off.add(i)
        s.save()
        s.recheck()

    @Slot(str, bool)
    def preview(s, i, on):
        k = kinds.by.get(i)
        if not k or isinstance(k, kinds.desktop):
            return
        try:
            ch, fp = kinds.plan(k, s.relay, on)
            s._prev = dict(id=i, on=on, name=k.name, fp=fp, diff='\n'.join(c['diff'] for c in ch)[:60000], files=[c['p'] for c in ch], err='',
                           note=k.note if on else '', empty=not ch)
        except Exception as e:
            s._prev = dict(id=i, on=on, name=k.name, fp='', diff='', files=[], err=str(e), note='', empty=False)
        s.chg.emit()

    @Slot(result=str)
    def commit(s):
        p = s._prev
        k = kinds.by.get(p.get('id', ''))
        if not k or not p.get('fp'):
            return 'Nothing to apply'
        try:
            s.relay.sync()
            baks = kinds.apply(k, s.relay, p['on'], p['fp'])
        except Exception as e:
            s._prev = dict(p, err=str(e))
            s.chg.emit()
            return str(e)
        s._prev = {}
        s.recheck()
        return ('Connected. ' + k.note if p['on'] else 'Disconnected.') + (' Backup saved next to the file.' if baks else '')

    @Slot()
    def unprev(s):
        s._prev = {}
        s.chg.emit()
