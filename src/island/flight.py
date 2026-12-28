"""Follows a flight. The route comes from adsbdb.com, the live position from adsb.lol and adsb.fi: open data, no account."""
import re
import json
import math
import time
import logging
import threading
import urllib.error
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Property, Signal, Slot

log = logging.getLogger('island.flight')
agent = 'DeskHalo (+https://deskhalo.online)'
feeds = ('https://api.adsb.lol/v2/callsign/', 'https://opendata.adsb.fi/api/v2/callsign/')
most = 4


def fetch(u, t=12):
    r = urllib.request.Request(u, headers={'User-Agent': agent, 'Accept': 'application/json'})
    with urllib.request.urlopen(r, timeout=t) as f:
        return json.loads(f.read(2_000_000).decode('utf-8', 'replace'))


def clean(x):
    """'6e 2341', '6E-2341' and 'flight 6E2341' all mean 6E2341. Empty when it is not a flight number."""
    x = re.sub(r'(?i)^\s*flight\s+', '', str(x or ''))
    x = re.sub(r'[\s\-]+', '', x).upper()
    m = re.fullmatch(r'([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])(\d{1,4}[A-Z]{0,2})', x)
    return m.group(1) + (m.group(2).lstrip('0') or '0') if m else ''


def km(a, b, c, d):
    p, q = math.radians(a), math.radians(c)
    h = math.sin((q - p) / 2) ** 2 + math.cos(p) * math.cos(q) * math.sin(math.radians(d - b) / 2) ** 2
    return 12742 * math.asin(min(1, math.sqrt(h)))


def route(j):
    """Origin and destination out of adsbdb's answer, or None when it does not know the flight."""
    r = j.get('response') if isinstance(j, dict) else None
    f = r.get('flightroute') if isinstance(r, dict) else None
    if not isinstance(f, dict):
        return None

    def side(x):
        try:
            return dict(c=str(x.get('iata_code') or x.get('icao_code') or '')[:4], city=str(x.get('municipality') or x.get('name') or '')[:40], la=float(x['latitude']), lo=float(x['longitude']))
        except (KeyError, TypeError, ValueError, AttributeError):
            return None
    a, b = side(f.get('origin')), side(f.get('destination'))
    if not a or not b or not a['c'] or not b['c']:
        return None
    al = f.get('airline') if isinstance(f.get('airline'), dict) else {}
    return dict(a=a, b=b, icao=str(f.get('callsign_icao') or f.get('callsign') or '').upper(), iata=str(f.get('callsign_iata') or '').upper(), line=str(al.get('name') or '')[:40])


def plane(j):
    """The aircraft in a position answer: (lat, lon, feet, knots, on the ground, age in seconds), or None."""
    for x in (j.get('ac') or j.get('aircraft') or []) if isinstance(j, dict) else []:
        try:
            la, lo = float(x['lat']), float(x['lon'])
        except (KeyError, TypeError, ValueError):
            p = x.get('lastPosition') if isinstance(x, dict) else None
            try:
                la, lo = float(p['lat']), float(p['lon'])
            except (KeyError, TypeError, ValueError):
                continue
        alt = x.get('alt_baro', x.get('alt_geom'))
        gnd = alt == 'ground'
        try:
            alt = 0 if gnd or alt is None else int(float(alt))
            gs = float(x.get('gs') or 0)
            age = float(x.get('seen_pos') or 0)
        except (TypeError, ValueError):
            alt, gs, age = 0, 0.0, 0.0
        return la, lo, alt, gs, gnd, age
    return None


def step(f, p, now):
    """Moves a flight on with a new position (or none) and says what just happened: '', 'up', 'near' or 'down'."""
    a, b, was = f['a'], f['b'], f['st']
    full = max(1.0, km(a['la'], a['lo'], b['la'], b['lo']))
    ev = ''
    if p:
        la, lo, alt, gs, gnd, age = p
        left, gone = km(la, lo, b['la'], b['lo']), km(a['la'], a['lo'], la, lo)
        if gnd or (alt < 400 and gs < 60):
            if was == 'air' and left < 25:
                f.update(st='down', left=0, pct=1.0, eta=0, end=now)
                return 'down'
            if was in ('wait', 'soon'):
                # On the ground before leaving. At the destination it is an earlier leg that already ended.
                f.update(st='soon' if gone < 25 else 'wait', left=round(full), pct=0.0, eta=0, seen=now if gone < 25 else f.get('seen', 0))
            return ''
        if gone > full * 1.6 + 400 and left > full * 1.6 + 400:
            # Same call sign, somewhere else entirely: not this route.
            return ''
        f.update(st='air', la=la, lo=lo, alt=alt, gs=round(gs), left=round(left), seen=now - age, sure=True)
        f['pct'] = round(min(.99, max(.01, gone / (gone + left))), 3)
        if was in ('wait', 'soon'):
            ev = 'up'
    elif was == 'air':
        # No receiver hears it, which is normal over the sea: carry on from the last speed.
        quiet = now - f['seen']
        guess = f['left'] - f['gs'] * 1.852 * max(0, now - f.get('at', now)) / 3600
        if (f['alt'] < 9000 and f['left'] < 80 and quiet > 240) or guess <= 0:
            f.update(st='down', left=0, pct=1.0, eta=0, end=now)
            return 'down'
        if quiet > 6 * 3600:
            f.update(st='wait', pct=0.0, left=round(full), eta=0)
            return ''
        f.update(left=round(guess), pct=round(min(.99, max(f['pct'], 1 - guess / full)), 3), sure=quiet < 180)
    if f['st'] == 'air':
        v = max(420.0, f['gs'] * 1.852)
        # The last stretch is flown slower and not straight, so add a little.
        f['eta'] = int(now + f['left'] / v * 3600 + min(720, 240 + f['left'] * 2))
        f['at'] = now
        if not f.get('told') and f['eta'] - now < 1800:
            f['told'] = True
            ev = ev or 'near'
    return ev


class flights(QObject):
    chg = Signal()
    back = Signal(object)
    note = Signal(str, str, str)

    def __init__(s, st, cfg, demo=False):
        super().__init__()
        s.st, s.cfg, s.demo = st, cfg, demo
        got = st.get('flights', [])
        s.rows = [x for x in got if isinstance(x, dict) and x.get('no') and isinstance(x.get('a'), dict) and isinstance(x.get('b'), dict) and x.get('st') in ('wait', 'soon', 'air', 'down')][:most] if isinstance(got, list) else []
        s._busy, s._err = False, ''
        s.run = True
        s.kick = threading.Event()
        s.back.connect(lambda f: f())

    items = Property('QVariantList', lambda s: [dict(x) for x in s.rows], notify=chg)
    busy = Property(bool, lambda s: s._busy, notify=chg)
    err = Property(str, lambda s: s._err, notify=chg)

    def lead(s):
        up = [x for x in s.rows if x['st'] == 'air']
        return dict(min(up, key=lambda x: x['eta'])) if up else {}
    top = Property('QVariantMap', lead, notify=chg)

    def start(s):
        if not s.demo:
            threading.Thread(target=s.loop, name='flights', daemon=True).start()

    def stop(s):
        s.run = False
        s.kick.set()

    def save(s):
        s.st.put('flights', s.rows)
        s.chg.emit()

    def look(s, no):
        """The route of a flight number. Raises LookupError when nobody knows it."""
        try:
            r = route(fetch('https://api.adsbdb.com/v0/callsign/' + urllib.parse.quote(no)))
        except urllib.error.HTTPError as e:
            if e.code == 404:
                raise LookupError(no) from None
            raise
        if not r:
            raise LookupError(no)
        return r

    @Slot(str)
    def add(s, x):
        no = clean(x)
        s._err = ''
        if not no:
            s._err = 'That does not look like a flight number'
        elif any(no in (r['no'], r['icao'], r['iata']) for r in s.rows):
            s._err = 'You are already following it'
        elif len(s.rows) >= most:
            s._err = 'Four flights at a time. Remove one first'
        if s._err or s._busy:
            s.chg.emit()
            return
        s._busy = True
        s.chg.emit()

        def go():
            r, why = None, ''
            try:
                r = s.look(no)
            except LookupError:
                why = 'No route found for that flight number'
            except Exception as e:
                log.info('flight lookup: %s', e)
                why = 'Could not reach the flight service'
            s.back.emit(lambda: s.took(no, r, why))
        threading.Thread(target=go, name='flightadd', daemon=True).start()

    def took(s, no, r, why):
        s._busy, s._err = False, why
        if r:
            full = round(km(r['a']['la'], r['a']['lo'], r['b']['la'], r['b']['lo']))
            s.rows = s.rows + [dict(no=r['iata'] or no, icao=r['icao'] or no, iata=r['iata'], line=r['line'], a=r['a'], b=r['b'], st='wait', la=0.0, lo=0.0, alt=0, gs=0, left=full, full=full, pct=0.0, eta=0, seen=0, at=0, told=False, sure=True, end=0)]
            s.save()
            s.kick.set()
        else:
            s.chg.emit()

    @Slot(str)
    def remove(s, no):
        s.rows = [x for x in s.rows if x['no'] != no]
        s._err = ''
        s.save()

    @Slot()
    def calm(s):
        s._err = ''
        s.chg.emit()

    def where(s, cs):
        bad = None
        for i, u in enumerate(feeds):
            try:
                p = plane(fetch(u + urllib.parse.quote(cs)))
                bad = None
                if p:
                    return p
            except Exception as e:
                bad = e
        if bad:
            raise bad
        return None

    def loop(s):
        while s.run:
            for no, cs in [(x['no'], x['icao']) for x in s.rows if x['st'] != 'down']:
                try:
                    p = s.where(cs)
                except Exception as e:
                    log.debug('position of %s: %s', cs, e)
                    continue
                s.back.emit(lambda no=no, p=p: s.move(no, p))
                time.sleep(1.2)
            up = any(x['st'] == 'air' for x in s.rows)
            s.kick.wait(60 if up else 180 if s.rows else 3600)
            s.kick.clear()

    def move(s, no, p):
        f = next((x for x in s.rows if x['no'] == no), None)
        if f is None:
            return
        ev = step(f, p, time.time())
        # A landed flight stays on the list for three hours, then clears itself.
        s.rows = [x for x in s.rows if not (x['st'] == 'down' and time.time() - x.get('end', 0) > 10800)]
        s.save()
        if ev and s.cfg.value('tfly'):
            s.note.emit(ev, f['no'], f['a']['city'] if ev == 'up' else f['b']['city'])
