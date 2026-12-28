"""Teleprompter: scripts that scroll in the island, right under the webcam, at a set speed or along with your voice."""
import re
import time
import uuid
import array
import ctypes
import logging
import threading

from PySide6.QtCore import QObject, Property, QTimer, Signal, Slot

from . import win

log = logging.getLogger('island.prompt')
biggest, most = 60000, 60

sample = ('Hi! This is your teleprompter. It sits right under the webcam, so when you read from it, you look at the camera.\n\n'
          'Click the text to pause and go on. The mouse wheel moves it a line back or forward. After a click, Space and the arrow keys work too.\n\n'
          'Turn on Follow my voice and the text keeps pace with you: it moves while you speak and waits when you stop.\n\n'
          'Lines in [brackets] are notes for you. They are shown dimmed, so you know not to read them out.')


def words(t):
    """Words to read out; [notes] do not count. Scripts without spaces count by letters."""
    t = re.sub(r'\[[^\]\n]*\]', ' ', t)
    cjk = len(re.findall(r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af\u0e00-\u0e7f]', t))
    rest = re.sub(r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af\u0e00-\u0e7f]', ' ', t)
    return len([w for w in rest.split() if re.search(r'\w', w)]) + round(cjk / 2.2)


def beats(t):
    """About how many syllables a script has. The ear counts syllables, not words."""
    t = re.sub(r'\[[^\]\n]*\]', ' ', t)
    n = 0
    for w in re.findall(r'\w+', t):
        k = len(re.findall(r'[aeiouyàáâãäåæèéêëìíîïòóôõöøùúûüýœаеёиоуыэюяαεηιουω]+', w.lower()))
        # Indian scripts: a letter is a syllable unless it is joined to the next one.
        k = k or len(re.findall(r'[\u0905-\u0939\u0958-\u0961\u0985-\u09b9\u0a05-\u0a39\u0a85-\u0ab9\u0b85-\u0bb9\u0c05-\u0c39\u0c85-\u0cb9\u0d05-\u0d39](?![\u094d\u09cd\u0a4d\u0acd\u0bcd\u0c4d\u0ccd\u0d4d])', w))
        k = k or len(re.findall(r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]', w)) or max(1, round(len(w) / 2.6))
        n += k
    return n


class ear:
    """Tells from the microphone whether somebody speaks and how many syllables a second. It needs no words and no
    internet, so it works in every language."""
    def __init__(s, rate=16000):
        s.rate, s.hop = rate, rate // 100
        s.rest, s.n = array.array('h'), 0
        s.env, s.floor, s.top = 0.0, 0.0, 0.0
        s.till, s.hits, s.up, s.low, s.on = -1.0, [], False, 0.0, []
        s.slow = 0.0

    def feed(s, pcm):
        s.rest.extend(array.array('h', pcm))
        k = 0
        while len(s.rest) - k >= s.hop:
            f = s.rest[k:k + s.hop]
            k += s.hop
            # Every second sample is enough for loudness.
            v = (sum(x * x for x in f[::2]) / (len(f) // 2)) ** .5 / 32768
            s.frame(v)
        s.rest = s.rest[k:]

    def frame(s, v):
        s.n += 1
        t = s.n / 100.0
        s.env += (v - s.env) * .30
        s.slow += (v - s.slow) * .06
        # The quiet of the room: drops at once, rises slowly.
        s.floor = min(s.env, s.floor + max(.00002, s.floor * .004)) if s.n > 12 else max(s.floor, 0.0) or s.env
        if s.env > max(.0045, s.floor * 3.2):
            s.till = t + .42
        # One syllable is one hump of loudness.
        if s.env > s.slow * 1.10 and s.env > max(.0045, s.floor * 3.2) and not s.up and (not s.hits or t - s.hits[-1] > .09):
            s.up = True
            s.hits.append(t)
        elif s.env < s.slow * .98:
            s.up = False
        s.on = (s.on + [t < s.till])[-400:]
        s.hits = [x for x in s.hits if t - x < 4.0]

    talking = property(lambda s: s.n / 100.0 < s.till)

    def speed(s):
        """Syllables a second while speaking, over the last four seconds. 0 when there was too little to tell."""
        on = sum(s.on) / 100.0
        return len(s.hits) * 1.08 / on if on > 1.2 and len(s.hits) >= 4 else 0.0


class prompt(QObject):
    chg = Signal()
    state = Signal()
    flow = Signal()
    got = Signal(object)

    def __init__(s, st, cfg=None):
        super().__init__()
        s.st, s.cfg = st, cfg
        v = st.get('scripts', None)
        s.rows = [dict(id=str(x['id']), t=str(x.get('t') or '')[:80], x=x['x'][:biggest]) for x in v if isinstance(x, dict) and x.get('id') and isinstance(x.get('x'), str)] if isinstance(v, list) else []
        if not s.rows:
            old = st.get('prompt', None)
            s.rows = [dict(id='first', t='' if isinstance(old, str) and old.strip() else 'Try me', x=old[:biggest] if isinstance(old, str) and old.strip() else sample)]
        s.cur = st.get('script', '')
        if s.row is None:
            s.cur = s.rows[0]['id']
        s._on, s._play, s._seen = False, False, True
        s._talk, s._rate, s._lv, s._hear, s.gen = False, 0.0, 0.0, '', 0
        s._sum = {}
        s.got.connect(lambda f: f())
        s.sv = QTimer(s, singleShot=True, interval=600, timeout=s.save)

    row = property(lambda s: next((x for x in s.rows if x['id'] == s.cur), None))

    def tally(s, x):
        k = s._sum.get(x['id'])
        if not k or k[0] != x['x']:
            k = s._sum[x['id']] = (x['x'], words(x['x']), max(1, beats(x['x'])))
        return k

    text = Property(str, lambda s: s.row['x'], notify=chg)
    title = Property(str, lambda s: s.name(s.row), notify=chg)
    script = Property(str, lambda s: s.cur, notify=chg)
    count = Property(int, lambda s: s.tally(s.row)[1], notify=chg)
    syll = Property(int, lambda s: s.tally(s.row)[2], notify=chg)
    scripts = Property('QVariantList', lambda s: [dict(id=x['id'], t=s.name(x), n=s.tally(x)[1]) for x in s.rows], notify=chg)
    on = Property(bool, lambda s: s._on, notify=state)
    play = Property(bool, lambda s: s._play, notify=state)
    # False when Windows could not keep the island out of screen sharing.
    hidden = Property(bool, lambda s: s._seen, notify=state)
    talking = Property(bool, lambda s: s._talk, notify=flow)
    rate = Property(float, lambda s: s._rate, notify=flow)
    level = Property(float, lambda s: s._lv, notify=flow)
    hearing = Property(str, lambda s: s._hear, notify=flow)

    def name(s, x):
        if x['t']:
            return x['t']
        one = next((l.strip(' #*[]') for l in x['x'].split('\n') if l.strip(' #*[]')), '')
        return one[:40] or 'New script'

    def save(s):
        s.st.put('scripts', s.rows)
        s.st.put('script', s.cur)

    def stop(s):
        s.deaf()
        if s.sv.isActive():
            s.sv.stop()
            s.save()

    def changed(s):
        s.sv.start()
        s.chg.emit()

    @Slot(str)
    def write(s, t):
        t = str(t or '')[:biggest]
        if t != s.row['x']:
            s.row['x'] = t
            s.changed()

    @Slot(str)
    def rename(s, t):
        t = ' '.join(str(t or '').split())[:80]
        if t != s.name(s.row):
            s.row['t'] = t
            s.changed()

    @Slot()
    def new(s):
        if len(s.rows) >= most:
            return
        # An empty one is used again instead of piling up.
        x = next((x for x in s.rows if not x['x'].strip() and not x['t']), None)
        if x is None:
            x = dict(id=uuid.uuid4().hex[:12], t='', x='')
            s.rows.insert(0, x)
        s.cur = x['id']
        s.changed()

    @Slot(str)
    def pick(s, i):
        if any(x['id'] == i for x in s.rows) and i != s.cur:
            s.cur = i
            s.changed()

    @Slot(str)
    def rm(s, i):
        s.rows = [x for x in s.rows if x['id'] != i] or [dict(id=uuid.uuid4().hex[:12], t='', x='')]
        if s.row is None:
            s.cur = s.rows[0]['id']
        s.changed()

    @Slot()
    def go(s):
        if s.text.strip():
            s._on, s._play = True, True
            s.state.emit()
            if s.cfg is not None and s.cfg.value('pvoice'):
                s.listen()

    @Slot()
    def end(s):
        if s._on:
            s._on, s._play = False, False
            s.deaf()
            s.state.emit()

    @Slot(bool)
    def run(s, v):
        if s._on and v != s._play:
            s._play = v
            s.state.emit()

    @Slot()
    def tog(s):
        """The shortcut: start, then pause and carry on."""
        if s._on:
            s.run(not s._play)
        else:
            s.go()

    def shown(s, ok):
        if ok != s._seen:
            s._seen = ok
            s.state.emit()

    # Following the voice

    @Slot()
    def listen(s):
        s.gen += 1
        s._hear, s._talk, s._rate = 'on', False, 0.0
        s.flow.emit()
        if win.on:
            threading.Thread(target=s.follow, args=(s.gen,), name='promptear', daemon=True).start()

    @Slot()
    def deaf(s):
        if s._hear:
            s.gen += 1
            s._hear, s._talk, s._rate, s._lv = '', False, 0.0, 0.0
            s.flow.emit()

    def set(s, g, talk, rate, lv):
        if g == s.gen:
            s._talk, s._rate, s._lv = talk, rate, lv
            s.flow.emit()

    def follow(s, g):
        from .hear import speaker, rate
        ole = ctypes.WinDLL('ole32')
        ole.CoInitializeEx(None, 0)
        mic = None
        try:
            mic = speaker(True)
            e = ear(rate)
            while s.gen == g:
                time.sleep(.05)
                b = mic.read()
                if b:
                    e.feed(b)
                    s.got.emit(lambda a=e.talking, r=e.speed(), v=min(1.0, (e.env / .12) ** .6): s.set(g, a, r, v))
        except Exception as x:
            log.info('microphone for the teleprompter: %s', x)

            def failed():
                if g == s.gen:
                    # Without a microphone the text goes on at the set speed.
                    s._hear = 'no'
                    s.flow.emit()
            s.got.emit(failed)
        finally:
            if mic is not None:
                mic.close()
            ole.CoUninitialize()
