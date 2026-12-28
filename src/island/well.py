"""Small breaks and your own reminders: rest your eyes, stretch, take vitamins. Water has its own file."""
import time
import uuid
import logging

from PySide6.QtCore import QObject, Property, Signal, Slot, QTimer

from . import win

log = logging.getLogger('island.well')
breaks = {'eyes': ('awake', '#a78bff', 'Rest your eyes', 'Look at something far away until the ring closes', 'weyes', 'weyesm'),
          'stretch': ('steps', '#36d399', 'Time to stretch', 'Stand up and move for a minute', 'wstretch', 'wstretchm')}
away = 300


class well(QObject):
    chg = Signal()
    due = Signal(str, str, str, str, str)

    def __init__(s, st, cfg, h, demo=False):
        super().__init__()
        s.st, s.cfg, s.h, s.demo = st, cfg, h, demo
        v = st.get('well', [])
        s.rows = []
        for x in v if isinstance(v, list) else []:
            if isinstance(x, dict) and x.get('id') and isinstance(x.get('t'), str):
                s.rows.append(s.clean(x))
        now = time.time()
        s.at = {k: now + s.gap(k) for k in breaks}
        s.gone, s.held = False, 0.0
        s.idle = lambda: win.idlems() / 1000.0 if win.on else 0.0
        for x in s.rows:
            x['next'] = s.when(x, now)
        s.tm = QTimer(s, interval=5000, timeout=s.check)

    def clean(s, x):
        days = [d for d in x.get('days') or [] if isinstance(d, int) and 0 <= d < 7]
        return dict(id=str(x['id']), t=x['t'][:80], ic=str(x.get('ic') or 'bell'), c=str(x.get('c') or '#ffb13d'), mode='every' if x.get('mode') == 'every' else 'at',
                    h=max(0, min(23, int(x.get('h') or 0))), m=max(0, min(59, int(x.get('m') or 0))), days=sorted(set(days)), every=max(5, min(720, int(x.get('every') or 60))), on=bool(x.get('on', True)), next=0.0)

    def start(s):
        s.tm.start()

    def save(s):
        s.st.put('well', [{k: v for k, v in x.items() if k != 'next'} for x in s.rows])
        s.chg.emit()

    def gap(s, k):
        return max(1, int(s.cfg.value(breaks[k][5]) or 20)) * 60

    def when(s, x, now):
        """The next time a reminder is due."""
        if x['mode'] == 'every':
            return now + x['every'] * 60
        lt = time.localtime(now)
        for i in range(8):
            t = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday + i, x['h'], x['m'], 0, 0, 0, -1))
            if t > now and (not x['days'] or time.localtime(t).tm_wday in x['days']):
                return t
        return now + 7 * 86400

    def check(s):
        now = time.time()
        if s.cfg.value('wellcall') and s.h.calls._on:
            # Nothing interrupts a call. What came due waits until it ends.
            s.held = now
            s.chg.emit()
            return
        if s.held and now - s.held < 60:
            s.held = 0.0
            for k in breaks:
                s.at[k] = max(s.at[k], now + 60)
        if s.idle() >= away:
            s.gone = True
        elif s.gone:
            # Five minutes away from the desk was the break.
            s.gone = False
            for k in breaks:
                s.at[k] = now + s.gap(k)
        for k, (ic, c, t, u, key, mins) in breaks.items():
            if not s.cfg.value(key):
                s.at[k] = now + s.gap(k)
            elif s.at[k] > now + s.gap(k):
                s.at[k] = now + s.gap(k)
            elif s.at[k] <= now and not s.gone:
                late = now - s.at[k]
                s.at[k] = now + s.gap(k)
                if late < 600:
                    s.due.emit(ic, t, u, c, f'Skip=well:ok:{k};In 5 min=well:later:{k}')
        for x in s.rows:
            if x['on'] and x['next'] <= now:
                late = now - x['next']
                x['next'] = s.when(x, now)
                if late < 3600:
                    s.due.emit(x['ic'], x['t'], '', x['c'], f'Done=well:ok:{x["id"]};In 10 min=well:later:{x["id"]}')
        s.chg.emit()

    def tap(s, cmd):
        """A button of a pop-up: well:ok:id or well:later:id."""
        p = cmd.split(':')
        if len(p) != 3 or p[1] != 'later':
            return
        now = time.time()
        if p[2] in breaks:
            s.at[p[2]] = now + 300
        for x in s.rows:
            if x['id'] == p[2]:
                x['next'] = now + 600
        s.chg.emit()

    def left(s, k):
        return max(0, int(s.at[k] - time.time()))

    eyesin = Property(int, lambda s: s.left('eyes'), notify=chg)
    stretchin = Property(int, lambda s: s.left('stretch'), notify=chg)
    paused = Property(bool, lambda s: bool(s.held) and time.time() - s.held < 12, notify=chg)
    items = Property('QVariantList', lambda s: [dict(x, left=max(0, int(x['next'] - time.time()))) for x in s.rows], notify=chg)

    @Slot(str, str, str, str, str, int, int, 'QVariantList', int)
    def put(s, i, t, ic, c, mode, h, m, days, every):
        """Saves a reminder; without an id it is a new one."""
        t = ' '.join(t.split())
        if not t or not i and len(s.rows) >= 30:
            return
        x = s.clean(dict(id=i or uuid.uuid4().hex[:12], t=t, ic=ic, c=c, mode=mode, h=h, m=m, days=[int(d) for d in days], every=every))
        x['next'] = s.when(x, time.time())
        s.rows = [x if y['id'] == i else y for y in s.rows] if i else s.rows + [x]
        s.save()

    @Slot(str, bool)
    def turn(s, i, on):
        for x in s.rows:
            if x['id'] == i:
                x['on'] = on
                x['next'] = s.when(x, time.time())
        s.save()

    @Slot(str)
    def rm(s, i):
        s.rows = [x for x in s.rows if x['id'] != i]
        s.save()

    @Slot(str)
    def test(s, k):
        ic, c, t, u = breaks.get(k, breaks['eyes'])[:4]
        s.due.emit(ic, t, u, c, 'Skip=well:ok:test')

    @Slot()
    def fresh(s):
        """A break was switched on or got another rhythm."""
        for k in breaks:
            s.at[k] = time.time() + s.gap(k)
        s.chg.emit()
