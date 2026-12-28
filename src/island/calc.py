import re
import ast
import json
import math
import time
import logging
import operator
import threading
import urllib.request
from .lang import day as day_

log = logging.getLogger('island.calc')

ratesurl = 'https://open.er-api.com/v6/latest/USD'
ratesage = 12 * 3600
big = 1e300
ops = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv, ast.FloorDiv: operator.floordiv, ast.Mod: operator.mod}
funcs = dict(sqrt=math.sqrt, cbrt=lambda x: math.copysign(abs(x) ** (1 / 3), x), abs=abs, round=round, floor=math.floor, ceil=math.ceil,
             sin=math.sin, cos=math.cos, tan=math.tan, asin=math.asin, acos=math.acos, atan=math.atan, log=math.log10, log10=math.log10, log2=math.log2,
             ln=math.log, exp=math.exp, min=min, max=max, pow=None, fact=None, deg=math.degrees, rad=math.radians)
names = dict(pi=math.pi, e=math.e, tau=math.tau)
looks = re.compile(r'[-+*/^%()!×÷√]|\d\s*x\s*\d|\b(' + '|'.join(funcs) + r')\s*\(|\bof\b|\d\s*(k|m|bn|mn|lakhs?|lac|crores?|cr)\b', re.I)

length = dict(mm=.001, cm=.01, m=1, km=1000, inch=.0254, ft=.3048, yd=.9144, mi=1609.344, nmi=1852)
mass = dict(mg=1e-6, g=.001, kg=1, t=1000, oz=.028349523125, lb=.45359237, st=6.35029318)
volume = dict(ml=.001, l=1, gal=3.785411784, qt=.946352946, pt=.473176473, cup=.2365882365, floz=.0295735296, tsp=.00492892159, tbsp=.0147867648)
speed = {'m/s': 1, 'km/h': 1 / 3.6, 'mph': .44704, 'knot': .514444, 'ft/s': .3048}
span = dict(ms=.001, s=1, min=60, h=3600, day=86400, week=604800, month=2629800, year=31557600)
data = dict(bit=.125, b=1, kb=1024, mb=1024 ** 2, gb=1024 ** 3, tb=1024 ** 4)
area = dict(sqm=1, sqkm=1e6, sqft=.09290304, sqin=.00064516, acre=4046.8564224, ha=10000)
groups = (length, mass, volume, speed, span, data, area)
alias = {'millimeter': 'mm', 'millimeters': 'mm', 'millimetre': 'mm', 'centimeter': 'cm', 'centimeters': 'cm', 'centimetre': 'cm', 'meter': 'm', 'meters': 'm',
         'metre': 'm', 'metres': 'm', 'kilometer': 'km', 'kilometers': 'km', 'kilometre': 'km', 'kilometres': 'km', 'kms': 'km', 'in': 'inch', 'inches': 'inch',
         '"': 'inch', 'foot': 'ft', 'feet': 'ft', "'": 'ft', 'yard': 'yd', 'yards': 'yd', 'mile': 'mi', 'miles': 'mi', 'milligram': 'mg', 'milligrams': 'mg',
         'gram': 'g', 'grams': 'g', 'kilogram': 'kg', 'kilograms': 'kg', 'kgs': 'kg', 'kilo': 'kg', 'kilos': 'kg', 'ton': 't', 'tons': 't', 'tonne': 't',
         'tonnes': 't', 'ounce': 'oz', 'ounces': 'oz', 'pound': 'lb', 'pounds': 'lb', 'lbs': 'lb', 'stone': 'st', 'milliliter': 'ml', 'milliliters': 'ml',
         'millilitre': 'ml', 'liter': 'l', 'liters': 'l', 'litre': 'l', 'litres': 'l', 'gallon': 'gal', 'gallons': 'gal', 'quart': 'qt', 'quarts': 'qt',
         'pint': 'pt', 'pints': 'pt', 'cups': 'cup', 'teaspoon': 'tsp', 'teaspoons': 'tsp', 'tablespoon': 'tbsp', 'tablespoons': 'tbsp', 'mps': 'm/s',
         'kmh': 'km/h', 'kph': 'km/h', 'kmph': 'km/h', 'knots': 'knot', 'kn': 'knot', 'fps': 'ft/s', 'millisecond': 'ms', 'milliseconds': 'ms', 'sec': 's',
         'secs': 's', 'second': 's', 'seconds': 's', 'mins': 'min', 'minute': 'min', 'minutes': 'min', 'hr': 'h', 'hrs': 'h', 'hour': 'h', 'hours': 'h',
         'd': 'day', 'days': 'day', 'weeks': 'week', 'wk': 'week', 'months': 'month', 'years': 'year', 'yr': 'year', 'yrs': 'year', 'bits': 'bit',
         'byte': 'b', 'bytes': 'b', 'kilobyte': 'kb', 'kilobytes': 'kb', 'megabyte': 'mb', 'megabytes': 'mb', 'gigabyte': 'gb', 'gigabytes': 'gb',
         'terabyte': 'tb', 'terabytes': 'tb', 'm2': 'sqm', 'km2': 'sqkm', 'ft2': 'sqft', 'in2': 'sqin', 'acres': 'acre', 'hectare': 'ha', 'hectares': 'ha'}
temps = {'c': 'c', '°c': 'c', 'celsius': 'c', 'centigrade': 'c', 'f': 'f', '°f': 'f', 'fahrenheit': 'f', 'k': 'k', 'kelvin': 'k'}
money = {'$': 'USD', 'usd': 'USD', 'dollar': 'USD', 'dollars': 'USD', 'bucks': 'USD', '€': 'EUR', 'eur': 'EUR', 'euro': 'EUR', 'euros': 'EUR', '£': 'GBP',
         'gbp': 'GBP', 'pound sterling': 'GBP', 'quid': 'GBP', '₹': 'INR', 'inr': 'INR', 'rs': 'INR', 'rupee': 'INR', 'rupees': 'INR', '¥': 'JPY', 'jpy': 'JPY',
         'yen': 'JPY', 'cny': 'CNY', 'yuan': 'CNY', 'rmb': 'CNY', 'aed': 'AED', 'dirham': 'AED', 'dirhams': 'AED', 'cad': 'CAD', 'aud': 'AUD', 'sgd': 'SGD',
         'chf': 'CHF', 'franc': 'CHF', 'francs': 'CHF', 'krw': 'KRW', 'won': 'KRW', 'rub': 'RUB', 'ruble': 'RUB', 'rubles': 'RUB', 'brl': 'BRL', 'real': 'BRL',
         'mxn': 'MXN', 'peso': 'MXN', 'pesos': 'MXN', 'pkr': 'PKR', 'bdt': 'BDT', 'taka': 'BDT', 'npr': 'NPR', 'lkr': 'LKR', 'sar': 'SAR', 'riyal': 'SAR',
         'btc': 'BTC', 'bitcoin': 'BTC', 'idr': 'IDR', 'rp': 'IDR', 'rupiah': 'IDR', 'php': 'PHP', '₱': 'PHP', 'thb': 'THB', '฿': 'THB', 'baht': 'THB',
         'vnd': 'VND', '₫': 'VND', 'dong': 'VND', 'myr': 'MYR', 'rm': 'MYR', 'ringgit': 'MYR', 'try': 'TRY', '₺': 'TRY', 'lira': 'TRY', '₩': 'KRW', '₽': 'RUB',
         'r$': 'BRL', 'a$': 'AUD', 'c$': 'CAD', 'hk$': 'HKD', 's$': 'SGD', 'nz$': 'NZD', 'hkd': 'HKD', 'nzd': 'NZD', 'zar': 'ZAR', 'rand': 'ZAR', 'egp': 'EGP',
         'ngn': 'NGN', '₦': 'NGN', 'naira': 'NGN', 'kes': 'KES', 'qar': 'QAR', 'kwd': 'KWD', 'omr': 'OMR', 'bhd': 'BHD', 'ils': 'ILS', '₪': 'ILS', 'shekel': 'ILS',
         'sek': 'SEK', 'nok': 'NOK', 'dkk': 'DKK', 'pln': 'PLN', 'zloty': 'PLN', 'czk': 'CZK', 'huf': 'HUF', 'uah': 'UAH', '₴': 'UAH', 'twd': 'TWD', 'nt$': 'TWD'}
sign = {'USD': '$', 'EUR': '€', 'GBP': '£', 'INR': '₹', 'JPY': '¥', 'IDR': 'Rp', 'KRW': '₩', 'RUB': '₽', 'TRY': '₺', 'VND': '₫', 'PHP': '₱', 'THB': '฿',
        'BRL': 'R$', 'AUD': 'A$', 'CAD': 'C$', 'SGD': 'S$', 'HKD': 'HK$', 'NZD': 'NZ$', 'NGN': '₦', 'ILS': '₪', 'UAH': '₴', 'CNY': '¥', 'MYR': 'RM'}
conv = re.compile(r'^\s*(nt\$|hk\$|nz\$|[rasc]\$|rp\.?|rm|[$€£₹¥₩₽₺₫₱฿₦₪₴])?\s*(-?[\d.,]*\d(?:\s*(?:k|m|mn|bn|b|lakhs?|lac|crores?|cr)\b)?)\s*(.*?)\s+(?:to|in|into|as|=)\s+(.+?)\s*$', re.I)
scale = {'k': 1e3, 'm': 1e6, 'mn': 1e6, 'b': 1e9, 'bn': 1e9, 'lakh': 1e5, 'lakhs': 1e5, 'lac': 1e5, 'cr': 1e7, 'crore': 1e7, 'crores': 1e7}


def number(raw, dots=False):
    raw = raw.strip().lower()
    m = re.fullmatch(r'(-?[\d.,]*\d)\s*([a-z]*)', raw)
    if not m:
        raise ValueError(raw)
    n, suf = m.groups()
    if suf and suf not in scale:
        raise ValueError(raw)
    if re.fullmatch(r'-?\d{1,3}(\.\d{3}){2,}(,\d+)?', n) or re.fullmatch(r'-?\d{1,3}(\.\d{3})+,\d+', n):
        n = n.replace('.', '').replace(',', '.')
    elif dots and re.fullmatch(r'-?\d{1,3}(\.\d{3})+', n):
        n = n.replace('.', '')
    else:
        n = n.replace(',', '')
    return float(n) * scale.get(suf, 1)


class bad(Exception):
    pass


def num(x):
    if isinstance(x, bool) or not isinstance(x, (int, float)):
        raise bad('not a number')
    if isinstance(x, float) and (math.isnan(x) or math.isinf(x)):
        raise bad('not finite')
    if abs(x) > big:
        raise bad('too large')
    return x


def power(a, b):
    if abs(b) > 4096 or (abs(a) > 1 and abs(b) * math.log10(abs(a) + 1) > 300):
        raise bad('too large')
    r = a ** b
    if isinstance(r, complex):
        raise bad('complex')
    return r


def fact(n):
    if n != int(n) or n < 0 or n > 170:
        raise bad('factorial range')
    return math.factorial(int(n))


def walk(n, depth=0):
    if depth > 40:
        raise bad('too deep')
    if isinstance(n, ast.Expression):
        return walk(n.body, depth + 1)
    if isinstance(n, ast.Constant):
        return num(n.value)
    if isinstance(n, ast.UnaryOp) and isinstance(n.op, (ast.UAdd, ast.USub)):
        v = walk(n.operand, depth + 1)
        return -v if isinstance(n.op, ast.USub) else v
    if isinstance(n, ast.BinOp):
        a, b = walk(n.left, depth + 1), walk(n.right, depth + 1)
        if isinstance(n.op, ast.Pow):
            return num(power(a, b))
        f = ops.get(type(n.op))
        if not f:
            raise bad('operator')
        return num(f(a, b))
    if isinstance(n, ast.Name) and n.id.lower() in names:
        return names[n.id.lower()]
    if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and not n.keywords and n.func.id.lower() in funcs and len(n.args) <= 8:
        k = n.func.id.lower()
        a = [walk(x, depth + 1) for x in n.args]
        if k == 'pow':
            if len(a) != 2:
                raise bad('pow takes two values')
            return num(power(*a))
        if k == 'fact':
            if len(a) != 1:
                raise bad('fact takes one value')
            return fact(a[0])
        return num(funcs[k](*a))
    raise bad('unsupported')


def tidy(q):
    t = q.strip().rstrip('=').strip().lower()
    t = t.replace('×', '*').replace('÷', '/').replace('−', '-').replace('–', '-').replace('^', '**').replace('√', 'sqrt')
    t = re.sub(r'\b\d{1,3}(?:\.\d{3}){2,}(?:,\d+)?\b', lambda m: m.group(0).replace('.', '').replace(',', '.'), t)
    t = re.sub(r'(?<=\d),(?=\d{3}\b)', '', t)
    t = re.sub(r'(\d+(?:\.\d+)?)\s*(lakhs?|lac|crores?|cr|bn|mn|k|m|b)\b', lambda m: f'({m.group(1)}*{scale[m.group(2)]:g})', t)
    t = re.sub(r'sqrt\s*(\d+(?:\.\d+)?)', r'sqrt(\1)', t)
    t = re.sub(r'^(.*\d|.*\))\s*([+-])\s*(\d+(?:\.\d+)?)\s*%$', r'(\1)*(1\2\3/100)', t)
    t = re.sub(r'(\d+(?:\.\d+)?)\s*%\s*of\s+', r'(\1/100)*', t)
    t = re.sub(r'(\d+(?:\.\d+)?)\s*%(?!\s*[\d(a-z])', r'(\1/100)', t)
    t = re.sub(r'(\d+)\s*!', r'fact(\1)', t)
    t = re.sub(r'(?<=\d)\s*x\s*(?=\d)', '*', t)
    t = re.sub(r'(\d|\))\s*\(', r'\1*(', t)
    t = re.sub(r'\b(' + '|'.join(funcs) + r')\*\(', r'\1(', t)
    return t


def show(v, places=6):
    if isinstance(v, float) and v == int(v) and abs(v) < 1e15:
        v = int(v)
    if isinstance(v, int):
        return f'{v:,}' if abs(v) < 1e21 else f'{v:.6e}'
    if v != 0 and (abs(v) >= 1e15 or abs(v) < 1e-6):
        return f'{v:.6g}'
    s = f'{v:,.{places}f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def math_(q):
    if len(q) > 120 or not re.search(r'\d', q) or not looks.search(q):
        return None
    t = tidy(q)
    if re.fullmatch(r'[-+]?[\d.,\s]+', t):
        return None
    try:
        v = walk(ast.parse(t, mode='eval'))
    except (bad, SyntaxError, ValueError, ZeroDivisionError, OverflowError, TypeError, MemoryError, RecursionError):
        return None
    return dict(kind='calc', icon='calc', text=show(v), copy=show(v).replace(',', ''), sub=' '.join(q.split()) + ' =', src='')


def unit(k):
    k = k.strip().lower().rstrip('.')
    k = alias.get(k, k)
    for g in groups:
        if k in g:
            return g, k
    return None, k


def heat(v, a, b):
    c = v if a == 'c' else (v - 32) * 5 / 9 if a == 'f' else v - 273.15
    return c if b == 'c' else c * 9 / 5 + 32 if b == 'f' else c + 273.15


class rates:
    def __init__(s, st=None, wake=None):
        s.st, s.wake = st, wake
        sv = st.get('rates', {}) if st else {}
        s.at = float(sv.get('at', 0) or 0)
        s.map = sv.get('map', {}) if isinstance(sv.get('map'), dict) else {}
        s.busy = False
        s.err = ''

    def fresh(s):
        return bool(s.map) and time.time() - s.at < ratesage

    def need(s):
        if s.fresh() or s.busy:
            return
        s.busy = True
        threading.Thread(target=s.pull, name='rates', daemon=True).start()

    def pull(s):
        try:
            rq = urllib.request.Request(ratesurl, headers={'User-Agent': 'DeskHalo'})
            with urllib.request.urlopen(rq, timeout=10) as r:
                js = json.loads(r.read(400000).decode('utf-8'))
            m = js.get('rates') if isinstance(js, dict) else None
            if not isinstance(m, dict) or 'USD' not in m:
                raise ValueError('unexpected response')
            s.map = {str(k).upper(): float(v) for k, v in m.items() if isinstance(v, (int, float)) and v > 0}
            s.at, s.err = time.time(), ''
            if s.st:
                s.st.put('rates', dict(at=s.at, map=s.map))
            log.info('exchange rates updated: %s currencies', len(s.map))
        except Exception as e:
            s.err = 'Exchange rates are unavailable right now'
            log.info('exchange rates failed: %s', e)
        finally:
            s.busy = False
            if s.wake:
                s.wake()


def coin(k, book):
    k = k.strip().lower().rstrip('.')
    if k in money:
        return money[k]
    return k.upper() if len(k) == 3 and k.isalpha() and (not book.map or k.upper() in book.map) else None


def convert(q, book):
    m = conv.match(q)
    if not m:
        return None
    lead, raw, a, b = m.groups()
    lead = (lead or '').lower().rstrip('.')
    if not a.strip() and not lead:
        sm = re.fullmatch(r'(.*?\d)\s*([a-z]+)', raw.strip(), re.I)
        if sm:
            raw, a = sm.group(1), sm.group(2)
    a = a.strip() or lead
    try:
        v = number(raw, money.get(a.lower().rstrip('.'), '') in ('IDR', 'VND', 'CLP', 'COP', 'KRW', 'HUF', 'PYG', 'IRR'))
    except ValueError:
        return None
    if lead and m.group(3).strip():
        return None
    al, bl = a.lower().rstrip('.'), b.lower().rstrip('.')
    if al in temps and bl in temps:
        r = heat(v, temps[al], temps[bl])
        lab = {'c': '°C', 'f': '°F', 'k': 'K'}
        return dict(kind='unit', icon='swap', text=f'{show(round(r, 2))} {lab[temps[bl]]}', copy=show(round(r, 2)).replace(',', ''), sub=f'{show(v)} {lab[temps[al]]} =')
    ga, ka = unit(a)
    gb, kb = unit(b)
    if ga is not None and ga is gb:
        r = v * ga[ka] / gb[kb]
        up = lambda k: k.upper() if gb is data and k != 'bit' else k
        r = float(f'{r:.7g}')
        return dict(kind='unit', icon='swap', text=f'{show(r)} {up(kb)}', copy=show(r).replace(',', ''), sub=f'{show(v)} {up(ka)} =')
    ca, cb = coin(a, book), coin(b, book)
    if ca and cb and (al in money or bl in money or (ca in book.map and cb in book.map) or not book.map):
        if not book.fresh():
            book.need()
        if not book.map:
            return dict(kind='wait', icon='swap', text='Getting exchange rates…' if not book.err else book.err, copy='', sub=f'{show(v)} {ca} to {cb}')
        if ca not in book.map or cb not in book.map:
            return None
        r = v / book.map[ca] * book.map[cb]
        places = 2 if abs(r) >= 1 else 4
        when = day_('%d %b', time.localtime(book.at))
        if cb in ('IDR', 'VND', 'CLP', 'COP', 'PYG', 'IRR'):
            fx = show(round(r) if abs(r) >= 100 else r, places).replace(',', '\0').replace('.', ',').replace('\0', '.')
            return dict(kind='money', icon='swap', text=f'{sign.get(cb, "")}{fx} {cb}', copy=show(r, places).replace(',', ''), sub=f'{sign.get(ca, "")}{show(v)} {ca} =',
                        src=f'ExchangeRate-API · rate from {when}', rate=f'1 {ca} = {sign.get(cb, "")}{show(book.map[cb] / book.map[ca], 4)} {cb}')
        return dict(kind='money', icon='swap', text=f'{sign.get(cb, "")}{show(r, places)} {cb}', copy=show(r, places).replace(',', ''), sub=f'{sign.get(ca, "")}{show(v)} {ca} =',
                    src=f'ExchangeRate-API · rate from {when}', rate=f'1 {ca} = {sign.get(cb, "")}{show(book.map[cb] / book.map[ca], 4)} {cb}')
    return None


def solve(q, book):
    q = q.strip().rstrip('=').strip()
    if not q or len(q) > 160:
        return None
    return convert(q, book) or math_(q)
