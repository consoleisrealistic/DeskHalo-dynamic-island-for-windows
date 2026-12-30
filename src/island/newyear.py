"""New Year: the last minute of the year counts down in the pill, then a card with wishes waits until it is closed.
Goes by the date of this PC, comes every year, and is gone after 2 January."""
import datetime

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop


def phase(now):
    """What to show at a moment: ('count' | 'card' | '', the year it is about, seconds until that changes)."""
    d = datetime.datetime
    y = now.year
    if now.month == 1 and now.day <= 2:
        return 'card', y, (d(y, 1, 3) - now).total_seconds()
    last = d(y, 12, 31, 23, 59)
    if now >= last:
        return 'count', y + 1, (d(y + 1, 1, 1) - now).total_seconds()
    return '', y + 1, (last - now).total_seconds()


class newyear(QObject):
    chg = Signal()

    st = prop(str, 'st', chg)
    year = prop(int, 'year', chg)
    left = prop(int, 'left', chg)
    # From 31 December to 2 January, when the switch is there in Settings.
    season = prop(bool, 'season', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._st, s._year, s._left, s._season = '', 0, 0, False
        s.clock = datetime.datetime.now
        s.tm = QTimer(s, singleShot=True, timeout=s.tick)
        h.cfg.valueChanged.connect(lambda k, v: k == 'newyear' and s.tick())

    def start(s):
        if not s.demo:
            s.tick()

    def tick(s):
        now = s.clock()
        st, y, left = phase(now)
        season = st != '' or (now.month == 12 and now.day == 31)
        if not s.h.cfg.value('newyear') or (st == 'card' and s.h.st.get('newyear', 0) == y):
            st = ''
        # The number that is still left, so 0 is the new year itself.
        n = int(-(-left // 1)) if st == 'count' else 0
        if (st, y, n, season) != (s._st, s._year, s._left, s._season):
            s._st, s._year, s._left, s._season = st, y, n, season
            s.chg.emit()
        if st == 'count':
            wait = left - (n - 1)
        else:
            # Looked at again now and then, because the PC may sleep or its clock may change.
            wait = min(left, 60 if season else 1800)
        s.tm.start(int(max(.02, wait) * 1000) + 5)

    @Slot()
    def close(s):
        """Closed by the person: not shown again this year."""
        if s._st == 'card':
            s.h.st.put('newyear', s._year)
        s._st = ''
        s.chg.emit()
