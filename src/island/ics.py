"""Calendars by link: reads .ics and webcal feeds, repeating events included, without signing in anywhere."""
import re
import calendar
import datetime
import urllib.request
from datetime import timedelta as td

utc = datetime.timezone.utc
days = dict(MO=0, TU=1, WE=2, TH=3, FR=4, SA=5, SU=6)
agent = {'User-Agent': 'DeskHalo (+https://deskhalo.online)', 'Accept': 'text/calendar, */*'}
most = 12_000_000


def address(u):
    u = re.sub(r'^webcals?://', 'https://', str(u or '').strip(), flags=re.I)
    return u if re.match(r'https?://[^\s"<>]+$', u) else ''


def fetch(u):
    with urllib.request.urlopen(urllib.request.Request(address(u), headers=agent), timeout=20) as r:
        b = r.read(most + 1)
    if len(b) > most:
        raise ValueError('This calendar is too big')
    t = b.decode('utf-8-sig', 'replace')
    if 'BEGIN:VCALENDAR' not in t[:4000]:
        raise ValueError('This link is not a calendar')
    return t


def zone(n):
    try:
        import zoneinfo
        return zoneinfo.ZoneInfo(n.strip('"').split('/', 1)[1] if n.startswith('/') else n.strip('"'))
    except Exception:
        return None


def text(v):
    return re.sub(r'\\([,;\\nN])', lambda m: '\n' if m.group(1) in 'nN' else m.group(1), v).strip()


def stamp(v, tz):
    """A date or time as written: (value, whole day?). Times without a zone are local to this PC."""
    m = re.match(r'(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)?(Z)?)?', v.strip())
    if not m:
        return None, False
    y, mo, d = int(m[1]), int(m[2]), int(m[3])
    if m[4] is None:
        return datetime.datetime(y, mo, d), True
    x = datetime.datetime(y, mo, d, int(m[4]), int(m[5]), min(59, int(m[6] or 0)))
    return x.replace(tzinfo=utc if m[7] else zone(tz) if tz else None), False


def epoch(x):
    return x.timestamp() if x.tzinfo else x.astimezone().timestamp()


def span(v):
    m = re.match(r'([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$', v.strip())
    return td(weeks=int(m[2] or 0), days=int(m[3] or 0), hours=int(m[4] or 0), minutes=int(m[5] or 0), seconds=int(m[6] or 0)) if m else td()


def parse(t):
    out, cur, deep = [], None, 0
    for ln in re.sub(r'\r?\n[ \t]', '', t).splitlines():
        head, _, val = ln.partition(':')
        # A quoted parameter may hold a colon.
        while head.count('"') % 2 and _:
            more, _, val = val.partition(':')
            head += ':' + more
        k, *ps = head.split(';')
        k = k.upper()
        if k == 'BEGIN':
            if val.strip().upper() == 'VEVENT':
                cur = dict(ex=[])
            elif cur is not None:
                deep += 1
        elif k == 'END':
            if val.strip().upper() == 'VEVENT' and cur is not None:
                out.append(cur)
                cur, deep = None, 0
            elif cur is not None:
                deep = max(0, deep - 1)
        elif cur is not None and not deep:
            p = dict(x.split('=', 1) for x in ps if '=' in x)
            tz = p.get('TZID', '')
            if k in ('DTSTART', 'DTEND', 'RECURRENCE-ID'):
                cur[k] = stamp(val, tz)
            elif k == 'EXDATE':
                cur['ex'] += [x for x, _ in (stamp(v, tz) for v in val.split(',')) if x]
            elif k in ('SUMMARY', 'LOCATION', 'DESCRIPTION', 'URL', 'UID', 'STATUS', 'RRULE', 'DURATION', 'X-GOOGLE-CONFERENCE', 'X-MICROSOFT-SKYPETEAMSMEETINGURL'):
                cur[k] = text(val) if k != 'RRULE' else val
    return out


def nth(y, m, wd, n):
    c = [d for d in range(1, calendar.monthrange(y, m)[1] + 1) if datetime.date(y, m, d).weekday() == wd]
    return c if not n else [c[n - 1 if n > 0 else n]] if abs(n) <= len(c) else []


def repeat(st, rule, lo, hi, cap=20000):
    """Every start of a repeating event between two moments (epoch seconds). Clock times stay put over a change to summer time."""
    r = dict(x.split('=', 1) for x in rule.upper().split(';') if '=' in x)
    f, step = r.get('FREQ', ''), max(1, int(r.get('INTERVAL', 1)))
    count = int(r['COUNT']) if r.get('COUNT', '').isdigit() else 0
    until = None
    if r.get('UNTIL'):
        u, whole = stamp(r['UNTIL'], '')
        until = epoch(u + td(days=1) - td(seconds=1)) if u and whole else epoch(u) if u else None
    by = [(int(m[1] or 0), days[m[2]]) for m in (re.match(r'([+-]?\d+)?(MO|TU|WE|TH|FR|SA|SU)$', x) for x in r.get('BYDAY', '').split(',')) if m]
    md = [int(x) for x in r.get('BYMONTHDAY', '').split(',') if re.match(r'-?\d+$', x)]
    bm = [int(x) for x in r.get('BYMONTH', '').split(',') if x.isdigit()]
    pos = [int(x) for x in r.get('BYSETPOS', '').split(',') if re.match(r'-?\d+$', x)]
    wkst = days.get(r.get('WKST', 'MO'), 0)
    d0, n, seen = st.date(), 0, 0

    def month(y, m):
        last = calendar.monthrange(y, m)[1]
        if md:
            c = sorted({d if d > 0 else last + d + 1 for d in md if 1 <= (d if d > 0 else last + d + 1) <= last})
            if by:
                c = [d for d in c if datetime.date(y, m, d).weekday() in {w for _, w in by}]
        elif by:
            c = sorted({d for k, w in by for d in nth(y, m, w, k)})
        else:
            c = [d0.day] if d0.day <= last else []
        if pos:
            c = [c[p - 1 if p > 0 else p] for p in pos if c and abs(p) <= len(c)]
        return [datetime.date(y, m, d) for d in sorted(c)]
    if not count and lo > epoch(st):
        # Nothing to count, so years that are over are skipped.
        gap = (lo - epoch(st)) / 86400
        n = max(0, int(gap / ({'DAILY': 1, 'WEEKLY': 7, 'MONTHLY': 31, 'YEARLY': 366}.get(f, 1e9) * step)) - 2)
    cap += n
    while n < cap:
        if f == 'DAILY':
            b = d0 + td(days=n * step)
            c = [b] if (not by or b.weekday() in {w for _, w in by}) and (not bm or b.month in bm) and (not md or b.day in md) else []
            reach = b
        elif f == 'WEEKLY':
            b = d0 - td(days=(d0.weekday() - wkst) % 7) + td(weeks=n * step)
            c = sorted(b + td(days=(w - wkst) % 7) for _, w in by) if by else [b + td(days=(d0.weekday() - wkst) % 7)]
            c = [x for x in c if not bm or x.month in bm]
            reach = b
        elif f == 'MONTHLY':
            i = d0.year * 12 + d0.month - 1 + n * step
            c = month(i // 12, i % 12 + 1) if not bm or i % 12 + 1 in bm else []
            reach = datetime.date(i // 12, i % 12 + 1, 1)
        elif f == 'YEARLY':
            y = d0.year + n * step
            if y > 9000:
                return
            c = [x for m in (bm or [d0.month]) for x in month(y, m)]
            reach = datetime.date(y, 1, 1)
        else:
            yield st
            return
        n += 1
        for x in c:
            if x < d0:
                continue
            at = datetime.datetime.combine(x, st.time(), st.tzinfo)
            e = epoch(at)
            seen += 1
            if (count and seen > count) or (until is not None and e > until):
                return
            if e > hi:
                return
            if e >= lo:
                yield at
        if epoch(datetime.datetime.combine(reach, datetime.time())) > hi + 40 * 86400:
            return


def events(t, lo, hi):
    """Events between two moments: (id, title, start, end, whole day?, text to look for a meeting link in, organiser free)."""
    evs, moved, out = parse(t), {}, []
    for e in evs:
        if e.get('RECURRENCE-ID') and e['RECURRENCE-ID'][0]:
            moved.setdefault(e.get('UID', ''), set()).add(epoch(e['RECURRENCE-ID'][0]))
    for e in evs:
        st, whole = e.get('DTSTART', (None, False))
        if not st or e.get('STATUS', '').upper() == 'CANCELLED':
            continue
        en = (e.get('DTEND') or (None,))[0]
        long_ = (epoch(en) - epoch(st)) if en else span(e['DURATION']).total_seconds() if e.get('DURATION') else 86400 if whole else 0
        long_ = max(0, long_)
        gone = {epoch(x) for x in e['ex']} | (moved.get(e.get('UID', ''), set()) if not e.get('RECURRENCE-ID') else set())
        info = ' '.join(e.get(k, '') for k in ('X-GOOGLE-CONFERENCE', 'X-MICROSOFT-SKYPETEAMSMEETINGURL', 'URL', 'LOCATION', 'DESCRIPTION'))
        try:
            for at in repeat(st, e['RRULE'], lo - long_, hi) if e.get('RRULE') and not e.get('RECURRENCE-ID') else [st]:
                a = epoch(at)
                if a in gone or a + long_ < lo or a > hi:
                    continue
                out.append(dict(id=f'{e.get("UID", "")}@{int(a)}', t=e.get('SUMMARY') or 'Untitled event', s=a, e=a + long_, ad=whole, info=info, loc=e.get('LOCATION', '').split('\n')[0][:80]))
        except (ValueError, OverflowError, KeyError):
            continue
    return sorted(out, key=lambda x: x['s'])
