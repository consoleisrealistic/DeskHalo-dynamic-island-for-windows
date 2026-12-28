"""The week in one card: screen time, music, focus and tasks. Everything is counted and kept on this PC."""
import os
import time
import logging
import datetime

from PySide6.QtCore import QObject, Signal, Slot, QTimer
from PySide6.QtGui import QGuiApplication, QImage

from . import win
from .base import prop, shelf
from .lang import day as day_
from .usage import cats, ci, mine

log = logging.getLogger('island.recap')
step = 10


def monday(d):
    return d - datetime.timedelta(days=d.weekday())


class recap(QObject):
    chg = Signal()

    data = prop('QVariantMap', 'data', chg)
    saved = prop(str, 'saved', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._data, s._saved, s.off = {}, '', 0
        s.plays = h.st.get('plays', {})
        s.dirty = 0
        s.tm = QTimer(s, interval=step * 1000, timeout=s.tick)
        s.thin = False
        h.use.chg.connect(s.refill)

    def start(s):
        if not s.demo:
            s.tm.start()
        QTimer.singleShot(90000, s.nudge)

    def stop(s):
        s.save()

    def save(s):
        if s.dirty:
            s.dirty = 0
            s.h.st.put('plays', s.plays)

    def tick(s):
        """Ten more seconds for the song that is playing."""
        m = s.h.media
        if not (s.h.cfg.value('sttrack') and m._has and m._play and m._title):
            return
        w = s.plays.setdefault(monday(datetime.date.today()).isoformat(), {})
        k = f'{m._title[:120]}\x1f{m._artist[:90]}'
        w[k] = w.get(k, 0) + step
        if len(w) > 1500:
            for x in sorted(w, key=w.get)[:300]:
                w.pop(x)
        for old in sorted(s.plays)[:-6]:
            s.plays.pop(old)
        s.dirty += 1
        if s.dirty >= 18:
            s.save()

    def nudge(s):
        """On the first start of a new week, says that last week's card is ready."""
        now = monday(datetime.date.today()).isoformat()
        if s.demo or not s.h.cfg.value('trecap') or s.h.st.get('recapweek', '') == now:
            return
        s.h.st.put('recapweek', now)
        if s.make(-1)['tot'] >= 3600:
            s.h.say('copy', 'time', 'Your week is ready', '', -1.0, '#bf9bff', 'See screen time, music and focus\x1fOpen=page:recap')

    def make(s, off):
        mon = monday(datetime.date.today()) + datetime.timedelta(days=7 * off)
        u = s.h.use
        per, cat, days, tot, long_ = {}, [0.0] * len(cats), [], 0.0, (0.0, '')
        prev = 0.0
        for j in range(7):
            d = mon + datetime.timedelta(days=j)
            t = 0.0
            if d <= datetime.date.today():
                run = None
                for b, e, k, st in (u.data if d == u.today else u.load(d))['s']:
                    if k in mine or st == 'i':
                        continue
                    n = max(0.0, e - b)
                    t += n
                    per[k] = per.get(k, 0.0) + n
                    cat[ci.get(u.meta(k)['cat'], len(cats) - 1)] += n
                    if st == 'a':
                        run = [k, b, e] if run is None or run[0] != k or b - run[2] > 45 else [k, run[1], e]
                        if run[2] - run[1] > long_[0]:
                            long_ = (run[2] - run[1], k)
            days.append(dict(d=day_('%a', d), t=t, now=d == datetime.date.today()))
            tot += t
            back = d - datetime.timedelta(days=7)
            # Compare with the same days of the week before, so a Tuesday is not measured against a whole week.
            if d <= datetime.date.today():
                prev += u.total(back)
        apps = [dict(u.meta(k), t=t) for k, t in sorted(per.items(), key=lambda x: -x[1])[:5]]
        w = s.plays.get(mon.isoformat(), {})
        songs, arts = sorted(w.items(), key=lambda x: -x[1]), {}
        for k, t in w.items():
            a = k.partition('\x1f')[2]
            if a:
                arts[a] = arts.get(a, 0) + t
        t0 = time.mktime(mon.timetuple())
        t1 = time.mktime((mon + datetime.timedelta(days=7)).timetuple())
        done = sum(1 for x in s.h.todo.items if x.get('done') and t0 <= float(x.get('fin') or 0) < t1)
        best = max(range(7), key=lambda i: days[i]['t']) if tot else -1
        end = mon + datetime.timedelta(days=6)
        return dict(off=off, label=f'{day_("%d %b", mon)} – {day_("%d %b", end)}', tot=tot, prev=prev, days=days, best=best, bestday=day_('%A', mon + datetime.timedelta(days=best)) if best >= 0 else '',
                    apps=apps, cats=[dict(n=c[1], c=c[2], t=cat[i]) for i, c in enumerate(cats) if cat[i] > 0], long=long_[0], longapp=u.meta(long_[1])['name'] if long_[1] else '',
                    songs=[dict(t=k.partition('\x1f')[0], a=k.partition('\x1f')[2], s=t) for k, t in songs[:5]], artist=max(arts, key=arts.get) if arts else '', artistt=max(arts.values()) if arts else 0,
                    music=sum(w.values()), done=done, avg=tot / max(1, sum(1 for x in days if x['t'] > 60)), more=(mon - datetime.timedelta(days=1)).isoformat() >= min(u.names or ['9']))

    @Slot(int)
    def show(s, off):
        s.off = max(-12, min(0, off))
        s._saved = ''
        try:
            s._data = s.make(s.off)
        except Exception as e:
            log.warning('recap failed: %s', e)
            s._data = {}
        # Older weeks are read in the background. The page fills in once they are here.
        s.thin = bool(s.h.use.wait)
        s.chg.emit()

    def refill(s):
        if s.thin and not s.h.use.wait:
            was = s._saved
            s.show(s.off)
            s._saved = was
            s.chg.emit()

    @Slot(result=str)
    def target(s):
        d = shelf('Pictures', 'Screenshots')
        os.makedirs(d, exist_ok=True)
        return os.path.join(d, f'DeskHalo week {monday(datetime.date.today()) + datetime.timedelta(days=7 * s.off)}.png')

    @Slot(str)
    def keep(s, path):
        """The card was saved: it is on the clipboard too, ready to paste into a chat."""
        img = QImage(path)
        if img.isNull():
            s.h.say('copy', 'shot', 'The card could not be saved', '', -1.0, '#ff9f0a', '')
            return
        s.h.clip.mute = time.monotonic() + 3
        QGuiApplication.clipboard().setImage(img)
        s._saved = path
        s.chg.emit()

    @Slot()
    def reveal(s):
        if s._saved and win.on:
            win.reveal(s._saved)
