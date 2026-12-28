import re
import time
import uuid
import logging
import calendar

from PySide6.QtCore import QObject, Signal, Slot, QTimer

from .base import prop

log = logging.getLogger('island.todo')
days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']
dayfull = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']
months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec']
reps = {'day': 'Daily', 'wkd': 'Weekdays', 'week': 'Weekly', 'month': 'Monthly', 'year': 'Yearly'}
prinames = {3: 'High', 2: 'Medium', 1: 'Low'}
cap = 2000
tones = ('#8b6cff', '#4aa8ff', '#36d399', '#ffb13d', '#ff6b81', '#ff8fd0', '#5ad1e6', '#c0c4cc')
guesses = ((('errand', 'shop', 'grocer', 'buy', 'saman'), 'cart'), (('work', 'office', 'job', 'client'), 'work'), (('sprint', 'project', 'bot', 'dev', 'code'), 'bolt'), (('home', 'house', 'ghar'), 'home'), (('study', 'school', 'exam', 'book', 'college'), 'book'),
           (('health', 'gym', 'fit'), 'heart'), (('trip', 'travel', 'holiday'), 'plane'), (('gift', 'birthday'), 'gift'), (('music', 'song'), 'note'), (('call', 'family'), 'call'), (('money', 'bill', 'bank'), 'recap'), (('idea',), 'spark'))


def midnight(t):
    lt = time.localtime(t)
    return time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, 0, 0, 0, 0, 0, -1))


def at(base, h, m):
    lt = time.localtime(base)
    return time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, h, m, 0, 0, 0, -1))


def addmonths(t, n):
    lt = time.localtime(t)
    y, mo = lt.tm_year + (lt.tm_mon - 1 + n) // 12, (lt.tm_mon - 1 + n) % 12 + 1
    d = min(lt.tm_mday, calendar.monthrange(y, mo)[1])
    return time.mktime((y, mo, d, lt.tm_hour, lt.tm_min, 0, 0, 0, -1))


def clock(t):
    lt = time.localtime(t)
    h = lt.tm_hour % 12 or 12
    return f'{h}:{lt.tm_min:02d} {"PM" if lt.tm_hour >= 12 else "AM"}' if lt.tm_min else f'{h} {"PM" if lt.tm_hour >= 12 else "AM"}'


timepat = re.compile(r'(?:\bat\s+)?\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b|(?:\bat\s+)?\b([01]?\d|2[0-3]):([0-5]\d)\b|\bat\s+(\d{1,2})\b|(?:\bat\s+)?\b(noon|midnight|morning|afternoon|evening|tonight)\b', re.I)


def parse(raw, now=None):
    now = now or time.time()
    s = ' ' + raw.strip() + ' '
    out = dict(p=0, tags=[], list='', due=0.0, tm=False, rep='', bits=[])

    def cut(m, label=None):
        nonlocal s
        if label:
            out['bits'].append(label)
        s = s[:m.start()] + ' ' + s[m.end():]

    m = re.search(r'(?:^|\s)(!{1,3}|![123]|!(?:high|med|medium|low)|\bp[123])(?=\s)', s, re.I)
    if m:
        k = m.group(1).lower()
        out['p'] = {'!!!': 3, '!1': 3, '!high': 3, 'p1': 3, '!!': 2, '!2': 2, '!med': 2, '!medium': 2, 'p2': 2}.get(k, 1)
        cut(m, ['pri', prinames[out['p']]])
    for m in list(re.finditer(r'(?:^|\s)#([\w-]{1,24})', s, re.U))[::-1]:
        out['tags'].insert(0, m.group(1).lower())
        cut(m)
    for t in out['tags']:
        out['bits'].append(['tag', '#' + t])
    m = re.search(r'(?:^|\s)@([\w-]{1,24})', s, re.U)
    if m:
        out['list'] = m.group(1)
        cut(m, ['list', m.group(1)])

    m = re.search(r'\bevery\s+(day|week|month|year|weekday|' + '|'.join(dayfull + days) + r')()\b', s, re.I) or re.search(r'\b()(daily|weekly|monthly|yearly|weekdays)\b', s, re.I)
    rday = None
    if m:
        k = (m.group(1) or m.group(2)).lower()
        if k in days or k in dayfull:
            out['rep'] = 'week'
            rday = (days.index(k[:3]))
        else:
            out['rep'] = {'day': 'day', 'daily': 'day', 'week': 'week', 'weekly': 'week', 'month': 'month', 'monthly': 'month', 'year': 'year', 'yearly': 'year', 'weekday': 'wkd', 'weekdays': 'wkd'}[k]
        cut(m, ['rep', reps[out['rep']] if rday is None else 'Every ' + dayfull[rday].title()])

    base, hh, mm, named = None, None, 0, False
    m = re.search(r'\bin\s+(\d{1,3})\s*(m|min|mins|minutes?|h|hr|hrs|hours?|d|days?|w|wk|weeks?)\b', s, re.I)
    if m:
        n, u = int(m.group(1)), m.group(2).lower()
        if u[0] == 'm':
            t = now + n * 60
            base, hh, mm = t, time.localtime(t).tm_hour, time.localtime(t).tm_min
        elif u[0] == 'h':
            t = now + n * 3600
            base, hh, mm = t, time.localtime(t).tm_hour, time.localtime(t).tm_min
        elif u[0] == 'd':
            base = now + n * 86400
        else:
            base = now + n * 7 * 86400
        cut(m)
    if base is None:
        m = re.search(r'\b(today|tod|tonight|tomorrow|tmrw?|tmr|day after tomorrow|next week|this weekend|weekend|next month)\b', s, re.I)
        if m:
            k = m.group(1).lower()
            wd = time.localtime(now).tm_wday
            base = {'today': now, 'tod': now, 'tonight': now, 'tomorrow': now + 86400, 'tmr': now + 86400, 'tmrw': now + 86400, 'tmw': now + 86400,
                    'day after tomorrow': now + 2 * 86400, 'next week': now + (7 - wd) * 86400, 'weekend': now + ((5 - wd) % 7) * 86400,
                    'this weekend': now + ((5 - wd) % 7) * 86400, 'next month': addmonths(midnight(now), 1)}.get(k, now)
            if k == 'tonight':
                hh = 20
            if k != 'tonight':
                cut(m)
    if base is None:
        m = re.search(r'\b(next\s+|this\s+|on\s+)?(' + '|'.join(dayfull + days) + r')\b', s, re.I)
        if m:
            d = days.index(m.group(2).lower()[:3])
            wd = time.localtime(now).tm_wday
            ahead = (d - wd) % 7
            if m.group(1) and m.group(1).lower().startswith('next'):
                ahead = (7 - wd) + d
            base, named = now + ahead * 86400, ahead == 0
            cut(m)
    if base is None:
        m = re.search(r'\b(\d{1,2})\s*(?:st|nd|rd|th)?\s+(' + '|'.join(months) + r')[a-z]*\b|\b(' + '|'.join(months) + r')[a-z]*\s+(\d{1,2})(?:st|nd|rd|th)?\b', s, re.I)
        if m:
            d = int(m.group(1) or m.group(4))
            mo = months.index((m.group(2) or m.group(3)).lower()[:3]) + 1
            lt = time.localtime(now)
            y = lt.tm_year
            if (mo, d) < (lt.tm_mon, lt.tm_mday):
                y += 1
            if 1 <= d <= calendar.monthrange(y, mo)[1]:
                base = time.mktime((y, mo, d, 12, 0, 0, 0, 0, -1))
                cut(m)
    if base is None:
        m = re.search(r'\b(\d{1,2})[/.-](\d{1,2})(?:[/.-](\d{2,4}))?\b', s)
        if m:
            d, mo = int(m.group(1)), int(m.group(2))
            lt = time.localtime(now)
            y = int(m.group(3)) if m.group(3) else lt.tm_year
            y = y + 2000 if y < 100 else y
            if 1 <= mo <= 12 and 1 <= d <= calendar.monthrange(y, mo)[1]:
                if not m.group(3) and (mo, d) < (lt.tm_mon, lt.tm_mday):
                    y += 1
                base = time.mktime((y, mo, d, 12, 0, 0, 0, 0, -1))
                cut(m)

    m = timepat.search(s)
    if m and hh is None or (m and m.group(7) and m.group(7).lower() == 'tonight'):
        if m.group(1):
            hh, mm = int(m.group(1)) % 12 + (12 if m.group(3).lower() == 'pm' else 0), int(m.group(2) or 0)
        elif m.group(4):
            hh, mm = int(m.group(4)), int(m.group(5))
        elif m.group(6):
            hh = int(m.group(6))
            hh = hh + 12 if 1 <= hh <= 7 else hh
        else:
            hh = {'noon': 12, 'midnight': 0, 'morning': 9, 'afternoon': 14, 'evening': 18, 'tonight': 20}[m.group(7).lower()]
            mm = 0
        if hh > 23 or mm > 59:
            hh = None
        else:
            cut(m)
    elif hh is not None and base is not None and re.search(r'\btonight\b', s, re.I):
        s = re.sub(r'\btonight\b', ' ', s, flags=re.I)

    if rday is not None and base is None:
        wd = time.localtime(now).tm_wday
        base, named = now + ((rday - wd) % 7) * 86400, rday == wd
    if out['rep'] and base is None:
        base = now
    if hh is not None and base is None:
        base = now if at(now, hh, mm) > now else now + 86400
    if base is not None:
        if hh is not None:
            if named and at(base, hh, mm) <= now:
                # Friday 7 am, said on a Friday evening, is the next one.
                base += 7 * 86400
            out['due'], out['tm'] = at(base, hh, mm), True
        else:
            out['due'] = midnight(base)
        out['bits'].insert(0, ['due', label(out['due'], out['tm'], now)])
    title = re.sub(r'\s+', ' ', s).strip(' ,;-')
    if out['due'] or out['rep']:
        while True:
            nt = re.sub(r'\s+(on|at|by|due|for|from|every)$', '', title, flags=re.I).strip(' ,;-')
            if nt == title:
                break
            title = nt
    out['t'] = title
    return out


def label(due, tm, now=None):
    now = now or time.time()
    d = round((midnight(due) - midnight(now)) / 86400)
    lt = time.localtime(due)
    day = 'Today' if d == 0 else 'Tomorrow' if d == 1 else 'Yesterday' if d == -1 else (dayfull[lt.tm_wday].title() if 1 < d < 7 else f'{lt.tm_mday} {months[lt.tm_mon - 1].title()}' + (f' {lt.tm_year}' if lt.tm_year != time.localtime(now).tm_year else ''))
    return day + (' ' + clock(due) if tm else '')


class todo(QObject):
    chg = Signal()
    due = Signal(str, str)

    rows = prop('QVariantList', 'rows', chg)
    lists = prop('QVariantList', 'lists', chg)
    counts = prop('QVariantMap', 'counts', chg)
    gone = prop(str, 'gone', chg)
    # The next seven days, for the strip above Upcoming.
    week = prop('QVariantList', 'week', chg)

    def __init__(s, st):
        super().__init__()
        s.st = st
        d = st.get('todo', {})
        s.items = [x for x in d.get('items', []) if isinstance(x, dict) and x.get('id') and isinstance(x.get('t'), str)]
        s.names = [x for x in d.get('lists', []) if isinstance(x, str)]
        for x in s.items:
            x.setdefault('done', False)
            x.setdefault('p', 0)
            x.setdefault('due', 0.0)
            x.setdefault('tm', False)
            x.setdefault('list', '')
            x.setdefault('tags', [])
            x.setdefault('note', '')
            x.setdefault('subs', [])
            x.setdefault('rep', '')
            x.setdefault('made', time.time())
            x.setdefault('fin', 0.0)
            x.setdefault('ord', x['made'])
            x.setdefault('rang', False)
        s.looks = {k: v for k, v in (d.get('looks') or {}).items() if isinstance(v, list) and len(v) == 2}
        s._week = []
        s.view, s.inlist, s.q, s.sort = 'today', '', '', 'smart'
        s.bin = None
        s._rows, s._lists, s._counts, s._gone = [], [], {}, ''
        s.tm = QTimer(s, interval=15000, timeout=s.check)
        s.show()

    def start(s):
        s.tm.start()
        s.check()

    def save(s):
        s.st.put('todo', dict(items=s.items, lists=s.names, looks=s.looks))
        s.show()

    def get(s, i):
        return next((x for x in s.items if x['id'] == i), None)

    def bucket(s, x, now):
        if x['done']:
            return 6, 'Done'
        if not x['due']:
            return 5, 'No date'
        d = round((midnight(x['due']) - midnight(now)) / 86400)
        if d < 0 or (x['tm'] and x['due'] < now and d == 0):
            return 0, 'Overdue'
        if d == 0:
            return 1, 'Today'
        if d == 1:
            return 2, 'Tomorrow'
        if d < 7:
            return 3, 'This week'
        return 4, 'Later'

    def row(s, x, now):
        b, g = s.bucket(x, now)
        over = b == 0
        return dict(id=x['id'], t=x['t'], done=x['done'], p=x['p'], due=x['due'], tm=x['tm'], list=x['list'], tags=x['tags'], note=x['note'],
                    subs=x['subs'], sd=sum(1 for y in x['subs'] if y.get('d')), sn=len(x['subs']), rep=x['rep'], rl=reps.get(x['rep'], ''),
                    dl=(('Overdue · ' if over else '') + label(x['due'], x['tm'], now)) if x['due'] else '', dc='over' if over else 'today' if b == 1 else 'soon' if b in (2, 3) else 'later',
                    g=g if s.sort == 'smart' else '', fin=x['fin'])

    def show(s):
        now = time.time()
        today = midnight(now)
        live = [x for x in s.items if not x['done']]
        c = dict(today=sum(1 for x in live if x['due'] and midnight(x['due']) <= today),
                 over=sum(1 for x in live if x['due'] and (midnight(x['due']) < today or (x['tm'] and x['due'] < now))),
                 upcoming=sum(1 for x in live if x['due'] and midnight(x['due']) > today),
                 all=len(live), done=sum(1 for x in s.items if x['done']),
                 donetoday=sum(1 for x in s.items if x['done'] and x['fin'] >= today),
                 inbox=sum(1 for x in live if not x['list']))
        c['todaytotal'] = c['today'] + c['donetoday']
        s._counts = c
        seen = []
        for x in s.names + sorted({x['list'] for x in s.items if x['list']}):
            if x and x not in seen:
                seen.append(x)
        s._lists = [dict(n=n, c=sum(1 for x in live if x['list'] == n), ic=s.look(n)[0], k=s.look(n)[1]) for n in seen]
        s._week = []
        for i in range(7):
            d = midnight(today + i * 86400 + 43200)
            xs = [x for x in live if x['due'] and midnight(x['due']) == d]
            s._week.append(dict(d=d, wd=time.localtime(d).tm_wday, n=time.localtime(d).tm_mday, c=len(xs), hot=any(x['p'] == 3 for x in xs)))
        q = s.q.strip().lower()
        pick = []
        for x in s.items:
            if s.inlist and (x['list'] or 'Inbox') != s.inlist:
                continue
            if q and q not in x['t'].lower() and q not in x['note'].lower() and not any(q.lstrip('#') in t for t in x['tags']) and q not in x['list'].lower():
                continue
            if not q:
                if s.view == 'done':
                    if not x['done']:
                        continue
                elif s.view == 'today':
                    if x['done'] and x['fin'] < today:
                        continue
                    if not x['done'] and not (x['due'] and midnight(x['due']) <= today):
                        continue
                    if x['done'] and not (x['due'] and midnight(x['due']) <= today) and x['fin'] < today:
                        continue
                elif s.view.startswith('day:'):
                    if x['done'] and x['fin'] < today or not x['due'] or midnight(x['due']) != s.dayof():
                        continue
                elif s.view == 'upcoming':
                    if x['done'] or not x['due'] or midnight(x['due']) <= today:
                        continue
                elif x['done'] and x['fin'] < today:
                    continue
            pick.append(x)
        if s.view == 'done' and not q:
            pick.sort(key=lambda x: -x['fin'])
        elif s.sort == 'smart':
            pick.sort(key=lambda x: (s.bucket(x, now)[0], x['due'] or 0, -x['p'], x['ord']))
        elif s.sort == 'pri':
            pick.sort(key=lambda x: (x['done'], -x['p'], x['due'] or 9e12, x['ord']))
        elif s.sort == 'due':
            pick.sort(key=lambda x: (x['done'], x['due'] or 9e12, -x['p'], x['ord']))
        else:
            pick.sort(key=lambda x: (x['done'], x['ord']))
        s._rows = [s.row(x, now) for x in pick[:400]]
        s.chg.emit()

    def check(s):
        now, hit = time.time(), False
        for x in s.items:
            if not x['done'] and x['tm'] and x['due'] and not x['rang'] and x['due'] <= now:
                x['rang'] = True
                hit = True
                if now - x['due'] < 6 * 3600:
                    log.info('todo due: %s', x['t'][:60])
                    s.due.emit(x['id'], x['t'])
        if hit:
            s.save()
        else:
            s.show()

    @Slot(str, result='QVariantMap')
    def peek(s, raw):
        r = parse(raw)
        return dict(t=r['t'], bits=r['bits'])

    @Slot(str, result=bool)
    def add(s, raw):
        r = parse(raw)
        if not r['t']:
            return False
        if len(s.items) >= cap:
            s.items = [x for x in s.items if not x['done']][-cap + 1:]
        lst = r['list'] or (s.inlist if s.inlist and s.inlist != 'Inbox' else '')
        due = r['due']
        if not due and s.view == 'today' and not s.q:
            due = midnight(time.time())
        if not due and s.view.startswith('day:') and not s.q:
            due = s.dayof()
        now = time.time()
        x = dict(id=uuid.uuid4().hex[:16], t=r['t'][:300], done=False, p=r['p'], due=due, tm=r['tm'], list=lst, tags=r['tags'][:8], note='', subs=[],
                 rep=r['rep'], made=now, fin=0.0, ord=-now if s.sort == 'manual' else now, rang=False)
        if lst and lst not in s.names:
            s.names.append(lst)
        s.items.append(x)
        s.save()
        return True

    @Slot(str)
    def tog(s, i):
        x = s.get(i)
        if not x:
            return
        if not x['done'] and x['rep'] and x['due']:
            s.items.append(dict(x, id=uuid.uuid4().hex[:16], done=True, fin=time.time(), rep='', subs=[dict(y) for y in x['subs']]))
            x['due'] = s.next(x)
            x['rang'] = False
            for y in x['subs']:
                y['d'] = False
        else:
            x['done'] = not x['done']
            x['fin'] = time.time() if x['done'] else 0.0
        s.save()

    def next(s, x):
        d = x['due']
        while True:
            if x['rep'] == 'day':
                d += 86400
            elif x['rep'] == 'wkd':
                d += 86400
                while time.localtime(d).tm_wday >= 5:
                    d += 86400
            elif x['rep'] == 'week':
                d += 7 * 86400
            elif x['rep'] == 'month':
                d = addmonths(d, 1)
            else:
                d = addmonths(d, 12)
            if d > time.time() or not x['tm'] and midnight(d) >= midnight(time.time()):
                lt = time.localtime(x['due'])
                return at(d, lt.tm_hour, lt.tm_min) if x['tm'] else midnight(d)

    @Slot(str, str)
    def title(s, i, t):
        x = s.get(i)
        t = t.strip()
        if x and t and t != x['t']:
            x['t'] = t[:300]
            s.save()

    @Slot(str, str)
    def notes(s, i, t):
        x = s.get(i)
        if x and t != x['note']:
            x['note'] = t[:4000]
            s.save()

    @Slot(str, int)
    def pri(s, i, p):
        x = s.get(i)
        if x:
            x['p'] = max(0, min(3, p))
            s.save()

    @Slot(str, str)
    def rep(s, i, r):
        x = s.get(i)
        if x:
            x['rep'] = r if r in reps else ''
            if x['rep'] and not x['due']:
                x['due'] = midnight(time.time())
            s.save()

    @Slot(str, str)
    def move(s, i, l):
        x = s.get(i)
        if x:
            x['list'] = '' if l == 'Inbox' else l
            if x['list'] and x['list'] not in s.names:
                s.names.append(x['list'])
            s.save()

    @Slot(str, str, result=bool)
    def when(s, i, raw):
        x = s.get(i)
        if not x:
            return False
        raw = raw.strip().lower()
        if raw in ('', 'none', 'clear', 'no date'):
            x['due'], x['tm'], x['rang'] = 0.0, False, False
            s.save()
            return True
        r = parse('x ' + raw)
        if not r['due']:
            return False
        x['due'], x['tm'], x['rang'] = r['due'], r['tm'], False
        if r['rep']:
            x['rep'] = r['rep']
        s.save()
        return True

    @Slot(str, int)
    def snooze(s, i, mins):
        x = s.get(i)
        if x:
            x['due'] = time.time() + mins * 60
            x['tm'] = True
            x['rang'] = False
            s.save()

    @Slot(str, str)
    def sub(s, i, t):
        x = s.get(i)
        t = t.strip()
        if x and t and len(x['subs']) < 50:
            x['subs'].append(dict(t=t[:200], d=False))
            s.save()

    @Slot(str, int)
    def subtog(s, i, k):
        x = s.get(i)
        if x and 0 <= k < len(x['subs']):
            x['subs'][k]['d'] = not x['subs'][k].get('d')
            s.save()

    @Slot(str, int)
    def subrm(s, i, k):
        x = s.get(i)
        if x and 0 <= k < len(x['subs']):
            x['subs'].pop(k)
            s.save()

    @Slot(str)
    def rm(s, i):
        x = s.get(i)
        if x:
            s.bin = x
            s.items = [y for y in s.items if y['id'] != i]
            s._gone = x['t']
            s.save()

    @Slot()
    def undo(s):
        if s.bin:
            s.items.append(s.bin)
            s.bin = None
            s._gone = ''
            s.save()

    @Slot()
    def forget(s):
        s.bin = None
        if s._gone:
            s._gone = ''
            s.chg.emit()

    @Slot()
    def sweep(s):
        s.items = [x for x in s.items if not x['done']]
        s.save()

    @Slot(str, int)
    def place(s, i, k):
        if s.sort != 'manual':
            return
        order = [r['id'] for r in s._rows]
        if i not in order:
            return
        order.remove(i)
        order.insert(max(0, min(len(order), k)), i)
        for n, rid in enumerate(order):
            x = s.get(rid)
            if x:
                x['ord'] = n
        s.save()

    @Slot(str, str, str, str)
    def pick(s, view, lst, q, sort):
        s.view, s.inlist, s.q, s.sort = view, lst, q, sort
        s.show()

    def dayof(s):
        try:
            return float(s.view[4:])
        except ValueError:
            return midnight(time.time())

    def look(s, n):
        """Icon and colour of a list: the ones you chose, or a fitting guess from its name."""
        if n in s.looks:
            return s.looks[n]
        k = n.lower()
        for words, ic in guesses:
            if any(w in k for w in words):
                return [ic, tones[sum(map(ord, ic)) % len(tones)]]
        return ['folder', tones[sum(map(ord, k)) % len(tones)]]

    @Slot(str, result='QVariantList')
    def guess(s, n):
        return list(s.look(n.strip()))

    @Slot(str, str, str, str, result=str)
    def shape(s, old, new, icon, colour):
        """Makes a list, or changes the name, icon and colour of one."""
        new = ' '.join(new.split()).lstrip('@')[:24] or old
        if not new or new == 'Inbox':
            return ''
        if old and old != new:
            s.names = [new if x == old else x for x in s.names if x != new]
            s.looks.pop(old, None)
            for x in s.items:
                if x['list'] == old:
                    x['list'] = new
            if s.inlist == old:
                s.inlist = new
        if new not in s.names:
            s.names.append(new)
        s.looks[new] = [icon, colour]
        s.save()
        return new

    @Slot()
    def catchup(s):
        """Everything that is late moves to today."""
        now = time.time()
        today = midnight(now)
        for x in s.items:
            if not x['done'] and x['due'] and (midnight(x['due']) < today or x['tm'] and x['due'] < now):
                x['due'], x['tm'], x['rang'] = today, False, False
        s.save()

    @Slot(str)
    def mklist(s, n):
        n = n.strip().lstrip('@')[:24]
        if n and n != 'Inbox' and n not in s.names:
            s.names.append(n)
            s.save()

    @Slot(str)
    def rmlist(s, n):
        if n in s.names:
            s.names.remove(n)
        s.looks.pop(n, None)
        for x in s.items:
            if x['list'] == n:
                x['list'] = ''
        if s.inlist == n:
            s.inlist = ''
        s.save()
