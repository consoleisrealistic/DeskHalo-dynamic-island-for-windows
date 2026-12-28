"""Names the song that is playing on this PC or in the room. The recording lives in memory only and is gone after the answer."""
import io
import re
import json
import time
import wave
import array
import base64
import ctypes
import difflib
import logging
import queue
import threading
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import uuid
from concurrent.futures import ThreadPoolExecutor

from PySide6.QtCore import QObject, Signal, Slot, QUrl
from PySide6.QtGui import QDesktopServices

from .base import prop, later
from .lang import tr
from . import com, win
from .audio import loud
from .media import latin

log = logging.getLogger('island.hear')
audd = 'https://api.audd.io/'
atag = 'https://audiotag.info/api'
lrc = 'https://lrclib.net/api/search?'
itunes = 'https://itunes.apple.com/search?'
deezer = 'https://api.deezer.com/search?'
agent = {'User-Agent': 'DeskHalo/1.0 (DeskHalo for Windows)'}
rate, quiet = 16000, 0.004
# The first try starts after this many seconds of music. Listening goes on meanwhile, and a second try gets twice as much.
marks = (11.0, 24.0)

hears = '''This recording has a song in it, taken from a computer or a room. There may be talking, noise or effects over the music, and the song can be sped up, slowed down or cut as in short videos.
Listen to all of it. Write down every sung word you can make out, in order, exactly as sung, in the usual script of that language. Do not fix grammar, do not fill gaps with lyrics you know, and leave out what is only spoken.
Then say which song it could be, best guess first, up to four. Judge by the words you wrote, the melody and the voice.
{clue}Reply with only this JSON:
{{"kind": "song" or "instrumental" or "speech" or "silence", "language": "", "heard": "the sung words", "latin": "the same words in Latin letters", "songs": [{{"title": "", "artist": "", "sure": 0 to 100}}]}}
Leave songs empty when you have no idea. A wrong song is worse than none.'''

finds = '''These words were heard in a song. They were written down by ear, so some are wrong or missing:
"{heard}"
Language: {lang}
{clue}Search the web for the most unusual part of these words together with "lyrics", try more than one part, and find which song they are from. Prefer the original recording over covers and remixes.
Reply with only this JSON: {{"songs": [{{"title": "", "artist": "", "sure": 0 to 100}}]}} with up to five songs, best first, titles and artists in Latin letters as music apps write them. Leave songs empty when nothing fits.'''


def plain(t):
    """Letters and digits only, in lower case and without accents. Works for every script."""
    t = (c for c in unicodedata.normalize('NFKD', str(t or '').lower()) if not '\u0300' <= c <= '\u036f' and c != '\u093c' and c not in "'’")
    # Vowel signs are part of a Hindi or Tamil word, so marks stay.
    return ' '.join(''.join(c if unicodedata.category(c)[0] in 'LNM' else ' ' for c in t).split())


def bare(t):
    """A title without the (Official Video) and feat. parts."""
    return re.split(r'\s[-–|]\s|\s*[(\[]|\s+(?:feat|ft)\.?\s', str(t or ''))[0].strip() or str(t or '').strip()


def alike(a, b):
    a, b = plain(bare(a)), plain(bare(b))
    return bool(a and b) and (a == b or a.startswith(b + ' ') or b.startswith(a + ' ') or difflib.SequenceMatcher(None, a, b).ratio() > .82)


def by(a, b):
    """Whether two artist lines share a name."""
    f = lambda x: {plain(p) for p in re.split(r',|&|;|/| feat\.? | ft\.? | x | and ', str(x or ''), flags=re.I)} - {''}
    x, y = f(a), f(b)
    return any(i == j or (len(i) > 3 and i in j) or (len(j) > 3 and j in i) for i in x for j in y)


soft = (('chh', 'c'), ('sh', 's'), ('ch', 'c'), ('ph', 'f'), ('th', 't'), ('dh', 'd'), ('bh', 'b'), ('kh', 'k'), ('gh', 'g'), ('jh', 'j'), ('aa', 'a'), ('ee', 'i'), ('oo', 'u'), ('ou', 'u'), ('ei', 'e'), ('ai', 'e'),
        ('w', 'v'), ('z', 'j'), ('q', 'k'), ('x', 'ks'), ('y', 'i'))
small = frozenset('a an the i im you me my we us he she it is are am be to of in on and or so no not do dont that this with for your all oh ooh ah yeah hey la na uh o hai he ho hu main me mein tu tum ki ka ke ko se na ye vo jo to bhi hi re aur par'.split())


def sounds(t):
    """The words of a text the way they sound, so one spelling of a sung word finds another: kesariyaa and kesariya, tera and teraa."""
    t = plain(latin(str(t or '')))
    out = []
    for w in t.split():
        if w.isascii():
            for a, b in soft:
                w = w.replace(a, b)
            w = re.sub(r'(.)\1+', r'\1', w)
            w = w[:-1] if len(w) > 3 and w[-1] in 'hn' else w
            out.append(w)
        elif any('\u3040' <= c <= '\u9fff' for c in w):
            # Chinese and Japanese have no spaces between words.
            out += list(w)
        else:
            out.append(w)
    return out


def match(heard, words):
    """How well heard words fit lyrics: (share that fits in order, longest run, words that say something), or None when it cannot be told."""
    h, w = sounds(heard), sounds(words)
    # A line sung twice in a row counts once.
    h = [x for k, x in enumerate(h) if not (k > 5 and h[k - 6:k] == h[k:k + 6])][:90]
    if len(h) < 4 or not w:
        return None
    pool = {}
    for x in set(w):
        pool.setdefault(x[0], []).append(x)
    known = {}
    for x in set(h):
        if x in pool.get(x[0], ()):
            known[x] = x
        elif len(x) > 3:
            near = difflib.get_close_matches(x, [y for y in pool.get(x[0], ()) if abs(len(y) - len(x)) < 3], 1, .72)
            if near:
                known[x] = near[0]
    h = [known.get(x, '\0' + x) for x in h]
    top = difflib.SequenceMatcher(None, h, w, False).find_longest_match(0, len(h), 0, len(w))
    if not top.size:
        return 0.0, 0, 0
    a = max(0, top.b - top.a - 10)
    got = [b for b in difflib.SequenceMatcher(None, h, w[a:a + len(h) + 24], False).get_matching_blocks() if b.size]
    hit = [h[k] for b in got for k in range(b.a, b.a + b.size)]
    return len(hit) / len(h), top.size, len({x for x in hit if x not in small})


def verdict(m):
    """2: these are the lyrics, 1: could be, 0: they are not, -1: cannot be told."""
    if m is None:
        return -1
    part, run, solid = m
    if solid >= 3 and (part >= .55 and run >= 3 or part >= .4 and run >= 5):
        return 2
    return 1 if part >= .3 and solid >= 2 or part >= .8 else 0


def clues(title, by_):
    """Songs a window title may name. Videos are often called "Artist - Song (Official Video) | Label", either way round."""
    t = re.sub(r'\s*[(\[][^)\]]*[)\]]', ' ', str(title or ''))
    t = re.sub(r'(?i)\b(official|lyrical|lyrics?|music|video|audio|full song|song|hd|4k|slowed|reverb|remix|status|whatsapp|instagram|youtube|reels?|shorts)\b', ' ', t)
    parts = [' '.join(p.split()).strip(' -|:•"\'') for p in re.split(r'\s[-–—|•:]\s|\||: ', t)]
    parts = [p for p in parts if 1 < len(p) < 60][:3]
    who = re.sub(r'(?i)\s*(- topic|vevo|official|records?|music)\s*$', '', str(by_ or '')).strip()
    out = []
    if len(parts) > 1:
        out += [(parts[1], parts[0]), (parts[0], parts[1])]
    if parts:
        out.append((parts[0], who))
    return [x for k, x in enumerate(out) if x not in out[:k]][:3]


def parse(t):
    """The JSON object in an answer, also with a fence or a sentence around it."""
    t = str(t or '')
    i = t.find('{')
    while i >= 0:
        try:
            o = json.JSONDecoder().raw_decode(t[i:])[0]
            if isinstance(o, dict) and ('kind' in o or 'songs' in o):
                return o
        except ValueError:
            pass
        i = t.find('{', i + 1)
    return {}


def even(pcm):
    """Quiet recordings are made as loud as they can be. A microphone across the room is often far too soft to make out words."""
    a = array.array('h', pcm)
    if not a:
        return pcm
    # A few clicks should not decide how loud the rest may get.
    top = sorted(abs(x) for x in a[::7])[int(len(a[::7]) * .999) - 1] or 1
    k = min(30.0, 29000 / top)
    return pcm if k < 1.15 else array.array('h', [max(-32768, min(32767, int(x * k))) for x in a]).tobytes()


def pack(pcm, hz=rate):
    if hz == rate // 2:
        a = array.array('h', pcm)
        pcm = array.array('h', [(x + y) >> 1 for x, y in zip(a[::2], a[1::2])]).tobytes()
    b = io.BytesIO()
    with wave.open(b, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(hz)
        w.writeframes(pcm)
    return b.getvalue()


def peak(pcm):
    a = array.array('h', pcm)
    return max(max(a), -min(a)) / 32768 if a else 0.0


class form(ctypes.Structure):
    _pack_ = 1
    _fields_ = [('tag', ctypes.c_ushort), ('ch', ctypes.c_ushort), ('rate', ctypes.c_uint), ('bps', ctypes.c_uint), ('align', ctypes.c_ushort), ('bits', ctypes.c_ushort), ('more', ctypes.c_ushort)]


def turn(raw, ch, bits, hz):
    """Any shared-mode format to 16 kHz mono with 16 bits."""
    if bits == 32:
        a = array.array('f', raw)
        a = array.array('h', [int(max(-1.0, min(1.0, x)) * 32767) for x in a[::ch]])
    else:
        a = array.array('h', raw)[::ch]
    if hz == rate:
        return a.tobytes()
    n = int(len(a) * rate / hz)
    k = hz / rate
    if k >= 2:
        # Three neighbours together take the edge off before samples are dropped.
        m = len(a) - 2
        return array.array('h', [(a[j] + a[j + 1] + a[j + 2]) // 3 for j in (min(m - 1, int(i * k)) for i in range(n))] if m > 0 else []).tobytes()
    return array.array('h', [a[int(i * k)] for i in range(n)]).tobytes()


class speaker:
    """What the PC plays, taken before it reaches the speakers, or what the microphone hears."""
    def __init__(s, mic=False, ch=1, hz=rate, secs=1):
        s.room = int(secs * 10_000_000)
        s.loop = 0 if mic else 0x20000
        s.c = s.cap = s.dev = None
        en = com.make('bcde0395-e52f-467c-8e3d-c4579291692e', 'a95664d2-9614-4f35-a746-de8db63617e6')
        try:
            s.dev = com.com()
            en.call(4, ctypes.c_int(1 if mic else 0), ctypes.c_int(0 if mic else 1), ctypes.byref(s.dev.p))
        finally:
            en.free()
        try:
            try:
                f = form(1, ch, hz, hz * ch * 2, ch * 2, 16, 0)
                # Windows turns it into our format by itself.
                s.open(ctypes.byref(f), s.loop | 0x80000000 | 0x08000000)
                s.fmt = (ch, 16, hz)
            except OSError as e:
                log.info('own format refused, using the mix format: %s', e)
                s.drop()
                p = ctypes.c_void_p()
                s.make()
                s.c.call(8, ctypes.byref(p))
                try:
                    f = ctypes.cast(p, ctypes.POINTER(form))[0]
                    s.fmt = (f.ch, f.bits, f.rate)
                    if f.bits not in (16, 32):
                        raise OSError(f'{f.bits} bits')
                    s.c.call(3, ctypes.c_int(0), com.dword(s.loop), ctypes.c_longlong(s.room), ctypes.c_longlong(0), p, ctypes.c_void_p())
                finally:
                    ole = ctypes.WinDLL('ole32')
                    ole.CoTaskMemFree.argtypes = [ctypes.c_void_p]
                    ole.CoTaskMemFree(p)
            s.cap = com.com()
            s.c.call(14, ctypes.byref(com.gid('c8adbd64-e71e-48a0-a4de-185c395cd317')), ctypes.byref(s.cap.p))
            s.c.call(10)
        except Exception:
            s.close()
            raise

    def make(s):
        s.c = com.com()
        s.dev.call(3, ctypes.byref(com.gid('1cb9ad4c-dbfa-4c32-b178-c2f568a703b2')), com.dword(23), ctypes.c_void_p(), ctypes.byref(s.c.p))

    def open(s, f, flags):
        s.make()
        s.c.call(3, ctypes.c_int(0), com.dword(flags), ctypes.c_longlong(s.room), ctypes.c_longlong(0), f, ctypes.c_void_p())

    def read(s):
        out = b''.join(b for _, b in s.parts())
        return turn(out, *s.fmt) if out else b''

    def parts(s):
        """What came in since the last time, as it is: (when its first sample was played, the bytes). The clock is the one of time.perf_counter."""
        out, ch, bits, hz = [], *s.fmt
        n = ctypes.c_uint()
        while True:
            s.cap.call(5, ctypes.byref(n))
            if not n.value:
                return out
            p, k, fl, at = ctypes.c_void_p(), ctypes.c_uint(), com.dword(), ctypes.c_uint64()
            s.cap.call(3, ctypes.byref(p), ctypes.byref(k), ctypes.byref(fl), ctypes.c_void_p(), ctypes.byref(at))
            size, now = k.value * ch * bits // 8, time.perf_counter()
            when = at.value / 1e7
            if fl.value & 4 or not now - 30 < when < now + 1:
                when = now - k.value / hz
            out.append((when, bytes(size) if fl.value & 2 or not p.value else ctypes.string_at(p.value, size)))
            s.cap.call(4, k)

    def drop(s):
        if s.c is not None:
            s.c.free()
            s.c = None

    def close(s):
        if s.c is not None and s.cap is not None:
            try:
                s.c.call(11)
            except OSError:
                pass
        for x in (s.cap, s.c, s.dev):
            if x is not None:
                x.free()
        s.cap = s.c = s.dev = None


class hear(QObject):
    chg = Signal()
    lvl = Signal()
    show = Signal()
    got = Signal(object)

    st = prop(str, 'st', chg)
    song = prop('QVariantMap', 'song', chg)
    msg = prop(str, 'msg', chg)
    past = prop('QVariantList', 'past', chg)
    ready = prop(bool, 'ready', chg)
    exact = prop(bool, 'exact', chg)
    heard = prop(str, 'heard', chg)
    mic = prop(bool, 'mic', chg)
    lv = prop(float, 'lv', lvl)
    part = prop(float, 'part', lvl)

    def __init__(s, h, d='', demo=False):
        super().__init__()
        s.h, s.d, s.demo = h, d, demo
        s._st, s._msg, s._song, s._lv, s._part = '', '', {}, 0.0, 0.0
        s._past = [x for x in h.st.get('heard', []) if isinstance(x, dict) and x.get('t')][:60]
        s._ready = s._exact = s._mic = False
        s._heard = ''
        s.gen = 0
        s.got.connect(lambda f: f())
        s.fresh()

    @Slot()
    def fresh(s):
        """Whether there is anything to ask, and which covers are still on disk."""
        s._exact = bool(s.h.vt.get('atag') or s.h.vt.get('audd'))
        s._ready = s.demo or s.h.ask.gem() is not None or s._exact
        us = [x['u'] for x in s._past if x.get('u')]

        def done(r):
            for x in s._past if r else ():
                x['p'] = r.get(x.get('u'), x.get('p') or '')
            s.chg.emit()
        later(lambda: {u: s.h.live.pics.have([u])[0] for u in us}, done, 'covers')

    def set(s, v, msg=''):
        s._st, s._msg = v, msg
        s.chg.emit()

    # Starting and stopping

    @Slot()
    def tog(s):
        s.stop() if s._st in ('pc', 'mic', 'think') else s.go(False)

    @Slot()
    def again(s):
        """Listens even when the player already told the name."""
        s.go(True)

    @Slot()
    def stop(s):
        if s._st in ('pc', 'mic', 'think'):
            s.gen += 1
            s._lv = s._part = 0.0
            s.set('')

    def go(s, force):
        if s._st in ('pc', 'mic', 'think'):
            return
        s.fresh()
        m, src = s.h.media, int(s.h.cfg.value('hearsrc'))
        on_ = m._has and m._play and m._title and src != 2
        # A music app knows its own song. A web page only knows the name of the video, so that is no more than a hint.
        own = dict(t=m._title, a=m._artist, app=getattr(m, 'app', '')) if on_ and m._artist and m.music() and not force else None
        if not s._ready:
            if own:
                s.gen += 1
                s.look(s.gen, dict(t=own['t'], a=own['a'], sure=True, how='player'))
                return
            s.set('key')
            s.show.emit()
            return
        if s.demo or not win.on:
            return
        s.gen += 1
        s._song, s._part, s._heard, s._mic = {}, 0.0, '', src == 2
        s.set('mic' if src == 2 else 'pc')
        threading.Thread(target=s.run, args=(s.gen, src, own, clues(m._title, m._artist) if on_ else [], str(m._title)[:120] if on_ else ''), name='hear', daemon=True).start()

    def level(s, g, v, part):
        if g == s.gen:
            s._lv, s._part = v, part
            s.lvl.emit()

    def run(s, g, src, own, hints, title):
        ole = ctypes.WinDLL('ole32')
        ole.CoInitializeEx(None, 0)
        try:
            if own:
                # The player is right only while nothing else makes a sound, such as a reel in the browser.
                try:
                    on_ = loud()
                except Exception as e:
                    # Not known, so the sound itself has to decide.
                    log.info('sound sessions: %s', e)
                    on_ = None
                if on_ is not None and all(n in own['app'] for n in on_):
                    return s.look(g, dict(t=own['t'], a=own['a'], sure=True, how='player'))
            r = None
            if src != 2:
                try:
                    r = s.listen(g, False, src == 0, hints, title)
                except OSError as e:
                    log.info('PC sound: %s', e)
                    if src == 1:
                        raise
            if r is None and src != 1 and g == s.gen:
                s.got.emit(lambda: g == s.gen and (setattr(s, '_mic', True), s.set('mic')))
                # What a window on this PC is called says nothing about the room.
                r = s.listen(g, True, False, [], '')
            if g != s.gen:
                return
            if r is None:
                return s.end(g, 'no', tr('Nothing is playing on this PC') if src == 1 else tr('It is too quiet. Turn the song up or move closer'))
            if not r.get('t'):
                return s.end(g, 'no', {'speech': tr('Only talking was heard, no song'), 'instrumental': tr('This part has no singing. Try again when the words start')}.get(r.get('kind'), tr('No match. Try again during the chorus')))
            s.look(g, r)
        except Exception as e:
            log.warning('song: %s', str(e)[:160])
            s.end(g, 'no', s.why(e))
        finally:
            ole.CoUninitialize()

    def listen(s, g, mic, may, hints, title):
        """Records and looks for the name at the same time. None when it stays silent; with may that is decided quickly."""
        try:
            sp = speaker(mic)
        except OSError as e:
            if mic:
                raise nogo(tr('The microphone cannot be used. Check Windows Settings › Privacy › Microphone')) from e
            raise
        out, size, top, t0 = [], 0, 0.0, time.time()
        box, jobs, todo, best = queue.SimpleQueue(), 0, list(marks), {}
        try:
            while g == s.gen:
                time.sleep(.05)
                b = sp.read() if sp is not None else b''
                v = peak(b) if b else 0.0
                top = max(top, v)
                if sp is not None:
                    if top >= quiet:
                        out.append(b)
                        size += len(b)
                    elif time.time() - t0 > (1.8 if may else 6):
                        return None
                n = size / (rate * 2)
                s.got.emit(lambda v=min(1.0, v * (3 if mic else 1.4)) ** .7, p=min(1.0, n / marks[0]): s.level(g, v, p))
                late = time.time() - t0 > marks[-1] + 6
                if todo and (n >= todo[0] or late and n > 5):
                    if late:
                        todo[:] = todo[:1]
                    last = len(todo) == 1
                    todo.pop(0)
                    jobs += 1
                    threading.Thread(target=s.work, args=(g, box, b''.join(out), hints, title, last), name='hearname', daemon=True).start()
                    s.got.emit(lambda: g == s.gen and s.set('think'))
                if sp is not None and not todo:
                    sp.close()
                    sp = None
                try:
                    r = box.get_nowait()
                except queue.Empty:
                    if sp is None and not jobs:
                        return best
                    continue
                jobs -= 1
                if isinstance(r, Exception):
                    # One try that failed is no answer yet when another one is on its way.
                    if not jobs and (not todo or time.time() - t0 > marks[-1]) and not best:
                        raise r
                    continue
                if r.get('sure'):
                    return r
                if r.get('t') or not best.get('t'):
                    best = r
                if not jobs and not todo:
                    return best
        finally:
            if sp is not None:
                sp.close()
        return best

    def work(s, g, box, pcm, hints, title, last):
        try:
            box.put(s.name(even(pcm), hints, title, last, g))
        except Exception as e:
            log.info('song try: %s', str(e)[:160])
            box.put(e)

    def why(s, e):
        if isinstance(e, nogo):
            return str(e)
        if isinstance(e, (urllib.error.URLError, TimeoutError)) or type(e).__name__ == 'bad':
            return s.h.ask.gem().why(e) if s.h.ask.gem() is not None else tr('No internet connection')
        return tr('The sound could not be recorded')

    def end(s, g, st, msg=''):
        def f():
            if g == s.gen:
                s._lv = s._part = 0.0
                s.set(st, msg)
                s.show.emit()
        s.got.emit(f)

    # Finding the name

    def name(s, pcm, hints=(), title='', last=True, g=None):
        """Asks everything that is set up at once. The first certain answer wins."""
        box, n = queue.SimpleQueue(), 0
        ways = []
        if s.h.vt.get('atag'):
            ways.append(lambda: s.tag(s.h.vt.get('atag'), pack(pcm, rate // 2)))
        if s.h.vt.get('audd'):
            ways.append(lambda: s.sound(s.h.vt.get('audd'), pack(pcm[-int(rate * 2 * 12):])))
        gm = s.h.ask.strong()
        if gm is not None:
            ways.append(lambda: s.guess(gm, pack(pcm), hints, title, last, g))

        def go(f):
            try:
                box.put(f())
            except Exception as e:
                log.info('song service: %s', str(e)[:140])
                box.put(e)
        for f in ways:
            n += 1
            threading.Thread(target=go, args=(f,), name='hearway', daemon=True).start()
        best, err = {}, None
        for _ in range(n):
            r = box.get()
            if isinstance(r, Exception):
                err = r
            elif r.get('sure'):
                return r
            elif r.get('t') or not best.get('t') and r.get('kind'):
                best = r
        if not best and err is not None:
            raise err
        return best

    def form(s, url, key, wav, **kv):
        b = uuid.uuid4().hex
        head = ''.join(f'--{b}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n' for k, v in kv.items())
        body = head.encode()
        if wav is not None:
            body += (f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="s.wav"\r\nContent-Type: audio/wav\r\n\r\n').encode() + wav + b'\r\n'
        body += f'--{b}--\r\n'.encode()
        with urllib.request.urlopen(urllib.request.Request(url, data=body, headers=dict(agent, **{'Content-Type': 'multipart/form-data; boundary=' + b})), timeout=25) as r:
            return json.loads(r.read(2_000_000))

    def tag(s, key, wav):
        """AudioTag compares the sound itself with recordings. The key is the person's own, free for three hours of sound a month."""
        j = s.form(atag, key, wav, apikey=key, action='identify')
        if not j.get('success'):
            m = str(j.get('error') or '')
            raise nogo(tr('AudioTag did not accept the key') if 'key' in m.lower() else tr('The free AudioTag time for this month is used up') if 'balance' in m.lower() or 'credit' in m.lower() else 'AudioTag: ' + m[:120])
        end = time.time() + 40
        while time.time() < end:
            time.sleep(.6)
            r = s.form(atag, key, None, apikey=key, action='get_result', token=j.get('token') or '')
            if r.get('result') == 'found':
                d = sorted((x for x in r.get('data') or [] if x.get('tracks')), key=lambda x: -float(x.get('confidence') or 0))
                x = d[0]['tracks'][0] if d else []
                return dict(t=str(x[0]), a=str(x[1]) if len(x) > 1 else '', al=str(x[2] or '') if len(x) > 2 else '', sure=True, how='sound') if x and x[0] else {}
            if r.get('result') != 'wait' or not r.get('success', True):
                return {}
        return {}

    def sound(s, key, wav):
        """Compares the sound itself, so it also knows music without words. Needs the person's own AudD token."""
        j = s.form(audd, key, wav, api_token=key, **{'return': 'apple_music'})
        if j.get('status') != 'success':
            e = j.get('error') or {}
            raise nogo(tr('AudD did not accept the token') if e.get('error_code') in (900, 901) else 'AudD: ' + str(e.get('error_message') or '')[:120])
        x = j.get('result') or {}
        return dict(t=x['title'], a=x.get('artist') or '', al=x.get('album') or '', sure=True, how='sound') if x.get('title') else {}

    def ask(s, gm, parts, web=False, timeout=60):
        body = {'contents': [{'role': 'user', 'parts': parts}], 'generationConfig': {'temperature': 0}}
        if web:
            body['tools'] = [{'google_search': {}}]
        return parse(s.h.ask.attempt(gm, body, lambda c, b: c.once(b, timeout), lambda n: None)[1])

    @staticmethod
    def songs(o):
        out = []
        for x in (o.get('songs') or [])[:5]:
            if isinstance(x, dict) and str(x.get('title') or '').strip():
                try:
                    sure = float(x.get('sure') or 0)
                except (TypeError, ValueError):
                    sure = 0.0
                out.append((str(x['title']).strip()[:120], str(x.get('artist') or '').strip()[:120], sure))
        return out

    def guess(s, gm, wav, hints, title, last, g=None):
        """Gemini writes down the words and names songs. Only a song whose real lyrics have these words counts as found."""
        clue = f'A window that plays sound is titled "{title}". It may name the song, or something else.\n' if title else ''
        o = s.ask(gm, [{'text': hears.format(clue=clue)}, {'inline_data': {'mime_type': 'audio/wav', 'data': base64.b64encode(wav).decode()}}])
        kind = str(o.get('kind') or '')
        words = str(o.get('heard') or '').strip()[:900]
        alt = str(o.get('latin') or '').strip()[:900]
        if words and g is not None:
            s.got.emit(lambda: g == s.gen and s._st == 'think' and (setattr(s, '_heard', ' '.join(words.split())[:160]), s.chg.emit()))
        first = s.songs(o)
        seen, maybe = set(), None

        def walk(rows, trust):
            """Checks songs against their lyrics, several at once, and keeps the best that is only likely."""
            nonlocal maybe
            rows = [r for r in rows if (plain(bare(r[0])), plain(r[1])[:12]) not in seen]
            seen.update((plain(bare(r[0])), plain(r[1])[:12]) for r in rows)
            if not rows:
                return None
            with ThreadPoolExecutor(5) as ex:
                got = list(ex.map(lambda r: s.check(r[0], r[1], words, alt), rows))
            for (v, m, t, a), r in sorted(zip(got, rows), key=lambda x: (-x[0][0], -x[0][1])):
                log.info('song check: verdict %d, fit %.2f', v, m)
                if v == 2:
                    return dict(t=t, a=a, sure=True, how='words')
                p = (m if v == 1 else .35 if v < 0 and r[2] >= trust else 0)
                if p and (maybe is None or p > maybe[0]):
                    maybe = (p, dict(t=t, a=a, sure=False, how='guess'))
            return None
        hit = walk([(t, a, 0) for t, a in hints] + first, 80)
        if hit:
            return hit
        if len(sounds(alt or words)) >= 5:
            try:
                p = s.ask(gm, [{'text': finds.format(heard=(words + (' / ' + alt if alt and plain(alt) != plain(words) else ''))[:700], lang=str(o.get('language') or 'unknown')[:40], clue=clue)}], True)
                hit = walk(s.songs(p), 75)
                if hit:
                    return hit
            except Exception as e:
                log.info('song by words: %s', str(e)[:120])
        # Shown only at the end, and marked as a guess. A name that no music service knows was made up.
        if maybe and last:
            y = {}
            try:
                y = s.find(maybe[1])
            except (OSError, ValueError, KeyError):
                pass
            if y:
                return dict(maybe[1], **{k: y[k] for k in ('t', 'a')})
        return dict(kind=kind)

    def check(s, t, a, *heard):
        """(verdict, fit, title, artist) for one song, from its lyrics on LRCLIB."""
        rows = []
        who = re.split(r',|&|;| feat| ft', a)[0].strip()
        for q in ([dict(track_name=bare(t), artist_name=who)] if who else []) + [dict(q=f'{bare(t)} {who}'.strip())]:
            try:
                got = s.fetch(lrc + urllib.parse.urlencode(q))
            except (OSError, ValueError):
                continue
            rows = [r for r in got if isinstance(r, dict) and r.get('plainLyrics') and alike(r.get('trackName'), t)] if isinstance(got, list) else []
            if rows:
                break
        best = (-1, 0.0, t, a)
        for r in rows[:10]:
            for x in heard:
                if not x or not same(latin(x), latin(r['plainLyrics'])):
                    continue
                m = match(x, r['plainLyrics'])
                v = (verdict(m), m[0] if m else 0.0)
                if v > best[:2]:
                    best = (*v, r.get('trackName') or t, r.get('artistName') or a)
        return best

    def fetch(s, u):
        with urllib.request.urlopen(urllib.request.Request(u, headers=agent), timeout=9) as r:
            return json.loads(r.read(4_000_000))

    def look(s, g, r):
        """Shows the result, then adds the cover, the album and the proper spelling."""
        x = dict(t=r['t'], a=r.get('a') or '', al=r.get('al') or '', p='', u='', sure=bool(r.get('sure')), how=r.get('how') or '', at=int(time.time()))

        def first():
            if g != s.gen:
                return
            s._song, s._lv, s._part, s._heard = dict(x), 0.0, 0.0, ''
            s.set('ok')
            s.save(x)
            s.show.emit()
        s.got.emit(first)

        def more():
            try:
                y = s.find(x)
            except Exception as e:
                log.info('song cover: %s', str(e)[:120])
                return
            if y:
                x.update(y)
                x['p'] = s.h.live.pics.want([x['u']])[0] if x['u'] else ''
                s.got.emit(lambda: s.better(g, x))
        threading.Thread(target=more, name='hearpic', daemon=True).start()

    def find(s, x):
        q = f"{bare(x['t'])} {re.split(r',|&', x['a'])[0].strip()}".strip()
        try:
            for r in s.fetch(itunes + urllib.parse.urlencode(dict(term=q, media='music', entity='song', limit=10))).get('results', []):
                if alike(r.get('trackName'), x['t']) and (not x['a'] or by(r.get('artistName'), x['a'])):
                    return dict(t=r['trackName'], a=r['artistName'], al=x.get('al') or r.get('collectionName') or '', u=re.sub(r'/\d+x\d+bb\.', '/600x600bb.', r.get('artworkUrl100') or ''))
        except (OSError, ValueError, KeyError) as e:
            log.info('itunes: %s', str(e)[:80])
        for r in s.fetch(deezer + urllib.parse.urlencode(dict(q=q, limit=10))).get('data', []):
            if alike(r.get('title'), x['t']) and (not x['a'] or by((r.get('artist') or {}).get('name'), x['a'])):
                return dict(t=r['title'], a=r['artist']['name'], al=x.get('al') or (r.get('album') or {}).get('title') or '', u=(r.get('album') or {}).get('cover_big') or '')
        return {}

    def better(s, g, x):
        for y in s._past:
            if y['at'] == x['at']:
                y.update(x)
        s.keep()
        if g == s.gen and s._st == 'ok':
            s._song = dict(x)
        s.chg.emit()

    # Found songs

    def save(s, x):
        s._past = ([dict(x)] + [y for y in s._past if not (alike(y['t'], x['t']) and by(y['a'], x['a']))])[:60]
        s.keep()

    def keep(s):
        if not s.demo:
            s.h.st.put('heard', [{k: v for k, v in x.items() if k != 'p'} for x in s._past])

    @Slot(int)
    def drop(s, at):
        s._past = [x for x in s._past if x['at'] != at]
        s.keep()
        s.chg.emit()

    @Slot()
    def clear(s):
        s._past = []
        s.keep()
        s.chg.emit()

    @Slot(str, str, str)
    def play(s, where, t, a):
        q = urllib.parse.quote(f"{bare(t)} {re.split(r',|&', a)[0].strip()}".strip(), safe='')
        if where == 'spotify':
            if not (s.h.doer.app('spotify') and win.run('spotify:search:' + q)):
                QDesktopServices.openUrl(QUrl('https://open.spotify.com/search/' + q, QUrl.StrictMode))
        else:
            QDesktopServices.openUrl(QUrl(('https://www.youtube.com/results?search_query=' if where == 'youtube' else 'https://music.youtube.com/search?q=') + q, QUrl.StrictMode))

    @Slot(result=bool)
    def tagged(s):
        return bool(s.h.vt.get('atag'))

    @Slot(str)
    def settag(s, v):
        s.h.vt.put(atag=v.strip())
        s.fresh()

    @Slot(result=bool)
    def token(s):
        return bool(s.h.vt.get('audd'))

    @Slot(str)
    def settoken(s, v):
        s.h.vt.put(audd=v.strip())
        s.fresh()


class nogo(Exception):
    """A problem that is already worded for the person."""


def same(x, w):
    """Whether two texts are written in the same script, because only then can they be compared."""
    f = lambda t: max((sum(1 for c in t[:3000] if a <= c <= b), n) for n, (a, b) in enumerate((('a', 'z'), ('\u0900', '\u097f'), ('\u0600', '\u06ff'), ('\u0400', '\u04ff'), ('\u3040', '\u9fff'), ('\uac00', '\ud7a3'), ('\u0a00', '\u0d7f'))))[1]
    return f(str(x).lower()) == f(str(w).lower())
