import json
import time
import logging
import threading
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from . import lang
from .base import prop

log = logging.getLogger('island.weather')
api = 'https://api.open-meteo.com/v1/forecast?'
geo = 'https://geocoding-api.open-meteo.com/v1/search?'
ipgeo = ('https://ipapi.co/json/', 'https://ipwho.is/')
ask = dict(current='temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day,precipitation',
           hourly='temperature_2m,precipitation_probability,weather_code,precipitation',
           daily='weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max',
           timezone='auto', forecast_days=6, timeformat='unixtime')
agent = {'User-Agent': 'DeskHalo/1.0 (DeskHalo for Windows)'}
stale = 6 * 3600


def fetch(url, wait=10):
    with urllib.request.urlopen(urllib.request.Request(url, headers=agent), timeout=wait) as r:
        return json.load(r)


class weather(QObject):
    chg = Signal()
    note = Signal(str, str, str, str)
    got = Signal(object, str)

    ok = prop(bool, 'ok', chg)
    busy = prop(bool, 'busy', chg)
    city = prop(str, 'city', chg)
    msg = prop(str, 'msg', chg)
    temp = prop(float, 'temp', chg)
    feel = prop(float, 'feel', chg)
    hum = prop(int, 'hum', chg)
    wind = prop(float, 'wind', chg)
    code = prop(int, 'code', chg)
    day = prop(bool, 'day', chg)
    pop = prop(int, 'pop', chg)
    rise = prop(str, 'rise', chg)
    dusk = prop(str, 'dusk', chg)
    hours = prop('QVariantList', 'hours', chg)
    days = prop('QVariantList', 'days', chg)

    def __init__(s, st, cfg):
        super().__init__()
        s.st = st
        s.cfg = cfg
        s.loc = st.get('wxloc', {})
        s._ok = s._busy = False
        s._city = s.loc.get('n', '')
        s._msg = '' if s.loc else 'No city set'
        s._temp = s._feel = s._wind = 0.0
        s._hum = s._code = s._pop = 0
        s._day = True
        s._rise = s._dusk = ''
        s._hours, s._days = [], []
        s.at = 0.0
        s.told = {}
        s.live = True
        s.demo = False
        s.got.connect(s.take)
        s.tm = QTimer(s, interval=60000, timeout=s.tick)
        old = st.get('wx', {})
        if old.get('at', 0) > time.time() - stale and old.get('js'):
            s.fill(old['js'], old['at'], False)

    def start(s):
        if s.demo:
            return
        s.tm.start()
        s.tick()

    def tick(s):
        if s.live and s.loc and not s._busy and time.time() - s.at > max(10, int(s.cfg.value('wxint'))) * 60:
            s.pull()

    def run(s, fn, *a):
        s._busy = True
        s.chg.emit()
        threading.Thread(target=fn, args=a, name='weather', daemon=True).start()

    def pull(s):
        s.run(s.load, dict(s.loc))

    def load(s, loc):
        try:
            q = dict(ask, latitude=loc['lat'], longitude=loc['lon'])
            s.got.emit(dict(js=fetch(api + urllib.parse.urlencode(q)), loc=loc), '')
        except Exception as e:
            log.warning('weather update failed: %s', e)
            s.got.emit(None, 'Could not reach the weather service')

    def seek(s, name):
        try:
            r = (fetch(geo + urllib.parse.urlencode(dict(name=name, count=1, language='en'))).get('results') or [None])[0]
            if not r:
                s.got.emit(None, f'No place called "{name}"')
                return
            s.load(dict(lat=r['latitude'], lon=r['longitude'], n=', '.join(x for x in (r.get('name'), r.get('admin1'), r.get('country_code')) if x)))
        except Exception as e:
            log.warning('city lookup failed: %s', e)
            s.got.emit(None, 'City lookup failed')

    def here(s):
        for u in ipgeo:
            try:
                r = fetch(u, 6)
                lat, lon = r.get('latitude'), r.get('longitude')
                if lat is not None and lon is not None:
                    s.load(dict(lat=float(lat), lon=float(lon), n=', '.join(x for x in (r.get('city'), r.get('region'), r.get('country_code')) if x)))
                    return
            except Exception as e:
                log.debug('location lookup failed at %s: %s', u, e)
        s.got.emit(None, 'Could not detect your location')

    def take(s, d, err):
        s._busy = False
        if d is None:
            s._msg = err
            s.chg.emit()
            return
        if d['loc'] != s.loc:
            s.loc = d['loc']
            s.st.put('wxloc', s.loc)
        s._city = s.loc.get('n', '')
        now = time.time()
        s.st.put('wx', dict(at=now, js=d['js']))
        s.fill(d['js'], now, True)

    def again(s):
        old = s.st.get('wx', {})
        if s._ok and old.get('js'):
            s.fill(old['js'], s.at, False)

    def fill(s, js, at, warn):
        try:
            c, h, d = js['current'], js['hourly'], js['daily']
            off = int(js.get('utc_offset_seconds', 0))
            hm = lambda t: lang.hm(t, off)
            # On the hour the minutes say nothing: 5 PM.
            hh = lambda t: hm(t) if lang.h24[0] else time.strftime('%I %p', time.gmtime(t + off)).lstrip('0')
            s._temp, s._feel = float(c['temperature_2m']), float(c['apparent_temperature'])
            s._hum, s._wind = int(c['relative_humidity_2m']), float(c['wind_speed_10m'])
            s._code, s._day = int(c['weather_code']), bool(c.get('is_day', 1))
            i0 = next((i for i, t in enumerate(h['time']) if t + 3600 > time.time()), 0)
            rows = range(i0, min(i0 + 12, len(h['time'])))
            s._hours = [dict(h=hh(h['time'][i]), t=float(h['temperature_2m'][i]), c=int(h['weather_code'][i]), p=int(h['precipitation_probability'][i] or 0), r=float(h['precipitation'][i] or 0)) for i in rows]
            s._pop = s._hours[0]['p'] if s._hours else 0
            s._days = [dict(d=time.strftime('%a', time.gmtime(d['time'][i] + off)), hi=float(d['temperature_2m_max'][i]), lo=float(d['temperature_2m_min'][i]), c=int(d['weather_code'][i]), p=int(d['precipitation_probability_max'][i] or 0)) for i in range(min(6, len(d['time'])))]
            s._rise, s._dusk = hm(d['sunrise'][0]), hm(d['sunset'][0])
            s._ok, s._msg, s.at = True, '', at
            if warn:
                s.alert()
        except Exception as e:
            log.warning('weather data unreadable: %s', e)
            s._msg = 'Weather data was unreadable'
        s.chg.emit()

    def once(s, k):
        day = time.strftime('%j')
        if s.told.get(k) == day:
            return False
        s.told[k] = day
        return True

    def alert(s):
        near = s._hours[:3]
        if s._code >= 95 and s.once('storm'):
            s.note.emit('wstorm', 'Thunderstorm', s._city.split(',')[0], '#ffd60a')
        elif any(x['r'] >= 7.5 or x['c'] in (65, 82) for x in near) and s.once('heavy'):
            s.note.emit('wrain', 'Heavy rain soon', f'{max(x["p"] for x in near)}%', '#0a84ff')
        elif s._code < 51 and any(x['p'] >= 60 for x in near) and s.once('rain'):
            s.note.emit('wrain', 'Rain expected', f'{max(x["p"] for x in near)}%', '#0a84ff')
        if (s._temp >= 42 or s._feel >= 45) and s.once('hot'):
            s.note.emit('temp', 'Extreme heat', f'{round(s._temp)}°C', '#ff453a')
        elif s._temp <= 0 and s.once('cold'):
            s.note.emit('wsnow', 'Freezing outside', f'{round(s._temp)}°C', '#64d2ff')

    @Slot(str)
    def find(s, name):
        if name.strip() and not s._busy:
            s.run(s.seek, name.strip())

    @Slot()
    def auto(s):
        if not s._busy:
            s.run(s.here)

    @Slot()
    def refresh(s):
        if s.loc and not s._busy:
            s.pull()
