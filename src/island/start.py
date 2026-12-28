"""What the Start menu holds: the apps a person uses, told apart from the tools, manuals and uninstallers that came along."""
import ctypes
import logging
import os
import re
import struct
import sys

from PySide6.QtGui import QImage

from . import usage

log = logging.getLogger('island.start')
on = sys.platform == 'win32'
store = 'shell:AppsFolder\\'

# Never an app: how to remove one, and what there is to read about it.
junk = re.compile(r'uninstall|\b(un)?inst(all)?er log|read ?me|release notes|what.?s new|changelog|\blicen[cs]e|documentation|\bdocs\b|\bmanuals?\b|\bhelp\b|user.?s? guide|\bfaq\b|\btutorials?\b'
                  r'|\bweb ?site\b|\bhome ?page\b|on the web|^visit |report a (bug|problem)|\bsamples?\b', re.I)
# Real programs that people do not look for: they stay out of the page, and searching by name still finds them.
tool = re.compile(r'command prompt|native tools|cross tools|developer powershell|\bgit (cmd|gui|bash)\b|^idle \(|^python \d|^python \(|\bodbc\b|\bsafe mode\b|telemetry|language preferences|(database|spreadsheet) compare'
                  r'|recording manager|upload center|\bdiagnos|troubleshoot|crash report|error report|\bdebug|^about |^configure |configuration$|\bupdater?\b|check for updates|^repair |^reset |\bsetup$|\binstaller$|\(administrator\)'
                  r'|^install |additional tools|^deskhalo$|^island$', re.I)
corners = {'administrative tools', 'windows administrative tools', 'windows tools', 'system tools', 'windows system', 'accessories', 'windows accessories', 'accessibility', 'windows accessibility',
           'windows ease of access', 'ease of access', 'windows powershell', 'maintenance', 'startup', 'autostart', 'windows kits'}
# Parts of Windows that people do open.
known = {'explorer.exe', 'notepad.exe', 'mspaint.exe', 'snippingtool.exe', 'calc.exe', 'wt.exe', 'wmplayer.exe', 'wordpad.exe'}
readable = ('.chm', '.txt', '.pdf', '.htm', '.html', '.mht', '.rtf', '.doc', '.docx', '.md', '.ini', '.log', '.xml', '.hlp')
# Programs that only start another one. A window of theirs says nothing about which entry it came from.
hosts = {'chrome_proxy.exe', 'msedge_proxy.exe', 'brave_proxy.exe', 'cmd.exe', 'powershell.exe', 'pwsh.exe', 'python.exe', 'pythonw.exe', 'javaw.exe', 'java.exe', 'update.exe', 'rundll32.exe', 'msiexec.exe',
         'mmc.exe', 'wscript.exe', 'cscript.exe', 'hh.exe', 'control.exe'}
storetools = ('microsoft.gethelp_', 'microsoft.getstarted_', 'microsoft.windowsfeedbackhub_', 'microsoft.sechealthui_', 'microsoftcorporationii.quickassist_', 'microsoft.mixedreality.portal_', 'microsoft.startexperiencesapp_',
              'microsoft.xboxgamingoverlay_', 'microsoft.xboxspeechtotextoverlay_', 'microsoft.windowsappruntime', 'microsoft.desktopappinstaller_', 'microsoft.win32webviewhost', 'microsoft.microsoftedgedevtoolsclient')
ai = re.compile(r'chatgpt|\bclaude|antigravity|gemini|copilot|perplexity|ollama|lm studio|windsurf|\bcodex|\bkiro\b|\btrae\b|\bcursor\b|deepseek|\bgrok\b|jan$', re.I)
kinds = {'dev': 'code', 'web': 'web', 'chat': 'chat', 'play': 'media', 'make': 'media', 'game': 'games'}


def link(p):
    """The program a shortcut starts, and what it is started with."""
    try:
        with open(p, 'rb') as f:
            b = f.read(262144)
        if len(b) < 0x4c or b[:4] != b'L\0\0\0':
            return '', ''
        fl, o, to = struct.unpack_from('<I', b, 0x14)[0], 0x4c, ''
        ansi = 'mbcs' if on else 'latin-1'
        if fl & 1:
            o += 2 + struct.unpack_from('<H', b, o)[0]
        if fl & 2:
            size, hs, lf = struct.unpack_from('<III', b, o)
            if lf & 1:
                u = struct.unpack_from('<I', b, o + 28)[0] if hs >= 0x24 else 0
                if u:
                    i = o + u
                    while i + 1 < len(b) and b[i:i + 2] != b'\0\0':
                        i += 2
                    to = b[o + u:i].decode('utf-16-le', 'ignore')
                else:
                    a, c = o + struct.unpack_from('<I', b, o + 16)[0], o + struct.unpack_from('<I', b, o + 24)[0]
                    to = (b[a:b.index(b'\0', a)] + b[c:b.index(b'\0', c)]).decode(ansi, 'ignore')
            o += size
        args = ''
        for bit in (4, 8, 0x10, 0x20, 0x40):
            if fl & bit:
                n = struct.unpack_from('<H', b, o)[0] * (2 if fl & 0x80 else 1)
                if bit == 0x20:
                    args = b[o + 2:o + 2 + n].decode('utf-16-le' if fl & 0x80 else ansi, 'ignore').strip('\0 ')
                o += 2 + n
        while not to and o + 8 <= len(b):
            n, sig = struct.unpack_from('<II', b, o)
            if n < 8:
                break
            if sig == 0xA0000001 and n >= 0x314:
                to = os.path.expandvars(b[o + 268:o + 788].decode('utf-16-le', 'ignore').split('\0')[0])
            o += n
        return to, args
    except (OSError, ValueError, struct.error, LookupError):
        return '', ''


def program(to, args):
    """The name of the program whose window belongs to a shortcut, or ''."""
    x = re.split(r'[\\/]', to)[-1].lower()
    m = re.search(r'--process-?start[= ]+"?([^"]+?\.exe)', args, re.I)
    if m:
        return re.split(r'[\\/]', m[1])[-1].lower()
    return x if x.endswith('.exe') and x not in hosts else ''


def group(n, x, to=''):
    if ai.search(n):
        return 'code'
    low = re.sub(r'^(microsoft|google|mozilla)\s+', '', n.lower())
    k = usage.kind(x[:-4], to) if x else 'etc'
    if k in ('etc', 'sys'):
        k = usage.kind({'edge': 'msedge', 'visual studio code': 'code', 'terminal': 'wt', 'netflix': 'netflix', 'whatsapp desktop': 'whatsapp', 'media player': 'wmplayer', 'prime video': 'primevideo',
                        'apple music': 'applemusic', 'prime video for windows': 'primevideo', 'whatsapp beta': 'whatsapp', 'telegram desktop': 'telegram', 'zoom workplace': 'zoom', 'teams': 'ms-teams'}.get(low, low), to)
    return kinds.get(k, 'apps')


def entry(root, p, there=os.path.lexists):
    """One shortcut as a row, or None when it is no app. t says that it is a tool."""
    n, ext = os.path.splitext(os.path.basename(p))
    ext = ext.lower()
    if ext not in ('.lnk', '.url', '.appref-ms') or junk.search(n):
        return None
    folders = [x.lower() for x in os.path.relpath(os.path.dirname(p), root).replace('\\', '/').split('/')]
    hide = bool(tool.search(n)) or any(x in corners for x in folders)
    if ext == '.url':
        try:
            with open(p, 'r', encoding='utf-8', errors='ignore') as f:
                m = re.search(r'^URL=\s*([a-z][\w.+-]*):', f.read(8192), re.I | re.M)
        except OSError:
            return None
        if not m or m[1].lower() == 'file':
            return None
        web = m[1].lower() in ('http', 'https')
        return dict(p=p, n=n, x='', f='', c='web' if web else 'games', t=web or hide, k='')
    to, args = link(p) if ext == '.lnk' else ('', '')
    low, x = to.lower(), re.split(r'[\\/]', to)[-1].lower()
    if x.endswith(readable) or re.match(r'unins|uninst', x) or x == 'msiexec.exe' and re.search(r'/x|/uninstall', args, re.I):
        return None
    # A shortcut that was left behind. A drive that is not there now, and a folder Windows keeps closed, prove nothing.
    if re.match(r'[a-z]:\\', low) and '\\windowsapps\\' not in low and there(to[:3]) and not there(to):
        return None
    if x in known or n.lower() == 'file explorer':
        hide = bool(args) and x != 'explorer.exe'
        x = x or 'explorer.exe'
    elif x and (not x.endswith('.exe') or re.match(r'[a-z]:\\windows\\', low) or x in hosts and x not in ('chrome_proxy.exe', 'msedge_proxy.exe', 'brave_proxy.exe', 'update.exe', 'javaw.exe')):
        hide = True
    prog = 'explorer.exe' if x == 'explorer.exe' and not args else program(to, args)
    return dict(p=p, n=n, x=prog, f='', c=group(n, prog, low), t=hide, k=f'{low}|{args.lower()}' if to else '')


def shop(xs):
    """Rows for the apps from the Microsoft Store: [(name, id)]."""
    out = []
    for n, i in xs:
        fam = i.split('!')[0].lower()
        if '!' not in i or not n or n.startswith('ms-resource') or junk.search(n):
            continue
        hide = fam.startswith(storetools) or bool(tool.search(n)) or fam.endswith('_cw5n1h2txyewy') and 'immersivecontrolpanel' not in fam
        out.append(dict(p=store + i, n=n, x='', f=fam, c=group(n, ''), t=hide, k=''))
    return out


def merge(rows):
    """One row for each app. The same program is often in the menu twice, for the person and for everybody."""
    out, names, ways = [], {}, {}
    for r in sorted(rows, key=lambda r: (r['t'], bool(r['f']), len(r['n']), r['n'].lower())):
        n = r['n'].casefold()
        if n in names or r['k'] and r['k'] in ways:
            continue
        names[n] = 1
        if r['k']:
            ways[r['k']] = 1
        out.append({k: r[k] for k in 'pnxfct'})
    return sorted(out, key=lambda r: r['n'].casefold())


def scan():
    rows = []
    if not on:
        return rows
    for k in ('APPDATA', 'PROGRAMDATA'):
        root = os.path.join(os.environ.get(k, ''), 'Microsoft', 'Windows', 'Start Menu', 'Programs')
        for d, _, fs in os.walk(root):
            for f in fs:
                try:
                    r = entry(root, os.path.join(d, f))
                except (OSError, ValueError) as e:
                    log.debug('%s: %s', f, e)
                    continue
                if r:
                    rows.append(r)
    try:
        rows += shop(inside('shell:AppsFolder'))
    except Exception as e:
        log.info('store apps: %s', e)
    return merge(rows)


def live(rows, wins):
    """Which rows have a window: {path: window}. wins comes from pc.windows, the front one first."""
    prog, fam, name, out = {}, {}, {}, {}
    for w in wins:
        p = w['p'].lower()
        x = p.split('\\')[-1]
        m = re.search(r'\\windowsapps\\([^_\\]+)_[^\\]*__([a-z0-9]+)\\', p)
        if x == 'applicationframehost.exe':
            name.setdefault(w['t'].casefold(), w['h'])
            name.setdefault(re.split(r'\s[-–—]\s', w['t'])[-1].casefold(), w['h'])
        elif m:
            fam.setdefault(f'{m[1]}_{m[2]}', w['h'])
        prog.setdefault(x, w['h'])
    for r in rows:
        h = prog.get(r['x']) if r['x'] else fam.get(r['f']) or name.get(r['n'].casefold()) if r['f'] else None
        if h:
            out[r['p']] = h
    return out


# ---- Windows' own list of apps and their pictures, through the shell

class guid(ctypes.Structure):
    _fields_ = [('a', ctypes.c_uint32), ('b', ctypes.c_uint16), ('c', ctypes.c_uint16), ('d', ctypes.c_ubyte * 8)]

    def __init__(s, t):
        h = t.replace('-', '')
        super().__init__(int(h[:8], 16), int(h[8:12], 16), int(h[12:16], 16), (ctypes.c_ubyte * 8)(*bytes.fromhex(h[16:])))


class size(ctypes.Structure):
    _fields_ = [('w', ctypes.c_long), ('h', ctypes.c_long)]


item, itemlist, itempic, listing = '43826d1e-e718-42ee-bc55-a1e261c37bfe', '70629033-e363-4a28-a567-0db78006e6d7', 'bcc18b79-ba16-442f-80c4-8a59c30c463b', '94f60519-2850-4924-aa5a-d15e84868039'
ptr = ctypes.c_void_p


def call(o, i, *a, types=()):
    """Calls method i of a COM object."""
    table = ctypes.cast(o, ctypes.POINTER(ctypes.POINTER(ptr))).contents
    return ctypes.WINFUNCTYPE(ctypes.c_long, ptr, *types)(table[i])(o, *a)


def drop(o):
    if o:
        call(o, 2)


def shellitem(path, kind):
    sh = ctypes.WinDLL('shell32')
    sh.SHCreateItemFromParsingName.argtypes = [ctypes.c_wchar_p, ptr, ptr, ptr]
    sh.SHCreateItemFromParsingName.restype = ctypes.c_long
    o = ptr()
    r = sh.SHCreateItemFromParsingName(path, None, ctypes.byref(guid(kind)), ctypes.byref(o))
    return None if r < 0 or not o.value else o


def inside(path):
    """What a shell folder holds: [(name, id)]. For a thread of its own with COM ready."""
    out, top, ls = [], shellitem(path, item), ptr()
    if not top:
        return out
    ole = ctypes.WinDLL('ole32')
    ole.CoTaskMemFree.argtypes = [ptr]

    def text(o, what):
        t = ptr()
        if call(o, 5, ctypes.c_uint32(what), ctypes.byref(t), types=(ctypes.c_uint32, ptr)) < 0 or not t.value:
            return ''
        try:
            return ctypes.wstring_at(t.value)
        finally:
            ole.CoTaskMemFree(t)
    try:
        if call(top, 3, None, ctypes.byref(guid(listing)), ctypes.byref(guid(itemlist)), ctypes.byref(ls), types=(ptr, ptr, ptr, ptr)) < 0 or not ls.value:
            return out
        while len(out) < 3000:
            o, n = ptr(), ctypes.c_uint32(0)
            if call(ls, 3, ctypes.c_uint32(1), ctypes.byref(o), ctypes.byref(n), types=(ctypes.c_uint32, ptr, ptr)) != 0 or not o.value:
                break
            try:
                out.append((text(o, 0), text(o, 0x80018001)))
            finally:
                drop(o)
    finally:
        drop(ls)
        drop(top)
    return out


def picture(path, px=96):
    """The picture Windows shows for a file, a shortcut or a Store app, or None."""
    class head(ctypes.Structure):
        _fields_ = [('size', ctypes.c_uint32), ('w', ctypes.c_long), ('h', ctypes.c_long), ('planes', ctypes.c_uint16), ('bits', ctypes.c_uint16), ('comp', ctypes.c_uint32), ('bytes', ctypes.c_uint32),
                    ('x', ctypes.c_long), ('y', ctypes.c_long), ('used', ctypes.c_uint32), ('need', ctypes.c_uint32), ('pad', ctypes.c_uint32 * 4)]
    o = shellitem(path, itempic)
    if not o:
        return None
    g, u, bm = ctypes.WinDLL('gdi32'), ctypes.WinDLL('user32'), ptr()
    try:
        # 4: the icon, never a preview of what is in the file.
        if call(o, 3, size(px, px), ctypes.c_int(4), ctypes.byref(bm), types=(size, ctypes.c_int, ptr)) < 0 or not bm.value:
            return None
    finally:
        drop(o)
    u.GetDC.argtypes, u.GetDC.restype, u.ReleaseDC.argtypes = [ptr], ptr, [ptr, ptr]
    g.GetDIBits.argtypes, g.DeleteObject.argtypes = [ptr, ptr, ctypes.c_uint, ctypes.c_uint, ptr, ptr, ctypes.c_uint], [ptr]
    dc = u.GetDC(None)
    try:
        h = head(size=40)
        if not g.GetDIBits(dc, bm, 0, 0, None, ctypes.byref(h), 0) or not 0 < h.w <= 1024 or not 0 < abs(h.h) <= 1024:
            return None
        w, t = h.w, abs(h.h)
        h = head(size=40, w=w, h=-t, planes=1, bits=32)
        buf = ctypes.create_string_buffer(w * t * 4)
        if not g.GetDIBits(dc, bm, 0, t, buf, ctypes.byref(h), 0):
            return None
    finally:
        u.ReleaseDC(None, dc)
        g.DeleteObject(bm)
    return trim(buf.raw, w, t)


def trim(b, w, h):
    """Turns the pixels into a picture and cuts wide empty edges, which make a small Store logo look lost."""
    alpha = b[3::4]
    if not any(alpha):
        return None
    img = QImage(b, w, h, w * 4, QImage.Format_ARGB32_Premultiplied).copy()
    rows = [y for y in range(h) if any(alpha[y * w:(y + 1) * w])]
    cols = [x for x in range(w) if any(alpha[x::w])]
    x0, x1, y0, y1 = cols[0], cols[-1] + 1, rows[0], rows[-1] + 1
    side = max(x1 - x0, y1 - y0)
    if side > .86 * max(w, h) or side < 8:
        return img
    cx, cy = (x0 + x1 - side) // 2, (y0 + y1 - side) // 2
    return img.copy(cx, cy, side, side)
