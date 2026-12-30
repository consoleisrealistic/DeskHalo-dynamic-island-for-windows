"""Collects every text DeskHalo shows and keeps the language packs complete.

  python tools/langs.py scan            write pack/lang/keys.json
  python tools/langs.py check           report gaps and broken translations, exit 1 on any
  python tools/langs.py pack            build island/assets/lang/*.json.gz from pack/lang/*.json
"""
import ast
import gzip
import glob
import json
import os
import re
import sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(root, 'pack', 'lang')
out = os.path.join(root, 'island', 'assets', 'lang')
brands = ('DeskHalo', 'Spotify', 'GitHub', 'Gmail', 'Outlook', 'Codex', 'Gemini', 'Claude Code', 'Windows', 'Google', 'YouTube', 'Chrome', 'VS Code')
marks = {'DeskHalo': 'DH7', 'Gemini': 'GM8', 'GitHub': 'GH3', 'Spotify': 'SP4', 'Gmail': 'GL5', 'Outlook': 'OK6', 'Claude Code': 'CD9', 'Codex': 'CX2', 'OpenCode': 'ON4', 'Cloudflare': 'CF3', 'Google': 'GG2', 'Zoom': 'ZM6'}
keep = {'DeskHalo', 'DESKHALO', 'Spotify', 'GitHub', 'Gmail', 'Outlook', 'Codex', 'Gemini', 'Claude Code', 'YouTube', 'WhatsApp', 'Ctrl', 'Shift', 'Alt', 'CPU', 'GPU', 'RAM', 'Up', 'PDF', 'HTML', 'FPS'}
qlit = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
word = re.compile(r'^(AI|CPU|GPU|SSD|RAM|NVIDIA|OCR|USB|PC|PDF) (?!and Mic)[A-Za-z]|^[−+]?\d+ (min|hours?|days|year|h)$|^\s*[·•–(+×✓]*\s*[A-Z][a-z]+|^[A-Z]{4,}[A-Z &0-9·]*$|[a-z]{2,} [a-z(]|^\s+[a-z]{2,}')
junk = re.compile(r'\x1f|=json|=show:|=open:|^(https?:|qrc|image:|file:|#|M-?\d)|Segoe|DejaVu|Consolas|Cascadia|[MLHVCAZ]-?\d+(\.\d+)?[ .]\d|yyyy|MMM|HH:mm|h:mm|hh:mm|ddd|<|\\u|\.(exe|dll|json|py|txt|png|ps1|wav)\b|^[a-z0-9_./:-]+$|::|__')


names = re.compile(r'^(EIGHTELEV|FIVETENA|FIVETWEL|ITSNAB|MQUART|NINESEV|OCLOCKD|THREEFOU|TOONET|TWENTYL|New York\||Hetzner|Linode|OVH|Vultr|Leaseweb|Clouvider|Chennai|Mumbai|Royal|Manchester|Real Madrid|Barcelona|Arsenal|Asha|Riya|Priya|Rahul|Aya Sol|Bahnschrift|Gabriola|Georgia|Cascadia|Segoe|Bitcoin|Ethereum|Apple|Tesla|Antigravity|Amp|OpenCode|OpenAI|Obsidian$|Notion|Figma|Discord$|Slack|Telegram|Signal$|Firefox|Opera|Brave|Vivaldi|Arc$|Chrome $|Google Chrome|Google Meet|Microsoft Edge|Excel|PowerPoint|Word$|PyCharm|Valorant|Cloudflare$|Bash|Bearer|Cookie|Cu$|Co$|Cx|Dev$|Am$|Rp$|Hi$|English$|Hindi$|Spanish$|Japanese$|Claude$|Claude Desktop|NIFTY|SENSEX|Sensex|USDINR|AAPL|GEMINI|GITHUB|SMTWTFS|User-Agent|Content-Type|Cache-Control|Authorization|WebP|WEBP|Night Drive|Midnight|Neon Harbor|Goa trip|Mom |Call (mom|with)|Book dentist|Dentist|Sprint review|India$|Australia$|Courier New|Galaxy Watch|Xbox Wireless|MX Master|call mom|Caps Lock|Num Lock|Pomodoro|Markdown|Bluetooth$|Wi-Fi$|Visual Studio|Steam)')


def shown(x):
    return not names.search(x) and not re.search(r'^[A-Z]?[a-z]+[A-Z]|\.qml$|^Ctrl', x.strip().replace('DeskHalo', '').replace('GitHub', '').replace('OpenAI', '').replace('YouTube', '')) and bool(word.search(x)) and not junk.search(x) and x.strip() not in keep and len(x) < 420


# Whole texts that only stand in tables the scan does not read.
more = ('{n} has a birthday today', "{n}'s birthday is tomorrow", "{n}'s birthday is in {d} days", 'Birthday', '1 day', 'missed call', 'missed calls', 'notification', 'notifications', 'reminder', 'reminders', 'meeting started', 'meetings started', 'download finished', 'downloads finished',
        'agent update', 'agent updates', 'flight update', 'flight updates', 'Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha',
        'Open', 'Search the web', 'Open the page', 'Open in Settings', 'Play', 'Music', 'Volume', 'Sound', 'Brightness', 'Timer', 'Stopwatch', 'Focus', 'Reminder', 'Add a task', 'Write a note', 'Place', 'Side by side', 'Close',
        'Minimize', 'Switch to', 'Show the desktop', 'Night light', 'Keep awake', 'Stop the music later', 'Lock the PC', 'Screenshot', 'Copy text from screen', 'Water', 'Power', 'Fullscreen lyrics', 'Mini player',
        'App notifications', 'Edge light', 'Pause', 'Sleep', 'Start', 'Drift', 'One line', 'Glow', 'Vinyl', 'Cover',
        # Real texts that look like file names, shortcuts or names to the scan.
        'AI & Code', 'WhatsApp number', 'OBS recording',
        'PIN pairing', 'APP SWITCHES', 'WebP is small and sharp, works in browsers and most apps',
        'A .zip, a folder, an install.inf, or single .cur, .ani or .png files', 'API key', 'Ctrl + Alt + A opens it from anywhere',
        'COPY TEXT (OCR)', 'Browse for an .exe…', 'UI sounds',
        'Ctrl + Win + Alt with an arrow key puts the window in front on a part of the screen', 'Pomodoro', 'Pomodoro, timer, stopwatch, reminders and water',
        'AudioTag key', 'AudD token', 'Ctrl + Alt + G switches it by hand. Ctrl + Alt + Space brings DeskHalo back when hidden',
        'FPS counter', 'Add .exe', '2. Client ID', 'Midnight')


def qml():
    got = set(more)
    for f in sorted(glob.glob(os.path.join(root, 'island', 'qml', '*.qml'))):
        t = open(f, encoding='utf-8').read()
        name = os.path.basename(f)
        t = re.sub(r'(?m)^\s*//.*$', '', t)
        for m in re.finditer(r'Ui\.tr\("((?:[^"\\\n]|\\.)*)"', t):
            got.add(json.loads('"' + m.group(1) + '"'))
        if name in ('IslandThemes.qml', 'Ico.qml', 'Inbox.qml', 'Pages.qml'):
            continue
        for x in qlit.findall(t):
            try:
                x = json.loads('"' + x + '"')
            except ValueError:
                continue
            if shown(x):
                got.add(x)
    return got


def py():
    got = set()
    skip = ('cart.py', 'win.py', 'probe.py', 'hook.py', 'lang.py', 'fps.py', 'base.py')
    for f in sorted(glob.glob(os.path.join(root, 'island', '**', '*.py'), recursive=True)):
        if os.path.basename(f) in skip or os.sep + 'mail' + os.sep in f:
            continue
        tree = ast.parse(open(f, encoding='utf-8').read())
        no = set()
        for n in ast.walk(tree):
            if isinstance(n, ast.Call):
                fn = ast.unparse(n.func)
                if fn.startswith(('log.', 're.', 'os.', 'os.environ', 'logging')) or fn.endswith(('.startswith', '.endswith', '.setTitle', '.getenv', '.Popen', '.run', '.ps')):
                    no.update(id(x) for x in ast.walk(n) if x is not n)
            elif isinstance(n, ast.Assign) and any(ast.unparse(t) in ('langs', 'names', 'apps', 'cats', 'kinds', 'countries', 'cities', 'words', 'defs', 'known', 'mods', 'how', 'pages', 'agent') for t in n.targets):
                no.update(id(x) for x in ast.walk(n.value))
            elif isinstance(n, (ast.FunctionDef, ast.ClassDef, ast.Module)):
                # Notes for whoever reads the code, sample data for screenshots, and instructions for the model.
                if getattr(n, 'name', '') in ('shots', 'store', 'order'):
                    no.update(id(x) for x in ast.walk(n))
                elif n.body and isinstance(n.body[0], ast.Expr) and isinstance(n.body[0].value, ast.Constant):
                    no.add(id(n.body[0].value))
            elif isinstance(n, ast.Dict):
                no.update(id(k) for k in n.keys)
            elif isinstance(n, ast.Compare):
                no.update(id(x) for x in ast.walk(n))
        for n in ast.walk(tree):
            if id(n) in no:
                continue
            if isinstance(n, ast.JoinedStr):
                no.update(id(x) for x in ast.walk(n))
                t = ''.join(v.value if isinstance(v, ast.Constant) else '{n}' for v in n.values)
                if 1 <= t.count('{n}') <= 2 and re.fullmatch(r"(\{n\} [a-z][a-z' ]+(\{n\}[a-z' ]*)?|[A-Z][A-Za-z' ]+ \{n\}[a-z'% ]*)", t) and shown(t.replace('{n}', '1 a')):
                    got.add(t)
            elif isinstance(n, ast.Constant) and isinstance(n.value, str) and re.match(r'^[A-Z][a-z]+', n.value) and '\n' not in n.value and shown(n.value) and len(n.value) < 220:
                if ' ' in n.value or len(n.value) < 14:
                    got.add(n.value)
    return got


def table(f):
    if f == 'core.txt':
        one, two = table('core1'), table('core2.txt')
        out = {}
        for c in one:
            d = {**two[c], **one[c]}
            up = (lambda x: x) if c in ('ka', 'en') else str.upper
            low = (lambda x: x) if c in ('de', 'ka') else (lambda x: x[:1].lower() + x[1:])
            for k in ('Upcoming', 'Paused', 'Display', 'History', 'Upload', 'Done', 'System', 'Start', 'Notes', 'Controls', 'Live'):
                d[k.upper()] = up(d[k])
            d.update({'just now': low(d['Just now']), ' upcoming': ' ' + low(d['Upcoming']), '  paused': '  ' + low(d['Paused']), 'Overdue · ': d['Overdue'] + ' · ', 'Tomorrow ': d['Tomorrow'] + ' ',
                      'Running ': d['Running'] + ': ', 'Custom…': d['Custom'] + '…', 'Today': low(d[' today'].strip())[:1].upper() + d[' today'].strip()[1:] if c != 'ka' else d[' today'].strip(), 'APPS · ': 'APPS · '})
            out[c] = d
        return out
    f = 'core.txt' if f == 'core1' else f
    rows = [x.split('|') for x in open(os.path.join(src, f), encoding='utf-8').read().split('\n') if x.strip()]
    return {r[0]: dict(zip(rows[0][1:], r[1:])) for r in rows}


def keys():
    return json.load(open(os.path.join(src, 'keys.json'), encoding='utf-8'))


def edges(x):
    """A text's own leading and trailing blanks and separators, which must survive translation."""
    m = re.match(r'^([\s·,.:(+]*)(.*?)([\s·:(]*)$', x, re.S)
    return m.groups()


def wrong(k, v):
    if not isinstance(v, str) or not v.strip():
        return 'empty'
    if edges(k)[0].strip(' ') == '' and (k[0] == ' ') != (v[0] == ' '):
        return 'leading space'
    if (k[-1] == ' ') != (v[-1] == ' '):
        return 'trailing space'
    if k.count('{n}') != v.count('{n}'):
        return 'number slot'
    if any(b in k and b not in v for b in marks):
        return 'brand'
    if '\n' in v.strip() or 'DH7' in v:
        return 'junk'
    if len(v) > 60 and len(v) > 3.2 * len(k):
        return 'too long'
    return ''


def main(what):
    if what == 'scan':
        os.makedirs(src, exist_ok=True)
        k = sorted(qml() | py())
        json.dump(k, open(os.path.join(src, 'keys.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
        print(len(k), 'texts,', sum(map(len, k)), 'characters')
        return 0
    sys.path.insert(0, root)
    from island.lang import by
    core = table('core.txt')
    p = os.path.join(src, 'fix.json')
    fix = json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}
    bad = 0
    for c in by:
        if c == 'en':
            continue
        p = os.path.join(src, c + '.json')
        d = json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}
        ks = keys()
        mine = dict(fix.get(c, {}))
        for a, b in mine.pop('~', []):
            d = {k: v.replace(a, b) for k, v in d.items()}
        d = {**d, **core[c], **mine}
        for k in ('Notch', 'Pill', 'Space', 'Mochi', 'Ping', 'PING', 'px', 'Mbps', 'VRAM', 'Cc / Bcc', 'Cc: ', 'Bcc: ', ' ms', ' ml', ' px', ' km/h', ' mph', ' Mbps'):
            d[k] = mine.get(k, k)
        for k in ('CPU TEMP', 'GPU TEMP', 'SSD TEMP'):
            d[k] = mine.get(k, k[:3] + ' °C')
        for k in ('Memory', 'MEMORY'):
            d[k] = mine.get(k, 'RAM')
        gaps = [k for k in ks if k not in d]
        broke = [(k, wrong(k, d[k])) for k in ks if k in d and k not in core[c] and k not in mine and wrong(k, d[k])]
        if what == 'check':
            if gaps or broke:
                bad += 1
                print(c, len(gaps), 'missing', len(broke), 'broken', broke[:3], gaps[:3])
        elif what == 'pack':
            os.makedirs(out, exist_ok=True)
            drop = {k for k, _ in broke}
            good = {k: d[k] for k in ks if k in d and k not in drop and d[k] != k}
            with open(os.path.join(out, c + '.json.gz'), 'wb') as f:
                f.write(gzip.compress(json.dumps(good, ensure_ascii=False, separators=(',', ':')).encode(), 9, mtime=0))
    if what == 'check':
        print('all languages complete' if not bad else f'{bad} languages need work')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else 'check'))
