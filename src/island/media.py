import os
import re
import sys
import json
import bisect
import urllib.parse
import urllib.request
import time
import asyncio
import hashlib
import logging
import threading
from datetime import datetime, timezone

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QUrl, Qt, QPointF
from PySide6.QtGui import QImage, QColor, QPainter, QLinearGradient, QRadialGradient

from .base import prop, disk

log = logging.getLogger('island.media')
lrc = 'https://lrclib.net/api/search?'
junk = re.compile(r'\s*[\(\[][^\)\]]*[\)\]]|\s+-\s+.*$')
stamp = re.compile(r'\[(\d+):(\d+(?:\.\d+)?)\]')
wtag = re.compile(r'<(\d+):(\d+(?:\.\d+)?)>')
itunes = 'https://itunes.apple.com/search?'
deezer = 'https://api.deezer.com/search?'
agent = 'DeskHalo/1.0 (DeskHalo for Windows)'
fake = [
    ('Midnight Circuit', 'Neon Harbor', 214, ('#ff5f6d', '#7b2ff7')),
    ('Glass Garden', 'Aya Sol', 187, ('#11998e', '#38ef7d')),
    ('Paper Satellites', 'The Lowlands', 243, ('#f7971e', '#ffd200')),
]


def tint(img):
    sm = img.scaled(20, 20, Qt.IgnoreAspectRatio, Qt.SmoothTransformation).convertToFormat(QImage.Format_RGB32)
    r = g = b = w = 0.0
    for y in range(sm.height()):
        for x in range(sm.width()):
            c = QColor(sm.pixel(x, y))
            k = c.hsvSaturationF() ** 2 * c.valueF() + 0.0001
            r += c.redF() * k
            g += c.greenF() * k
            b += c.blueF() * k
            w += k
    c = QColor.fromRgbF(r / w, g / w, b / w)
    h, s = c.hsvHueF(), c.hsvSaturationF()
    if h < 0 or s < 0.12:
        return QColor('#ffffff')
    return QColor.fromHsvF(h, min(max(s, 0.4), 0.72), 1.0)


def shades(img):
    sm = img.scaled(24, 24, Qt.IgnoreAspectRatio, Qt.SmoothTransformation).convertToFormat(QImage.Format_RGB32)
    bins = {}
    for y in range(sm.height()):
        for x in range(sm.width()):
            c = QColor(sm.pixel(x, y))
            h, sat, val = c.hsvHueF(), c.hsvSaturationF(), c.valueF()
            if h < 0 or sat < 0.14 or val < 0.16:
                continue
            k = int(h * 12) % 12
            w = sat * val
            b = bins.setdefault(k, [0.0, 0.0, 0.0, 0.0])
            b[0] += w
            b[1] += h * w
            b[2] += sat * w
            b[3] += val * w
    top = sorted(bins.values(), key=lambda b: b[0], reverse=True)[:3]
    if not top or top[0][0] < 2:
        return ['#3d4466', '#5b4a78', '#2f5568']
    out = [QColor.fromHsvF(min(b[1] / b[0], .999), min(max(b[2] / b[0], .5), .85), min(max(b[3] / b[0], .62), .95)) for b in top]
    while len(out) < 3:
        c = out[len(out) - 1]
        out.append(QColor.fromHsvF((c.hsvHueF() + .09) % 1, c.hsvSaturationF(), max(.5, c.valueF() - .12)))
    return [c.name() for c in out]


def paint(a, b):
    img = QImage(320, 320, QImage.Format_RGB32)
    p = QPainter(img)
    g = QLinearGradient(0, 0, 320, 320)
    g.setColorAt(0, QColor(a))
    g.setColorAt(1, QColor(b))
    p.fillRect(img.rect(), g)
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(Qt.NoPen)
    for x, y, r, o in ((230, 90, 120, 60), (90, 240, 90, 45)):
        rg = QRadialGradient(QPointF(x, y), r)
        rg.setColorAt(0, QColor(255, 255, 255, o))
        rg.setColorAt(1, QColor(255, 255, 255, 0))
        p.setBrush(rg)
        p.drawEllipse(QPointF(x, y), r, r)
    p.end()
    return img


def tidy(t):
    return junk.sub('', t).strip() or t


def parse(txt):
    out = []
    for ln in txt.splitlines():
        ms = list(stamp.finditer(ln))
        if not ms:
            continue
        w, cues = timed(ln[ms[-1].end():])
        for m in ms:
            out.append((int(m.group(1)) * 60 + float(m.group(2)), w, cues if len(ms) == 1 else []))
    return sorted(out, key=lambda x: x[0])


def timed(body):
    ts = list(wtag.finditer(body))
    if not ts:
        return body.strip(), []
    words, cues = body[:ts[0].start()].split(), []
    cues += [None] * len(words)
    for i, m in enumerate(ts):
        t = int(m.group(1)) * 60 + float(m.group(2))
        nx = ts[i + 1] if i + 1 < len(ts) else None
        ws = body[m.end():nx.start() if nx else len(body)].split()
        end = int(nx.group(1)) * 60 + float(nx.group(2)) if nx else t + .34 * len(ws)
        for j, x in enumerate(ws):
            words.append(x)
            cues.append(t + (end - t) * j / len(ws))
    if not words or any(c is None for c in cues) or any(b < a for a, b in zip(cues, cues[1:])):
        return ' '.join(words), []
    return ' '.join(words), cues


def squash(t):
    return re.sub(r'[^a-z0-9]+', '', t.lower())


common = frozenset("and you your that with this what have will don't i'm are was of for from when they she it's love can't not just know never like there where been would could them their".split())
desi = frozenset("hai ke ka ki se ne mein main tu tera teri mera meri nahi nahin kya ko toh bhi yo tere mere da di de nu vich naal sa su manne tanne kade aale aali aala hoon tha thi ho na re ve ni kar jab tab ek dil yaar kon kyu kyun pe par te mainu tainu saade haan".split())
word = re.compile(r"[a-z']+")
tags = re.compile(r'\[[^\]]*\]|<[^>]*>')


cons = {0x15: 'k', 0x16: 'kh', 0x17: 'g', 0x18: 'gh', 0x19: 'ng', 0x1a: 'ch', 0x1b: 'chh', 0x1c: 'j', 0x1d: 'jh', 0x1e: 'ny', 0x1f: 't', 0x20: 'th', 0x21: 'd', 0x22: 'dh',
        0x23: 'n', 0x24: 't', 0x25: 'th', 0x26: 'd', 0x27: 'dh', 0x28: 'n', 0x2a: 'p', 0x2b: 'ph', 0x2c: 'b', 0x2d: 'bh', 0x2e: 'm', 0x2f: 'y', 0x30: 'r', 0x32: 'l',
        0x33: 'l', 0x35: 'v', 0x36: 'sh', 0x37: 'sh', 0x38: 's', 0x39: 'h', 0x58: 'q', 0x59: 'kh', 0x5a: 'g', 0x5b: 'z', 0x5c: 'r', 0x5d: 'rh', 0x5e: 'f', 0x5f: 'y'}
vows = {0x05: 'a', 0x06: 'aa', 0x07: 'i', 0x08: 'ee', 0x09: 'u', 0x0a: 'oo', 0x0b: 'ri', 0x0d: 'e', 0x0f: 'e', 0x10: 'ai', 0x11: 'o', 0x13: 'o', 0x14: 'au'}
marks = {0x3e: 'aa', 0x3f: 'i', 0x40: 'ee', 0x41: 'u', 0x42: 'oo', 0x43: 'ri', 0x45: 'e', 0x47: 'e', 0x48: 'ai', 0x49: 'o', 0x4b: 'o', 0x4c: 'au'}
dots = {'k': 'q', 'j': 'z', 'ph': 'f', 'd': 'r', 'dh': 'rh', 's': 'sh'}
ends = {'aa': 'a', 'ee': 'i', 'oo': 'u'}
bases = (0x900, 0xa00, 0xa80)


def off(c):
    o = ord(c)
    for b in bases:
        if b <= o < b + 0x80:
            return o - b, b
    return -1, 0


def indic(text):
    return any(off(c)[0] >= 0 for c in text)


def spell(w):
    syl, twin = [], False
    for c in w:
        o, b = off(c)
        if o in cons:
            k = cons[o]
            if twin:
                k, twin = k if len(k) > 1 else k + k, False
            syl.append([k, 'a', False])
        elif o in vows:
            v = vows[o]
            if v in ('a', 'aa') and syl and syl[-1][1] in ('i', 'ee'):
                syl[-1][1] = 'i'
                syl.append(['y', v, True])
            else:
                syl.append(['', v, True])
        elif b == 0xa00 and o in (0x72, 0x73):
            syl.append(['', 'a' if o == 0x72 else 'u', False])
        elif o in marks and syl:
            syl[-1][1], syl[-1][2] = marks[o], True
        elif o == 0x4d and syl:
            syl[-1][1], syl[-1][2] = '', True
        elif o == 0x3c and syl:
            syl[-1][0] = dots.get(syl[-1][0], syl[-1][0])
        elif o in (0x01, 0x02) or (b == 0xa00 and o == 0x70):
            if syl and syl[-1][1] == 'e':
                syl[-1][1] = 'ei'
            syl.append(['n', '', True])
        elif o == 0x03:
            syl.append(['h', '', True])
        elif b == 0xa00 and o == 0x71:
            twin = True
    n = len(syl)
    if n > 1 and syl[-1][0] and not syl[-1][2]:
        syl[-1][1] = ''
    for i in range(n - 2, 0, -1):
        s, nx, pv = syl[i], syl[i + 1], syl[i - 1]
        if s[0] and not s[2] and s[1] == 'a' and nx[0] and nx[1] and pv[1]:
            s[1] = ''
    if n > 1 and syl[-1][1] in ends:
        syl[-1][1] = ends[syl[-1][1]]
    return ''.join(k + v for k, v, _ in syl)


def latin(text):
    out, w = [], ''
    for c in text:
        o, b = off(c)
        if o >= 0 and o not in (0x64, 0x65):
            w += c
            continue
        if w:
            out.append(spell(w))
            w = ''
        if o < 0:
            out.append(c)
    if w:
        out.append(spell(w))
    return ' '.join(''.join(out).split())


def tongue(text):
    body = tags.sub(' ', text)
    alpha = [c for c in body if c.isalpha()]
    if not alpha:
        return 'en'
    if sum(1 for c in alpha if ord(c) > 0x24f) / len(alpha) > .3:
        return 'native'
    ws = word.findall(body.lower())
    en, hi = sum(1 for w in ws if w in common), sum(1 for w in ws if w in desi)
    return 'en' if ws and en / len(ws) >= .1 and en > hi * 2 else 'roman'


def pick(hits, roman=False):
    seen, rows = set(), []
    for x in hits:
        if x.get('id') not in seen:
            seen.add(x.get('id'))
            rows.append(x)
    if not rows:
        return None
    kinds = [tongue(x['syncedLyrics']) for x in rows]
    en = kinds.count('en')
    rest = len(rows) - en
    if not rest or en >= rest * 3:
        return rows[kinds.index('en')] if en else rows[0]
    want = 'roman' if kinds.count('roman') >= kinds.count('native') or (roman and 'roman' in kinds) else 'native'
    return rows[kinds.index(want)]


brandurl = QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'brands')).toString() + '/'
brands = [('instagram', '#d62976', ('instagram',)), ('youtubemusic', '#ff0000', ('youtube music',)), ('youtube', '#ff0033', ('- youtube ', '• youtube', 'youtube shorts')),
          ('netflix', '#e50914', ('netflix',)), ('twitch', '#9146ff', ('twitch',)), ('facebook', '#0866ff', ('facebook',)), ('tiktok', '#ff2d55', ('tiktok',)),
          ('reddit', '#ff4500', ('reddit',)), ('crunchyroll', '#f47521', ('crunchyroll',)), ('soundcloud', '#ff5500', ('soundcloud',)), ('x', '#ffffff', (' / x ', ' on x:', '• x '))]
ytm = ('youtube-music', 'youtubemusic', 'youtube music', 'ytmdesktop', 'ytmusic', 'cinhimbnkkaeohfgghhklpknlkffjgod', 'music.youtube.com')
apm = ('applemusic', 'apple music', 'appleinc.applemusic', 'itunes')
srcs = [('spotify', '#1ed760', ('spotify',)), ('applemusic', '#fa243c', apm), ('youtubemusic', '#ff0000', ytm)]
players = ('spotify',) + apm + ytm + ('tidal', 'deezer', 'amazonmusic', 'amazon music', 'foobar', 'musicbee', 'aimp', 'winamp', 'zunemusic', 'qobuz', 'soundcloud', 'vlc', 'mpv', 'potplayer', 'mediamonkey', 'dopamine', 'audacious', 'clementine', 'strawberry', 'jiosaavn', 'saavn', 'gaana', 'wynk', 'pandora', 'napster', 'audiomack', 'bandcamp', 'anghami', 'boomplay', 'resso', 'cider', 'th-ch.youtube-music')
webs = ('chrome', 'msedge', 'firefox', 'brave', 'opera', 'vivaldi', 'arc', 'zen', 'thebrowser')


def letterbox(img):
    w, h = img.width(), img.height()
    if w < 40 or h < 40 or abs(w - h) < 4:
        return img
    big, small = max(w, h), min(w, h)
    if big / small > 2.2:
        return img
    band = (big - small) // 2
    if band < 3:
        return img
    def flat(x0, y0, x1, y1):
        vals = []
        for i in range(10):
            for j in range(10):
                c = img.pixelColor(int(x0 + (x1 - x0 - 1) * i / 9), int(y0 + (y1 - y0 - 1) * j / 9))
                vals.append((c.red(), c.green(), c.blue()))
        m = [sum(v[k] for v in vals) / len(vals) for k in range(3)]
        return max(max(abs(v[k] - m[k]) for k in range(3)) for v in vals) < 26
    if w > h:
        a, b = (0, 0, max(2, band - 2), h), (w - max(2, band - 2), 0, w, h)
        if flat(*a) and flat(*b):
            return img.copy(band, 0, small, small)
    else:
        a, b = (0, 0, w, max(2, band - 2)), (0, h - max(2, band - 2), w, h)
        if flat(*a) and flat(*b):
            return img.copy(0, band, small, small)
    return img


def player(a):
    a = (a or '').lower()
    return any(w in a for w in players)


class media(QObject):
    chg = Signal()
    tick = Signal()
    swap = Signal()
    got = Signal(object, object)
    sung = Signal(object, object)
    lined = Signal()
    texted = Signal()
    hdd = Signal()
    mode = Signal()
    moded = Signal(object)
    sharp = Signal(object, str, str)

    has = prop(bool, 'has', chg)
    live = prop(bool, 'live', chg)
    play = prop(bool, 'play', chg)
    title = prop(str, 'title', chg)
    artist = prop(str, 'artist', chg)
    art = prop(str, 'art', chg)
    accent = prop(QColor, 'accent', chg)
    pos = prop(float, 'pos', tick)
    dur = prop(float, 'dur', tick)
    line = prop(str, 'line', lined)
    album = prop(str, 'album', chg)
    pal = prop('QVariantList', 'pal', chg)
    lines = prop('QVariantList', 'lines', texted)
    at = prop(int, 'at', lined)
    stamps = prop('QVariantList', 'stamps', texted)
    cues = prop('QVariantList', 'cues', texted)
    hd = prop(str, 'hd', hdd)
    shuf = prop(bool, 'shuf', mode)
    rep = prop(int, 'rep', mode)
    modes = prop(bool, 'modes', mode)

    def __init__(s, cache, demo=False):
        super().__init__()
        s.cache = cache
        s.demo = demo or sys.platform != 'win32'
        s._has = s._live = s._play = False
        s._title = s._artist = s._art = ''
        s._album = ''
        s._pal = ['#3d4466', '#5b4a78', '#2f5568']
        s._lines = []
        s._stamps = []
        s._cues = []
        s._hd = ''
        s.hdfile = ''
        s.hdkey = None
        s.hdon = True
        s.big = False
        s.lead = 0.25
        s.off = 0.0
        s._at = -1
        s.pals = {}
        s._accent = QColor('#ffffff')
        s._pos = s._dur = 0.0
        s._line = ''
        s.seen = 0.0
        s.show = True
        s.keep = 120
        s.lyr = False
        s.roman = True
        s.gen = 0
        s.askd = 0.0
        s.rows = []
        s.marks = []
        s.file = ''
        s.on = True
        s.lp = None
        s.ss = None
        s.idx = 0
        s.got.connect(s.take)
        s.sung.connect(s.words)
        s.sharp.connect(s.crisp)
        # Shuffle, repeat (0 off, 1 this song, 2 all) and whether the player lets them be changed.
        s._shuf, s._rep, s._modes = False, 0, s.demo
        s.moded.connect(s.setmode)
        s.near = False
        s.t0 = time.monotonic()
        # When the place in the song was last changed from here, and whether the lyric video needs quick reports.
        s.sought, s.quick = 0.0, False
        s.lt = QTimer(s, interval=220, timeout=s.sing)
        s.age = QTimer(s, interval=5000, timeout=s.fade)
        s.age.start()

    def start(s):
        if s.demo:
            s.sim = QTimer(s, interval=500, timeout=s.step)
            return
        threading.Thread(target=s.spin, name='media', daemon=True).start()

    def stop(s):
        s.on = False
        for p in (s.file, s.hdfile):
            if p:
                try:
                    os.remove(p)
                except OSError:
                    pass

    def fade(s):
        lv = s._has and (s._play or time.time() - s.seen < s.keep)
        if lv != s._live:
            s._live = lv
            s.chg.emit()

    def take(s, d, art):
        if d is None or not s.show:
            if s._has:
                s._has = s._live = s._play = False
                s.chg.emit()
            if s.rows:
                s.rows, s.marks = [], []
                s.sing()
            s.pace()
            return
        new = (d['title'], d['artist']) != (s._title, s._artist) or not s._has
        was = (s._has, s._title, s._artist, s._play, s._live, s._art)
        moved = abs(d['pos'] - s._pos) > 0.05 or d['dur'] != s._dur
        est = s.now()
        glide = not new and s._play and d['play'] and d['dur'] == s._dur and abs(d['pos'] - est) < 0.7
        if s.sought:
            if new or time.monotonic() - s.sought > 2:
                s.sought = 0.0
            elif abs(d['pos'] - est) > 1.5:
                # The player has not told Windows about the jump yet.
                d = dict(d, pos=est)
            else:
                s.sought, glide = 0.0, False
        s.t0 = time.monotonic()
        s._has = True
        s._title, s._artist, s._play = d['title'], d['artist'], d['play']
        s.app = (d.get('app') or '').lower()
        s._album = d.get('album', '')
        s._album = d.get('album', '') if d.get('album') != d['title'] else ''
        s._pos, s._dur = est + (d['pos'] - est) * 0.12 if glide else d['pos'], d['dur']
        if s._play:
            s.seen = time.time()
        s._live = s._play or time.time() - s.seen < s.keep
        if new or (s.lyr and s._dur > 0 and abs(s._dur - s.askd) > 3):
            s.rows, s.marks = [], []
            if s._lines:
                s._lines, s._stamps, s._cues = [], [], []
                s.texted.emit()
            if s._line or s._at != -1:
                s._line, s._at = '', -1
                s.lined.emit()
            s.pace()
            s.ask()
        if new:
            if s._hd:
                s._hd = ''
                s.hdd.emit()
            s.sharpen()
        if art is not None:
            old = s.file
            s.file, s._art, s._accent = art
            s._pal = s.pals.pop(s.file, None) or s._pal
            if len(s.pals) > 4:
                s.pals.clear()
            if old and old != s.file:
                disk.put(old, lambda: os.path.exists(old) and os.remove(old))
        b = s.brand()
        if b and (not s._art or s._art.startswith(brandurl)):
            s._art, s._accent = brandurl + b[0] + '.png', QColor(b[1])
        elif not b and s._art.startswith(brandurl):
            s._art = ''
        if was != (s._has, s._title, s._artist, s._play, s._live, s._art):
            s.chg.emit()
        if (moved and s.near) or new:
            s.tick.emit()
        s.pace()
        if new and s._play:
            s.swap.emit()

    def bake(s, art, key=''):
        img = art if isinstance(art, QImage) else QImage.fromData(art) if art else QImage()
        if img.isNull():
            return '', '', QColor('#ffffff')
        img = letterbox(img)
        if key:
            s.artpx = min(img.width(), img.height())
        if max(img.width(), img.height()) > 1000:
            img = img.scaled(1000, 1000, Qt.KeepAspectRatio, Qt.SmoothTransformation)
        tag = hashlib.md5(f'{key}{time.time()}'.encode()).hexdigest()[:12]
        p = os.path.join(s.cache, f'art_{tag}.jpg')
        if not img.convertToFormat(QImage.Format_RGB32).save(p, 'JPG', 95):
            log.warning('could not save cover to %s', p)
            return '', '', QColor('#ffffff')
        try:
            s.pals[p] = shades(img)
        except Exception as e:
            log.debug('palette failed: %s', e)
        return p, QUrl.fromLocalFile(p).toString(), tint(img)

    def brand(s):
        k = f' {s._title} {s._artist} '.lower()
        a = getattr(s, 'app', '')
        for n, c, keys in brands:
            if any(w in k for w in keys):
                return n, c
        for n, c, ids in srcs:
            if any(w in a for w in ids):
                return n, c
        return None

    def music(s):
        a = getattr(s, 'app', '')
        if s.demo or player(a):
            return True
        return any(w in a for w in webs) and bool(getattr(s, '_album', ''))

    @Slot(result=str)
    def source(s):
        a = getattr(s, 'app', '')
        for n, c, ids in srcs:
            if any(w in a for w in ids):
                return n
        return 'web' if any(w in a for w in webs) else ''

    def maybe(s, loose=False):
        a = getattr(s, 'app', '')
        if not (any(w in a for w in webs) or '_crx_' in a) or not s._artist:
            return False
        d = s._dur or 0
        if not (60 <= d <= 720 or (loose and d == 0)):
            return False
        k = f'{s._title} {s._artist}'.lower()
        return not any(w in k for w in ('•', ' | ', 'instagram', 'watch ', 'episode', 'jiohotstar', 'netflix', 'prime video', 'trailer', 'podcast', 'live stream', 'tutorial', 'how to'))

    def ask(s):
        s.gen += 1
        s.askd = s._dur
        if s.lyr and s._has and s._title and (s.music() or s.maybe()):
            threading.Thread(target=s.fetch, args=(s._title, s._artist, s._dur, s.gen), name='lyrics', daemon=True).start()

    def pull(s, q, d, plain=None):
        js = None
        for n in range(2):
            try:
                rq = urllib.request.Request(lrc + urllib.parse.urlencode(q), headers={'User-Agent': 'DeskHalo/1.0 (DeskHalo for Windows)'})
                with urllib.request.urlopen(rq, timeout=8 + 6 * n) as r:
                    js = json.load(r)
                break
            except Exception as e:
                if n:
                    raise
                log.debug('lyrics retry after: %s', e)
                time.sleep(.6)
        if isinstance(js, list):
            pl = [x for x in js if isinstance(x, dict) and not x.get('syncedLyrics') and (x.get('plainLyrics') or '').strip() and not x.get('instrumental')]
            if d:
                pl = [x for x in pl if abs(float(x.get('duration') or 0) - d) <= 6]
            if plain is not None:
                plain += pl
        hits = [x for x in js if isinstance(x, dict) and x.get('syncedLyrics')] if isinstance(js, list) else []
        if d and hits:
            gap = lambda x: abs(float(x.get('duration') or 0) - d)
            near = [x for x in hits if gap(x) <= 4] or [x for x in hits if gap(x) <= 12]
            hits = sorted(near, key=gap)
        return hits

    def fetch(s, t, a, d, gen, again=True):
        hits, fails = [], 0
        plain = []
        who = [x.strip() for x in re.split(r',|&|;| feat\.? | ft\.? | x ', a, flags=re.I) if x.strip()] or [a]
        base = tidy(t)
        bare = re.split(r'\s[-–(\[]', base)[0].strip() or base
        tries = [dict(track_name=t, artist_name=a), dict(track_name=base, artist_name=who[0]), dict(q=f'{base} {who[0]}'), dict(track_name=bare, artist_name=who[0])]
        tries += [dict(track_name=bare, artist_name=x) for x in who[1:3]]
        if d:
            tries += [dict(track_name=bare), dict(q=bare)]
        done = []
        for q in tries:
            if q in done:
                continue
            done.append(q)
            try:
                hits += s.pull(q, d, plain)
            except Exception as e:
                fails += 1
                log.warning('lyrics lookup failed: %s', e)
                if fails >= 2:
                    break
                continue
            if gen != s.gen:
                return
            if any(tongue(x['syncedLyrics']) != 'en' for x in hits):
                break
        if not hits and fails and again and gen == s.gen:
            log.info('lyrics lookup will retry in 12 s: %s - %s', a, t)
            time.sleep(12)
            if gen == s.gen:
                return s.fetch(t, a, d, gen, False)
        if gen != s.gen:
            return
        hit = pick(hits, s.roman)
        rows = parse(hit['syncedLyrics']) if hit else []
        if not hit and plain and d > 30:
            ls = [x.strip() for x in plain[0]['plainLyrics'].splitlines()]
            ls = [x for x in ls if x and not x.startswith('[')]
            if ls:
                a0, a1 = d * 0.06, d * 0.94
                rows = [(a0 + (a1 - a0) * i / max(1, len(ls)), w, []) for i, w in enumerate(ls)]
                log.info('lyrics: no synced version, using plain lyrics with estimated timing (%s lines): %s - %s', len(rows), a, t)
        if s.roman:
            rows = [(p, latin(w) if indic(w) else w, c) for p, w, c in rows]
        if hit:
            log.info('lyrics picked %s of %s versions (%s), starts: %s', tongue(hit['syncedLyrics']), len(hits), ', '.join(tongue(x['syncedLyrics']) for x in hits),
                     ' / '.join(x[1] for x in rows if x[1])[:90])
        log.info('lyrics %s%s: %s - %s', f'{len(rows)} lines' if rows else 'not found', ', word timed' if any(x[2] for x in rows) else '', a, t)
        s.sung.emit((t, a), rows)

    def words(s, key, rows):
        if rows and not s.lyr:
            return
        if key == (s._title, s._artist):
            s.rows = rows
            s.marks = [x[0] for x in rows]
            s._lines = [x[1] for x in rows]
            s._stamps = [float(x[0]) for x in rows]
            s._cues = [list(x[2]) if len(x) > 2 and len(x[2]) == len(x[1].split()) else [] for x in rows]
            s.texted.emit()
            s.sing()
            s.pace()

    def pace(s):
        go = s.lyr and bool(s.rows) and s._play and s._has
        if go != s.lt.isActive():
            s.lt.start() if go else s.lt.stop()

    @Slot()
    def sing(s):
        pos = s.now() - s.off
        i = bisect.bisect_right(s.marks, pos + s.lead) - 1 if s.lyr else -1
        ln = s.rows[i][1] if 0 <= i < len(s.rows) else ''
        if ln != s._line or i != s._at:
            s._line, s._at = ln, i
            s.lined.emit()

    @Slot(result=float)
    def now(s):
        return s._pos + (time.monotonic() - s.t0 if s._play else 0.0)

    @Slot(bool)
    def tight(s, v):
        s.big = v
        s.lead = 0.1 if v else 0.25
        if v:
            s.sharpen()

    def sharpen(s):
        k = (s._title, s._artist)
        if not (s.big and s.hdon and s._has and s._title) or s.demo or k == s.hdkey:
            return
        if not s.music() and getattr(s, 'artpx', 0) >= 500:
            return
        s.hdkey = k
        threading.Thread(target=s.hunt, args=(k,), name='cover', daemon=True).start()

    def grab(s, url, n=6_000_000):
        rq = urllib.request.Request(url, headers={'User-Agent': agent})
        with urllib.request.urlopen(rq, timeout=10) as r:
            return r.read(n)

    def hunt(s, k):
        t, a = k
        who = [x.strip() for x in re.split(r',|&|;| feat\.? | ft\.? | x ', a, flags=re.I) if x.strip()] or [a]
        base = tidy(t)
        bare = re.split(r'\s[-–(\[]', base)[0].strip() or base
        st, sa = squash(bare), squash(who[0])
        fit = lambda tt, aa: bool(st) and (squash(tidy(tt)) == st or squash(tt).startswith(st)) and (not sa or sa in squash(aa) or squash(aa) in sa)
        url = ''
        try:
            js = json.loads(s.grab(itunes + urllib.parse.urlencode(dict(term=f'{bare} {who[0]}', media='music', entity='song', limit=10))))
            for x in js.get('results', []):
                u = x.get('artworkUrl100') or ''
                if u and fit(x.get('trackName') or '', x.get('artistName') or ''):
                    url = re.sub(r'/\d+x\d+bb\.', '/1200x1200bb.', u)
                    break
        except Exception as e:
            log.debug('cover search failed: %s', e)
        if not url:
            try:
                js = json.loads(s.grab(deezer + urllib.parse.urlencode(dict(q=f'artist:"{who[0]}" track:"{bare}"', limit=10))))
                for x in js.get('data', []):
                    u = (x.get('album') or {}).get('cover_xl') or ''
                    if u and fit(x.get('title') or '', (x.get('artist') or {}).get('name') or ''):
                        url = u
                        break
            except Exception as e:
                log.debug('cover search failed: %s', e)
        if not url:
            log.info('sharp cover not found: %s - %s', a, t)
            return
        try:
            img = QImage.fromData(s.grab(url))
            if img.isNull() or min(img.width(), img.height()) < 500:
                log.info('sharp cover unusable: %s - %s', a, t)
                return
            if max(img.width(), img.height()) > 1200:
                img = img.scaled(1200, 1200, Qt.KeepAspectRatio, Qt.SmoothTransformation)
            p = os.path.join(s.cache, f'hd_{hashlib.md5(f"{t}{a}{time.time()}".encode()).hexdigest()[:12]}.jpg')
            if img.convertToFormat(QImage.Format_RGB32).save(p, 'JPG', 93):
                log.info('sharp cover %sx%s: %s - %s', img.width(), img.height(), a, t)
                s.sharp.emit(k, p, QUrl.fromLocalFile(p).toString())
        except Exception as e:
            log.info('sharp cover failed: %s', e)

    def blur(s):
        s.hdkey = None
        s.artpx = 0
        if s._hd:
            s._hd = ''
            s.hdd.emit()

    def crisp(s, k, p, url):
        if k != (s._title, s._artist) or not s.hdon:
            disk.put(p, lambda: os.path.exists(p) and os.remove(p))
            return
        old, s.hdfile, s._hd = s.hdfile, p, url
        s.hdd.emit()
        if old and old != p:
            QTimer.singleShot(4000, lambda: disk.put(old, lambda: os.path.exists(old) and os.remove(old)))

    @Slot(bool)
    def look(s, v):
        s.near = v
        if v:
            s.tick.emit()

    @Slot(bool)
    def fast(s, v):
        s.quick = v

    def spin(s):
        while s.on:
            try:
                s.lp = asyncio.new_event_loop()
                s.lp.run_until_complete(s.loop())
            except ImportError as e:
                log.error('now playing is off, package missing: %s', e)
                s.lp = None
                return
            except Exception as e:
                log.warning('media loop died: %s', e)
            s.lp = None
            time.sleep(5)

    def pick(s, mg, st):
        try:
            on = [x for x in mg.get_sessions() if x.get_playback_info().playback_status == st.PLAYING]
            for x in on:
                if player(x.source_app_user_model_id):
                    return x
            if on:
                return on[0]
        except Exception as e:
            log.debug('session list failed: %s', e)
        return mg.get_current_session()

    async def thumb(s, ref):
        from winrt.windows.storage.streams import Buffer, InputStreamOptions, DataReader
        st = await ref.open_read_async()
        n = st.size
        if not n:
            return b''
        buf = Buffer(n)
        await st.read_async(buf, n, InputStreamOptions.READ_AHEAD)
        try:
            return bytes(memoryview(buf))[:buf.length]
        except TypeError:
            rd = DataReader.from_buffer(buf)
            out = bytearray(buf.length)
            rd.read_bytes(out)
            return bytes(out)

    async def loop(s):
        from winrt.windows.media.control import GlobalSystemMediaTransportControlsSessionManager as man
        from winrt.windows.media.control import GlobalSystemMediaTransportControlsSessionPlaybackStatus as st
        mg = await man.request_async()
        log.info('media session manager ready')
        key = None
        tries = 0
        bare, redo = False, 0.0
        lp = asyncio.get_running_loop()
        nudge = asyncio.Event()
        poke = lambda *_: lp.call_soon_threadsafe(nudge.set)
        hooked = set()
        evok = True
        was, went, was2 = False, 0.0, None
        try:
            mg.add_current_session_changed(poke)
            mg.add_sessions_changed(lambda *_: lp.call_soon_threadsafe(lambda: (hooked.clear(), nudge.set())))
        except Exception as e:
            evok = False
            log.debug('media session events unavailable: %s', e)
        while s.on:
            try:
                ss = s.pick(mg, st)
                p = await ss.try_get_media_properties_async() if ss else None
                if not p or not (p.title or p.artist):
                    s.ss = None
                    if key is not None:
                        s.got.emit(None, None)
                    key = None
                    tries = 0
                else:
                    s.ss = ss
                    sid = ss.source_app_user_model_id
                    if sid not in hooked:
                        hooked.add(sid)
                        try:
                            ss.add_playback_info_changed(poke)
                            ss.add_media_properties_changed(poke)
                        except Exception as e:
                            evok = False
                            log.debug('media change events unavailable: %s', e)
                    pi = ss.get_playback_info()
                    tl = ss.get_timeline_properties()
                    play = pi.playback_status == st.PLAYING
                    try:
                        cs = pi.controls
                        md = (bool(pi.is_shuffle_active), int(pi.auto_repeat_mode or 0), bool(cs.is_shuffle_enabled or cs.is_repeat_enabled))
                        if md != was2:
                            was2 = md
                            s.moded.emit(md)
                    except Exception as e:
                        log.debug('shuffle state: %s', e)
                    dur = max(0.0, (tl.end_time - tl.start_time).total_seconds())
                    pos = tl.position.total_seconds()
                    if play and not was:
                        went = time.monotonic()
                    was = play
                    if play and dur and tl.last_updated_time.year > 2000:
                        late = (datetime.now(timezone.utc) - tl.last_updated_time).total_seconds()
                        late = max(0.0, min(late, time.monotonic() - went + 0.25))
                        pos += late * (pi.playback_rate or 1.0)
                    k0 = (p.title or '', p.artist or '')
                    if not dur:
                        if k0 != getattr(s, 'ck', None):
                            s.ck, s.cpos, s.cat = k0, 0.0, time.monotonic()
                        if play:
                            s.cpos += time.monotonic() - s.cat
                        s.cat = time.monotonic()
                        pos = s.cpos
                    else:
                        pos = min(max(pos, 0.0), dur)
                    ar = re.sub(r'\s+-\s+Topic$', '', p.artist or '')
                    d = dict(title=p.title or '', artist=ar, album=getattr(p, 'album_title', '') or '', play=play, pos=pos, dur=dur, app=sid or '')
                    art = None
                    k = (d['title'], d['artist'])
                    if k != key:
                        key = k
                        tries = 20
                        bare, redo = False, 0.0
                        s.artpx = 0
                    if not tries and bare and time.monotonic() > redo:
                        tries = 3
                    if tries:
                        tries -= 1
                        b = b''
                        if p.thumbnail:
                            try:
                                b = await s.thumb(p.thumbnail)
                            except Exception as e:
                                log.debug('thumbnail failed: %s', e)
                        if b:
                            art = s.bake(b, d['title'])
                            tries = 0
                            bare = not art[0]
                        elif not tries:
                            if not bare:
                                art = s.bake(b'')
                            bare, redo = True, time.monotonic() + 6
                    s.got.emit(d, art)
            except Exception as e:
                log.debug('media poll failed: %s', e)
            nudge.clear()
            try:
                await asyncio.wait_for(nudge.wait(), 0.4 if tries or s.quick else 1.0 if s.near or not evok else 4.0)
                await asyncio.sleep(0.3)
            except asyncio.TimeoutError:
                pass

    async def call(s, fn):
        try:
            await fn(s.ss)
        except Exception as e:
            log.warning('media command failed: %s', e)

    def do(s, fn):
        if s.lp and s.ss:
            asyncio.run_coroutine_threadsafe(s.call(fn), s.lp)

    def load(s, i, play=True):
        s.idx = i % len(fake)
        t, a, d, c = fake[s.idx]
        s._title, s._artist = '', ''
        s.take(dict(title=t, artist=a, album=('Signals', 'Greenhouse', 'Low Orbit')[s.idx % 3], play=play, pos=0.0, dur=float(d)), s.bake(paint(*c), t))
        s.sim.start()

    def step(s):
        if s._play:
            s._pos += 0.5
            s.t0 = time.monotonic()
            if s._pos >= s._dur:
                s.load(s.idx + 1)
            s.tick.emit()

    @Slot()
    def tog(s):
        if not s._has:
            return
        s._play = not s._play
        if s._play:
            s.seen = time.time()
        s.chg.emit()
        s.do(lambda x: x.try_toggle_play_pause_async())

    @Slot()
    def next(s):
        if s.demo and s._has:
            s.load(s.idx + 1)
        s.do(lambda x: x.try_skip_next_async())

    @Slot()
    def prev(s):
        if s.demo and s._has:
            s.load(s.idx - 1)
        s.do(lambda x: x.try_skip_previous_async())

    def setmode(s, m):
        if m != (s._shuf, s._rep, s._modes):
            s._shuf, s._rep, s._modes = m
            s.mode.emit()

    @Slot()
    def shuffle(s):
        v = not s._shuf
        s.setmode((v, s._rep, s._modes))
        s.do(lambda x: x.try_change_shuffle_active_async(v))

    @Slot()
    def loopy(s):
        """Repeat: off, all, this song."""
        v = {0: 2, 2: 1, 1: 0}[s._rep]
        s.setmode((s._shuf, v, s._modes))

        def go(x):
            from winrt.windows.media import MediaPlaybackAutoRepeatMode as m
            return x.try_change_auto_repeat_mode_async(m(v))
        s.do(go)

    @Slot(float)
    def seek(s, v):
        if not s._dur:
            return
        s._pos = min(max(v, 0.0), 1.0) * s._dur
        s.t0 = time.monotonic()
        s.sought = s.t0 if not s.demo else 0.0
        s.tick.emit()
        t = int(s._pos * 10_000_000)
        s.do(lambda x: x.try_change_playback_position_async(t))
