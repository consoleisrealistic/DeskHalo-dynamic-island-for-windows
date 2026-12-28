"""Prayer times, worked out on this PC from the place set in Weather. No service is asked."""
import math
import time
import logging
import datetime

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop
from .lang import tr

log = logging.getLogger('island.pray')
# name: Fajr angle, Isha angle or minutes after Maghrib, Maghrib angle (0 = sunset)
ways = {'MWL': (18, 17, 0), 'Karachi': (18, 18, 0), 'Egypt': (19.5, 17.5, 0), 'Makkah': (18.5, '90', 0), 'ISNA': (15, 15, 0), 'Turkey': (18, 17, 0), 'Dubai': (18.2, 18.2, 0), 'Kuwait': (18, 17.5, 0), 'Singapore': (20, 18, 0), 'France': (12, 12, 0),
        'Tehran': (17.7, 14, 4.5), 'Jafari': (16, 14, 4)}
near = {'IN': 'Karachi', 'PK': 'Karachi', 'BD': 'Karachi', 'AF': 'Karachi', 'EG': 'Egypt', 'SD': 'Egypt', 'LY': 'Egypt', 'SY': 'Egypt', 'LB': 'Egypt', 'SA': 'Makkah', 'YE': 'Makkah', 'US': 'ISNA', 'CA': 'ISNA', 'TR': 'Turkey', 'AE': 'Dubai',
        'KW': 'Kuwait', 'SG': 'Singapore', 'MY': 'Singapore', 'ID': 'Singapore', 'FR': 'France', 'IR': 'Tehran'}
names = ('Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha')
sin, cos, tan = (lambda f: lambda d: f(math.radians(d)))(math.sin), (lambda f: lambda d: f(math.radians(d)))(math.cos), (lambda f: lambda d: f(math.radians(d)))(math.tan)


def sun(jd):
    """Declination of the sun in degrees and the equation of time in hours."""
    d = jd - 2451545.0
    g, q = (357.529 + 0.98560028 * d) % 360, (280.459 + 0.98564736 * d) % 360
    lon = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) % 360
    e = 23.439 - 0.00000036 * d
    ra = math.degrees(math.atan2(cos(e) * sin(lon), cos(lon))) / 15 % 24
    eq = q / 15 - ra
    return math.degrees(math.asin(sin(e) * sin(lon))), (eq + 12) % 24 - 12


def times(day, lat, lon, way='MWL', hanafi=False):
    """The six times of a day as UTC seconds. Far north and south, night prayers fall back to a share of the night."""
    fa, ia, ma = ways.get(way, ways['MWL'])
    jd = day.toordinal() + 1721424.5 - lon / 360
    base = datetime.datetime.combine(day, datetime.time(), datetime.timezone.utc).timestamp() - lon * 240

    def noon(t):
        return 12 - sun(jd + t / 24)[1]

    def arc(angle, t, side):
        dec = sun(jd + t / 24)[0]
        x = (-sin(angle) - sin(dec) * sin(lat)) / (cos(dec) * cos(lat))
        if not -1 <= x <= 1:
            return None
        return noon(t) + side * math.degrees(math.acos(x)) / 15

    def asr(t):
        dec = sun(jd + t / 24)[0]
        a = -math.degrees(math.atan(1 / ((2 if hanafi else 1) + tan(abs(lat - dec)))))
        return arc(a, t, 1)
    v = dict(f=5.0, r=6.0, d=12.0, a=13.0, s=18.0, m=18.0, i=18.0)
    for _ in range(3):
        n = dict(f=arc(fa, v['f'], -1), r=arc(0.833, v['r'], -1), d=noon(v['d']), a=asr(v['a']), s=arc(0.833, v['s'], 1), m=arc(ma, v['m'], 1) if ma else None, i=arc(float(ia), v['i'], 1) if not isinstance(ia, str) else None)
        v = {k: v[k] if n[k] is None else n[k] for k in v}
        bad = {k for k in n if n[k] is None}
    if bad & {'r', 's'}:
        return None
    night = 24 - (v['s'] - v['r'])
    if not ma:
        v['m'] = v['s']
    if 'f' in bad or v['r'] - v['f'] > night * fa / 60:
        v['f'] = v['r'] - night * fa / 60
    if isinstance(ia, str):
        v['i'] = v['m'] + float(ia) / 60
    elif 'i' in bad or v['i'] - v['s'] > night * ia / 60:
        v['i'] = v['s'] + night * ia / 60
    return [base + v[k] * 3600 for k in ('f', 'r', 'd', 'a', 'm', 'i')]


class pray(QObject):
    chg = Signal()

    rows = prop('QVariantList', 'rows', chg)
    next = prop('QVariantMap', 'next', chg)
    city = prop(str, 'city', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._rows, s._next, s._city = [], {}, ''
        s.told = set()
        s.tm = QTimer(s, interval=15000, timeout=s.tick)
        s.last = time.time()
        h.wx.chg.connect(s.fill)
        h.cfg.valueChanged.connect(lambda k, v: s.fill() if k in ('wpray', 'praym', 'prayh', 'h24') else None)

    def start(s):
        s.tm.start()
        s.fill()

    def way(s):
        w = str(s.h.cfg.value('praym') or '')
        return w if w in ways else near.get(str(s.h.wx.loc.get('n', '')).rpartition(',')[2].strip().upper(), 'MWL')

    def fill(s, now=None):
        now = now or time.time()
        loc = s.h.wx.loc or {}
        old = (s._rows, s._next, s._city)
        s._rows, s._next = [], {}
        s._city = str(loc.get('n', '')).split(',')[0]
        if s.h.cfg.value('wpray') and loc.get('lat') is not None:
            try:
                d = datetime.date.fromtimestamp(now)
                a = times(d, float(loc['lat']), float(loc['lon']), s.way(), bool(s.h.cfg.value('prayh')))
                b = times(d + datetime.timedelta(days=1), float(loc['lat']), float(loc['lon']), s.way(), bool(s.h.cfg.value('prayh')))
                if a and b:
                    s._rows = [dict(n=n, at=round(t / 60) * 60, past=t < now, sun=n == 'Sunrise') for n, t in zip(names, a)]
                    s._next = next((dict(r) for r in s._rows if r['at'] > now and not r['sun']), dict(n='Fajr', at=round(b[0] / 60) * 60, past=False, sun=False, tomorrow=True))
            except Exception as e:
                log.warning('prayer times failed: %s', e)
        if old != (s._rows, s._next, s._city):
            s.chg.emit()

    def tick(s, now=None):
        now = now or time.time()
        due = s._next
        was, s.last = s.last, now
        # After sleep a time that passed long ago is not announced any more.
        if due and s.h.cfg.value('praysay') and was < due['at'] <= now and now - due['at'] < 300 and due['at'] not in s.told:
            s.told = {due['at']}
            s.h.say('rem', 'pray', tr(due['n']), time.strftime('%H:%M' if s.h.cfg.value('h24') else '%I:%M %p', time.localtime(due['at'])).lstrip('0'), -1.0, '#6fd6a8', 'Time to pray')
            if s.h.cfg.value('tsound'):
                from . import win
                win.beep(s.h.wav)
        s.fill(now)

    @Slot()
    def locate(s):
        s.h.wx.auto()
