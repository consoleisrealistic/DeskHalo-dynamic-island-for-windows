"""Drafts missing translations with Google Translate. Only DeskHalo's own interface texts are sent.
Run it, read the result, put corrections in pack/lang/fix.json, then run: python tools/langs.py pack"""
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import langs as L

sys.path.insert(0, L.root)
from island.lang import by

code = {'he': 'iw', 'nb': 'no', 'fil': 'tl', 'pt-BR': 'pt'}


def ask(lines, to, tries=6, src='en'):
    body = urllib.parse.urlencode([('q', x) for x in lines]).encode()
    u = f'https://translate.googleapis.com/translate_a/t?client=gtx&sl={src}&tl={code.get(to, to)}&format=text'
    for n in range(tries):
        try:
            r = urllib.request.Request(u, data=body, headers={'User-Agent': 'Mozilla/5.0', 'Content-Type': 'application/x-www-form-urlencoded'})
            j = json.loads(urllib.request.urlopen(r, timeout=30).read().decode())
            j = [x[0] if isinstance(x, list) else x for x in j]
            if len(j) == len(lines):
                return j
            print('  got', len(j), 'for', len(lines))
        except Exception as e:
            print('  retry', n, e)
        time.sleep(3 * 2 ** n)
    return None


def out_(k):
    a, m, z = L.edges(k)
    up = m.isupper() and len(m) > 3
    if up:
        m = m[0] + m[1:].lower()
        for b in L.brands:
            m = re.sub(b, b, m, flags=re.I)
    return a, m.replace('{n}', '47', 1).replace('{n}', '58', 1), z, up


def back(k, v):
    a, _, z, up = out_(k)
    v = ''.join(str(int(c)) if c.isdecimal() and not c.isascii() else c for c in v).strip()
    if '{n}' in k:
        v = v.replace('47', '{n}', 1)
        if k.count('{n}') == 2:
            v = v.replace('58', '{n}', 1)
    if up:
        v = v.upper().replace('{N}', '{n}').replace('DESKHALO', 'DeskHalo' if 'DeskHalo' in k else 'DESKHALO')
    if k.rstrip().endswith('…') and v.endswith('...'):
        v = v[:-3] + '…'
    return a + v + z


def main():
    ks = L.keys()
    for c in by:
        if c == 'en':
            continue
        p = os.path.join(L.src, c + '.json')
        d = json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}
        todo = [k for k in ks if k not in d or L.wrong(k, d[k])]
        part, size = [], 0
        rows = []
        for k in todo:
            part.append(k)
            size += len(k) + 8
            if size > 3500 or len(part) >= 100:
                rows.append(part)
                part, size = [], 0
        if part:
            rows.append(part)
        for part in rows:
            got = ask([out_(k)[1] for k in part], c)
            if got is None:
                print(c, 'gave up on', len(part))
                continue
            for k, v in zip(part, got):
                d[k] = back(k, v)
            time.sleep(.4)
        json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=0, sort_keys=True)
        print(c, len(d), 'texts,', sum(bool(L.wrong(k, d[k])) for k in ks if k in d), 'to fix by hand', flush=True)

# ---- second pass: short labels -------------------------------------------------------------------
def rows(xs, to, src='en'):
    out = []
    for i in range(0, len(xs), 90):
        part = xs[i:i + 90]
        got = ask(part, to, tries=3, src=src)
        if not got:
            got = []
            for j in range(0, len(part), 15):
                bit = part[j:j + 15]
                got += ask(bit, to, tries=2, src=src) or [(ask([x], to, tries=1, src=src) or [''])[0] for x in bit]
        out += got
        time.sleep(.3)
    return out


small = set('a an the is are it was were be been to of on in at for and or this that with your you by from please now'.split())


def bag(x):
    out = []
    for w in re.findall(r'[a-z0-9]+', x.lower().replace("'", '')):
        if w in small:
            continue
        for e in ('ing', 'ed', 'es', 's', 'e'):
            if w.endswith(e) and len(w) - len(e) > 2:
                w = w[:-len(e)]
                break
        out.append(w)
    return out or re.findall(r'[a-z0-9]+', x.lower())


syn = {}
groups = [bag(x) for x in ('app application program software', 'sign log login enter entry', 'could not cannot fail failed unable unabl impossible', 'plug connect power charg',
    'upcom come next forthcom future soon', 'overdue late expired delay past deadline', 'trash garbage recycle bin basket delet', 'issue problem question', 'just recent moment ago right current now',
    'skip miss omit pass', 'pick choose select own', 'deny refuse reject allow disallow', 'every each all', 'run work launch execut operat', 'chart diagram graph plot', 'pause suspend break stop', 'pin attach fix fasten',
    'undo cancel revert', 'everyth all whole', 'upload load send', 'repo repositor storage', 'tile card', 'alert warn notif notic', 'thing item element object', 'folder director', 'disk disc drive', 'computer pc', 'picture image photo',
    'delete erase remove clear', 'color colour', 'quit exit close leave', 'show display', 'shelf rack', 'web site page', 'device gadget equipment', 'email mail letter', 'great excellent super', 'none no nothing', 'custom customiz personal adjust', 'modif change alter', 'reset restor', 'test check try', 'weather', 'gibbous crescent moon wan wax', 'due deadline', 'reconnect connect again')]


def kin(w):
    if w not in syn:
        out = {w}
        for g in groups:
            if w in g:
                out.update(g)
        for f in (w, w + 'e', w + 's') if wn else ():
            for z in wn.synsets(f):
                for y in [z] + z.similar_tos() + z.hypernyms():
                    for n in y.lemma_names():
                        out.update(bag(n.replace('_', ' ')))
        syn[w] = out
    return syn[w]


def near(a, b):
    a, b = bag(a), bag(b)
    if not a or not b:
        return 0
    hit = lambda x, ys: any(x == y or x[:5] == y[:5] and len(x) > 4 or y in kin(x) or x in kin(y) for y in ys)
    return min(sum(hit(x, b) for x in a) / len(a), sum(hit(x, a) for x in b) / len(b) + .2)


def veil(x):
    for b, t in L.marks.items():
        x = x.replace(b, t)
    return x


def tidy(k, v, c):
    a, m, z = L.edges(k)
    v = ''.join(str(int(q)) if q.isdecimal() and not q.isascii() else q for q in v).strip()
    v = re.sub(r'[DdДд]\s?[HhХхН]\s?-?7', 'DeskHalo', v)
    for b, t in L.marks.items():
        v = re.sub(re.escape(t[:2]) + r'\s?-?' + t[2], b, v, flags=re.I)
    v = re.sub(r'Desk\s?Hal[aeou]\w?\b|ДескХало', 'DeskHalo', v)
    if m[-1:] not in '.!?。' or m.endswith('…'):
        v = v.rstrip('.。।։ ').rstrip()
    if m.endswith('…') and not v.endswith('…'):
        v = v.rstrip('.') + '…'
    if '{n}' in k:
        v = v.replace('47', '{n}', 1)
        if k.count('{n}') == 2:
            v = v.replace('58', '{n}', 1)
    for b, t in L.marks.items():
        if b in k and b not in v:
            v = re.sub(r'[^\W\d_]{2,7}[ .-]?' + t[2] + r'(?!\d)', b, v, count=1)
    first = m[:1]
    if c == 'ka':
        v = ''.join(q.lower() if 0x1c90 <= ord(q) <= 0x1cbf else q for q in v)  # no capitals in running Georgian
        return a + v + z
    if v and first.isupper() and v[0].islower():
        v = v[0].upper() + v[1:]
    elif v and first.islower() and v[:2].istitle() and c not in ('de',):
        v = v[0].lower() + v[1:]
    if m.isupper() and len(m) > 3:
        v = v.upper().replace('{N}', '{n}')
    return a + v + z


def second(c):
    p = os.path.join(L.src, c + '.json')
    d = json.load(open(p, encoding='utf-8'))
    ks, core = L.keys(), L.table('core.txt')[c]
    hint = dict(x.split('=', 1) for x in open(os.path.join(L.src, 'hints.txt'), encoding='utf-8').read().split('\n') if '=' in x)
    d = {k: v for k, v in d.items() if k in ks}
    d = {k: tidy(k, L.edges(v)[1], c) for k, v in d.items() if v.strip()}
    say = {k: hint.get(k) or out_(k)[1] for k in ks}
    redo = [k for k in ks if k not in core and (k in hint or k not in d or L.wrong(k, d.get(k, '')))]
    for k, v in zip(redo, rows([veil(say[k]) for k in redo], c)):
        d[k] = tidy(k, v, c)
    for k in ks:
        if k not in core and k not in redo:
            d[k] = tidy(k, L.edges(d[k])[1], c)
    look = [k for k in ks if k not in core and len(say[k].split()) <= 5 and d.get(k, '').strip()]
    good = {}
    for k, b in zip(look, rows([L.edges(d[k])[1].replace('{n}', '47') for k in look], 'en', src=code.get(c, c))):
        good[k] = near(say[k], b)
    weak = [k for k in look if good[k] < .5]
    alt = {}
    for k, v in zip(weak, rows(['Button: ' + veil(say[k]) for k in weak], c)):
        m = re.split(r'[:：՝]', v, maxsplit=1)
        if len(m) == 2 and m[1].strip():
            alt[k] = tidy(k, m[1], c)
    ak = list(alt)
    for k, b in zip(ak, rows([L.edges(alt[k])[1].replace('{n}', '47') for k in ak], 'en', src=code.get(c, c))):
        if near(say[k], b) > good[k]:
            good[k], d[k] = near(say[k], b), alt[k]
    doubt = [k for k in look if good[k] < .5]
    for k in doubt:
        d.pop(k)
    bad = [k for k in d if k not in core and L.wrong(k, d[k])]
    for k in bad:
        d.pop(k)
    json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=0, sort_keys=True)
    json.dump({k: say[k] for k in doubt + bad}, open(os.path.join(L.src, 'doubt-' + c + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    print(c, len(d), 'kept,', len(redo), 'redone,', len(weak), 'weak,', len(doubt), 'doubtful,', len(bad), 'broken', flush=True)


try:
    import nltk
    nltk.download('wordnet', quiet=True)
    from nltk.corpus import wordnet as wn
    wn.synsets('close')
except Exception as e:
    print('no wordnet', e)
    wn = None
from concurrent.futures import ThreadPoolExecutor
todo = [c for c in by if c != 'en' and (len(sys.argv) < 2 or c in sys.argv[1].split(','))]


def safe(c):
    try:
        second(c)
    except Exception as e:
        print(c, 'FAILED', repr(e), flush=True)


with ThreadPoolExecutor(4) as ex:
    list(ex.map(safe, todo))
