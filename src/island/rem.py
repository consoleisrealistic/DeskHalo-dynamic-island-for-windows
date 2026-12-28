import time
import logging

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop
from . import lang
from .lang import day as day_, tr

log = logging.getLogger('island.rem')
step = dict(day=86400, week=604800)


class rem(QObject):
    chg = Signal()
    due = Signal(str, str)

    items = prop('QVariantList', 'items', chg)

    def __init__(s, st):
        super().__init__()
        s.st = st
        s.rows = [r for r in st.get('rem', []) if isinstance(r, dict) and 'id' in r and 'at' in r]
        s._items = []
        s.tm = QTimer(s, interval=5000, timeout=s.check)
        s.show()

    def start(s):
        s.tm.start()
        s.check()

    def label(s, at):
        lt, now = time.localtime(at), time.localtime()
        days = (time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, 0, 0, 0, 0, 0, -1)) - time.mktime((now.tm_year, now.tm_mon, now.tm_mday, 0, 0, 0, 0, 0, -1))) / 86400
        day = tr('Today') if round(days) == 0 else tr('Tomorrow') if round(days) == 1 else tr('Yesterday') if round(days) == -1 else day_('%a %d %b', lt)
        return f'{day} {lang.hm(lt)}'

    def show(s):
        rows = sorted(s.rows, key=lambda r: (r.get('done', False), r['at']))
        s._items = [dict(id=r['id'], t=r['t'], at=r['at'], w=s.label(r['at']), rep=r.get('rep', ''), done=bool(r.get('done')), late=not r.get('done') and r['at'] < time.time()) for r in rows]
        s.chg.emit()

    def save(s):
        s.st.put('rem', s.rows)
        s.show()

    def get(s, i):
        return next((r for r in s.rows if r['id'] == i), None)

    def check(s):
        now, hit = time.time(), False
        for r in s.rows:
            if not r.get('done') and not r.get('rang') and r['at'] <= now:
                r['rang'] = True
                hit = True
                s.due.emit(r['id'], r['t'])
        if hit:
            s.save()
        elif any(x['late'] != (not r.get('done') and r['at'] < now) for x, r in zip(s._items, sorted(s.rows, key=lambda r: (r.get('done', False), r['at'])))):
            s.show()

    @Slot(str, float, str)
    def add(s, t, at, rep):
        t = t.strip()
        if not t or at <= 0:
            return
        s.rows.append(dict(id=f'{int(time.time() * 1000)}', t=t[:200], at=float(at), rep=rep if rep in step else ''))
        s.save()

    @Slot(str, int)
    def snooze(s, i, mins):
        r = s.get(i)
        if r:
            r['at'] = time.time() + mins * 60
            r['rang'] = False
            r['done'] = False
            s.save()

    @Slot(str)
    def done(s, i):
        r = s.get(i)
        if not r:
            return
        if r.get('rep') in step and not r.get('done'):
            while r['at'] <= time.time():
                r['at'] += step[r['rep']]
            r['rang'] = False
        else:
            r['done'] = not r.get('done')
            r['rang'] = True
        s.save()

    @Slot(str)
    def rm(s, i):
        s.rows = [r for r in s.rows if r['id'] != i]
        s.save()

    @Slot()
    def sweep(s):
        s.rows = [r for r in s.rows if not r.get('done')]
        s.save()
