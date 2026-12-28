import time
import logging

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from . import lang
from .base import prop

log = logging.getLogger('island.water')


def day(t=None):
    return time.strftime('%Y-%m-%d', time.localtime(t))


class water(QObject):
    chg = Signal()
    due = Signal()
    nag = Signal()
    won = Signal()
    splash = Signal(int)

    ml = prop(int, 'ml', chg)
    n = prop(int, 'n', chg)
    hours = prop('QVariantList', 'hours', chg)
    nextin = prop(int, 'nextin', chg)
    streak = prop(int, 'streak', chg)
    last = prop(str, 'last', chg)
    pend = prop(bool, 'pend', chg)
    rings = prop(int, 'rings', chg)
    late = prop(int, 'late', chg)
    week = prop('QVariantList', 'week', chg)

    def __init__(s, st, cfg):
        super().__init__()
        s.st = st
        s.cfg = cfg
        d = st.get('water', {})
        s.day = d.get('day') if isinstance(d.get('day'), str) else day()
        s.log = [[float(a), int(b)] for a, b in d.get('log', []) if isinstance(a, (int, float)) and isinstance(b, (int, float))] if isinstance(d.get('log'), list) else []
        s.met = d.get('met') if isinstance(d.get('met'), str) else ''
        s._streak = int(d.get('streak', 0)) if isinstance(d.get('streak'), (int, float)) else 0
        s.hist = {k: int(v) for k, v in (d.get('hist') or {}).items() if isinstance(k, str) and isinstance(v, (int, float))} if isinstance(d.get('hist'), dict) else {}
        s._week = []
        s.poke = time.time()
        s.hold = 0.0
        s._pend = False
        s.since = 0.0
        s.chimed = 0.0
        s._rings = int(d.get('rings', 0)) if isinstance(d.get('rings'), (int, float)) and d.get('day') == s.day else 0
        s._late = 0
        s._ml = s._n = 0
        s._hours = [0] * 24
        s._nextin = -1
        s._last = ''
        s.tm = QTimer(s, interval=1000, timeout=s.check)
        s.roll()
        s.show()

    def start(s):
        s.tm.start()

    def goal(s):
        return max(100, int(s.cfg.value('wgoal') or 2500))

    def gap(s):
        return max(10, int(s.cfg.value('wsec') or 3600))

    def roll(s):
        now = day()
        if s.day != now:
            s.hist[s.day] = sum(x[1] for x in s.log)
            s.hist = dict(sorted(s.hist.items())[-60:])
            s.day, s.log = now, []
            s.poke = time.time()
            s._rings = 0
            s._pend = False
        if s.met not in (now, day(time.time() - 86400)):
            s._streak = 0

    def save(s):
        s.st.put('water', dict(day=s.day, log=s.log, met=s.met, streak=s._streak, rings=s._rings, hist=s.hist))

    def window(s):
        a, b = int(s.cfg.value('wfrom') or 0), int(s.cfg.value('wto') or 24)
        lt = time.localtime()
        base = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, 0, 0, 0, 0, 0, -1))
        return base + a * 3600, base + (b if b > a else 24) * 3600

    def plan(s):
        if not s.cfg.value('twater') or not s.cfg.value('wwater') or s._ml >= s.goal():
            return -1.0
        a, b = s.window()
        at = max(max([s.poke] + [x[0] for x in s.log[-1:]]) + s.gap(), s.hold, a)
        return at if at < b else -1.0

    def show(s):
        s._ml = sum(x[1] for x in s.log)
        s._n = len(s.log)
        hs = [0] * 24
        for t, v in s.log:
            hs[time.localtime(t).tm_hour] += v
        s._hours = hs
        s._week = []
        for i in range(6, -1, -1):
            t = time.time() - i * 86400
            s._week.append(dict(wd=time.localtime(t).tm_wday, ml=s._ml if i == 0 else s.hist.get(day(t), 0)))
        s._last = lang.hm(s.log[-1][0]) if s.log else ''
        at = s.plan()
        s._nextin = -1 if at < 0 or s._pend else max(0, int(at - time.time()))
        s._late = int(time.time() - s.since) if s._pend else 0
        sig = (s._ml, s._n, s._last, s._pend, s._late // 60, s._nextin if 0 <= s._nextin < 60 else s._nextin // 60, tuple(hs), s.goal())
        if sig != getattr(s, 'sig', None):
            s.sig = sig
            s.chg.emit()

    def check(s):
        old = s.day
        s.roll()
        if old != s.day:
            s.save()
        now = time.time()
        if s._pend:
            if not s.cfg.value('twater') or not s.cfg.value('wwater') or s._ml >= s.goal():
                s.clear()
            else:
                nag = int(s.cfg.value('wnag') or 0)
                if nag > 0 and now - s.chimed >= nag:
                    s.chimed = now
                    s.nag.emit()
        else:
            at = s.plan()
            if 0 <= at <= now:
                s.poke = now
                s.hold = 0.0
                s._pend = True
                s.since = s.chimed = now
                s._rings += 1
                s.save()
                log.info('water reminder, %s of %s ml', s._ml, s.goal())
                s.due.emit()
        s.show()

    def clear(s):
        s._pend = False
        s.poke = time.time()
        s.since = 0.0

    @Slot(int)
    def add(s, v):
        v = max(10, min(2000, int(v)))
        s.roll()
        was = s._ml
        s.log.append([time.time(), v])
        s.hold = 0.0
        if s._pend:
            s.clear()
        if was < s.goal() <= was + v:
            now = day()
            if s.met != now:
                s._streak = s._streak + 1 if s.met == day(time.time() - 86400) else 1
                s.met = now
            s.won.emit()
        s.save()
        s.show()
        s.splash.emit(v)

    @Slot()
    def undo(s):
        if not s.log:
            return
        s.log.pop()
        if s.met == day() and sum(x[1] for x in s.log) < s.goal():
            s.met = ''
            s._streak = max(0, s._streak - 1)
        s.save()
        s.show()

    @Slot(int)
    def snooze(s, secs):
        s.clear()
        s.hold = time.time() + max(10, secs)
        s.show()

    @Slot()
    def skip(s):
        s.clear()
        s.show()

    @Slot()
    def test(s):
        if not s._pend:
            s.poke = 0.0
            s.hold = 0.0
            s._pend = True
            s.since = s.chimed = time.time()
            s._rings += 1
            s.due.emit()
            s.show()

    @Slot()
    def fresh(s):
        s.show()
