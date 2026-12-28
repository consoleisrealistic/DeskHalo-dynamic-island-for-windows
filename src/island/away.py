"""What happened while you were away: counted from the last touch of the mouse or keyboard to the next."""
import re
import time
import logging

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from . import win
from .base import prop

log = logging.getLogger('island.away')
missed = re.compile(r'\bmissed\b.*\bcall|\bcall\b.*\bmissed|मिस्ड कॉल|llamada perdida|appel manqué|verpasster anruf', re.I)
kinds = dict(down='down', agent='agent', rem='rem', todo='rem', meet='meet', disc='', hw='', fly='fly', score='score')


class away(QObject):
    chg = Signal()

    on = prop(bool, 'on', chg)
    mins = prop(int, 'mins', chg)
    rows = prop('QVariantList', 'rows', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._on, s._mins, s._rows = False, 0, []
        s.gone, s.log, s.bat = 0.0, [], -1
        s.tm = QTimer(s, interval=4000, timeout=s.tick)

    def start(s):
        if win.on and not s.demo:
            s.tm.start()

    def watching(s):
        """A film or a call counts as being here, even with the mouse still."""
        return s.h.calls._on or (s.h.media._play and s.h.fs) or bool(s.h.game._name)

    def tick(s):
        s.see(win.idlems() / 1000.0, time.time())

    def see(s, idle, now):
        if not s.h.cfg.value('taway'):
            s.gone, s.log = 0.0, []
            return
        need = max(2, int(s.h.cfg.value('awaymin') or 10)) * 60
        if not s.gone:
            if idle >= need and not s.watching():
                s.gone = now - idle
                s.bat = int(s.h.mon._bat) if s.h.mon._bat is not None else -1
            # Alerts from the last minutes are kept, because the time away starts at the last touch, not when it is noticed.
            s.log = [x for x in s.log if now - x[0] < need + 60]
        elif idle < 8:
            t0, s.gone = s.gone, 0.0
            got, s.log = [x for x in s.log if x[0] >= t0], []
            s.back(int(round((now - idle - t0) / 60)), got)

    def saw(s, kind, title, app, body=''):
        k = 'call' if kind == 'note' and missed.search(f'{title} {body}') else 'note' if kind == 'note' else kinds.get(kind, '')
        if k:
            s.log = (s.log + [(time.time(), k, str(title)[:90], str(app)[:40])])[-200:]

    def back(s, mins, got):
        rows = []

        def of(k):
            return [x for x in got if x[1] == k]

        def names(xs, i):
            seen = {}
            for x in xs:
                seen[x[i]] = seen.get(x[i], 0) + 1
            top = sorted(seen.items(), key=lambda v: -v[1])
            return ' · '.join(f'{n} {c}' if c > 1 else n for n, c in top[:3] if n) + (f' +{len(top) - 3}' if len(top) > 3 else '')
        for k, one, many, ic, c, go, i in (('call', 'missed call', 'missed calls', 'call', '#ff453a', 'feed', 2), ('note', 'notification', 'notifications', 'bell', '#ffd60a', 'feed', 3),
                                           ('rem', 'reminder', 'reminders', 'rem', '#ff9f0a', 'timer', 2), ('meet', 'meeting started', 'meetings started', 'meet', '#30d158', 'meet', 2),
                                           ('down', 'download finished', 'downloads finished', 'down', '#0a84ff', 'live', 2), ('agent', 'agent update', 'agent updates', 'bot', '#bf5af2', 'agents', 2), ('fly', 'flight update', 'flight updates', 'fly', '#64d2ff', 'live', 2)):
            xs = of(k)
            if xs:
                rows.append(dict(k=k, n=len(xs), t=one if len(xs) == 1 else many, d=names(xs, i), ic=ic, c=c, go=go))
        bat = int(s.h.mon._bat) if s.h.mon._bat is not None else -1
        if 0 <= bat < s.bat - 9:
            rows.append(dict(k='bat', n=0, t='Battery', d=f'{s.bat}% → {bat}%', ic='bat', c='#ff9f0a' if bat > 20 else '#ff453a', go='stats'))
        if not rows:
            return
        s._rows, s._mins, s._on = rows[:4], max(1, mins), True
        log.info('back after %s min: %s', mins, [(r['k'], r['n']) for r in rows])
        s.chg.emit()

    @Slot()
    def close(s):
        if s._on:
            s._on = False
            s.chg.emit()
