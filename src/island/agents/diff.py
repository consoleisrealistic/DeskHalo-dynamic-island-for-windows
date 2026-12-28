import os
import re
import html
import difflib

big = 2 * 1024 * 1024
far = 6000

kw = {
    'py': 'False None True and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield self',
    'js': 'async await break case catch class const continue debugger default delete do else export extends false finally for from function if import in instanceof let new null of return static super switch this throw true try typeof undefined var void while with yield interface type enum implements private public protected readonly as',
    'rs': 'as async await break const continue crate else enum extern false fn for if impl in let loop match mod move mut pub ref return self Self static struct super trait true type unsafe use where while dyn',
    'go': 'break case chan const continue default defer else fallthrough for func go goto if import interface map package range return select struct switch type var nil true false',
    'c': 'auto break case char const continue default do double else enum extern float for goto if inline int long register return short signed sizeof static struct switch typedef union unsigned void volatile while class namespace public private protected template typename virtual new delete this true false nullptr bool using override',
    'java': 'abstract assert boolean break byte case catch char class const continue default do double else enum extends final finally float for if implements import instanceof int interface long native new null package private protected public return short static super switch synchronized this throw throws transient true false try void volatile while var record',
    'sh': 'if then else elif fi for while do done case esac function in return export local echo exit set unset',
    'qml': 'import property readonly signal function var let const if else return true false null id parent required alias component default',
}
lang = {'.py': 'py', '.pyw': 'py', '.js': 'js', '.mjs': 'js', '.cjs': 'js', '.ts': 'js', '.tsx': 'js', '.jsx': 'js', '.rs': 'rs', '.go': 'go',
        '.c': 'c', '.h': 'c', '.cpp': 'c', '.hpp': 'c', '.cc': 'c', '.cs': 'java', '.java': 'java', '.kt': 'java', '.swift': 'java',
        '.sh': 'sh', '.bash': 'sh', '.ps1': 'sh', '.qml': 'qml', '.json': 'js', '.css': 'js', '.scss': 'js', '.php': 'js', '.rb': 'py', '.lua': 'js'}
hashc = ('py', 'sh')
cols = dict(k='#ff7ab2', s='#fc6a5d', c='#6c7986', n='#d9c97c', f='#67b7a4')


def load(p):
    try:
        st = os.stat(p)
    except OSError:
        return None
    if st.st_size > big:
        return dict(big=True, t='')
    try:
        with open(p, 'rb') as f:
            b = f.read(big + 1)
    except OSError:
        return None
    if b'\0' in b[:8000]:
        return dict(bin=True, t='')
    return dict(t=b.decode('utf-8', 'replace'))


def count(a, b):
    x, y = a.splitlines(), b.splitlines()
    if len(x) + len(y) > 40000:
        return None, None
    ad = rm = 0
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, x, y, autojunk=False).get_opcodes():
        if op in ('replace', 'delete'):
            rm += i2 - i1
        if op in ('replace', 'insert'):
            ad += j2 - j1
    return ad, rm


def esc(v):
    return html.escape(v.replace('\t', '    ')).replace(' ', '&nbsp;')


def tint(line, l):
    if not l:
        return esc(line)
    words = set(kw.get(l, '').split())
    cm = '#' if l in hashc else '//'
    out, i, _n = [], 0, len(line)
    pat = re.compile(r'(?P<c>' + re.escape(cm) + r'.*$|/\*.*?(\*/|$))|(?P<s>"(\\.|[^"\\])*"?|\'(\\.|[^\'\\])*\'?|`[^`]*`?)|(?P<n>\b\d[\d_.xXa-fA-F]*\b)|(?P<w>[A-Za-z_][A-Za-z0-9_]*)(?P<p>\s*\()?')
    for m in pat.finditer(line):
        if m.start() > i:
            out.append(esc(line[i:m.start()]))
        t = m.group(0)
        if m.group('c') is not None:
            out.append(f'<font color="{cols["c"]}">{esc(t)}</font>')
        elif m.group('s') is not None:
            out.append(f'<font color="{cols["s"]}">{esc(t)}</font>')
        elif m.group('n') is not None:
            out.append(f'<font color="{cols["n"]}">{esc(t)}</font>')
        else:
            w = m.group('w')
            if w in words:
                out.append(f'<font color="{cols["k"]}"><b>{esc(w)}</b></font>')
            elif m.group('p'):
                out.append(f'<font color="{cols["f"]}">{esc(w)}</font>')
            else:
                out.append(esc(w))
            if m.group('p'):
                out.append(esc(m.group('p')))
        i = m.end()
    out.append(esc(line[i:]))
    return ''.join(out)


def rows(a, b, path, ctx=3):
    l = lang.get(os.path.splitext(path)[1].lower(), '')
    x, y = a.splitlines(), b.splitlines()
    out, hunks = [], []
    sm = difflib.SequenceMatcher(None, x, y, autojunk=False)
    for g in sm.get_grouped_opcodes(ctx):
        i1, j1 = g[0][1], g[0][3]
        i2, j2 = g[-1][2], g[-1][4]
        hunks.append(len(out))
        out.append(dict(t='@', a=0, b=0, h=esc(f'@@ -{i1 + 1},{i2 - i1} +{j1 + 1},{j2 - j1} @@')))
        for op, a1, a2, b1, b2 in g:
            if op == 'equal':
                for k in range(a2 - a1):
                    out.append(dict(t=' ', a=a1 + k + 1, b=b1 + k + 1, h=tint(x[a1 + k][:far], l)))
                continue
            if op in ('replace', 'delete'):
                for k in range(a1, a2):
                    out.append(dict(t='-', a=k + 1, b=0, h=tint(x[k][:far], l)))
            if op in ('replace', 'insert'):
                for k in range(b1, b2):
                    out.append(dict(t='+', a=0, b=k + 1, h=tint(y[k][:far], l)))
        if len(out) > 8000:
            out.append(dict(t='@', a=0, b=0, h='Diff too long to show here, open the file instead'))
            break
    return out, hunks


def unified(a, b, path):
    return ''.join(difflib.unified_diff(a.splitlines(True), b.splitlines(True), 'a/' + path, 'b/' + path))


def paths(inp, cwd):
    out = []
    if not isinstance(inp, dict):
        return out
    for k in ('file_path', 'filePath', 'path', 'target_file', 'TargetFile', 'absolute_path', 'AbsolutePath', 'notebook_path', 'file', 'filename', 'target'):
        v = inp.get(k)
        if isinstance(v, str) and v.strip() and '\n' not in v:
            out.append(v.strip())
    for k in ('edits', 'files', 'changes'):
        v = inp.get(k)
        if isinstance(v, list):
            for e in v[:50]:
                if isinstance(e, dict):
                    out += [e[x] for x in ('file_path', 'path', 'filePath') if isinstance(e.get(x), str)]
                elif isinstance(e, str) and '\n' not in e:
                    out.append(e)
    for v in inp.values():
        if isinstance(v, str) and '*** ' in v:
            out += re.findall(r'^\*\*\* (?:Update|Add|Delete) File: (.+?)\s*$', v, re.M)
            out += re.findall(r'^\*\*\* Move to: (.+?)\s*$', v, re.M)
    res = []
    for p in out:
        p = os.path.expanduser(p)
        if not os.path.isabs(p) and cwd:
            p = os.path.join(cwd, p)
        p = os.path.normpath(p)
        if p not in res:
            res.append(p)
    return res[:30]
