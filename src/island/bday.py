"""Birthdays: a reminder in time and a wish ready to send. Kept on this PC."""
import re
import time
import calendar
import datetime
import logging
import threading
import urllib.parse

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QUrl
from PySide6.QtGui import QDesktopServices

from . import win
from .base import prop
from .lang import tr

log = logging.getLogger('island.bday')
cols = ('#ff7a59', '#bf5af2', '#40c8e0', '#ff375f', '#30d158', '#ffd60a', '#5e7bff')
wishes = {
    'en': {'warm': ('Happy birthday, {n}! 🎂 Hope this year brings you everything you have been working for.', 'Happy birthday, {n}! Wishing you good health, good people and a lot of laughs this year. 🎉', 'Many happy returns of the day, {n}! So glad you are in my life. ❤️'),
           'fun': ('Happy birthday, {n}! One year older, exactly zero years wiser. 😄 When is the cake?', 'Happy birthday, {n}! You are not old, you are a limited edition. 🎂', 'HBD {n}! Eat the cake first, count the candles later. 🎉'),
           'short': ('Happy birthday, {n}! 🎂', 'HBD {n}! Have a great one 🎉', 'Happy birthday {n}! ❤️')},
    'hinglish': {'warm': ('Happy birthday {n}! 🎂 Is saal tumhe wo sab mile jo tum chahte ho.', 'Janamdin mubarak ho {n}! Hamesha khush raho, healthy raho. 🎉', 'Happy birthday {n}! Tere jaise log kam milte hain, thanks for everything. ❤️'),
                 'fun': ('Happy birthday {n}! Umar badh gayi, akal wahi ki wahi. 😄 Party kab de raha hai?', 'HBD {n}! Aaj ka din tera, bill bhi tera. 🎂', 'Happy birthday {n}! Umar badh rahi hai, par style abhi bhi on hai. 😎'),
                 'short': ('Happy birthday {n}! 🎂', 'HBD {n}! Party due hai 🎉', 'Janamdin mubarak {n}! ❤️')},
    'hi': {'warm': ('जन्मदिन की बहुत-बहुत शुभकामनाएँ, {n}! 🎂 यह साल आपके लिए खुशियाँ और सफलता लेकर आए।', 'जन्मदिन मुबारक हो, {n}! आप हमेशा स्वस्थ और खुश रहें। 🎉', 'जन्मदिन की ढेरों बधाई, {n}! आपका साथ बहुत कीमती है। ❤️'),
           'fun': ('जन्मदिन मुबारक, {n}! उम्र तो बस एक नंबर है, केक असली चीज़ है। 😄', 'जन्मदिन मुबारक, {n}! आज केक की कोई गिनती नहीं होगी। 🎂', 'जन्मदिन मुबारक, {n}! मोमबत्तियाँ संभाल कर बुझाना। 🎉'),
           'short': ('जन्मदिन मुबारक, {n}! 🎂', 'जन्मदिन की बधाई, {n}! 🎉', 'शुभ जन्मदिन, {n}! ❤️')},
}


def on(y, m, d):
    """The day it is kept in a year. 29 February moves to the 28th in other years."""
    return datetime.date(y, m, min(d, calendar.monthrange(y, m)[1]))


def coming(x, today):
    """Next birthday: (date, days left, the age then or 0)."""
    dt = on(today.year, x['m'], x['d'])
    if dt < today:
        dt = on(today.year + 1, x['m'], x['d'])
    return dt, (dt - today).days, dt.year - x['y'] if x.get('y') else 0


class bday(QObject):
    chg = Signal()
    later = Signal(object)

    rows = prop('QVariantList', 'rows', chg)
    busy = prop(bool, 'busy', chg)
    ai = prop(str, 'ai', chg)
    pick = prop(str, 'pick', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s.xs = [x for x in h.st.get('bdays', []) if isinstance(x, dict) and x.get('id') and x.get('n') and isinstance(x.get('m'), int) and isinstance(x.get('d'), int) and 1 <= x['m'] <= 12 and 1 <= x['d'] <= 31]
        s._rows, s._busy, s._ai, s._pick = [], False, '', ''
        s.told = h.st.get('bdaytold', {})
        s.later.connect(lambda f: f())
        s.tm = QTimer(s, interval=60000, timeout=s.tick)
        h.cfg.valueChanged.connect(lambda k, v: s.tick() if k in ('tbday', 'bdayat', 'bdaybefore') else None)
        s.fill()

    def start(s):
        s.tm.start()
        QTimer.singleShot(6000, s.tick)

    def save(s):
        s.h.st.put('bdays', s.xs)
        s.fill()

    def fill(s, today=None):
        s.day = today or datetime.date.today()
        out = []
        for x in s.xs:
            dt, left, age = coming(x, s.day)
            out.append(dict(id=x['id'], n=x['n'], d=x['d'], m=x['m'], y=x.get('y', 0), rel=x.get('rel', ''), tel=x.get('tel', ''), note=x.get('note', ''), col=x.get('col') or cols[0], left=left, age=age, at=time.mktime(dt.timetuple())))
        s._rows = sorted(out, key=lambda r: (r['left'], r['n'].lower()))
        s.chg.emit()

    def tick(s, now=None):
        now = now or datetime.datetime.now()
        if s.day != now.date():
            s.fill(now.date())
        if not s.h.cfg.value('tbday') or now.hour < int(s.h.cfg.value('bdayat') if s.h.cfg.value('bdayat') is not None else 9):
            return
        early, day, hit = int(s.h.cfg.value('bdaybefore') or 0), now.date().isoformat(), False
        for r in s._rows:
            if r['left'] and r['left'] != early:
                continue
            k = f"{r['id']}:{r['left']}"
            if s.told.get(k) == day:
                continue
            # Several on one day come one after another.
            s.told[k], hit = day, True
            old = f" · {r['age']}" if r['age'] else ''
            if r['left'] == 0:
                if s.h.cfg.value('tsound'):
                    win.beep(s.h.wav)
                s.h.say('rem', 'cake', tr('{n} has a birthday today').replace('{n}', r['n']), (r['rel'] or tr('Send a wish')) + old, -1.0, r['col'], f'{tr("Birthday")}\x1fSend a wish=wish:{r["id"]}')
            else:
                s.h.say('rem', 'cake', (tr("{n}'s birthday is tomorrow") if r['left'] == 1 else tr("{n}'s birthday is in {d} days").replace('{d}', str(r['left']))).replace('{n}', r['n']), (r['rel'] or tr('Time to find a gift')) + old, -1.0, r['col'], '')
            break
        if hit:
            s.told = {k: v for k, v in s.told.items() if v >= (now.date() - datetime.timedelta(days=3)).isoformat()}
            s.h.st.put('bdaytold', s.told)
            QTimer.singleShot(12000, s.tick)

    @Slot(str)
    def choose(s, i):
        """The person whose wish is on the page."""
        s._pick, s._ai = i, ''
        s.chg.emit()

    def at(s, i):
        return next((x for x in s.xs if x['id'] == i), None)

    @Slot('QVariantMap', result=str)
    def put(s, m):
        """Adds or changes one. Says what is wrong, or nothing."""
        n = str(m.get('n', '')).strip()[:60]
        try:
            d, mo, y = int(m.get('d') or 0), int(m.get('m') or 0), int(m.get('y') or 0)
        except (TypeError, ValueError):
            return tr('Check the date')
        if not n:
            return tr('Write a name')
        this = datetime.date.today()
        if y and not 1900 <= y <= this.year:
            return tr('Check the year')
        try:
            if datetime.date(y or 2000, mo, d) > this:
                return tr('Check the year')
        except ValueError:
            return tr('Check the date')
        tel = re.sub(r'[^\d+]', '', str(m.get('tel', '')))[:20]
        x = s.at(str(m.get('id', '')))
        new = dict(n=n, d=d, m=mo, y=y, rel=str(m.get('rel', '')).strip()[:30], tel=tel, note=str(m.get('note', '')).strip()[:200])
        if x:
            x.update(new)
        else:
            s.xs.append(dict(new, id=str(int(time.time() * 1000)), col=cols[sum(n.encode()) % len(cols)]))
        s.save()
        return ''

    @Slot(str)
    def rm(s, i):
        s.xs = [x for x in s.xs if x['id'] != i]
        s.save()

    @Slot(int, int, result='QVariantMap')
    def month(s, y, m):
        """Birthdays in a month, by day."""
        out = {}
        for x in s.xs:
            if x['m'] == m:
                out.setdefault(str(on(y, m, x['d']).day), []).append(x['n'])
        return out

    # Wishes

    @Slot(str, str, str, int, result=str)
    def wish(s, i, lang, tone, k):
        x = s.at(i)
        w = wishes.get(lang, wishes['en']).get(tone, wishes['en']['warm'])
        return w[k % len(w)].replace('{n}', x['n'].split()[0]) if x else ''

    @Slot(str, str, str)
    def write(s, i, lang, tone):
        """A new wish from Gemini, with the key set in Ask AI."""
        x = s.at(i)
        gm = s.h.ask.gem() if x else None
        if not x or s._busy:
            return
        if gm is None:
            s._ai = ''
            s.h.act('prefs:ask')
            return
        s._busy, s._ai = True, ''
        s.chg.emit()
        _, _, age = coming(x, datetime.date.today())
        ask = (f"Write one birthday message to {x['n'].split()[0]}" + (f", who is my {x['rel']}" if x.get('rel') else '') + (f", turning {age}" if age else '') + (f". About them: {x['note']}" if x.get('note') else '')
               + f". Tone: {dict(warm='warm and sincere', fun='funny, friendly teasing', short='very short')[tone if tone in ('warm', 'fun', 'short') else 'warm']}. Language: {dict(en='English', hi='Hindi in Devanagari', hinglish='Hinglish, Hindi in Latin letters')[lang if lang in wishes else 'en']}. At most 45 words, at most two emoji. Reply with the message only.")

        def go():
            try:
                t = gm.once({'contents': [{'role': 'user', 'parts': [{'text': ask}]}]}).strip().strip('"')
            except Exception as e:
                log.info('wish: %s', e)
                t = ''
            s.later.emit(lambda: (setattr(s, '_busy', False), setattr(s, '_ai', t), s.chg.emit()))
        threading.Thread(target=go, name='wish', daemon=True).start()

    @Slot(str, str)
    def send(s, i, text):
        """Opens WhatsApp with the wish typed in. The person presses send."""
        x = s.at(i)
        tel = re.sub(r'\D', '', x.get('tel', '')) if x else ''
        if len(tel) == 10 and x['tel'][:1] != '+' and str(s.h.holcountry()) == 'IN':
            tel = '91' + tel
        QDesktopServices.openUrl(QUrl(f'https://wa.me/{tel}?text=' + urllib.parse.quote(text)))
