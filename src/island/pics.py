"""Small logos for teams, companies, coins and currencies: downloaded once, kept on this PC."""
import os
import time
import hashlib
import logging
import threading
import urllib.request

from PySide6.QtCore import QUrl
from PySide6.QtGui import QImage

log = logging.getLogger('island.pics')
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assets', 'coins')
agent = {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'}
light, dark = '#f2f2f4', '#1e1e21'


def tile(f):
    """The colour a logo should sit on. A picture with its own background keeps it; a dark logo gets a light tile."""
    im = QImage(f)
    if im.isNull():
        return ''
    im = im.convertToFormat(QImage.Format_ARGB32)
    w, h = im.width(), im.height()
    at = [im.pixelColor(x, y) for x, y in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2))] if w > 3 and h > 3 else []
    if at and all(c.alpha() > 250 for c in at) and max(c.lightness() for c in at) - min(c.lightness() for c in at) < 12:
        return at[0].name()
    k = n = 0
    for y in range(0, h, max(1, h // 24)):
        for x in range(0, w, max(1, w // 24)):
            c = im.pixelColor(x, y)
            if c.alpha() > 128:
                n += 1
                k += .299 * c.red() + .587 * c.green() + .114 * c.blue()
    return light if n and k / n < 92 else dark


def tidy(d, most=60 << 20, days=90):
    """Deletes pictures not used for a long time, and the oldest ones when the folder is too big."""
    try:
        with os.scandir(d) as it:
            fs = sorted(((max(x.stat().st_atime, x.stat().st_mtime), x.stat().st_size, x.path) for x in it if x.is_file()), reverse=True)
    except OSError:
        return
    n = 0
    for t, size, p in fs:
        n += size
        if n > most or time.time() - t > days * 86400:
            try:
                os.remove(p)
            except OSError:
                pass


class pics:
    def __init__(s, d):
        s.d = os.path.join(d, 'logos')
        s.bad, s.bg = set(), {}
        s.lock = threading.Lock()
        threading.Thread(target=tidy, args=(s.d,), name='pictidy', daemon=True).start()

    def path(s, u):
        return os.path.join(s.d, hashlib.sha1(u.encode()).hexdigest()[:16] + '.png')

    def show(s, f):
        if f not in s.bg:
            s.bg[f] = tile(f)
        return QUrl.fromLocalFile(f).toString(), s.bg[f]

    def have(s, us):
        """The first of these addresses that is already on disk, as (file address, tile colour)."""
        for u in us:
            f = s.path(u)
            if u and os.path.exists(f):
                r = s.show(f)
                if r[1]:
                    return r
        return '', ''

    def want(s, us):
        """Like have, but downloads when needed. Slow: call it from a thread."""
        got = s.have(us)
        for u in () if got[0] else us:
            if not u or u in s.bad:
                continue
            f = s.path(u)
            try:
                with urllib.request.urlopen(urllib.request.Request(u, headers=agent), timeout=9) as r:
                    b = r.read(2_000_000)
                im = QImage.fromData(b)
                if len(b) < 90 or im.isNull() or im.width() < 12:
                    raise ValueError('not a picture')
                with s.lock:
                    os.makedirs(s.d, exist_ok=True)
                    with open(f + '.tmp', 'wb') as o:
                        o.write(b)
                    os.replace(f + '.tmp', f)
                s.bg.pop(f, None)
                return s.show(f)
            except Exception as e:
                log.debug('%s: %s', u, e)
                # Away from the internet nothing loads; only a clear "no such picture" is worth remembering.
                if getattr(e, 'code', 0) in (403, 404, 410) or isinstance(e, ValueError):
                    s.bad.add(u)
        return got


def team(sport, i, u=''):
    """Addresses for a team's logo: the one ESPN names, then the usual place for its number."""
    out = []
    for p in (str(u or ''), f'https://a.espncdn.com/i/teamlogos/{sport}/500/{i}.png' if str(i or '').isdigit() else ''):
        if p.startswith('https://a.espncdn.com/i/') and p.endswith('.png'):
            p = 'https://a.espncdn.com/combiner/i?img=' + p[len('https://a.espncdn.com'):] + '&h=96&w=96'
        if p.startswith('https://') and p not in out:
            out.append(p)
    return out


flags = {'^NSEI': 'in', '^BSESN': 'in', '^NSEBANK': 'in', '^IXIC': 'us', '^GSPC': 'us', '^DJI': 'us', '^RUT': 'us', '^FTSE': 'gb', '^GDAXI': 'de', '^FCHI': 'fr', '^N225': 'jp', '^HSI': 'hk', '^KS11': 'kr',
         '^AXJO': 'au', '^GSPTSE': 'ca', '^BVSP': 'br', '^STOXX50E': 'eu', '000001.SS': 'cn'}
money = {'USD': 'us', 'INR': 'in', 'EUR': 'eu', 'GBP': 'gb', 'JPY': 'jp', 'AUD': 'au', 'CAD': 'ca', 'CHF': 'ch', 'CNY': 'cn', 'SGD': 'sg', 'AED': 'ae', 'NZD': 'nz', 'KRW': 'kr', 'BRL': 'br', 'ZAR': 'za', 'RUB': 'ru',
         'HKD': 'hk', 'SEK': 'se', 'NOK': 'no', 'DKK': 'dk', 'MXN': 'mx', 'TRY': 'tr', 'THB': 'th', 'IDR': 'id', 'PKR': 'pk', 'BDT': 'bd', 'LKR': 'lk', 'NPR': 'np', 'SAR': 'sa', 'PHP': 'ph', 'MYR': 'my'}
stuff = {'GC=F': ('Au', '#d9a520'), 'SI=F': ('Ag', '#a9b0b8'), 'CL=F': ('Oil', '#8a5a2b'), 'BZ=F': ('Oil', '#8a5a2b'), 'NG=F': ('Gas', '#3b82c4'), 'HG=F': ('Cu', '#c0703a'), 'PL=F': ('Pt', '#9aa7b4')}


def ticker(y, kind=''):
    """What stands for a market symbol: (bundled file, addresses to try, how to draw it, letters, colour)."""
    y = str(y or '').upper()
    if y in stuff:
        return '', [], '', *stuff[y]
    m = '' if y.endswith('=X') or y.startswith('^') else y.partition('-')
    if m and m[2] and (kind == 'CRYPTOCURRENCY' or m[2] in ('USD', 'INR', 'EUR', 'USDT', 'GBP')):
        c = ''.join(x for x in m[0].lower() if x.isalnum())
        f = os.path.join(here, c + '.png')
        # Yahoo adds a number to newer coins that share a name with an older one, like PEPE24478.
        short = c.rstrip('0123456789') or c
        return f if os.path.exists(f) else '', [f'https://assets.coincap.io/assets/icons/{x}@2x.png' for x in dict.fromkeys((c, short))], 'full', '', ''
    if y in flags or y.endswith('=X'):
        cc = flags.get(y)
        if not cc:
            p = y[:-2]
            cc = money.get(p[:3] if len(p) == 6 else 'USD')
        return '', [f'https://flagcdn.com/w160/{cc}.png'] if cc else [], 'crop', '', ''
    if y.startswith('^'):
        return '', [], '', '', ''
    return '', [f'https://financialmodelingprep.com/image-stock/{urllib.request.quote(y)}.png'], '', '', ''
