import math

from PySide6.QtCore import QPointF, Qt
from PySide6.QtGui import QPolygonF

k = 0.68
arw = 'M12 8 L12 97 L33 77 L48 111 L63 104 L48 71 L78 71 Z'
fingers = [(34, 6, 22, 74, 11), (54, 46, 20, 40, 10), (72, 52, 19, 36, 9.5), (89, 60, 17, 30, 8.5), (34, 62, 72, 58, 20)]
thumb = (12, 66, 22, 44, 11, -38, 23, 88)


def doc(body, defs=''):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><defs>{defs}</defs>{body}</svg>'


def lin(i, stops, x1=0, y1=0, x2=0, y2=1):
    s = ''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in [(t[0], t[1], t[2] if len(t) > 2 else 1) for t in stops])
    return f'<linearGradient id="{i}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{s}</linearGradient>'


def rad(i, stops, cx=.5, cy=.5, r=.5):
    s = ''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in [(t[0], t[1], t[2] if len(t) > 2 else 1) for t in stops])
    return f'<radialGradient id="{i}" cx="{cx}" cy="{cy}" r="{r}">{s}</radialGradient>'


def glow(d, col, s=1.0):
    if col == 'shadow':
        return '<g transform="translate(1.5 3)">' + ''.join(f'<path d="{d}" fill="none" stroke="#000000" stroke-opacity="{o}" stroke-width="{w * s}" stroke-linejoin="round" stroke-linecap="round"/>' for w, o in ((16, .05), (11, .08), (7, .12))) + '</g>'
    return ''.join(f'<path d="{d}" fill="none" stroke="{col}" stroke-opacity="{o}" stroke-width="{w * s}" stroke-linejoin="round" stroke-linecap="round"/>' for w, o in ((24, .05), (17, .09), (11, .15), (7, .22)))


def star(x, y, r, col, o=1.0):
    q = r * .28
    return f'<path d="M{x} {y - r} Q{x + q} {y - q} {x + r} {y} Q{x + q} {y + q} {x} {y + r} Q{x - q} {y + q} {x - r} {y} Q{x - q} {y - q} {x} {y - r} Z" fill="{col}" fill-opacity="{o}"/>'


def inside(pts, x, y):
    return QPolygonF([QPointF(a, b) for a, b in pts]).containsPoint(QPointF(x, y), Qt.OddEvenFill)


def arc(cx, cy, r, a0, a1):
    x0, y0 = cx + r * math.cos(math.radians(a0)), cy + r * math.sin(math.radians(a0))
    x1, y1 = cx + r * math.cos(math.radians(a1)), cy + r * math.sin(math.radians(a1))
    return f'M{x0:.2f} {y0:.2f} A{r} {r} 0 {1 if a1 - a0 > 180 else 0} 1 {x1:.2f} {y1:.2f}'


class pal:
    def __init__(s, a, b, c, edge, rim, glow, acc, track=None):
        s.a, s.b, s.c, s.edge, s.rim, s.glow, s.acc = a, b, c, edge, rim, glow, acc
        s.track = track or b


class pack:
    def __init__(s, id, name, tag, p, arrow=None, hand=None, busy=None, tip=None, sc=k, kit=None, htip=None, hsc=None):
        s.id, s.name, s.tag, s.p, s.sc = id, name, tag, p, sc
        s.htip = htip
        s.hsc = hsc
        s.kit = dict(dict(hand='glove', rz='solid', ib='serif', cr='ring', no='ring', pen='pencil'), **(kit or {}))
        s._arrow, s._hand, s._busy = arrow, hand, busy
        s.tip = tip or (12, 8)

    def fill(s, i='f'):
        return lin(i, [(0, s.p.a), (.55, s.p.b), (1, s.p.c)], 0, 0, .7, 1)

    def arrow(s):
        if s._arrow:
            return s._arrow(s)
        return glow(arw, s.p.glow) + f'<path d="{arw}" fill="{s.p.edge}" stroke="{s.p.edge}" stroke-width="9" stroke-linejoin="round"/><path d="{arw}" fill="url(#f)"/><path d="{arw}" fill="none" stroke="{s.p.rim}" stroke-opacity=".75" stroke-width="2.2" stroke-linejoin="round"/>', s.fill()

    def hand(s):
        if s._hand:
            return s._hand(s)
        return hands(s.p, s.kit['hand'])

    def busy(s, t):
        if s._busy:
            return s._busy(s, t)
        return spin(s.p, t)


def spin(p, t, cx=64, cy=64, r=30, w=10):
    a = t * 360
    body = f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{p.edge}" stroke-width="{w + 7}"/><circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{p.track}" stroke-opacity=".28" stroke-width="{w}"/>'
    n = 22
    for i in range(n):
        a0 = a - 260 + i * 260 / n
        body += f'<path d="{arc(cx, cy, r, a0, a0 + 260 / n + 1)}" fill="none" stroke="{p.b if i < n - 6 else p.a}" stroke-opacity="{(i + 1) / n:.2f}" stroke-width="{w}" stroke-linecap="butt"/>'
    hx, hy = cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))
    body += f'<circle cx="{hx:.1f}" cy="{hy:.1f}" r="{w * 1.3}" fill="{p.glow}" fill-opacity=".25"/><circle cx="{hx:.1f}" cy="{hy:.1f}" r="{w / 2}" fill="{p.a}"/>'
    return body, ''


def rot(body, deg, cx=64, cy=64):
    return f'<g transform="rotate({deg:.1f} {cx} {cy})">{body}</g>'


def diag(body, x=10, y=10):
    return f'<g transform="translate({x} {y}) rotate(45)">{body}</g>'


def staff(s):
    p = s.p
    shaft = '<path d="M38 0 L146 0" stroke="#0b0d10" stroke-width="15" stroke-linecap="round"/><path d="M38 0 L146 0" stroke="url(#m)" stroke-width="8.5" stroke-linecap="round"/><path d="M42 -2 L144 -2" stroke="#ffffff" stroke-opacity=".22" stroke-width="2" stroke-linecap="round"/>'
    bands = ''.join(f'<rect x="{x}" y="-7" width="7" height="14" rx="2" fill="#0b0d10"/><rect x="{x + 1.5}" y="-5.5" width="4" height="11" rx="1.5" fill="#c9a24a"/>' for x in (70, 112))
    prong = '<path d="M26 -14 Q38 -16 46 -6 L44 0 L46 6 Q38 16 26 14 Q34 8 34 0 Q34 -8 26 -14 Z" fill="#0b0d10"/><path d="M28 -11 Q37 -12 43 -5 L41 0 L43 5 Q37 12 28 11 Q32 6 32 0 Q32 -6 28 -11 Z" fill="url(#m)"/>'
    gem = '<path d="M0 0 L9 -11 L28 -9 L35 0 L28 9 L9 11 Z" fill="#06150e" stroke="#06150e" stroke-width="6" stroke-linejoin="round"/><path d="M0 0 L9 -11 L28 -9 L35 0 L28 9 L9 11 Z" fill="url(#gm)"/>'
    facet = '<path d="M0 0 L35 0 M9 -11 L14 0 L9 11 M28 -9 L22 0 L28 9" stroke="#e9fff3" stroke-opacity=".45" stroke-width="1.3" fill="none"/><path d="M6 -4 L12 -8 L18 -7" stroke="#ffffff" stroke-width="2" stroke-linecap="round" fill="none"/>'
    aura = '<circle cx="16" cy="0" r="30" fill="url(#au)"/>'
    sp = star(48, 12, 7, p.a, .95) + star(14, 46, 5, p.a, .8) + star(40, 36, 3.5, '#ffffff', .9)
    defs = lin('m', [(0, '#5d6b78'), (.5, '#2a3138'), (1, '#14181c')]) + lin('gm', [(0, '#d9ffe9'), (.35, p.a), (.7, p.b), (1, p.c)], 0, 0, 1, 1) + rad('au', [(0, p.glow, .55), (.5, p.glow, .18), (1, p.glow, 0)])
    return diag(aura + shaft + bands + prong + gem + facet, 9, 9) + sp, defs


def katana(s):
    blade = '<path d="M0 0 Q30 -10 86 -8 L86 6 Q30 7 0 0 Z" fill="#0b0d12" stroke="#0b0d12" stroke-width="6" stroke-linejoin="round"/><path d="M0 0 Q30 -10 86 -8 L86 6 Q30 7 0 0 Z" fill="url(#bl)"/>'
    hamon = '<path d="M12 -1 Q18 -4 24 -1 Q30 -5 36 -2 Q42 -6 48 -3 Q54 -6 60 -3 Q66 -6 72 -3 Q78 -6 84 -3" fill="none" stroke="#ffffff" stroke-opacity=".8" stroke-width="1.6"/><path d="M8 -4 Q40 -10 84 -7" fill="none" stroke="#5b6573" stroke-width="1.3"/>'
    habaki = '<rect x="85" y="-8.5" width="7" height="15" rx="1.5" fill="#0b0d12"/><rect x="86.5" y="-7" width="4.5" height="12" rx="1" fill="#e2b54a"/>'
    tsuba = '<ellipse cx="96" cy="-1" rx="5" ry="16" fill="#0b0d12"/><ellipse cx="96" cy="-1" rx="3" ry="13.5" fill="#2b2b30" stroke="#d9a63c" stroke-width="1.5"/>'
    grip = '<rect x="100" y="-8" width="44" height="14" rx="4" fill="#0b0d12"/><rect x="102" y="-6" width="40" height="10" rx="3" fill="#a0171d"/>'
    wrap = ''.join(f'<path d="M{x} -6 L{x + 5} -1 L{x} 4 L{x - 5} -1 Z" fill="#14070a"/>' for x in range(107, 140, 8)) + ''.join(f'<circle cx="{x}" cy="-1" r="1.2" fill="#f2d16b"/>' for x in range(107, 140, 8))
    cap = '<rect x="142" y="-8" width="6" height="14" rx="2" fill="#0b0d12"/><rect x="143" y="-6.5" width="3.5" height="11" rx="1" fill="#e2b54a"/>'
    gl = '<path d="M2 -1 Q30 -9 84 -4" fill="none" stroke="#ff4f5e" stroke-opacity=".18" stroke-width="16" stroke-linecap="round"/>'
    defs = lin('bl', [(0, '#ffffff'), (.45, '#dfe6ee'), (1, '#8e9aa8')])
    return diag(gl + blade + hamon + habaki + tsuba + grip + wrap + cap, 9, 9), defs


def shuriken(s, t):
    pts = []
    for i in range(8):
        a = math.radians(i * 45 + t * 360)
        r = 36 if i % 2 == 0 else 11
        pts.append(f'{64 + r * math.cos(a):.1f},{64 + r * math.sin(a):.1f}')
    pl = ' '.join(pts)
    trail = '<circle cx="64" cy="64" r="34" fill="none" stroke="#ff4f5e" stroke-opacity=".14" stroke-width="10"/>'
    return trail + f'<polygon points="{pl}" fill="#0b0d12" stroke="#0b0d12" stroke-width="7" stroke-linejoin="round"/><polygon points="{pl}" fill="url(#st)"/><circle cx="64" cy="64" r="8" fill="#0b0d12"/><circle cx="64" cy="64" r="5" fill="#d61f2c"/><circle cx="62.5" cy="62.5" r="1.6" fill="#ffffff"/>', lin('st', [(0, '#ffffff'), (.5, '#c3ccd6'), (1, '#6f7b88')], 0, 0, 1, 1)


def fire(s, t):
    p = s.p
    body, defs = spin(p, t)
    a = t * 360
    for i in range(6):
        ang = math.radians(a + i * 60)
        x, y = 64 + 30 * math.cos(ang), 64 + 30 * math.sin(ang)
        ox, oy = math.cos(ang), math.sin(ang)
        h = 9 + 4 * math.sin(t * 2 * math.pi * 2 + i)
        body += f'<path d="M{x - oy * 5:.1f} {y + ox * 5:.1f} Q{x + ox * h * .6:.1f} {y + oy * h * .6:.1f} {x + ox * h:.1f} {y + oy * h:.1f} Q{x + ox * h * .6:.1f} {y + oy * h * .6:.1f} {x + oy * 5:.1f} {y - ox * 5:.1f} Z" fill="#ffd34d" fill-opacity=".8"/>'
    return body, defs


def flake(s, t):
    p = s.p
    arm = '<path d="M64 64 L64 26 M64 36 L56 28 M64 36 L72 28 M64 48 L54 40 M64 48 L74 40" stroke-linecap="round"/>'
    arms = ''.join(rot(arm, i * 60) for i in range(6))
    g = '<circle cx="64" cy="64" r="40" fill="url(#ic)"/>'
    return g + rot(f'<g fill="none" stroke="{p.edge}" stroke-width="10">{arms}</g><g fill="none" stroke="url(#fz)" stroke-width="5">{arms}</g><circle cx="64" cy="64" r="7" fill="{p.edge}"/><circle cx="64" cy="64" r="4.5" fill="#ffffff"/>', t * 120), rad('ic', [(0, p.glow, .35), (1, p.glow, 0)]) + lin('fz', [(0, '#ffffff'), (1, p.b)], 0, 0, 1, 1)


def neonbusy(s, t):
    p = s.p
    a = t * 360
    body = f'<circle cx="64" cy="64" r="30" fill="none" stroke="{p.edge}" stroke-width="16"/>'
    for w, o in ((22, .07), (15, .12), (9, .22)):
        body += f'<path d="{arc(64, 64, 30, a - 200, a)}" fill="none" stroke="{p.glow}" stroke-opacity="{o}" stroke-width="{w}" stroke-linecap="round"/>'
    body += f'<path d="{arc(64, 64, 30, a - 200, a)}" fill="none" stroke="url(#nb)" stroke-width="6" stroke-linecap="round"/><path d="{arc(64, 64, 30, a - 200, a)}" fill="none" stroke="#ffffff" stroke-opacity=".8" stroke-width="1.6" stroke-linecap="round"/>'
    body += f'<path d="{arc(64, 64, 30, a - 20 + 180, a + 50 + 180)}" fill="none" stroke="{p.glow}" stroke-width="4" stroke-linecap="round" stroke-opacity=".7"/>'
    return body, lin('nb', [(0, p.glow), (1, p.acc)], 0, 0, 1, 1)


def hole(s, t):
    p = s.p
    a = t * 360
    arms = ''
    for i in range(3):
        b = a + i * 120
        pts = []
        for j in range(16):
            r = 12 + j * 1.9
            ang = math.radians(b + j * 14)
            pts.append(f'{64 + r * math.cos(ang):.1f} {64 + r * math.sin(ang):.1f}')
        arms += f'<path d="M{" L".join(pts)}" fill="none" stroke="url(#ar)" stroke-width="{7 - i}" stroke-linecap="round"/>'
    return '<circle cx="64" cy="64" r="44" fill="url(#hz)"/>' + arms + f'<circle cx="64" cy="64" r="14" fill="#000000" stroke="{p.a}" stroke-width="2.5"/>', rad('hz', [(0, p.glow, .5), (.6, p.glow, .12), (1, p.glow, 0)]) + lin('ar', [(0, '#fff2d6'), (.5, p.a), (1, p.b)], 0, 0, 1, 1)


def ring(s, t):
    p = s.p
    body = f'<circle cx="64" cy="64" r="30" fill="none" stroke="{p.edge}" stroke-width="15"/><circle cx="64" cy="64" r="30" fill="none" stroke="url(#gr)" stroke-width="9"/><circle cx="64" cy="64" r="30" fill="none" stroke="#fff6c9" stroke-opacity=".5" stroke-width="1.4"/>'
    gems = ''
    for i in range(6):
        ang = math.radians(t * 360 + i * 60)
        x, y = 64 + 30 * math.cos(ang), 64 + 30 * math.sin(ang)
        col = ('#e0102f', '#2fa8ff', '#1fd17a')[i % 3]
        gems += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="6.5" fill="{p.edge}"/><circle cx="{x:.1f}" cy="{y:.1f}" r="4.4" fill="{col}"/><circle cx="{x - 1.5:.1f}" cy="{y - 1.5:.1f}" r="1.3" fill="#ffffff"/>'
    return body + gems, lin('gr', [(0, '#fff3b0'), (.5, '#e0a526'), (1, '#8a5a00')], 0, 0, 1, 1)


def spark(s, t):
    p = s.p
    body, defs = spin(p, t)
    a = t * 360
    for i in range(3):
        ang = a + i * 120 + 40
        pts = []
        for j in range(6):
            r = 30 + (7 if j % 2 else -7)
            q = math.radians(ang + j * 7)
            pts.append(f'{64 + r * math.cos(q):.1f} {64 + r * math.sin(q):.1f}')
        body += f'<path d="M{" L".join(pts)}" fill="none" stroke="#fff8b8" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round"/>'
    return body, defs


def eye(s, t):
    p = s.p
    body, defs = fire(s, t)
    blink = abs(math.cos(t * math.pi))
    ry = max(2.0, 14 * (0.35 + 0.65 * blink))
    body += f'<ellipse cx="64" cy="64" rx="20" ry="{ry + 3:.1f}" fill="{p.edge}"/><ellipse cx="64" cy="64" rx="17" ry="{ry:.1f}" fill="url(#ey)"/><ellipse cx="64" cy="64" rx="3.2" ry="{max(1.5, ry - 2):.1f}" fill="#120000"/><circle cx="58" cy="{64 - ry * .4:.1f}" r="2" fill="#ffffff" fill-opacity=".85"/>'
    return body, defs + rad('ey', [(0, '#fff3a0'), (.6, '#ff9c1a'), (1, '#b82a00')])


def blossom(x, y, r, petal, core, edge, rot0=0):
    out = ''
    for i in range(5):
        a = rot0 + i * 72
        out += f'<g transform="rotate({a:.1f} {x} {y})"><path d="M{x} {y} Q{x - r * .75} {y - r * .7} {x - r * .3} {y - r * 1.1} L{x} {y - r * .85} L{x + r * .3} {y - r * 1.1} Q{x + r * .75} {y - r * .7} {x} {y} Z" fill="{petal}" stroke="{edge}" stroke-width="{r * .14:.2f}" stroke-linejoin="round"/></g>'
    return out + f'<circle cx="{x}" cy="{y}" r="{r * .22:.1f}" fill="{core}"/>'


def petals(s, t):
    p = s.p
    return '<circle cx="64" cy="64" r="40" fill="url(#sg)"/>' + blossom(64, 64, 34, '#ffc2dc', '#ff3d8f', p.edge, t * 72) + star(64, 64, 6, '#ffffff', .9), rad('sg', [(0, p.glow, .35), (1, p.glow, 0)])


def comet(s):
    p = s.p
    tail = f'<path d="M16 16 Q60 52 104 100" fill="none" stroke="{p.edge}" stroke-opacity=".75" stroke-width="13" stroke-linecap="round"/>'
    for w, o, c in ((34, .10, p.c), (24, .2, p.b), (14, .45, p.b), (7, .8, p.a)):
        tail += f'<path d="M16 16 Q60 52 112 108" fill="none" stroke="url(#tl)" stroke-opacity="{o}" stroke-width="{w}" stroke-linecap="round"/>'
    head = f'<circle cx="17" cy="17" r="22" fill="url(#hd)"/><circle cx="17" cy="17" r="11" fill="{p.edge}"/><circle cx="17" cy="17" r="8.5" fill="#ffffff"/><circle cx="14" cy="14" r="3" fill="#ffffff"/>'
    dust = star(52, 30, 4, '#ffffff', .9) + star(30, 58, 3, '#ffffff', .8) + star(80, 70, 3.5, p.a, .9)
    return tail + head + dust, lin('tl', [(0, '#ffffff'), (.3, p.a), (1, p.c, 0)], 0, 0, 1, 1) + rad('hd', [(0, '#ffffff', .9), (.35, p.a, .6), (1, p.glow, 0)])


def orbit(s, t):
    p = s.p
    a = t * 360
    body = f'<circle cx="64" cy="64" r="30" fill="none" stroke="{p.track}" stroke-opacity=".25" stroke-width="3"/><circle cx="64" cy="64" r="9" fill="{p.edge}"/><circle cx="64" cy="64" r="6" fill="{p.b}"/>'
    for i in range(14):
        b = math.radians(a - i * 9)
        x, y = 64 + 30 * math.cos(b), 64 + 30 * math.sin(b)
        body += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{max(1.2, 7 - i * .45):.1f}" fill="{p.a if i < 3 else p.b}" fill-opacity="{1 - i / 15:.2f}"/>'
    x, y = 64 + 30 * math.cos(math.radians(a)), 64 + 30 * math.sin(math.radians(a))
    return body + f'<circle cx="{x:.1f}" cy="{y:.1f}" r="14" fill="{p.glow}" fill-opacity=".25"/><circle cx="{x:.1f}" cy="{y:.1f}" r="6" fill="#ffffff"/>', ''


def runes(s, t):
    p = s.p
    a = t * 360
    ticks = ''.join(rot(f'<path d="M64 24 L64 31" stroke="{p.a}" stroke-width="3" stroke-linecap="round"/>', i * 30) for i in range(12))
    tri = f'<path d="M64 42 L83 75 L45 75 Z M64 86 L45 53 L83 53 Z" fill="none" stroke="{p.a}" stroke-width="2.6" stroke-linejoin="round"/>'
    body = f'<circle cx="64" cy="64" r="44" fill="url(#rg)"/><circle cx="64" cy="64" r="36" fill="none" stroke="{p.edge}" stroke-width="12"/><circle cx="64" cy="64" r="36" fill="none" stroke="{p.b}" stroke-width="6"/><circle cx="64" cy="64" r="36" fill="none" stroke="#ffffff" stroke-opacity=".5" stroke-width="1.2"/>'
    body += rot(ticks, a) + rot(f'<circle cx="64" cy="64" r="24" fill="none" stroke="{p.edge}" stroke-width="6"/>' + tri, -a * 1.5)
    body += '<circle cx="64" cy="64" r="6" fill="#ffffff"/>'
    for i in range(3):
        b = math.radians(a * 2 + i * 120)
        body += star(64 + 36 * math.cos(b), 64 + 36 * math.sin(b), 6, '#ffffff', .95)
    return body, rad('rg', [(0, p.glow, .4), (1, p.glow, 0)])



def solid(s, d, fid='f', rimo=.7, extra=''):
    p = s.p
    return glow(d, p.glow) + f'<path d="{d}" fill="{p.edge}" stroke="{p.edge}" stroke-width="9" stroke-linejoin="round"/><path d="{d}" fill="url(#{fid})"/><path d="{d}" fill="none" stroke="{p.rim}" stroke-opacity="{rimo}" stroke-width="2" stroke-linejoin="round"/>' + extra


flamed = 'M12 8 C40 14 72 32 86 58 C98 82 88 108 64 113 C42 117 24 102 23 84 C22 68 33 58 31 44 C29 31 19 21 12 8 Z'


def flame(s):
    core = 'M40 46 C56 60 70 78 63 97 C56 106 41 101 41 86 C41 74 48 62 40 46 Z'
    tip = 'M58 70 C64 80 66 92 60 100 C55 104 50 98 52 90 C53 84 57 78 58 70 Z'
    return solid(s, flamed, extra=f'<path d="{core}" fill="url(#fc)"/><path d="{tip}" fill="#ffffff" fill-opacity=".8"/>') + star(26, 26, 4, '#fff8d0'), s.fill() + lin('fc', [(0, '#fffbe0'), (1, '#ffb52e')], 0, 0, .4, 1)


shardd = 'M12 8 L60 38 L90 44 L66 58 L80 98 L50 72 L30 106 L30 62 Z'


def shard(s):
    facets = '<path d="M12 8 L50 64 L30 106 M12 8 L66 58 M50 64 L66 58 M50 64 L80 98 M12 8 L30 62 L50 64 M60 38 L66 58" stroke="#ffffff" stroke-opacity=".55" stroke-width="1.4" fill="none" stroke-linejoin="round"/>'
    return solid(s, shardd, extra=facets) + star(22, 24, 5, '#ffffff') + star(70, 50, 3, '#ffffff', .9), s.fill()


def wire(s):
    p = s.p
    o = 'M12 8 L12 94 L36 71 L78 71 Z'
    i = 'M23 32 L23 70 L33 61 L53 61 Z'
    body = glow(o, p.glow, 1.25) + f'<path d="{o}" fill="#07070d" stroke="{p.edge}" stroke-width="12" stroke-linejoin="round"/><path d="{o}" fill="none" stroke="{p.acc}" stroke-width="4.5" stroke-linejoin="round"/>'
    body += f'<path d="{i}" fill="{p.b}" fill-opacity=".35" stroke="{p.b}" stroke-width="3" stroke-linejoin="round"/><path d="{o}" fill="none" stroke="#ffffff" stroke-opacity=".85" stroke-width="1.2" stroke-linejoin="round"/>'
    return body + '<circle cx="12" cy="8" r="3" fill="#ffffff"/>', ''


orbd = 'M12 8 C40 14 92 38 92 74 C92 97 74 112 54 112 C32 112 18 96 20 74 C22 52 23 30 12 8 Z'


def orb(s):
    p = s.p
    dots = ''
    for i, (x, y) in enumerate([(30, 40), (60, 60), (44, 92), (74, 88), (36, 70), (66, 40), (52, 76)]):
        dots += f'<circle cx="{x}" cy="{y}" r="{1.5 if i % 3 else 2.5}" fill="#ffffff" fill-opacity="{.95 if i % 2 else .6}"/>'
    ring_ = '<ellipse cx="56" cy="80" rx="40" ry="10" transform="rotate(-25 56 80)" fill="none" stroke="#f1d6ff" stroke-opacity=".7" stroke-width="2.5"/>'
    return solid(s, orbd, 'ov', .5, dots + ring_) + star(24, 22, 5, '#f3d9ff'), rad('ov', [(0, p.a), (.45, p.b), (1, p.c)], .45, .7, .7)


def spear(s):
    p = s.p
    head = '<path d="M0 0 L36 -22 L29 -8 L62 -6 L62 6 L29 8 L36 22 Z" fill="#000" stroke="' + p.edge + '" stroke-width="8" stroke-linejoin="round"/><path d="M0 0 L36 -22 L29 -8 L62 -6 L62 6 L29 8 L36 22 Z" fill="url(#f)"/>'
    vein = '<path d="M4 0 L58 0 M14 -6 L30 -4 M14 6 L30 4" stroke="#fff6c9" stroke-opacity=".75" stroke-width="1.6" fill="none"/>'
    collar = f'<rect x="60" y="-10" width="12" height="20" rx="3" fill="{p.edge}"/><rect x="62" y="-8" width="8" height="16" rx="2" fill="url(#f)"/>'
    shaft = f'<path d="M72 0 L140 0" stroke="{p.edge}" stroke-width="12" stroke-linecap="round"/><path d="M72 0 L140 0" stroke="#7a3d12" stroke-width="7" stroke-linecap="round"/>'
    gem = '<path d="M38 0 L45 -7 L52 0 L45 7 Z" fill="#3b0008"/><path d="M39.5 0 L45 -5.5 L50.5 0 L45 5.5 Z" fill="url(#rb)"/>'
    g = '<path d="M2 0 L60 0" stroke="#ffcc33" stroke-opacity=".18" stroke-width="40" stroke-linecap="round"/>'
    return diag(g + shaft + head + vein + collar + gem, 9, 9), s.fill() + lin('rb', [(0, '#ff8a9a'), (.5, '#e0102f'), (1, '#6d0012')], 0, 0, 1, 1)


boltd = 'M12 8 L66 34 L50 44 L90 70 L72 76 L100 112 L38 72 L56 64 L20 42 L34 36 Z'


def bolt(s):
    p = s.p
    core = 'M22 16 L58 36 L44 44 L80 68 L66 72 L84 96 L46 70 L60 64 L32 44 L42 38 Z'
    return glow(boltd, p.glow, 1.3) + f'<path d="{boltd}" fill="{p.edge}" stroke="{p.edge}" stroke-width="9" stroke-linejoin="round"/><path d="{boltd}" fill="url(#f)"/><path d="{core}" fill="#ffffff" fill-opacity=".55"/>', s.fill()


def talon(s):
    p = s.p
    d = 'M0 0 Q40 -4 72 -22 Q88 -30 100 -18 Q110 -4 96 8 Q70 24 32 14 Q14 9 0 0 Z'
    claw = f'<path d="{d}" fill="#000" stroke="{p.edge}" stroke-width="9" stroke-linejoin="round"/><path d="{d}" fill="url(#tg)"/>'
    edge_ = '<path d="M4 0 Q40 -2 70 -18" fill="none" stroke="#fff0c0" stroke-opacity=".8" stroke-width="2" stroke-linecap="round"/>'
    scales = ''.join(f'<path d="M{x} {y} q5 6 10 0" fill="none" stroke="#3a0505" stroke-opacity=".6" stroke-width="1.8"/>' for x, y in ((66, -6), (78, -12), (76, 2), (88, -4), (60, 6)))
    knuckle = f'<circle cx="100" cy="-6" r="14" fill="{p.edge}"/><circle cx="100" cy="-6" r="10.5" fill="url(#f)"/><circle cx="97" cy="-9" r="3" fill="#ffffff" fill-opacity=".4"/>'
    g = f'<path d="M2 0 Q40 -4 72 -20" fill="none" stroke="{p.glow}" stroke-opacity=".2" stroke-width="22" stroke-linecap="round"/>'
    return diag(g + knuckle + claw + edge_ + scales, 9, 9), s.fill() + lin('tg', [(0, '#fff6e6'), (.3, '#e9cfa6'), (.75, '#a8231a'), (1, '#4a0505')], 0, 0, 1, 0)


petald = 'M12 8 C50 18 92 46 90 80 C89 98 78 110 64 108 L58 97 L50 108 C33 108 20 94 22 74 C24 52 26 30 12 8 Z'


def petal(s):
    vein = '<path d="M16 14 C34 40 50 70 56 100 M36 52 L28 66 M46 72 L66 70" fill="none" stroke="#ffffff" stroke-opacity=".7" stroke-width="1.8" stroke-linecap="round"/>'
    return solid(s, petald, extra=vein) + blossom(78, 30, 9, '#ffd1e6', '#ff5fa2', '#7a2050', 20) + star(28, 40, 3.5, '#ffffff'), s.fill()


dart = 'M12 8 L90 60 L51 67 L25 103 Z'


def dartarrow(s):
    p = s.p
    return glow(dart, 'shadow') + f'<path d="{dart}" fill="{p.edge}" stroke="{p.edge}" stroke-width="11" stroke-linejoin="round"/><path d="{dart}" fill="{p.a}" stroke="{p.a}" stroke-width="2" stroke-linejoin="round"/>', ''


def flow(s, t):
    p = s.p
    a = t * 360
    span = 110 + 90 * math.sin(t * 2 * math.pi)
    d = arc(64, 64, 30, a, a + span)
    return f'<path d="{d}" fill="none" stroke="{p.edge}" stroke-width="17" stroke-linecap="round"/><path d="{d}" fill="none" stroke="{p.acc}" stroke-width="11" stroke-linecap="round"/>', ''


px = dict(o='#0a0a10', w='#ffffff', s='#d8e2ec', g='#7d8a99', y='#f2c641', d='#a8761a', b='#7a4a22', r='#e5243b', k='#3a2412')
sword = ['oo..............', 'owo.............', 'oswo............', '.oswo...........', '..oswo..........', '...oswo.........', '....oswo........', '.....oswo...oo..', '......oswo.oyo..', '.......osgoyo...', '........ogyo....', '.......oyyrbo...', '......oydoobbo..', '......oo...obbo.', '............oko.', '.............oo.']
glove = ['....oo..........', '...owwo.........', '...owwo.........', '...owwo.........', '...owwooo.......', '...owwowwoo.....', '...owwowwowo....', '.ooowwowwowwo...', 'owwowwwwwwwwo...', 'owwwwwwwwwwwo...', '.owwwwwwwwwwo...', '..owwwwwwwwo....', '...owwwwwwwo....', '....ossssso.....', '....ooooooo.....', '................']


def grid(rows, cell=6, x0=4, y0=4):
    out = ''
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != '.':
                out += f'<rect x="{x0 + i * cell}" y="{y0 + j * cell}" width="{cell + .3}" height="{cell + .3}" fill="{px[ch]}"/>'
    return out


def pxarrow(s):
    return grid(sword), ''


def pxhand(s):
    return grid(glove, 7, 4, 2), ''


def pxbusy(s, t):
    out = ''
    n = 8
    for i in range(n):
        a = math.radians(i * 45)
        x, y = 64 + 26 * math.cos(a) - 6, 64 + 26 * math.sin(a) - 6
        on = (i - int(t * n)) % n
        col = '#f2c641' if on == 0 else '#d8e2ec' if on in (1, 7) else '#4b5563'
        out += f'<rect x="{x - 3:.0f}" y="{y - 3:.0f}" width="18" height="18" fill="#0a0a10"/><rect x="{x:.0f}" y="{y:.0f}" width="12" height="12" fill="{col}"/>'
    return out, ''





def hands(p, style):
    tx, ty, tw, th, tr, ta, tcx, tcy = thumb
    if style == 'mitt':
        shapes = ['<rect x="36" y="8" width="24" height="66" rx="12"/>', '<ellipse cx="68" cy="84" rx="34" ry="29"/>', '<circle cx="38" cy="80" r="14"/>']
        cuff = f'<rect x="46" y="104" width="46" height="16" rx="6" fill="{p.edge}"/><rect x="49" y="107" width="40" height="10" rx="4" fill="{p.acc}"/>'
        lines = f'<path d="M62 64 Q66 74 62 84 M80 62 Q85 72 81 84" stroke="{p.edge}" stroke-opacity=".5" stroke-width="2.6" fill="none" stroke-linecap="round"/>'
    else:
        shapes = [f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"/>' for x, y, w, h, r in fingers] + [f'<rect x="{tx}" y="{ty}" width="{tw}" height="{th}" rx="{tr}" transform="rotate({ta} {tcx} {tcy})"/>']
        cuff = ''
        lines = f'<path d="M55 64 L55 80 M73 68 L73 84 M90 74 L90 88" stroke="{p.edge if style != "outline" else p.a}" stroke-opacity=".5" stroke-width="2.4" stroke-linecap="round"/>'
    sh = ''.join(shapes)
    if p.glow == 'shadow':
        g = '<g transform="translate(1.5 3)">' + ''.join(f'<g fill="none" stroke="#000000" stroke-opacity="{o}" stroke-width="{w}">{sh}</g>' for w, o in ((16, .05), (11, .08), (7, .12))) + '</g>'
    else:
        g = ''.join(f'<g fill="none" stroke="{p.glow}" stroke-opacity="{o}" stroke-width="{w}">{sh}</g>' for w, o in ((20, .05), (13, .1), (8, .18)))
    if style == 'outline':
        out = f'<g fill="{p.acc}" stroke="{p.acc}" stroke-width="11" stroke-linejoin="round">{sh}</g><g fill="{p.edge}" stroke="{p.edge}" stroke-width="3" stroke-linejoin="round">{sh}</g>'
        return g + out + f'<g fill="url(#h)" fill-opacity=".22">{sh}</g>' + lines, lin('h', [(0, p.a), (1, p.b)], 0, 0, .6, 1)
    out = f'<g fill="{p.edge}" stroke="{p.edge}" stroke-width="9" stroke-linejoin="round">{sh}</g>'
    body = f'<g fill="url(#h)">{sh}</g>'
    shine = '<rect x="41" y="13" width="6" height="40" rx="3" fill="#ffffff" fill-opacity=".35"/>'
    return g + out + body + lines + shine + cuff, lin('h', [(0, p.a), (.6, p.b), (1, p.c)], 0, 0, .6, 1)


def nano(s):
    p = s.p
    d = 'M12 8 L84 58 L56 64 L70 98 L56 104 L42 70 L22 88 Z'
    hud = '<path d="M20 26 L44 44 M24 44 L36 52 M30 70 L46 66" stroke="#bdfaff" stroke-opacity=".75" stroke-width="1.4" stroke-linecap="round"/>'
    core = '<path d="M46 52 L54 47 L62 52 L62 61 L54 66 L46 61 Z" fill="#031a20" stroke="#031a20" stroke-width="3" stroke-linejoin="round"/><path d="M48 53 L54 49.5 L60 53 L60 60 L54 63.5 L48 60 Z" fill="url(#nc)"/>'
    return solid(s, d, extra=hud + core) + '<circle cx="12" cy="8" r="2.6" fill="#ffffff"/>', s.fill() + rad('nc', [(0, '#ffffff'), (.4, p.acc), (1, p.b)])


def hudbusy(s, t):
    p = s.p
    out = f'<circle cx="64" cy="64" r="38" fill="none" stroke="{p.edge}" stroke-width="12"/>'
    for i in range(12):
        a0 = t * 360 + i * 30
        on = (i + int(t * 12)) % 12
        out += f'<path d="{arc(64, 64, 38, a0 + 3, a0 + 25)}" fill="none" stroke="{p.acc}" stroke-opacity="{.25 + .75 * (on < 4)}" stroke-width="6"/>'
    a = -t * 720
    out += rot(f'<path d="{arc(64, 64, 24, 0, 120)}" fill="none" stroke="{p.edge}" stroke-width="9" stroke-linecap="round"/><path d="{arc(64, 64, 24, 0, 120)}" fill="none" stroke="{p.a}" stroke-width="4" stroke-linecap="round"/><path d="{arc(64, 64, 24, 180, 300)}" fill="none" stroke="{p.edge}" stroke-width="9" stroke-linecap="round"/><path d="{arc(64, 64, 24, 180, 300)}" fill="none" stroke="{p.a}" stroke-width="4" stroke-linecap="round"/>', a)
    out += f'<path d="M58 60 L64 56 L70 60 L70 68 L64 72 L58 68 Z" fill="{p.edge}"/><path d="M60 61 L64 58.5 L68 61 L68 67 L64 69.5 L60 67 Z" fill="{p.acc}" fill-opacity="{.6 + .4 * math.sin(t * 2 * math.pi)}"/>'
    return out, ''


def comic(s):
    d = 'M12 8 L12 96 L34 76 L50 110 L66 102 L50 70 L80 70 Z'
    dots = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#e8590c" fill-opacity=".55"/>' for x, y, r in ((22, 60, 2.6), (28, 68, 2.2), (22, 72, 2.4), (34, 62, 1.6), (28, 80, 2.8), (20, 86, 2.2), (40, 72, 1.4), (34, 90, 1.8)))
    shine = '<path d="M18 22 L18 50" stroke="#ffffff" stroke-width="4" stroke-linecap="round"/>'
    burst = ''.join(f'<path d="M{86 + 9 * math.cos(math.radians(a)):.1f} {22 + 9 * math.sin(math.radians(a)):.1f} L{86 + 17 * math.cos(math.radians(a)):.1f} {22 + 17 * math.sin(math.radians(a)):.1f}" stroke="#111111" stroke-width="4" stroke-linecap="round"/>' for a in range(0, 360, 45))
    body = f'<path d="{d}" fill="#111111" stroke="#111111" stroke-width="12" stroke-linejoin="round"/><path d="{d}" fill="url(#f)"/>' + dots + shine
    return f'<g transform="translate(3 4)"><path d="{d}" fill="#111111" fill-opacity=".85" stroke="#111111" stroke-width="12" stroke-linejoin="round"/></g>' + body + burst, s.fill()


def powburst(s, t):
    k_ = 1 + .12 * math.sin(t * 4 * math.pi)
    pts = []
    for i in range(20):
        a = math.radians(i * 18 + t * 90)
        r = (38 if i % 2 == 0 else 24) * k_
        pts.append(f'{64 + r * math.cos(a):.1f},{64 + r * math.sin(a):.1f}')
    pl = ' '.join(pts)
    dots = ''.join(f'<circle cx="{64 + r * math.cos(math.radians(a + t * 90)):.1f}" cy="{64 + r * math.sin(math.radians(a + t * 90)):.1f}" r="2.2" fill="#e8590c" fill-opacity=".6"/>' for a in range(0, 360, 40) for r in (12, 18))
    return f'<g transform="translate(3 4)"><polygon points="{pl}" fill="#111111" stroke="#111111" stroke-width="8" stroke-linejoin="round"/></g><polygon points="{pl}" fill="#111111" stroke="#111111" stroke-width="8" stroke-linejoin="round"/><polygon points="{pl}" fill="#ffd43b"/>' + dots + '<circle cx="64" cy="64" r="9" fill="#111111"/><circle cx="64" cy="64" r="6" fill="#e03131"/>', ''


vx = dict(o='#120a24', a='#c8f7ff', b='#5fd4ff', c='#2b8cff', d='#7b3fe4', e='#4a1fa0', w='#ffffff', m='#ff5fd2')
vxarrowrows = ['o...............', 'oo..............', 'oao.............', 'oabo............', 'oabbo...........', 'oabbco..........', 'oabbcco.........', 'oabbccdo........', 'oabbccddo.......', 'oabbccdddo......', 'oabbcooooooo....', 'oabo.obdo.......', 'oao..obddo......', 'oo....obdo......', 'o.....obddo.....', '.......ooo......']
vxglove = ['....oo..........', '...oaao.........', '...oabo.........', '...oabo.........', '...oaboooo......', '...oabobboo.....', '...oabobbobo....', '.oooabobbobbo...', 'oaaoabbbbbbbo...', 'oabbbbbbbbbco...', '.obbbbbbbbbco...', '..obbbbbbbco....', '...obcccccdo....', '....oddddddo....', '....ooooooo.....', '................']


def vgrid(rows, cell=6, x0=4, y0=4):
    out = ''
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != '.':
                c = vx[ch]
                out += f'<rect x="{x0 + i * cell}" y="{y0 + j * cell}" width="{cell + .3}" height="{cell + .3}" fill="{c}"/>'
                if ch not in 'ow':
                    out += f'<rect x="{x0 + i * cell}" y="{y0 + j * cell}" width="{cell + .3}" height="1.6" fill="#ffffff" fill-opacity=".35"/>'
    return out


def vxarrow(s):
    return vgrid(vxarrowrows), ''


def vxhand(s):
    return vgrid(vxglove, 7, 4, 2), ''


def cube(x, y, z, top, left, right):
    return f'<path d="M{x} {y - z} L{x + z} {y - z / 2} L{x} {y} L{x - z} {y - z / 2} Z" fill="{top}" stroke="#120a24" stroke-width="2.5" stroke-linejoin="round"/><path d="M{x - z} {y - z / 2} L{x} {y} L{x} {y + z} L{x - z} {y + z / 2} Z" fill="{left}" stroke="#120a24" stroke-width="2.5" stroke-linejoin="round"/><path d="M{x} {y} L{x + z} {y - z / 2} L{x + z} {y + z / 2} L{x} {y + z} Z" fill="{right}" stroke="#120a24" stroke-width="2.5" stroke-linejoin="round"/>'


def vxbusy(s, t):
    out = ''
    cols = [('#c8f7ff', '#5fd4ff', '#2b8cff'), ('#e9d5ff', '#7b3fe4', '#4a1fa0'), ('#ffd6f5', '#ff5fd2', '#b0208f')]
    for i in range(3):
        x = 34 + 30 * i
        lift = 10 * max(0.0, math.sin((t * 3 - i / 3) * 2 * math.pi))
        out += cube(x, 76 - lift, 14, *cols[i])
    return out, ''


def tactical(s):
    p = s.p
    d = 'M12 8 L12 94 L32 76 L46 106 L60 100 L46 70 L74 70 Z'
    camo = ''.join(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}" fill-opacity=".9"/>' for x, y, w, h, c in ((14, 30, 10, 6, '#3d4a2a'), (20, 46, 8, 8, '#1f2616'), (14, 62, 12, 6, '#6b7a45'), (28, 58, 8, 6, '#3d4a2a'), (32, 68, 6, 4, '#1f2616'), (20, 78, 6, 8, '#6b7a45'), (40, 76, 6, 6, '#3d4a2a'), (46, 88, 6, 6, '#1f2616')))
    clip = f'<clipPath id="tc"><path d="{d}"/></clipPath>'
    body = f'<path d="{d}" fill="{p.edge}" stroke="{p.edge}" stroke-width="10" stroke-linejoin="round"/><path d="{d}" fill="url(#f)"/><g clip-path="url(#tc)">{camo}</g><path d="{d}" fill="none" stroke="{p.acc}" stroke-opacity=".9" stroke-width="2" stroke-linejoin="round"/>'
    dot = f'<circle cx="12" cy="8" r="3.2" fill="{p.acc}"/>'
    return glow(d, 'shadow') + body + dot, s.fill() + clip


def radar(s, t):
    p = s.p
    a = t * 360
    sweep = f'<path d="M64 64 L{64 + 34 * math.cos(math.radians(a)):.1f} {64 + 34 * math.sin(math.radians(a)):.1f} A34 34 0 0 0 {64 + 34 * math.cos(math.radians(a - 55)):.1f} {64 + 34 * math.sin(math.radians(a - 55)):.1f} Z" fill="{p.acc}" fill-opacity=".35"/>'
    out = f'<circle cx="64" cy="64" r="38" fill="#0e120a" stroke="{p.edge}" stroke-width="8"/><circle cx="64" cy="64" r="34" fill="none" stroke="{p.acc}" stroke-opacity=".7" stroke-width="2.5"/><circle cx="64" cy="64" r="22" fill="none" stroke="{p.acc}" stroke-opacity=".35" stroke-width="1.6"/><path d="M64 30 L64 98 M30 64 L98 64" stroke="{p.acc}" stroke-opacity=".3" stroke-width="1.4"/>' + sweep
    out += f'<path d="M64 64 L{64 + 34 * math.cos(math.radians(a)):.1f} {64 + 34 * math.sin(math.radians(a)):.1f}" stroke="{p.acc}" stroke-width="2.6"/>'
    for bx, by, ba in ((80, 50, 40), (50, 82, 200), (46, 46, 300)):
        fade = ((a - ba) % 360) / 360
        out += f'<circle cx="{bx}" cy="{by}" r="3.2" fill="{p.acc}" fill-opacity="{max(0.0, 1 - fade * 1.6):.2f}"/>'
    return out, ''


def wand(s):
    stick = '<path d="M34 0 L132 0" stroke="#4d1030" stroke-width="12" stroke-linecap="round"/><path d="M34 0 L132 0" stroke="url(#wd)" stroke-width="7" stroke-linecap="round"/>'
    ribbon = '<path d="M44 -4 Q52 -16 58 -4 Q64 8 72 -4" fill="none" stroke="#7ad7ff" stroke-width="3.2" stroke-linecap="round"/>'
    pts = ' '.join(f'{16 + (20 if i % 2 == 0 else 8.5) * math.cos(math.radians(i * 36 - 90)):.1f},{(20 if i % 2 == 0 else 8.5) * math.sin(math.radians(i * 36 - 90)):.1f}' for i in range(10))
    st = f'<g transform="rotate(-45 16 0)"><polygon points="{pts}" fill="#4d1030" stroke="#4d1030" stroke-width="7" stroke-linejoin="round"/><polygon points="{pts}" fill="url(#ws)"/><circle cx="12" cy="-5" r="3" fill="#ffffff" fill-opacity=".85"/></g>'
    g = '<circle cx="16" cy="0" r="30" fill="url(#wa)"/>'
    heart = '<path d="M0 4 C-6 -2 -2 -8 2 -4 C6 -8 10 -2 4 4 L2 6 Z"'
    hearts = f'<g transform="translate(48 30) scale(1.3)">{heart} fill="#ff5fa2" stroke="#4d1030" stroke-width="1.4"/></g><g transform="translate(26 50)">{heart} fill="#ffd1e6" stroke="#4d1030" stroke-width="1.2"/></g>'
    defs = lin('wd', [(0, '#ffffff'), (1, '#ffb3d9')]) + lin('ws', [(0, '#fff7c2'), (.6, '#ffd43b'), (1, '#ff9f1c')], 0, 0, 1, 1) + rad('wa', [(0, '#ff7ab8', .5), (1, '#ff7ab8', 0)])
    return diag(g + stick + ribbon + st, 9, 9) + hearts + star(70, 20, 4, '#ffffff'), defs


def hearts(s, t):
    out = ''
    heart = 'M0 5 C-8 -2 -3 -10 2 -5 C7 -10 12 -2 4 5 L2 7.5 Z'
    for i in range(6):
        a = math.radians(i * 60 + t * 360)
        x, y = 64 + 30 * math.cos(a), 64 + 30 * math.sin(a)
        sc = 1.6 + .5 * math.sin(t * 2 * math.pi + i)
        col = ('#ff5fa2', '#ffb3d9', '#b197fc')[i % 3]
        out += f'<g transform="translate({x:.1f} {y:.1f}) scale({sc:.2f})"><path d="{heart}" fill="{col}" stroke="#4d1030" stroke-width="1.6" stroke-linejoin="round"/></g>'
    out += star(64, 64, 10 + 3 * math.sin(t * 4 * math.pi), '#ffd43b')
    return out, ''


def raygun(s):
    barrel = '<path d="M0 0 L40 -7 L40 7 Z" fill="#0d1020"/><path d="M3 0 L38 -4.5 L38 4.5 Z" fill="url(#rgb)"/>'
    rings = ''.join(f'<rect x="{x}" y="-10" width="5" height="20" rx="2" fill="#0d1020"/><rect x="{x + 1}" y="-8.5" width="3" height="17" rx="1.5" fill="url(#rgr)"/>' for x in (14, 24, 34))
    body = '<path d="M40 -14 Q66 -20 82 -10 L84 10 Q66 18 40 14 Z" fill="#0d1020"/><path d="M42 -11.5 Q66 -17 80 -8 L81.5 8 Q66 15 42 11.5 Z" fill="url(#rgh)"/><path d="M46 -9 Q64 -13 76 -6" stroke="#ffffff" stroke-opacity=".7" stroke-width="2.4" fill="none" stroke-linecap="round"/>'
    bulb = '<circle cx="62" cy="0" r="9" fill="#0d1020"/><circle cx="62" cy="0" r="6.5" fill="url(#rgo)"/><circle cx="60" cy="-2.5" r="2" fill="#ffffff"/>'
    fin = '<path d="M76 -10 L96 -24 L90 -6 Z" fill="#0d1020"/><path d="M78 -10 L92 -20 L88 -7 Z" fill="#ff5f5f"/><path d="M76 10 L96 24 L90 6 Z" fill="#0d1020"/><path d="M78 10 L92 20 L88 7 Z" fill="#ff5f5f"/>'
    grip = '<path d="M66 10 L76 40 Q78 46 70 46 L62 46 Q56 46 56 40 L54 12 Z" fill="#0d1020"/><path d="M64 12 L72 38 Q73 42 69 42 L63 42 Q59 42 59 38 L57 13 Z" fill="url(#rgg)"/>'
    defs = lin('rgb', [(0, '#ffffff'), (1, '#9aa7c7')]) + lin('rgr', [(0, '#ffe08a'), (1, '#d08a00')]) + lin('rgh', [(0, '#ff8a8a'), (.5, '#e5243b'), (1, '#7a0b18')]) + rad('rgo', [(0, '#ffffff'), (.4, '#7df9ff'), (1, '#0a6bd6')]) + lin('rgg', [(0, '#5d6b8a'), (1, '#1d2335')])
    glo = '<circle cx="2" cy="0" r="7" fill="#7df9ff" fill-opacity=".5"/><circle cx="2" cy="0" r="3" fill="#ffffff"/>'
    return diag(grip + fin + body + barrel + rings + bulb + glo, 10, 10), defs


def rocket(s):
    hull = '<path d="M48 6 Q66 26 66 58 L66 82 L30 82 L30 58 Q30 26 48 6 Z" fill="#0d1020"/><path d="M48 11 Q62 29 62 58 L62 79 L34 79 L34 58 Q34 29 48 11 Z" fill="url(#rkh)"/>'
    nose = '<path d="M48 6 Q58 17 62 30 L34 30 Q38 17 48 6 Z" fill="#e5243b"/>'
    win = '<circle cx="48" cy="46" r="10" fill="#0d1020"/><circle cx="48" cy="46" r="7" fill="url(#rkw)"/><circle cx="45.5" cy="43.5" r="2.2" fill="#ffffff"/>'
    fins = '<path d="M30 60 L14 84 L30 84 Z" fill="#0d1020"/><path d="M31 64 L18 82 L31 82 Z" fill="#e5243b"/><path d="M66 60 L82 84 L66 84 Z" fill="#0d1020"/><path d="M65 64 L78 82 L65 82 Z" fill="#e5243b"/>'
    flame = '<path d="M36 84 Q48 124 60 84 Z" fill="#ff8a1f"/><path d="M41 84 Q48 110 55 84 Z" fill="#ffe066"/>'
    shine = '<path d="M40 30 Q37 48 38 72" stroke="#ffffff" stroke-opacity=".75" stroke-width="3" fill="none" stroke-linecap="round"/>'
    defs = lin('rkh', [(0, '#ffffff'), (.5, '#dfe6f2'), (1, '#8c99b5')], 0, 0, 1, 0) + rad('rkw', [(0, '#bff4ff'), (1, '#2b6cd6')])
    return flame + fins + hull + nose + win + shine, defs


def vaxe(s):
    shaft = '<path d="M20 0 L146 0" stroke="#1a0f08" stroke-width="13" stroke-linecap="round"/><path d="M20 0 L146 0" stroke="url(#vw)" stroke-width="8" stroke-linecap="round"/>'
    wraps = ''.join(f'<path d="M{x} -6 L{x + 6} 6" stroke="#2a1608" stroke-width="2.4"/>' for x in range(96, 140, 7))
    spike = '<path d="M0 0 L26 -6 L26 6 Z" fill="#11141a"/><path d="M4 0 L24 -3.5 L24 3.5 Z" fill="url(#vs)"/>'
    head = '<path d="M30 -6 Q40 -40 66 -40 Q56 -20 58 -6 Z" fill="#11141a"/><path d="M33 -7 Q42 -35 62 -37 Q54 -20 55 -7 Z" fill="url(#vs)"/><path d="M30 6 Q40 40 66 40 Q56 20 58 6 Z" fill="#11141a"/><path d="M33 7 Q42 35 62 37 Q54 20 55 7 Z" fill="url(#vs)"/>'
    edge = '<path d="M41 -32 Q50 -37 60 -37 M41 32 Q50 37 60 37" stroke="#ffffff" stroke-width="2" fill="none" stroke-linecap="round"/>'
    rune = '<path d="M44 -20 L48 -14 L44 -8 M47 -20 L47 -8 M44 12 L50 18 M47 10 L47 22" stroke="#7df9ff" stroke-width="1.8" fill="none" stroke-linecap="round"/>'
    collar = '<rect x="26" y="-9" width="34" height="18" rx="4" fill="#11141a"/><rect x="28" y="-7" width="30" height="14" rx="3" fill="url(#vg)"/>'
    defs = lin('vw', [(0, '#c58a52'), (1, '#6b3d1a')]) + lin('vs', [(0, '#ffffff'), (.5, '#c7d0db'), (1, '#6c7889')], 0, 0, 1, 1) + lin('vg', [(0, '#ffe08a'), (1, '#a86b00')])
    return diag(shaft + wraps + head + edge + rune + collar + spike, 10, 10), defs


def vshield(s):
    planks = '<circle cx="48" cy="58" r="40" fill="#11141a"/><circle cx="48" cy="58" r="35" fill="url(#vp)"/>'
    lines = ''.join(f'<path d="M{x} 25 L{x} 91" stroke="#5a3214" stroke-opacity=".6" stroke-width="1.6"/>' for x in (34, 48, 62))
    paint = '<path d="M48 58 L48 23 A35 35 0 0 1 83 58 Z" fill="#c92a2a" fill-opacity=".85"/><path d="M48 58 L48 93 A35 35 0 0 1 13 58 Z" fill="#c92a2a" fill-opacity=".85"/>'
    rim = '<circle cx="48" cy="58" r="35" fill="none" stroke="url(#vr)" stroke-width="5"/>'
    rivets = ''.join(f'<circle cx="{48 + 35 * math.cos(math.radians(a)):.1f}" cy="{58 + 35 * math.sin(math.radians(a)):.1f}" r="2" fill="#ffe08a"/>' for a in range(0, 360, 30))
    boss = '<circle cx="48" cy="58" r="12" fill="#11141a"/><circle cx="48" cy="58" r="9.5" fill="url(#vb)"/><circle cx="45" cy="55" r="3" fill="#ffffff" fill-opacity=".8"/>'
    tipm = '<path d="M48 4 L54 20 L42 20 Z" fill="#11141a"/><path d="M48 9 L51.5 18 L44.5 18 Z" fill="#dfe6ee"/>'
    defs = lin('vp', [(0, '#d99a5b'), (1, '#8a5022')]) + lin('vr', [(0, '#e6edf5'), (1, '#6c7889')], 0, 0, 1, 1) + rad('vb', [(0, '#ffffff'), (.5, '#c7d0db'), (1, '#5a6573')], .4, .4, .6)
    return tipm + planks + lines + paint + rim + rivets + boss, defs


def feather(s):
    d = 'M0 0 Q30 -26 92 -14 Q110 -8 120 0 Q110 8 92 14 Q30 26 0 0 Z'
    body = f'<path d="{d}" fill="#2a0600" stroke="#2a0600" stroke-width="6" stroke-linejoin="round"/><path d="{d}" fill="url(#ff)"/>'
    barbs = ''.join(f'<path d="M{x} 0 Q{x + 10} {-11 + abs(x - 60) / 9} {x + 22} {-12 + abs(x - 60) / 8} M{x} 0 Q{x + 10} {11 - abs(x - 60) / 9} {x + 22} {12 - abs(x - 60) / 8}" stroke="#fff3a0" stroke-opacity=".55" stroke-width="1.4" fill="none"/>' for x in range(12, 96, 12))
    quill = '<path d="M0 0 L132 0" stroke="#fff6c9" stroke-width="2.2" stroke-linecap="round"/><path d="M118 0 L140 0" stroke="#2a0600" stroke-width="5" stroke-linecap="round"/><path d="M118 0 L140 0" stroke="#ffe8b0" stroke-width="2.5" stroke-linecap="round"/>'
    sparks = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#ffd34d"/>' for x, y, r in ((30, -24, 2.4), (52, 24, 2), (78, -22, 1.6), (20, 18, 1.4)))
    g = '<path d="M2 0 Q30 -20 92 -10" fill="none" stroke="#ff6a00" stroke-opacity=".25" stroke-width="26" stroke-linecap="round"/>'
    defs = lin('ff', [(0, '#fff3a0'), (.35, '#ff8a1f'), (.75, '#e5243b'), (1, '#7a0b18')], 0, 0, 1, 0)
    return diag(g + body + barbs + quill + sparks, 9, 9), defs


def flameorb(s):
    out = '<path d="M48 4 C60 20 74 30 74 56 C74 76 62 90 48 90 C34 90 22 76 22 56 C22 38 34 28 38 14 C42 24 46 26 48 4 Z" fill="#2a0600"/>'
    out += '<path d="M48 10 C58 24 70 34 70 56 C70 73 60 86 48 86 C36 86 26 73 26 56 C26 40 36 32 39 21 C43 29 46 29 48 10 Z" fill="url(#fo)"/>'
    out += '<path d="M48 40 C54 50 60 56 60 66 C60 76 54 82 48 82 C42 82 36 76 36 66 C36 58 42 54 48 40 Z" fill="url(#fi)"/>'
    out += '<circle cx="48" cy="68" r="6" fill="#ffffff" fill-opacity=".85"/>'
    defs = lin('fo', [(0, '#ffd34d'), (.5, '#ff6a00'), (1, '#b3120f')]) + lin('fi', [(0, '#ffffff'), (1, '#ffd34d')])
    return out, defs


def crysword(s):
    blade = '<path d="M0 0 L22 -9 L88 -7 L88 7 L22 9 Z" fill="#071c3d"/><path d="M4 0 L23 -6.5 L86 -5 L86 5 L23 6.5 Z" fill="url(#cb)"/><path d="M6 0 L86 0" stroke="#ffffff" stroke-opacity=".8" stroke-width="1.4"/>'
    facets = ''.join(f'<path d="M{x} -6 L{x + 8} 0 L{x} 6" stroke="#ffffff" stroke-opacity=".35" stroke-width="1" fill="none"/>' for x in range(28, 84, 12))
    guard = '<path d="M86 -4 L96 -26 L104 -22 L98 -2 L98 2 L104 22 L96 26 L86 4 Z" fill="#071c3d"/><path d="M88 -3 L96.5 -22 L101 -20 L95.5 -2 L95.5 2 L101 20 L96.5 22 L88 3 Z" fill="url(#cg)"/>'
    gem = '<path d="M90 0 L96 -7 L102 0 L96 7 Z" fill="#071c3d"/><path d="M91.5 0 L96 -5 L100.5 0 L96 5 Z" fill="url(#cm)"/>'
    grip = '<rect x="102" y="-6" width="32" height="12" rx="4" fill="#071c3d"/><rect x="104" y="-4" width="28" height="8" rx="3" fill="#3a2a8f"/>' + ''.join(f'<path d="M{x} -4 L{x + 3} 4" stroke="#bff3ff" stroke-opacity=".6" stroke-width="1.4"/>' for x in range(107, 131, 5))
    pom = '<circle cx="138" cy="0" r="7" fill="#071c3d"/><circle cx="138" cy="0" r="4.8" fill="url(#cm)"/>'
    g = '<path d="M2 0 L86 0" stroke="#6fd8ff" stroke-opacity=".25" stroke-width="24" stroke-linecap="round"/>'
    defs = lin('cb', [(0, '#ffffff'), (.4, '#bff3ff'), (1, '#4aa8ff')], 0, 0, 0, 1) + lin('cg', [(0, '#fff3b0'), (1, '#c58a00')]) + lin('cm', [(0, '#ffb3f0'), (.5, '#d63aff'), (1, '#5b1fb8')], 0, 0, 1, 1)
    return diag(g + blade + facets + guard + gem + grip + pom, 9, 9) + star(30, 18, 5, '#ffffff'), defs


def gem(s):
    out = '<path d="M48 6 L72 28 L64 76 L48 92 L32 76 L24 28 Z" fill="#071c3d"/>'
    out += '<path d="M48 11 L68 30 L61 74 L48 87 L35 74 L28 30 Z" fill="url(#gg)"/>'
    out += '<path d="M48 11 L48 87 M28 30 L68 30 M35 74 L61 74 M28 30 L48 52 L68 30 M35 74 L48 52 L61 74" stroke="#ffffff" stroke-opacity=".45" stroke-width="1.4" fill="none"/>'
    out += '<path d="M36 22 L44 15" stroke="#ffffff" stroke-width="3" stroke-linecap="round"/>' + star(74, 18, 5, '#ffffff') + star(20, 62, 3.5, '#bff3ff')
    defs = lin('gg', [(0, '#e0f7ff'), (.45, '#6fd8ff'), (1, '#2f3bd6')], 0, 0, 1, 1)
    return out, defs


def lance(s):
    tip = '<path d="M0 0 L34 -9 L34 9 Z" fill="#0b0e14"/><path d="M4 0 L32 -6 L32 6 Z" fill="url(#lt)"/>'
    core = '<path d="M6 0 L30 0" stroke="#ffffff" stroke-width="2"/>'
    body = '<path d="M32 -12 L72 -10 L80 -16 L92 -16 L92 16 L80 16 L72 10 L32 12 Z" fill="#0b0e14"/><path d="M34 -9.5 L72 -7.5 L80.5 -13 L89.5 -13 L89.5 13 L80.5 13 L72 7.5 L34 9.5 Z" fill="url(#lb)"/>'
    vents = ''.join(f'<rect x="{x}" y="-5" width="3" height="10" rx="1" fill="#0b0e14"/>' for x in (44, 51, 58))
    light = '<rect x="78" y="-4" width="10" height="8" rx="2" fill="#0b0e14"/><rect x="79.5" y="-2.5" width="7" height="5" rx="1.5" fill="#ff3b5c"/>'
    shaft = '<path d="M92 0 L142 0" stroke="#0b0e14" stroke-width="11" stroke-linecap="round"/><path d="M92 0 L142 0" stroke="url(#ls)" stroke-width="6" stroke-linecap="round"/>'
    g = '<path d="M2 0 L32 0" stroke="#ff3b5c" stroke-opacity=".3" stroke-width="22" stroke-linecap="round"/>'
    defs = lin('lt', [(0, '#ffffff'), (1, '#ff8a9a')], 0, 0, 0, 1) + lin('lb', [(0, '#f1f3f7'), (.5, '#a9b3c4'), (1, '#4b5563')], 0, 0, 0, 1) + lin('ls', [(0, '#5d6b78'), (1, '#1d232b')])
    return diag(g + shaft + body + vents + light + tip + core, 9, 9), defs


def mechfist(s):
    out = '<rect x="36" y="4" width="22" height="50" rx="7" fill="#0b0e14"/><rect x="39" y="7" width="16" height="44" rx="5" fill="url(#mf)"/>'
    out += '<path d="M39 22 L55 22 M39 36 L55 36" stroke="#0b0e14" stroke-width="2.4"/>'
    out += '<rect x="24" y="44" width="58" height="46" rx="12" fill="#0b0e14"/><rect x="27" y="47" width="52" height="40" rx="10" fill="url(#mf)"/>'
    out += ''.join(f'<rect x="{x}" y="47" width="12" height="16" rx="4" fill="#0b0e14" fill-opacity=".35"/>' for x in (58, 70))
    out += '<circle cx="53" cy="72" r="7" fill="#0b0e14"/><circle cx="53" cy="72" r="4.5" fill="#ff3b5c"/><circle cx="51.5" cy="70.5" r="1.4" fill="#ffffff"/>'
    out += '<rect x="34" y="88" width="40" height="14" rx="4" fill="#0b0e14"/><rect x="37" y="90.5" width="34" height="9" rx="3" fill="#ff3b5c"/>'
    out += '<rect x="42" y="10" width="4" height="34" rx="2" fill="#ffffff" fill-opacity=".55"/>'
    defs = lin('mf', [(0, '#f1f3f7'), (.5, '#a9b3c4'), (1, '#4b5563')], 0, 0, 1, 1)
    return out, defs


packs = [
    pack('fluent', 'Fluent Light', 'Clean, tailless and modern, in white', pal('#ffffff', '#ffffff', '#e9e9ee', '#000000', '#ffffff', 'shadow', '#2b88ff', '#2b88ff'), dartarrow, None, flow,
         kit=dict(rz='line', ib='bar', cr='scope', pen='stylus')),
    pack('fluentdark', 'Fluent Dark', 'Clean, tailless and modern, in black', pal('#111114', '#111114', '#000000', '#ffffff', '#3a3a40', 'shadow', '#4cc2ff', '#4cc2ff'), dartarrow, None, flow,
         kit=dict(rz='line', ib='bar', cr='scope', pen='stylus')),
    pack('arcane', 'Arcane Staff', 'A sorcerer\'s staff crowned with a glowing emerald', pal('#8dffc4', '#18c97a', '#04563a', '#03140d', '#d9ffe9', '#2dff9a', '#2dff9a', '#18c97a'), staff, None, runes, (9, 9), .84,
         kit=dict(rz='diamond', ib='blade', cr='scope', pen='quill')),
    pack('ronin', 'Ronin', 'A katana pointer with a spinning shuriken', pal('#ffffff', '#c3ccd6', '#6f7b88', '#0b0d12', '#ffffff', '#ff4f5e', '#d61f2c'), katana, None, shuriken, (9, 9), .84,
         kit=dict(hand='outline', rz='line', ib='bar', cr='scope', no='stop', pen='stylus')),
    pack('inferno', 'Inferno', 'A living flame with a burning ring', pal('#fff3a0', '#ff8a1f', '#b3120f', '#2a0600', '#fff6c9', '#ff6a00', '#ffd34d'), flame, None, fire, (12, 8), .74,
         kit=dict(hand='mitt', rz='shard')),
    pack('frost', 'Frost', 'A jagged ice shard and a turning snowflake', pal('#ffffff', '#7fe3ff', '#2f6bff', '#071c3d', '#ffffff', '#6fd8ff', '#bff3ff'), shard, None, flake, (12, 8), .74,
         kit=dict(rz='shard', ib='blade', cr='diamond', pen='stylus')),
    pack('neon', 'Neon Pulse', 'Wireframe neon in cyan and magenta', pal('#7af7ff', '#ff2bd6', '#2b0040', '#05050a', '#ffffff', '#ff2bd6', '#2bf3ff', '#2bf3ff'), wire, None, neonbusy,
         kit=dict(hand='outline', rz='line', ib='bar', cr='scope', no='stop', pen='stylus')),
    pack('void', 'Void', 'A ringed dark-matter orb and a black hole', pal('#c792ff', '#5b1fb8', '#12021f', '#050008', '#e7c8ff', '#9d4dff', '#ffffff', '#9d4dff'), orb, None, hole, (12, 8), .74,
         kit=dict(hand='mitt', rz='rounded', ib='blade', cr='diamond', pen='quill')),
    pack('royal', 'Royal Gold', 'A golden spear set with a ruby', pal('#fff3b0', '#e0a526', '#8a5a00', '#2a1800', '#fff9dd', '#ffcc33', '#e0102f'), spear, None, ring, (9, 9), .84,
         kit=dict(rz='diamond', cr='diamond', pen='quill')),
    pack('volt', 'Volt', 'A lightning bolt pointer with a spark ring', pal('#fffbd1', '#ffd400', '#b38600', '#0a0e18', '#ffffff', '#ffe600', '#ffe94d', '#ffe600'), bolt, None, spark, (12, 8), .74,
         kit=dict(hand='outline', rz='shard', ib='bar', cr='scope', no='stop', pen='stylus')),
    pack('dragon', 'Dragon Talon', 'A hooked dragon claw and a burning eye', pal('#ff7a5c', '#c81d1d', '#4a0505', '#1a0202', '#ffcf6a', '#ff3b1f', '#ffcf6a'), talon, None, eye, (9, 9), .84,
         kit=dict(rz='shard', ib='blade', no='stop')),
    pack('sakura', 'Sakura', 'A soft petal pointer in bloom', pal('#fff0f7', '#ff9ccf', '#e0559a', '#4d1030', '#ffffff', '#ff7ab8', '#ff3d8f'), petal, None, petals, (12, 8), .74,
         kit=dict(hand='mitt', rz='rounded', pen='quill')),
    pack('comet', 'Comet', 'A blazing comet with a cosmic tail', pal('#bff4ff', '#5b8cff', '#3a1a8f', '#050818', '#ffffff', '#7ab8ff', '#bff4ff', '#5b8cff'), comet, None, orbit, (6, 6), .8,
         kit=dict(hand='mitt', rz='line', ib='bar', cr='scope', pen='stylus')),
    pack('pixel', '8-Bit Hero', 'Every pointer drawn in retro pixels', pal('#f2c641', '#d8e2ec', '#7d8a99', '#0a0a10', '#ffffff', '#f2c641', '#e5243b', '#4b5563'), pxarrow, pxhand, pxbusy, (5, 5), .8),
    pack('nanotech', 'Nano Suit', 'A superhero-tech pointer with a glowing core and HUD rings', pal('#e9fdff', '#8fdcef', '#2c6d85', '#041015', '#ffffff', '#3ee6ff', '#3ee6ff', '#3ee6ff'), nano, None, hudbusy, (12, 8), .74,
         kit=dict(hand='outline', rz='line', ib='bar', cr='scope', no='stop', pen='stylus')),
    pack('comic', 'Comic Hero', 'Bold comic-book ink with halftone dots and a spinning burst', pal('#fff3a0', '#ffd43b', '#f59f00', '#111111', '#ffffff', 'shadow', '#e03131', '#ffd43b'), comic, None, powburst, (12, 8), .74,
         kit=dict(hand='mitt', rz='solid', ib='serif', cr='ring', no='stop', pen='pencil')),
    pack('voxel', 'Voxel', 'Chunky block pixels with a bouncing cube loader', pal('#c8f7ff', '#5fd4ff', '#2b8cff', '#120a24', '#ffffff', '#5fd4ff', '#ff5fd2', '#7b3fe4'), vxarrow, vxhand, vxbusy, (5, 5), .8,
         kit=dict(rz='solid', ib='bar', cr='diamond', no='stop'), htip=(35, 9), hsc=.8),
    pack('tactical', 'Tactical Ops', 'Military camo pointer with a radar sweep and scope', pal('#a3b18a', '#6b7a45', '#3d4a2a', '#0b0e08', '#d7e3b5', 'shadow', '#9dff3c', '#9dff3c'), tactical, None, radar, (12, 8), .74,
         kit=dict(hand='outline', rz='line', ib='bar', cr='scope', no='stop', pen='stylus')),
    pack('magical', 'Magical Girl', 'A star wand with hearts and sparkles, anime style', pal('#fff0f7', '#ffb3d9', '#ff5fa2', '#4d1030', '#ffffff', '#ff7ab8', '#ffd43b', '#ff5fa2'), wand, None, hearts, (9, 9), .84,
         kit=dict(hand='mitt', rz='rounded', ib='blade', cr='diamond', pen='quill')),
    pack('ranger', 'Space Ranger', 'A retro ray gun and a little rocket for links', pal('#ffffff', '#7df9ff', '#2b6cd6', '#0d1020', '#ffffff', '#7df9ff', '#e5243b', '#7df9ff'), raygun, rocket, orbit, (10, 10), .92,
         kit=dict(rz='line', ib='bar', cr='scope', no='stop', pen='stylus'), htip=(48, 6), hsc=.8),
    pack('viking', 'Viking', 'A rune axe and a painted round shield', pal('#ffffff', '#c7d0db', '#6c7889', '#11141a', '#ffffff', 'shadow', '#c92a2a', '#c92a2a'), vaxe, vshield, ring, (10, 10), .78,
         kit=dict(rz='solid', ib='blade', cr='diamond', no='stop', pen='quill'), htip=(48, 4), hsc=.8),
    pack('phoenix', 'Phoenix', 'A blazing phoenix feather and a living flame', pal('#fff3a0', '#ff8a1f', '#b3120f', '#2a0600', '#fff6c9', '#ff6a00', '#ffd34d'), feather, flameorb, fire, (9, 9), .78,
         kit=dict(rz='shard', ib='blade', pen='quill'), htip=(48, 4), hsc=.8),
    pack('crystal', 'Crystal Knight', 'A crystal sword and a floating gem', pal('#ffffff', '#6fd8ff', '#2f3bd6', '#071c3d', '#ffffff', '#6fd8ff', '#d63aff', '#6fd8ff'), crysword, gem, flake, (9, 9), .8,
         kit=dict(rz='diamond', ib='blade', cr='diamond', pen='stylus'), htip=(48, 6), hsc=.8),
    pack('mecha', 'Mecha', 'A plasma lance and an armoured robot fist', pal('#f1f3f7', '#a9b3c4', '#4b5563', '#0b0e14', '#ffffff', '#ff3b5c', '#ff3b5c', '#ff3b5c'), lance, mechfist, hudbusy, (9, 9), .8,
         kit=dict(rz='line', ib='bar', cr='scope', no='stop', pen='stylus'), htip=(47, 4), hsc=.8),
]
byid = {p.id: p for p in packs}


def scaled(body, kk=k):
    return f'<g transform="scale({kk})">{body}</g>'


def strokes(p, d, w=10, iw=4.5, col=None):
    return f'<path d="{d}" fill="none" stroke="{p.edge}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="{col or p.a}" stroke-width="{iw}" stroke-linecap="round" stroke-linejoin="round"/>'


def ibeam(p, style):
    d = dict(serif='M50 30 Q64 30 64 41 Q64 30 78 30 M64 41 L64 87 M50 98 Q64 98 64 87 Q64 98 78 98 M57 64 L71 64',
             bar='M64 32 L64 96 M54 32 L74 32 M54 96 L74 96').get(style)
    if style == 'blade':
        b = 'M64 26 L70 64 L64 102 L58 64 Z'
        return glow(b, p.glow, .6) + f'<path d="{b}" fill="{p.edge}" stroke="{p.edge}" stroke-width="7" stroke-linejoin="round"/><path d="{b}" fill="{p.a}"/><path d="M56 64 L72 64" stroke="{p.edge}" stroke-width="8" stroke-linecap="round"/><path d="M56 64 L72 64" stroke="{p.acc}" stroke-width="3.5" stroke-linecap="round"/>', (64, 64)
    return glow(d, p.glow, .7) + strokes(p, d), (64, 64)


def cross(p, style):
    if style == 'scope':
        d = 'M64 30 L64 46 M64 82 L64 98 M30 64 L46 64 M82 64 L98 64'
        return glow('M64 38 A26 26 0 1 1 63.9 38 Z', p.glow, .6) + f'<circle cx="64" cy="64" r="26" fill="none" stroke="{p.edge}" stroke-width="9"/><circle cx="64" cy="64" r="26" fill="none" stroke="{p.a}" stroke-width="3.5"/>' + strokes(p, d, 9, 3.5) + f'<circle cx="64" cy="64" r="4" fill="{p.edge}"/><circle cx="64" cy="64" r="2.4" fill="{p.acc}"/>', (64, 64)
    if style == 'diamond':
        d = 'M64 40 L88 64 L64 88 L40 64 Z'
        l = 'M64 22 L64 40 M64 88 L64 106 M22 64 L40 64 M88 64 L106 64'
        return glow(d, p.glow, .6) + strokes(p, d, 9, 3.5) + strokes(p, l, 9, 3.5) + f'<circle cx="64" cy="64" r="3.5" fill="{p.acc}"/>', (64, 64)
    d = 'M64 26 L64 52 M64 76 L64 102 M26 64 L52 64 M76 64 L102 64'
    c = f'<circle cx="64" cy="64" r="20" fill="none" stroke="{p.edge}" stroke-width="9"/><circle cx="64" cy="64" r="20" fill="none" stroke="{p.b}" stroke-width="4"/>'
    return glow(d, p.glow, .7) + strokes(p, d) + c + f'<circle cx="64" cy="64" r="3" fill="{p.acc}"/>', (64, 64)


def nope(p, style):
    if style == 'stop':
        pts = ' '.join(f'{64 + 30 * math.cos(math.radians(22.5 + i * 45)):.1f},{64 + 30 * math.sin(math.radians(22.5 + i * 45)):.1f}' for i in range(8))
        return f'<polygon points="{pts}" fill="{p.edge}" stroke="{p.edge}" stroke-width="9" stroke-linejoin="round"/><polygon points="{pts}" fill="#e5243b"/><path d="M48 64 L80 64" stroke="#ffffff" stroke-width="8" stroke-linecap="round"/>', (64, 64)
    return glow('M64 36 A28 28 0 1 1 63.9 36 Z', p.glow, .7) + f'<circle cx="64" cy="64" r="28" fill="{p.edge}" fill-opacity=".35" stroke="{p.edge}" stroke-width="15"/><circle cx="64" cy="64" r="28" fill="none" stroke="#ff4a4a" stroke-width="8"/><path d="M45 45 L83 83" stroke="{p.edge}" stroke-width="15" stroke-linecap="round"/><path d="M45 45 L83 83" stroke="#ff4a4a" stroke-width="8" stroke-linecap="round"/>', (64, 64)


rzd = dict(solid='M64 22 L86 47 L72 47 L72 81 L86 81 L64 106 L42 81 L56 81 L56 47 L42 47 Z',
           diamond='M64 16 L80 34 L69 40 L69 88 L80 94 L64 112 L48 94 L59 88 L59 40 L48 34 Z',
           shard='M64 16 L86 50 L71 43 L71 85 L86 78 L64 112 L42 78 L57 85 L57 43 L42 50 Z',
           rounded='M64 24 L84 48 L71 48 L71 80 L84 80 L64 104 L44 80 L57 80 L57 48 L44 48 Z',
           line='M64 24 L64 104 M50 38 L64 24 L78 38 M50 90 L64 104 L78 90')
upd = dict(solid='M64 12 L90 44 L73 44 L73 108 L55 108 L55 44 L38 44 Z',
           diamond='M64 10 L82 32 L69 40 L69 110 L59 110 L59 40 L46 32 Z',
           shard='M64 10 L88 46 L71 40 L71 110 L57 110 L57 40 L40 46 Z',
           rounded='M64 14 L88 44 L72 44 L72 106 L56 106 L56 44 L40 44 Z',
           line='M64 14 L64 110 M46 32 L64 14 L82 32')


def parts(p, d, style):
    if style == 'line':
        return f'<path d="{d}" fill="none" stroke="{p.edge}" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"/>', f'<path d="{d}" fill="none" stroke="{p.a}" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>'
    if style == 'rounded':
        return f'<path d="{d}" fill="{p.edge}" stroke="{p.edge}" stroke-width="16" stroke-linejoin="round"/>', f'<path d="{d}" fill="url(#f)" stroke="url(#f)" stroke-width="7" stroke-linejoin="round"/>'
    return f'<path d="{d}" fill="{p.edge}" stroke="{p.edge}" stroke-width="8" stroke-linejoin="round"/>', f'<path d="{d}" fill="url(#f)"/><path d="{d}" fill="none" stroke="{p.rim}" stroke-opacity=".6" stroke-width="1.6" stroke-linejoin="round"/>'


four = 'M64 18 L80 36 L70 36 L70 58 L92 58 L92 48 L110 64 L92 80 L92 70 L70 70 L70 92 L80 92 L64 110 L48 92 L58 92 L58 70 L36 70 L36 80 L18 64 L36 48 L36 58 L58 58 L58 36 L48 36 Z'


def arrows(p, style, angles):
    if len(angles) > 1 and style != 'line':
        o, f = parts(p, four, style if style == 'rounded' else 'solid')
        return glow(four, p.glow, .8) + o + f
    d = rzd[style]
    o, f = parts(p, d, style)
    g = ''.join(rot(glow(d, p.glow, .8), a) for a in angles)
    return g + ''.join(rot(o, a) for a in angles) + ''.join(rot(f, a) for a in angles)


def up(p, style):
    d = upd[style]
    o, f = parts(p, d, style)
    return glow(d, p.glow, .8) + o + f, (64, 12 if style != 'line' else 14)


def pen(p, style):
    if style == 'stylus':
        body = f'<path d="M0 0 L12 -5 L100 -5 Q104 -5 104 0 Q104 5 100 5 L12 5 Z" fill="{p.edge}" stroke="{p.edge}" stroke-width="8" stroke-linejoin="round"/><path d="M12 -5 L100 -5 Q104 -5 104 0 Q104 5 100 5 L12 5 Z" fill="url(#f)"/><path d="M0 0 L12 -5 L12 5 Z" fill="{p.acc}"/><rect x="40" y="-5" width="6" height="10" fill="{p.acc}"/>'
    elif style == 'quill':
        body = f'<path d="M0 0 L114 0" stroke="{p.edge}" stroke-width="7" stroke-linecap="round"/><path d="M16 0 Q50 -24 114 -14 Q84 -4 16 0 Z M16 0 Q60 16 112 6 Q74 4 16 0 Z" fill="url(#f)" stroke="{p.edge}" stroke-width="4" stroke-linejoin="round"/>'
        body += ''.join(f'<path d="M{x} 0 L{x + 10} {-8 - (x - 30) * .06:.1f}" stroke="{p.rim}" stroke-opacity=".6" stroke-width="1.2"/>' for x in range(30, 100, 10))
        body += f'<path d="M0 0 L114 0" stroke="{p.rim}" stroke-width="2" stroke-linecap="round"/><path d="M0 0 L14 -3 L14 3 Z" fill="{p.edge}"/>'
    else:
        body = f'<path d="M0 0 L16 -9 L104 -9 L104 9 L16 9 Z" fill="{p.edge}" stroke="{p.edge}" stroke-width="9" stroke-linejoin="round"/><path d="M16 -9 L104 -9 L104 9 L16 9 Z" fill="url(#f)"/><path d="M0 0 L16 -9 L16 9 Z" fill="#f2d3a0"/><path d="M0 0 L6 -3.4 L6 3.4 Z" fill="{p.edge}"/><rect x="92" y="-9" width="12" height="18" fill="{p.acc}"/><path d="M20 -3 L100 -3" stroke="{p.rim}" stroke-opacity=".6" stroke-width="2"/>'
    return glow('M14 114 L88 40', p.glow, .9) + f'<g transform="translate(14 114) rotate(-45)">{body}</g>', (14, 114)


def badge(p, kind):
    c = f'<circle cx="94" cy="94" r="21" fill="{p.edge}"/><circle cx="94" cy="94" r="17" fill="url(#bg)"/>'
    if kind == 'help':
        g = f'<path d="M86 88 Q86 79 94 79 Q102 79 102 87 Q102 92 96 95 Q94 96 94 100" fill="none" stroke="{p.edge}" stroke-width="4.5" stroke-linecap="round"/><circle cx="94" cy="107" r="2.8" fill="{p.edge}"/>'
    elif kind == 'pin':
        g = f'<path d="M94 110 Q82 96 82 89 A12 12 0 0 1 106 89 Q106 96 94 110 Z" fill="{p.edge}"/><circle cx="94" cy="89" r="4.5" fill="{p.a}"/>'
    else:
        g = f'<circle cx="94" cy="86" r="6.5" fill="{p.edge}"/><path d="M81 106 Q81 95 94 95 Q107 95 107 106 Z" fill="{p.edge}"/>'
    return c + g, lin('bg', [(0, p.a), (1, p.b)])


roles = ['Arrow', 'Help', 'AppStarting', 'Wait', 'Crosshair', 'IBeam', 'NWPen', 'No', 'SizeNS', 'SizeWE', 'SizeNWSE', 'SizeNESW', 'SizeAll', 'UpArrow', 'Hand', 'Pin', 'Person']
names = dict(Arrow='arrow', Help='help', AppStarting='working', Wait='busy', Crosshair='cross', IBeam='text', NWPen='pen', No='no', SizeNS='ns', SizeWE='we', SizeNWSE='nwse', SizeNESW='nesw', SizeAll='move', UpArrow='up', Hand='link', Pin='pin', Person='person')
anim = ('Wait', 'AppStarting')
frames = 16


def pixelate(svg):
    from PySide6.QtCore import QByteArray, QRectF
    from PySide6.QtGui import QImage, QPainter
    from PySide6.QtSvg import QSvgRenderer
    im = QImage(64, 64, QImage.Format.Format_ARGB32)
    im.fill(0)
    pa = QPainter(im)
    pa.setRenderHint(QPainter.RenderHint.Antialiasing)
    QSvgRenderer(QByteArray(svg.encode())).render(pa, QRectF(0, 0, 64, 64))
    pa.end()
    out = ''
    for y in range(16):
        for x in range(16):
            best = None
            for j in range(4):
                for i in range(4):
                    c = im.pixelColor(x * 4 + i, y * 4 + j)
                    if best is None or c.alpha() > best.alpha() or (c.alpha() == best.alpha() and c.lightness() > best.lightness()):
                        best = c
            if best.alpha() > 170:
                out += f'<rect x="{x * 8}" y="{y * 8}" width="8.3" height="8.3" fill="{best.name()}"/>'
    return doc(out)


def art(pk, role, t=0.0):
    svg, hot = draw(pk, role, t)
    if pk.id == 'pixel' and role not in ('Arrow', 'Hand', 'Wait', 'AppStarting', 'Help', 'Pin', 'Person'):
        svg = pixelate(svg)
    return svg, hot


def draw(pk, role, t=0.0):
    p = pk.p
    kt = pk.kit
    kk = pk.sc
    tip = (pk.tip[0] * kk, pk.tip[1] * kk)
    if role == 'Arrow':
        b, d = pk.arrow()
        return doc(scaled(b, kk), d), tip
    if role == 'Hand':
        b, d = pk.hand()
        hs = pk.hsc or (kk if pk.id == 'pixel' else k)
        ht = pk.htip or ((35, 9) if pk.id == 'pixel' else (48, 9))
        return doc(scaled(b, hs), d), (ht[0] * hs, ht[1] * hs)
    if role in ('Help', 'Pin', 'Person'):
        b, d = pk.arrow()
        g, gd = badge(p, role.lower())
        return doc(scaled(b, kk) + g, d + gd), tip
    if role == 'AppStarting':
        b, d = pk.arrow()
        s, sd = pk.busy(t)
        return doc(scaled(b, kk) + f'<g transform="translate(64 64) scale(.5)">{s}</g>', d + sd), tip
    if role == 'Wait':
        s, sd = pk.busy(t)
        return doc(f'<g transform="translate(64 64) scale(.82) translate(-64 -64)">{s}</g>', sd), (64, 64)
    f = pk.fill()
    if role == 'IBeam':
        b, h = ibeam(p, kt['ib'])
    elif role == 'Crosshair':
        b, h = cross(p, kt['cr'])
    elif role == 'No':
        b, h = nope(p, kt['no'])
    elif role == 'NWPen':
        b, h = pen(p, kt['pen'])
    elif role == 'UpArrow':
        b, h = up(p, kt['rz'])
    elif role == 'SizeAll':
        b, h = arrows(p, kt['rz'], (0, 90)), (64, 64)
    else:
        b, h = arrows(p, kt['rz'], (dict(SizeNS=0, SizeWE=90, SizeNWSE=-45, SizeNESW=45)[role],)), (64, 64)
    return doc(b, f), h
