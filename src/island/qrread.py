"""Reads QR codes out of a picture, such as the screen. Plain Python, nothing leaves the PC."""
import re
import math
import logging

from PySide6.QtCore import Qt
from PySide6.QtGui import QImage

log = logging.getLogger('island.qrread')
runs = re.compile(rb'\x00+|\x01+')
alnum = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:'
expo, logs = [0] * 512, [0] * 256
x = 1
for i in range(255):
    expo[i], logs[x] = x, i
    x = x << 1 ^ (0x11D if x & 128 else 0)
for i in range(255, 512):
    expo[i] = expo[i - 255]


def mul(a, b):
    return expo[logs[a] + logs[b]] if a and b else 0


def ev(p, x):
    y = 0
    for c in p:
        y = mul(y, x) ^ c
    return y


def fix(msg, n):
    """Reed-Solomon: repairs up to n / 2 wrong bytes, or gives up with an error."""
    syn = [ev(msg, expo[i]) for i in range(n)]
    if not any(syn):
        return msg
    err, old = [1], [1]
    for i in range(n):
        old.append(0)
        d = syn[i]
        for j in range(1, len(err)):
            d ^= mul(err[-1 - j], syn[i - j])
        if d:
            if len(old) > len(err):
                new = [mul(c, d) for c in old]
                inv = expo[255 - logs[d]]
                old, err = [mul(c, inv) for c in err], new
            pad = [0] * (len(err) - len(old)) + [mul(c, d) for c in old]
            err = [a ^ b for a, b in zip(err, pad)]
    while err and not err[0]:
        err.pop(0)
    bad = len(err) - 1
    if bad * 2 > n:
        raise ValueError('too damaged')
    at = [i for i in range(len(msg)) if ev(err[::-1], expo[i % 255]) == 0]
    if len(at) != bad:
        raise ValueError('too damaged')
    # Forney: how wrong each of those bytes is.
    loc = [1]
    for i in at:
        a = expo[i]
        loc = [p ^ q for p, q in zip([mul(c, a) for c in loc] + [0], [0] + loc)]
    om = [0] * n
    rl = loc[::-1]
    for i in range(n):
        for j in range(min(i, len(rl) - 1) + 1):
            om[i] ^= mul(rl[j], syn[i - j])
    out = list(msg)
    for i in at:
        xi = expo[255 - i] if i else 1
        num = 0
        for c in reversed(om):
            num = mul(num, xi) ^ c
        den = 1
        for j in at:
            if j != i:
                den = mul(den, 1 ^ mul(xi, expo[j]))
        out[len(msg) - 1 - i] ^= mul(num, expo[255 - logs[den]]) if num else 0
    if any(ev(out, expo[i]) for i in range(n)):
        raise ValueError('too damaged')
    return out


forms = {}
for v in range(32):
    d = v << 10
    for i in range(4, -1, -1):
        if d >> (i + 10) & 1:
            d ^= 0x537 << i
    forms[(v << 10 | d) ^ 0x5412] = v
masks = (lambda r, c: (r + c) % 2 == 0, lambda r, c: r % 2 == 0, lambda r, c: c % 3 == 0, lambda r, c: (r + c) % 3 == 0, lambda r, c: (r // 2 + c // 3) % 2 == 0,
         lambda r, c: r * c % 2 + r * c % 3 == 0, lambda r, c: (r * c % 2 + r * c % 3) % 2 == 0, lambda r, c: ((r + c) % 2 + r * c % 3) % 2 == 0)


def text(m):
    """The text in a square of modules (True is dark)."""
    from segno import consts
    n = len(m)
    ver = (n - 17) // 4
    a = b = 0
    for r, c in [(8, i) for i in range(6)] + [(8, 7), (8, 8), (7, 8)] + [(i, 8) for i in range(5, -1, -1)]:
        a = a << 1 | m[r][c]
    for r, c in [(n - 1 - i, 8) for i in range(7)] + [(8, n - 8 + i) for i in range(8)]:
        b = b << 1 | m[r][c]
    gap, v = min((min(bin(a ^ f).count('1'), bin(b ^ f).count('1')), v) for f, v in forms.items())
    if gap > 3:
        raise ValueError('no format')
    lev = {1: consts.ERROR_LEVEL_L, 0: consts.ERROR_LEVEL_M, 3: consts.ERROR_LEVEL_Q, 2: consts.ERROR_LEVEL_H}[v >> 3]
    mask = masks[v & 7]
    busy = [[False] * n for _ in range(n)]

    def box(r0, c0, h, w):
        for r in range(max(0, r0), min(n, r0 + h)):
            for c in range(max(0, c0), min(n, c0 + w)):
                busy[r][c] = True
    box(0, 0, 9, 9), box(0, n - 8, 9, 8), box(n - 8, 0, 8, 9), box(6, 0, 1, n), box(0, 6, n, 1)
    if ver > 1:
        ps = consts.ALIGNMENT_POS[ver - 2]
        for r in ps:
            for c in ps:
                if (r, c) not in ((ps[0], ps[0]), (ps[0], ps[-1]), (ps[-1], ps[0])):
                    box(r - 2, c - 2, 5, 5)
    if ver > 6:
        box(0, n - 11, 6, 3), box(n - 11, 0, 3, 6)
    bits, up, c = [], True, n - 1
    while c > 0:
        if c == 6:
            c -= 1
        for r in range(n - 1, -1, -1) if up else range(n):
            for k in (c, c - 1):
                if not busy[r][k]:
                    bits.append(m[r][k] ^ mask(r, k))
        up, c = not up, c - 2
    raw = [int(''.join('1' if b else '0' for b in bits[i:i + 8]), 2) for i in range(0, len(bits) // 8 * 8, 8)]
    blocks = [[g.num_data, g.num_total - g.num_data, []] for g in consts.ECC[ver][lev] for _ in range(g.num_blocks)]
    it = iter(raw)
    for i in range(max(b[0] for b in blocks)):
        for b in blocks:
            if i < b[0]:
                b[2].append(next(it))
    for i in range(blocks[0][1]):
        for b in blocks:
            b[2].append(next(it))
    data = [x for nd, ne, w in blocks for x in fix(w, ne)[:nd]]
    s, at, out = ''.join(f'{x:08b}' for x in data), 0, bytearray()

    def take(k):
        nonlocal at
        at += k
        return int(s[at - k:at] or '0', 2)
    size = 0 if ver < 10 else 1 if ver < 27 else 2
    while at + 4 <= len(s):
        k = take(4)
        if k == 0:
            break
        if k == 7:
            v = take(8)
            if v & 128:
                take(8 if not v & 64 else 16)
        elif k == 1:
            c = take((10, 12, 14)[size])
            while c >= 3:
                out += b'%03d' % take(10)
                c -= 3
            if c:
                out += (b'%02d' % take(7)) if c == 2 else (b'%d' % take(4))
        elif k == 2:
            c = take((9, 11, 13)[size])
            while c >= 2:
                v = take(11)
                out += (alnum[v // 45] + alnum[v % 45]).encode()
                c -= 2
            if c:
                out += alnum[take(6)].encode()
        elif k == 4:
            for _ in range(take((8, 16, 16)[size])):
                out.append(take(8))
        else:
            raise ValueError('unknown part')
    try:
        return out.decode('utf-8')
    except UnicodeDecodeError:
        return out.decode('latin-1')


def eyes(rows, w, h, step):
    """The three corner squares of every code: (x, y, module size)."""
    out = []

    def cross(line, i):
        """Runs around position i of a line, when they look like a corner square: middle and module size."""
        if not line[i]:
            return None
        a = b = i
        while a > 0 and line[a - 1]:
            a -= 1
        while b < len(line) - 1 and line[b + 1]:
            b += 1
        c3 = b - a + 1
        ln = []
        for d, p in ((-1, a - 1), (1, b + 1)):
            for want in (0, 1):
                k = 0
                while 0 <= p < len(line) and line[p] == want and k <= c3:
                    p += d
                    k += 1
                ln.append(k)
        u = (c3 + sum(ln)) / 7
        if u < .9 or abs(c3 - 3 * u) > 1.1 * u + .6 or any(abs(k - u) > .7 * u + .6 for k in ln):
            return None
        return (a + b) / 2, u
    for y in range(0, h, step):
        row = rows[y]
        rs = [(m.start(), m.end()) for m in runs.finditer(row)]
        first = row[0]
        for i in range(0 if first else 1, len(rs) - 4, 2):
            a, b, c, d, e = (rs[i + k][1] - rs[i + k][0] for k in range(5))
            u = (a + b + c + d + e) / 7
            if u < .9 or abs(c - 3 * u) > 1.1 * u + .6 or any(abs(k - u) > .7 * u + .6 for k in (a, b, d, e)):
                continue
            cx = (rs[i + 2][0] + rs[i + 2][1] - 1) / 2
            if any(abs(cx - o[0]) < o[2] * 2 and abs(y - o[1]) < o[2] * 3 for o in out):
                continue
            r = int(u * 6) + 3
            y0 = max(0, y - r)
            col = bytes(rows[k][int(cx)] for k in range(y0, min(h, y + r + 1)))
            v = cross(col, y - y0)
            if not v or not .6 < v[1] / u < 1.7:
                continue
            cy = y0 + v[0]
            hz = cross(rows[int(cy)], int(cx))
            if hz:
                out.append((hz[0], cy, (hz[1] + v[1]) / 2))
        if len(out) > 60:
            break
    return out


def read(img, most=6):
    """Every QR text found in a QImage."""
    if img.isNull():
        return []
    if max(img.width(), img.height()) > 4200:
        img = img.scaled(4200, 4200, Qt.KeepAspectRatio, Qt.SmoothTransformation)
    if max(img.width(), img.height()) < 500:
        img = img.scaled(img.width() * 3, img.height() * 3, Qt.KeepAspectRatio, Qt.FastTransformation)
    g = img.convertToFormat(QImage.Format_Grayscale8)
    w, h, bl = g.width(), g.height(), g.bytesPerLine()
    raw = bytes(g.constBits())
    found = []
    # Dark on light first; dark mode pages turn it around. Other levels catch coloured or pale codes.
    for flip, lev in ((False, 128), (True, 128), (False, 80), (False, 185), (True, 70)):
        tb = bytes((1 if (i < lev) != flip else 0) for i in range(256))
        bw = raw.translate(tb)
        rows = [bw[y * bl:y * bl + w] for y in range(h)]
        es = eyes(rows, w, h, 2 if h < 1500 else 3)
        for i in range(len(es)):
            for j in range(len(es)):
                for k in range(j + 1, len(es)):
                    if i in (j, k):
                        continue
                    a, b, c = es[i], es[j], es[k]
                    u = (a[2] + b[2] + c[2]) / 3
                    if max(abs(e[2] - u) for e in (a, b, c)) > u * .4:
                        continue
                    p, q = (b[0] - a[0], b[1] - a[1]), (c[0] - a[0], c[1] - a[1])
                    lp, lq = math.hypot(*p), math.hypot(*q)
                    if min(lp, lq) < u * 12 or abs(lp - lq) > .12 * max(lp, lq) or abs(p[0] * q[0] + p[1] * q[1]) > .12 * lp * lq:
                        continue
                    if p[0] * q[1] - p[1] * q[0] < 0:
                        p, q = q, p
                    near = (lp + lq) / 2 / u + 7
                    vs = sorted((17 + 4 * v for v in range(1, 41)), key=lambda n: abs(n - near))[:3]
                    for n in vs:
                        try:
                            s, m = n - 7, []
                            for r in range(n):
                                fr = (r - 3) / s
                                ln = []
                                for z in range(n):
                                    fc = (z - 3) / s
                                    ln.append(bool(rows[int(a[1] + p[1] * fc + q[1] * fr + .5)][int(a[0] + p[0] * fc + q[0] * fr + .5)]))
                                m.append(ln)
                            t = text(m)
                            if t and t not in found:
                                found.append(t)
                            break
                        except (ValueError, IndexError, StopIteration, KeyError, ZeroDivisionError):
                            continue
                    if len(found) >= most:
                        return found
        if found:
            break
    return found
