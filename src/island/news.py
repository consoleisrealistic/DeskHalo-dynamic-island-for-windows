"""Headlines and trending searches from public RSS feeds. Read only while the News tab is open."""
import re
import html
import time
import logging
import threading
import email.utils
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PySide6.QtCore import QObject, Property, Signal, Slot, QLocale, QUrl
from PySide6.QtGui import QDesktopServices

log = logging.getLogger('island.news')
agent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) DeskHalo (+https://deskhalo.online)'
sky, cbs, fb = 'https://feeds.skynews.com/feeds/rss/', 'https://www.cbsnews.com/latest/rss/', 'https://feeds.feedburner.com/'
# kind: feeds for everyone, feeds added in India
feeds = {
    'top': ([('Sky News', sky + 'home.xml'), ('CBS News', cbs + 'main')], [('NDTV', fb + 'ndtvnews-top-stories')]),
    'world': ([('Sky News', sky + 'world.xml'), ('Al Jazeera', 'https://www.aljazeera.com/xml/rss/all.xml'), ('CBS News', cbs + 'world')], [('NDTV', fb + 'ndtvnews-world-news')]),
    'tech': ([('Sky News', sky + 'technology.xml'), ('CBS News', cbs + 'technology')], [('Gadgets 360', fb + 'gadgets360-latest')]),
    'money': ([('Sky News', sky + 'business.xml'), ('CBS News', cbs + 'moneywatch')], [('NDTV Profit', fb + 'ndtvprofit-latest')]),
    'sport': ([('Sky Sports', 'https://www.skysports.com/rss/12040')], [('NDTV Sports', fb + 'ndtvsports-latest')]),
    'fun': ([('Sky News', sky + 'entertainment.xml'), ('CBS News', cbs + 'entertainment')], [('NDTV Movies', fb + 'ndtvmovies-latest')]),
}
fresh = 600


def fetch(u, t=12):
    with urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': agent}), timeout=t) as r:
        return r.read(3_000_000).decode('utf-8', 'replace')


def plain(x):
    x = re.sub(r'<!\[CDATA\[(.*?)\]\]>', r'\1', x or '', flags=re.S)
    x = html.unescape(re.sub(r'<[^>]+>', ' ', html.unescape(x)))
    return re.sub(r'\s+', ' ', x).strip()


def tag(x, n):
    m = re.search(rf'<{n}(?:\s[^>]*)?>(.*?)</{n}>', x, re.S)
    return plain(m.group(1)) if m else ''


def web(u):
    u = html.unescape(str(u or '')).strip()
    return u if re.match(r'https?://[^\s"\'<>]+$', u) else ''


def when(x):
    try:
        return email.utils.parsedate_to_datetime(x).timestamp()
    except Exception:
        return 0.0


def picture(x):
    for p in (r'<media:thumbnail[^>]*?\burl="([^"]+)"', r'<media:content[^>]*?\burl="([^"]+)"', r'<enclosure[^>]*?\burl="([^"]+\.(?:jpe?g|png|webp)[^"]*)"', r'<image>\s*(?:<url>)?\s*(https?://[^<\s]+)', r'<img[^>]*?\bsrc="([^"]+)"'):
        m = re.search(p, x if 'img' not in p else html.unescape(x), re.I)
        if m:
            return web(m.group(1)).replace('http://', 'https://')
    return ''


def items(x):
    return re.findall(r'<item\b[^>]*>(.*?)</item>', x, re.S)


def stories(x, src, now=None):
    out = []
    for i in items(x):
        t, u = tag(i, 'title'), web(tag(i, 'link'))
        if t and u:
            out.append(dict(t=t[:240], d=tag(i, 'description')[:260], u=u, im=picture(i), src=src, at=min(when(tag(i, 'pubDate')), now or time.time()), n=''))
    return out


def trends(x):
    out = []
    for i in items(x):
        head, _, rest = i.partition('<ht:news_item>')
        t = tag(head, 'title')
        first = rest.partition('</ht:news_item>')[0]
        u = web(tag(first, 'ht:news_item_url'))
        if t:
            out.append(dict(t=t[:120], d=tag(first, 'ht:news_item_title')[:260], u=u or 'https://www.google.com/search?q=' + urllib.request.quote(t), im=web(tag(first, 'ht:news_item_picture')) or web(tag(head, 'ht:picture')),
                            src=tag(first, 'ht:news_item_source') or tag(head, 'ht:picture_source'), at=when(tag(head, 'pubDate')), n=tag(head, 'ht:approx_traffic')))
    return out


def blend(lists):
    """Newest first and no story twice, but never the same paper more than twice running when another has something."""
    seen, pool = set(), []
    for x in sorted((x for l in lists for x in l), key=lambda x: -x['at']):
        k = re.sub(r'\W+', '', x['t'].lower())[:60]
        if k not in seen:
            seen.add(k)
            pool.append(x)
    out = []
    while pool and len(out) < 30:
        i = 0
        if len(out) > 1 and out[-1]['src'] == out[-2]['src'] == pool[0]['src']:
            i = next((k for k, x in enumerate(pool[:12]) if x['src'] != out[-1]['src']), 0)
        out.append(pool.pop(i))
    return out


class news(QObject):
    chg = Signal()
    later = Signal(object)

    def __init__(s, cfg, demo=False):
        super().__init__()
        s.cfg, s.demo = cfg, demo
        s.later.connect(lambda f: f())
        s.got, s.busy_, s._kind, s._err = {}, set(), 'trend', ''

    @Property(str, notify=chg)
    def kind(s):
        return s._kind

    @Property('QVariantList', notify=chg)
    def rows(s):
        return s.got.get(s.key(s._kind), (0, []))[1]

    @Property(float, notify=chg)
    def at(s):
        return s.got.get(s.key(s._kind), (0, []))[0]

    @Property(bool, notify=chg)
    def busy(s):
        return s.key(s._kind) in s.busy_

    @Property(str, notify=chg)
    def err(s):
        return '' if s.busy or s.rows else s._err

    @Property(str, notify=chg)
    def country(s):
        return s.place()

    def place(s):
        c = str(s.cfg.value('newscc') or '').upper()
        return c if re.fullmatch('[A-Z]{2}', c) else QLocale.territoryToCode(QLocale.system().territory()).upper() or 'US'

    def key(s, k):
        return k + ':' + s.place()

    @Slot(str)
    def show(s, k):
        if k == 'trend' or k in feeds:
            s._kind = k
            s.chg.emit()
            s.pull(False)

    @Slot()
    def again(s):
        s.pull(True)

    def pull(s, force):
        k, cc = s._kind, s.place()
        q = s.key(k)
        if s.demo or q in s.busy_ or time.time() - s.got.get(q, (0, []))[0] < (20 if force else fresh):
            return
        s.busy_.add(q)
        s.chg.emit()
        threading.Thread(target=s.work, args=(k, cc, q), name='news', daemon=True).start()

    def work(s, k, cc, q):
        rows, err = [], ''
        try:
            if k == 'trend':
                for c in dict.fromkeys((cc, 'US')):
                    try:
                        rows = trends(fetch('https://trends.google.com/trending/rss?geo=' + c))
                    except Exception as e:
                        log.info('trends %s: %s', c, e)
                    if rows:
                        break
            else:
                every, india = feeds[k]
                src = (india + every if k in ('world', 'tech', 'money') else india or every) if cc == 'IN' else every

                def one(f):
                    try:
                        return stories(fetch(f[1]), f[0])
                    except Exception as e:
                        log.info('%s: %s', f[1], e)
                        return []
                with ThreadPoolExecutor(4) as p:
                    rows = blend(p.map(one, src))
                if not rows and cc == 'IN':
                    with ThreadPoolExecutor(4) as p:
                        rows = blend(p.map(one, every))
            err = '' if rows else 'Could not load the news'
        except Exception as e:
            log.warning('news %s: %s', k, e)
            err = 'Could not load the news'
        s.later.emit(lambda: s.done(q, rows, err))

    def done(s, q, rows, err):
        s.busy_.discard(q)
        if rows:
            s.got[q] = (time.time(), rows)
        s._err = err
        s.chg.emit()

    @Slot(str)
    def open(s, u):
        if web(u):
            QDesktopServices.openUrl(QUrl(web(u)))
