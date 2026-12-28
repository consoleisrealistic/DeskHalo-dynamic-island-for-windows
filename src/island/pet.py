"""A pet that lives in the island. It gets hungry, tired and bored in real time, also while DeskHalo is closed.

Nothing here can be rushed: food takes time to eat and to settle, a full pet turns its head away, play costs energy,
and petting stops being fun when it goes on for too long. It can be neglected, but it never dies.
"""
import os
import time
import wave
import array
import random
import logging
import threading

from PySide6.QtCore import QObject, Property, Signal, Slot, QTimer

from . import win

log = logging.getLogger('island.pet')
kinds = ('cat', 'dog', 'panda', 'hamster')
hour = 3600.0

# For each animal: points an hour. empty = how fast it gets hungry, tired = how fast energy goes, rest = how fast sleep brings it back,
# bored = how fast it gets bored, touch = how many strokes it enjoys in a row.
ways = {
    'cat': dict(empty=3.3, tired=5.6, rest=42.0, bored=1.5, touch=16),
    'dog': dict(empty=3.1, tired=4.8, rest=36.0, bored=2.2, touch=34),
    'panda': dict(empty=4.0, tired=5.2, rest=38.0, bored=1.4, touch=24),
    'hamster': dict(empty=3.7, tired=5.8, rest=48.0, bored=1.6, touch=12)}

# id: name, picture, what it fills, joy, seconds to eat, kind of food (meal, snack, treat, drink), sound
dishes = {
    'kibble': ('Dry food', 0, 34, 2, 14, 'meal', 'crunch'),
    'fish': ('Fish', 1, 30, 7, 12, 'meal', 'soft'),
    'chicken': ('Chicken', 2, 32, 7, 13, 'meal', 'soft'),
    'bamboo': ('Bamboo', 7, 30, 6, 16, 'meal', 'crunch'),
    'seeds': ('Seed mix', 0, 32, 3, 14, 'meal', 'nibble'),
    'milk': ('Pet milk', 3, 10, 5, 9, 'snack', 'lap'),
    'carrot': ('Carrot', 6, 9, 3, 9, 'snack', 'crunch'),
    'apple': ('Apple', 8, 9, 4, 9, 'snack', 'crunch'),
    'broccoli': ('Broccoli', 10, 10, 2, 10, 'snack', 'nibble'),
    'bone': ('Bone', 5, 4, 10, 20, 'treat', 'crunch'),
    'biscuit': ('Biscuit', 4, 6, 8, 6, 'treat', 'crunch'),
    'bun': ('Panda bun', 14, 8, 8, 7, 'treat', 'soft'),
    'sunflower': ('Sunflower seeds', 9, 5, 8, 8, 'treat', 'nibble'),
    'nut': ('Hazelnut', 11, 6, 8, 8, 'treat', 'nibble'),
    'water': ('Water', 12, 0, 1, 7, 'drink', 'lap')}
menu = {
    'cat': ('kibble', 'fish', 'chicken', 'milk', 'biscuit', 'water'),
    'dog': ('kibble', 'chicken', 'bone', 'biscuit', 'milk', 'carrot', 'water'),
    'panda': ('bamboo', 'apple', 'carrot', 'bun', 'milk', 'water'),
    'hamster': ('seeds', 'sunflower', 'nut', 'carrot', 'broccoli', 'water')}
loves = {'cat': 'fish', 'dog': 'bone', 'panda': 'bamboo', 'hamster': 'sunflower'}
games = {'cat': (('ball', 'Ball', 'ball'), ('feather', 'Feather', 'wand')), 'dog': (('ball', 'Fetch', 'ball'), ('dig', 'Zoomies', 'bolt')),
         'panda': (('ball', 'Ball', 'ball'), ('roll', 'Tumble', 'sync')), 'hamster': (('ball', 'Ball', 'ball'), ('wheel', 'Wheel', 'speed'))}
effort = dict(ball=(9, 11, 22), feather=(8, 12, 18), dig=(12, 13, 12), roll=(7, 10, 12), wheel=(11, 10, 20))
# What it can wear, and the level that brings it.
wears = ((0, 'Nothing', 1), (1, 'Collar', 2), (2, 'Bow tie', 3), (4, 'Flower', 4), (3, 'Bow', 5), (5, 'Party hat', 7), (6, 'Crown', 10))
longest = 21


def clamp(v, a=0.0, b=100.0):
    return max(a, min(b, v))


def need(level):
    """Points from one level to the next. A cared for pet gains about 60 a day."""
    return int(round((40 + 22 * (level - 1) ** 1.25) / 5.0) * 5)


def dark(now, kind=''):
    h = time.localtime(now).tm_hour
    # Hamsters are up late and sleep into the morning.
    return 2 <= h < 10 if kind == 'hamster' else h >= 22 or h < 7


def fresh(kind, colour, name, now):
    return dict(kind=kind, colour=colour, name=name, full=62.0, joy=70.0, energy=82.0, level=1, xp=0, born=now, at=now, asleep=False, since=now, wear=0, dye=0,
                belly=[], ate=0.0, treats=[], drank=now, stroked=0.0, strokes=0.0, played=0.0, sore=0.0, today='', got=0, log=[], told=0.0)


class pet(QObject):
    chg = Signal()
    moved = Signal()
    cue = Signal(str, str)
    calls = Signal(str, str)
    outchg = Signal()
    held = Signal(float, float)
    dropped = Signal(float, float)

    def __init__(s, st, cfg, d, demo=False):
        super().__init__()
        s.st, s.cfg, s.d, s.demo = st, cfg, d, demo
        o = st.get('pet', {})
        o = o if isinstance(o, dict) else {}
        s.all = {}
        for k, v in (o.get('all') or {}).items():
            if k in kinds and isinstance(v, dict):
                b = fresh(k, 0, k.title(), time.time())
                s.all[k] = {**b, **{x: y for x, y in v.items() if x in b and (not isinstance(y, (int, float)) or abs(y) < 1e12) and (isinstance(y, type(b[x])) or isinstance(y, (int, float)) and isinstance(b[x], (int, float)) and not isinstance(y, bool))}}
                s.all[k]['log'] = [x for x in s.all[k]['log'] if len(x) == 3 and isinstance(x[0], (int, float)) and all(isinstance(y, str) for y in x[1:])]
                s.all[k]['xp'], s.all[k]['level'] = max(0, min(10 ** 9, s.all[k]['xp'])), max(1, min(999, s.all[k]['level']))
        s.cur = o.get('cur') if o.get('cur') in s.all else ''
        s._act, s._arg, s._x, s._dir, s._long, s.until = 'sit', '', .42, 1, 0.0, 0.0
        s._out, s._say, s._picking = False, '', False
        s.spot = o.get('spot') if isinstance(o.get('spot'), list) and len(o.get('spot')) == 2 else [-1, -1]
        s.see, s.busy = 0, ''
        s.dish, s.eaten = '', 0.0
        s.tm = QTimer(s, interval=20000, timeout=s.tick)
        s.mind = QTimer(s, singleShot=True, timeout=s.think)
        s.hush = QTimer(s, singleShot=True, interval=4200, timeout=s.quiet)
        s.last = {}
        if s.p:
            s.catch(time.time())
            s._act = 'sleep' if s.p['asleep'] else 'sit'
            s._x = .77 if s.p['asleep'] else .42

    p = property(lambda s: s.all.get(s.cur))

    def f(k, d=0):
        return lambda s: s.p[k] if s.p else d

    has = Property(bool, lambda s: s.p is not None, notify=chg)
    picking = Property(bool, lambda s: s._picking or s.p is None, notify=chg)
    kind = Property(int, lambda s: kinds.index(s.cur) if s.cur else 0, notify=chg)
    colour = Property(int, f('colour'), notify=chg)
    wear = Property(int, f('wear'), notify=chg)
    dye_ = Property(int, f('dye'), notify=chg)
    name = Property(str, f('name', ''), notify=chg)
    full = Property(float, f('full'), notify=chg)
    joy = Property(float, f('joy'), notify=chg)
    energy = Property(float, f('energy'), notify=chg)
    level = Property(int, f('level', 1), notify=chg)
    xp = Property(int, f('xp'), notify=chg)
    need_ = Property(int, lambda s: need(s.p['level']) if s.p else 40, notify=chg)
    asleep = Property(bool, f('asleep', False), notify=chg)
    days = Property(int, lambda s: int((time.time() - s.p['born']) // 86400) + 1 if s.p else 1, notify=chg)
    # 1 for a baby, 0 for a grown animal. It grows up over the first eight levels.
    baby = Property(float, lambda s: clamp(1 - ((s.p['level'] - 1) + s.p['xp'] / need(s.p['level'])) / 7.0, 0, 1) if s.p else 1.0, notify=chg)
    mood = Property(str, lambda s: s.feel(), notify=chg)
    say = Property(str, lambda s: s._say, notify=chg)
    act = Property(str, lambda s: s._act, notify=moved)
    arg = Property(str, lambda s: s._arg, notify=moved)
    x = Property(float, lambda s: s._x, notify=moved)
    long_ = Property(float, lambda s: s._long, notify=moved)
    out = Property(bool, lambda s: s._out, notify=outchg)
    foods = Property('QVariantList', lambda s: s.table(), notify=chg)
    toys = Property('QVariantList', lambda s: [dict(k=k, n=n, ic=i) for k, n, i in games[s.cur]] if s.cur else [], notify=chg)
    closet = Property('QVariantList', lambda s: [dict(k=k, n=n, lv=lv, ok=bool(s.p) and s.p['level'] >= lv) for k, n, lv in wears], notify=chg)
    diary = Property('QVariantList', lambda s: [dict(t=t, ic=i, at=a) for a, i, t in (s.p['log'] if s.p else [])][:8], notify=chg)
    owned = Property('QVariantList', lambda s: [dict(kind=kinds.index(k), name=v['name'], level=v['level'], colour=v['colour'], wear=v['wear'], dye=v['dye']) for k, v in s.all.items()], notify=chg)

    def start(s):
        s.tm.start()

    def stop(s):
        s.save()

    def save(s):
        if not s.demo:
            s.st.put('pet', dict(cur=s.cur, all=s.all, spot=s.spot))

    # Time passing

    def catch(s, now):
        """Lives through the time since the last look in small steps, asleep or awake."""
        p = s.p
        gap = now - p['at']
        if gap <= 0 or gap > 400 * 86400:
            # The clock of the PC was changed.
            p['at'] = now
            return
        if gap > 2.5 * 86400:
            # A long time alone. A neighbour looked after it, so it is hungry and a bit sad, but well.
            p.update(full=min(p['full'], 34.0), joy=min(p['joy'], 38.0), energy=80.0, asleep=False, belly=[], strokes=0.0, treats=[], sore=0.0, drank=now - 3 * hour, at=now)
            return
        t = p['at']
        while t < now:
            step = min(300.0, now - t) if now - t > 60 else now - t
            s.live(p, t + step, step)
            t += step
        p['at'] = now

    def live(s, p, now, dt):
        w, h = ways[p['kind']], dt / hour
        zz = p['asleep']
        # Food on its way from the bowl to the stomach
        for b in p['belly']:
            a = min(b[0], b[1] * dt)
            p['full'] = clamp(p['full'] + a)
            b[0] -= a
        p['belly'] = [b for b in p['belly'] if b[0] > .01]
        p['full'] = clamp(p['full'] - w['empty'] * h * (.45 if zz else 1), 6)
        p['energy'] = clamp(p['energy'] + (w['rest'] if zz else -w['tired']) * h, 4)
        fall = w['bored'] * (0 if zz else 1)
        if p['full'] < 25:
            fall += (25 - p['full']) * .22
        if p['energy'] < 15 and not zz:
            fall += 4
        if now < p['sore']:
            fall += 9
        if now - p['drank'] > 13 * hour:
            fall += 1
        p['joy'] = clamp(p['joy'] - fall * h, 5)
        p['strokes'] = max(0.0, p['strokes'] - dt / 40.0)
        if zz:
            if p['energy'] >= 99 and not (dark(now, p['kind'])) or p['full'] < 7 and p['energy'] > 55:
                p['asleep'], p['since'] = False, now
        elif p['energy'] < 16 or p['energy'] < 62 and dark(now, p['kind']) and now - p['since'] > 1500:
            p['asleep'], p['since'] = True, now

    def tick(s):
        p = s.p
        if not p:
            return
        was, now = p['asleep'], time.time()
        s.catch(now)
        if was != p['asleep'] and not s.busy:
            s.settle(p['asleep'])
        s.warn(now)
        if int(now) % 60 < 20:
            s.save()
        s.chg.emit()

    def warn(s, now):
        p = s.p
        if not s.cfg.value('tpet') or not s.cfg.value('wpet') or p['asleep'] or now - p['told'] < 3 * hour or dark(now) or now - p['born'] < 1800:
            return
        why = 'Is hungry and waits for you' if p['full'] < 24 else 'Feels lonely and wants to play' if p['joy'] < 22 else ''
        if why:
            p['told'] = now
            s.calls.emit(p['name'], why)

    def feel(s):
        p = s.p
        if not p:
            return ''
        now = time.time()
        if p['asleep']:
            return 'Sleeping'
        if now < p['sore']:
            return 'Tummy ache'
        if p['full'] < 10:
            return 'Starving'
        if p['full'] < 30:
            return 'Hungry'
        if p['energy'] < 24:
            return 'Sleepy'
        if now - p['drank'] > 13 * hour:
            return 'Thirsty'
        if p['joy'] < 22:
            return 'Lonely'
        if p['joy'] < 42:
            return 'Bored'
        if p['joy'] > 86 and p['full'] > 45:
            return 'Ecstatic'
        return 'Happy' if p['joy'] > 62 else 'Content'

    def table(s):
        p, out = s.p, []
        if not p:
            return out
        for k in menu[s.cur]:
            n, pic, fill, joy, secs, sort, snd = dishes[k]
            out.append(dict(k=k, n=n, pic=pic, sort=sort, love=loves[s.cur] == k, no=s.refuse(k)))
        return out

    def refuse(s, k):
        """Why it would not take this now, or nothing."""
        p, now = s.p, time.time()
        n, pic, fill, joy, secs, sort, snd = dishes[k]
        coming = sum(b[0] for b in p['belly'])
        if p['asleep']:
            return 'asleep'
        if now < p['sore']:
            return 'sore' if sort != 'drink' else ''
        if sort == 'drink':
            return 'notthirsty' if now - p['drank'] < 40 * 60 else ''
        if sort == 'treat':
            # A begging pet takes a treat too many. Its stomach then tells it.
            return 'full' if p['full'] + coming > 97 else ''
        if p['full'] + coming > (92 if sort == 'snack' else 82):
            return 'full'
        if sort == 'meal' and now - p['ate'] < 25 * 60 and p['full'] + coming > 45:
            return 'justate'
        return ''

    def gain(s, n):
        p = s.p
        day = time.strftime('%Y-%m-%d')
        if p['today'] != day:
            p['today'], p['got'] = day, 0
        # A day has only so much to learn in it.
        n = min(int(n), max(0, 90 - p['got']))
        if n <= 0:
            return
        p['got'] += n
        p['xp'] += n
        while p['xp'] >= need(p['level']):
            p['xp'] -= need(p['level'])
            p['level'] += 1
            s.note('spark', f'Reached level {p["level"]}')
            s.cue.emit('level', str(p['level']))
            s.voice('happy')

    def note(s, icon, text):
        s.p['log'] = ([[time.time(), icon, text]] + s.p['log'])[:20]

    # What it does

    def do(s, act, arg='', x=None, long=0.0, busy='', then=None):
        s._act, s._arg, s._long = act, arg, float(long)
        if x is not None:
            s._x = clamp(x, .1, .9)
        s.busy, s.then = busy, then
        s.moved.emit()
        s.mind.start(int(max(.3, long) * 1000))

    def settle(s, zz):
        if zz:
            s.do('walk', 'bed', .77, 2.6, 'bed', lambda: s.do('sleep', '', .77, 60))
        else:
            s.do('stretch', '', None, 2.2)

    def think(s):
        """Chooses the next thing to do. Only the picture needs this, so it rests while nobody looks."""
        p, then = s.p, getattr(s, 'then', None)
        s.busy, s.then = '', None
        if not p:
            return
        if then is not None:
            then()
            return
        if p['asleep']:
            s.do('sleep', '', .77, 60)
            return
        if not s.see and not s._out:
            s._act = 'sit'
            return
        r, c = random.random(), s.cur
        tired, bored, hungry = p['energy'] < 26, p['joy'] < 40, p['full'] < 30
        if hungry and r < .30:
            s.do('beg', '', None, 3.2)
            if random.random() < .4:
                s.voice('call')
        elif tired and r < .45:
            s.do('yawn', '', None, 2.6)
        elif r < .34:
            s.do('walk', '', random.uniform(.14, .86), random.uniform(1.8, 3.6))
        elif r < .52:
            s.do('sit', '', None, random.uniform(2.5, 6))
        elif r < .66:
            s.do('groom', '', None, random.uniform(2.6, 4.2))
        elif r < .74 and not tired:
            s.do('hop', '', None, 1.5)
        elif r < .82:
            s.do('look', '', None, 3.4)
        elif r < .87 and not s._out and c == 'hamster' and p['energy'] > 40:
            s.do('walk', 'wheel', .25, 2.0, '', lambda: s.do('wheel', '', .25, 6))
        elif r < .90 and not bored:
            s.do('sit', '', None, 2)
            s.voice('call')
        else:
            s.do('lie', '', None, random.uniform(4, 8))

    @Slot(bool)
    def watch(s, v):
        """The page tells when somebody is looking."""
        s.see = 1 if v else 0
        if v and s.p:
            s.catch(time.time())
            if s.p['asleep'] and s._act != 'sleep' and not s.busy:
                s.do('sleep', '', .77, 60)
            elif not s.p['asleep'] and not s.busy:
                s.do('greet', '', None, 2.0)
            s.chg.emit()
        elif not v:
            s.quiet()

    @Slot(str)
    def talk(s, t):
        s._say = t
        s.hush.start()
        s.chg.emit()

    def quiet(s):
        if s._say:
            s._say = ''
            s.chg.emit()

    # Care

    @Slot(str)
    def feed(s, k):
        p = s.p
        if not p or k not in menu[s.cur] or s.busy in ('eat', 'play'):
            return
        now = time.time()
        s.catch(now)
        n, pic, fill, joy, secs, sort, snd = dishes[k]
        no = s.refuse(k)
        if no:
            s.talk({'asleep': 'Zzz…', 'full': 'I am full', 'justate': 'I just ate', 'notthirsty': 'Not thirsty', 'sore': 'My tummy hurts'}[no])
            if no != 'asleep':
                s.do('no', '', None, 1.8)
            return
        hungry = p['full'] < 60
        s.dish = k
        took = secs * (.75 if p['full'] < 25 else 1.0)
        s.noise(snd, .9)
        s.do('eat', str(pic), None, took, 'eat', lambda: s.done(k, hungry))
        s.chg.emit()

    def done(s, k, hungry):
        p, now = s.p, time.time()
        n, pic, fill, joy, secs, sort, snd = dishes[k]
        if sort == 'drink':
            p['drank'] = now
        else:
            # The stomach fills up over the next two minutes.
            p['belly'].append([float(fill), fill / 110.0])
            p['ate'] = now
            if k == 'milk':
                p['drank'] = now
        good = joy * (1.5 if loves[s.cur] == k else 1.0) * (1.0 if hungry or sort != 'meal' else .5)
        if sort == 'treat':
            p['treats'] = [t for t in p['treats'] if now - t < 8 * hour] + [now]
            m = len(p['treats'])
            if m > 3:
                good *= .2
            if m > 4:
                p['sore'] = now + 40 * 60
                p['joy'] = clamp(p['joy'] - 14)
                s.note('drop', 'Ate too many treats and got a tummy ache')
                s.do('no', '', None, 2.2)
                s.talk('Too many treats…')
                s.save()
                s.chg.emit()
                return
        p['joy'] = clamp(p['joy'] + good)
        s.gain(9 if sort == 'meal' and hungry else 3 if hungry or sort == 'drink' else 1)
        s.note('heart' if sort == 'treat' else 'drop' if sort == 'drink' else 'check', ('Drank: ' if sort == 'drink' or k == 'milk' else 'Ate: ') + n)
        s.do('joy', '', None, 2.0)
        s.voice('happy')
        s.save()
        s.chg.emit()

    @Slot()
    def stroke(s):
        """One stroke of the hand. Enough is enough: a cat leaves sooner than a dog."""
        p, now = s.p, time.time()
        if not p or s.busy == 'eat' or now - p['stroked'] < .28:
            return
        gap = now - p['stroked']
        p['stroked'] = now
        if p['asleep']:
            s.cue.emit('dream', '')
            p['joy'] = clamp(p['joy'] + .15)
            return
        p['strokes'] += 1
        limit = ways[s.cur]['touch']
        if p['strokes'] > limit * 1.4:
            p['joy'] = clamp(p['joy'] - .8)
            s.talk('Enough for now')
            s.do('walk', 'off', .86 if s._x < .5 else .14, 1.7)
            s.chg.emit()
            return
        more = max(0.0, 1.0 - p['strokes'] / limit)
        p['joy'] = clamp(p['joy'] + .25 + 1.15 * more)
        if p['strokes'] < 9:
            s.gain(1)
        if s._act != 'pet' or gap > 1.2:
            s.noise('purr', .8) if s.cur == 'cat' else s.voice('happy') if gap > 5 else None
        s.do('pet', '', None, 1.3)
        s.cue.emit('heart', '')
        s.chg.emit()

    @Slot(str)
    def play(s, k):
        p = s.p
        if not p or s.busy in ('eat', 'play') or k not in [x[0] for x in games[s.cur]]:
            return
        now = time.time()
        s.catch(now)
        cost, joy, secs = effort[k]
        no = 'Zzz…' if p['asleep'] else 'My tummy hurts' if now < p['sore'] else 'Too tired to play' if p['energy'] < 20 else 'Too hungry to play' if p['full'] < 12 else 'Let me digest first' if now - p['ate'] < 90 else ''
        if no:
            s.talk(no)
            if not p['asleep']:
                s.do('yawn' if p['energy'] < 20 else 'no', '', None, 2.0)
            return
        s.voice('play')
        s.do('play', k, .25 if k == 'wheel' else None, secs, 'play', lambda: s.played(k, cost, joy))
        s.chg.emit()

    def played(s, k, cost, joy):
        p, now = s.p, time.time()
        # The third round in a row is only half the fun.
        again = clamp((now - p['played']) / 1500.0, .3, 1.0)
        p['played'] = now
        p['energy'] = clamp(p['energy'] - cost, 4)
        p['full'] = clamp(p['full'] - 3, 3)
        p['joy'] = clamp(p['joy'] + joy * again)
        s.gain(8 * again)
        s.note('ball', 'Played: ' + next(n for x, n, i in games[s.cur] if x == k))
        s.do('pant', '', None, 3.0)
        s.save()
        s.chg.emit()

    @Slot()
    def nap(s):
        p = s.p
        if not p or s.busy in ('eat', 'play'):
            return
        if p['asleep']:
            s.wake()
            return
        if p['energy'] > 84:
            s.talk('Not sleepy at all')
            s.do('hop', '', None, 1.6)
            return
        p['asleep'], p['since'] = True, time.time()
        s.note('moon', 'Went for a nap')
        s.gain(4 if p['energy'] < 50 else 1)
        s.settle(True)
        s.save()
        s.chg.emit()

    @Slot()
    def wake(s):
        p = s.p
        if not p or not p['asleep']:
            return
        now = time.time()
        p['asleep'], p['since'] = False, now
        if p['energy'] < 45:
            p['joy'] = clamp(p['joy'] - 7)
            s.talk('Five more minutes…')
            s.note('moon', 'Was woken up too early')
        s.settle(False)
        s.save()
        s.chg.emit()

    # The animal itself

    @Slot(int, int, str)
    def adopt(s, kind, colour, name):
        if not 0 <= kind < 4:
            return
        k, now = kinds[kind], time.time()
        name = ' '.join(str(name).split())[:longest] or k.title()
        if k in s.all:
            s.all[k].update(colour=int(colour), name=name, at=now)
        else:
            s.all[k] = fresh(k, int(colour), name, now)
        s.cur, s._picking = k, False
        if not s.p['log']:
            s.note('heart', 'Moved in')
        s._x = .42
        s.do('greet', '', .42, 2.6)
        s.voice('happy')
        s.save()
        s.chg.emit()

    @Slot(bool)
    def choose(s, v):
        """Opens or leaves the page to pick another animal. The others wait and keep their level."""
        if v:
            s.tick()
            s.home()
        s._picking = bool(v)
        s.chg.emit()

    @Slot(str)
    def rename(s, n):
        n = ' '.join(str(n).split())[:longest]
        if s.p and n and n != s.p['name']:
            s.p['name'] = n
            s.save()
            s.chg.emit()

    @Slot(int)
    def paint(s, c):
        if s.p:
            s.p['colour'] = int(c)
            s.save()
            s.chg.emit()

    @Slot(int, int)
    def dress(s, k, dye):
        lv = next((lv for x, n, lv in wears if x == k), None)
        if s.p and lv is not None and s.p['level'] >= lv:
            s.p['wear'], s.p['dye'] = int(k), int(dye)
            if s._act in ('sit', 'look', 'lie', 'groom'):
                s.do('joy', '', None, 1.4)
            s.save()
            s.chg.emit()

    # Out on the desktop

    @Slot()
    def leave(s):
        if s.p and not s._out:
            s._out = True
            s.outchg.emit()

    @Slot()
    def home(s):
        if s._out:
            s._out = False
            s._x = .5
            s.outchg.emit()
            if s.p and not s.p['asleep'] and not s.busy:
                s.do('greet', '', .5, 2.0)

    @Slot()
    def pop(s):
        s.noise('pop', .6)

    @Slot(float)
    def at(s, x):
        """The picture tells where the pet really stopped."""
        s._x = clamp(x, .1, .9)

    @Slot(float, float)
    def carry(s, x, y):
        """Held by the mouse outside the island, at this place of the screen."""
        if s.p:
            if not s._out:
                s.leave()
            s.held.emit(x, y)

    @Slot(float, float)
    def drop(s, x, y):
        s.dropped.emit(x, y)
        s.do('look', '', None, 2.4)

    @Slot()
    def grabbed(s):
        """Picked up. Whatever it was doing ends, except a meal, which it takes along."""
        if s.p and s.busy not in ('eat', 'bed') and not s.p['asleep']:
            s.do('held', '', None, 60)

    @Slot()
    def freed(s):
        if s._act == 'held':
            s.do('hop', '', None, 1.4)

    # Sounds

    def voice(s, how):
        """call = asks for something, happy = short and bright, play = wild."""
        n = dict(call=1, happy=3, play=2)[how] if how != 'call' else random.choice((1, 2))
        s.noise(f'{s.cur}{n}', 1.0)

    @Slot(int, int)
    def hear(s, kind, n):
        """The voice of an animal on the page where one is chosen."""
        if 0 <= kind < 4:
            s.noise(f'{kinds[kind]}{n % 3 + 1}', 1.0, True)

    def noise(s, n, v=1.0, always=False):
        c = s.cfg.value
        if s.demo or not win.on or not c('petsnd') and not always:
            return
        if not s.see and not s._out and not always:
            return
        now = time.monotonic()
        if now - s.last.get(n, -9) < .35:
            return
        s.last[n] = now
        k = round(clamp(float(c('petvol') or .6) * v, .05, 1.0), 1)
        threading.Thread(target=s.ring, args=(n, k), name='petsnd', daemon=True).start()

    def ring(s, n, k):
        src = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assets', 'pet', n + '.wav')
        p = os.path.join(s.d, f'pet-{n}-{int(k * 10)}.wav')
        try:
            if not os.path.exists(p):
                with wave.open(src, 'rb') as f:
                    a, r = array.array('h', f.readframes(f.getnframes())), f.getframerate()
                with wave.open(p + '.tmp', 'wb') as f:
                    f.setnchannels(1)
                    f.setsampwidth(2)
                    f.setframerate(r)
                    f.writeframes(array.array('h', [int(x * k) for x in a]).tobytes())
                os.replace(p + '.tmp', p)
            win.beep(p)
        except (OSError, EOFError, wave.Error) as e:
            log.info('pet sound %s: %s', n, e)
