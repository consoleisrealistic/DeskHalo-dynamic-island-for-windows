import os
import re
import html
import json
import base64
import time
import logging
import threading
import urllib.error
import urllib.request

from PySide6.QtCore import QObject, Signal, Slot, Property, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QDesktopServices

from .base import prop
from . import calc

log = logging.getLogger('island.ask')
api = 'https://generativelanguage.googleapis.com/v1beta'
model = 'gemini-flash-latest'
skip = ('tts', 'image', 'embedding', 'live', 'audio', 'robotics', 'computer-use', 'transcribe', 'deep-research', 'veo', 'imagen', 'lyria', 'aqa', 'learnlm', 'omni', 'banana', 'gemma', 'translate', 'vision')
keyname = 'ai.gemini'
maxin = 5000

langs = [
    ('af', 'Afrikaans', 'Afrikaans'), ('sq', 'Albanian', 'Shqip'), ('am', 'Amharic', 'አማርኛ'), ('ar', 'Arabic', 'العربية'), ('hy', 'Armenian', 'Հայերեն'),
    ('as', 'Assamese', 'অসমীয়া'), ('ay', 'Aymara', 'Aymar aru'), ('az', 'Azerbaijani', 'Azərbaycan'), ('bm', 'Bambara', 'Bamanankan'), ('eu', 'Basque', 'Euskara'),
    ('be', 'Belarusian', 'Беларуская'), ('bn', 'Bengali', 'বাংলা'), ('bho', 'Bhojpuri', 'भोजपुरी'), ('bs', 'Bosnian', 'Bosanski'), ('bg', 'Bulgarian', 'Български'),
    ('my', 'Burmese', 'မြန်မာ'), ('ca', 'Catalan', 'Català'), ('ceb', 'Cebuano', 'Cebuano'), ('ny', 'Chichewa', 'Chichewa'), ('zh-CN', 'Chinese (Simplified)', '简体中文'),
    ('zh-TW', 'Chinese (Traditional)', '繁體中文'), ('yue', 'Cantonese', '粵語'), ('co', 'Corsican', 'Corsu'), ('hr', 'Croatian', 'Hrvatski'), ('cs', 'Czech', 'Čeština'),
    ('da', 'Danish', 'Dansk'), ('dv', 'Dhivehi', 'ދިވެހި'), ('doi', 'Dogri', 'डोगरी'), ('nl', 'Dutch', 'Nederlands'), ('dz', 'Dzongkha', 'རྫོང་ཁ'),
    ('en', 'English', 'English'), ('eo', 'Esperanto', 'Esperanto'), ('et', 'Estonian', 'Eesti'), ('ee', 'Ewe', 'Eʋegbe'), ('fil', 'Filipino', 'Filipino'),
    ('fi', 'Finnish', 'Suomi'), ('fr', 'French', 'Français'), ('fy', 'Frisian', 'Frysk'), ('gl', 'Galician', 'Galego'), ('ka', 'Georgian', 'ქართული'),
    ('de', 'German', 'Deutsch'), ('el', 'Greek', 'Ελληνικά'), ('gn', 'Guarani', 'Avañeẽ'), ('gu', 'Gujarati', 'ગુજરાતી'), ('ht', 'Haitian Creole', 'Kreyòl ayisyen'),
    ('ha', 'Hausa', 'Hausa'), ('haw', 'Hawaiian', 'ʻŌlelo Hawaiʻi'), ('he', 'Hebrew', 'עברית'), ('hi', 'Hindi', 'हिन्दी'), ('hmn', 'Hmong', 'Hmoob'),
    ('hu', 'Hungarian', 'Magyar'), ('is', 'Icelandic', 'Íslenska'), ('ig', 'Igbo', 'Igbo'), ('ilo', 'Ilocano', 'Ilokano'), ('id', 'Indonesian', 'Bahasa Indonesia'),
    ('ga', 'Irish', 'Gaeilge'), ('it', 'Italian', 'Italiano'), ('ja', 'Japanese', '日本語'), ('jv', 'Javanese', 'Basa Jawa'), ('kn', 'Kannada', 'ಕನ್ನಡ'),
    ('kk', 'Kazakh', 'Қазақ'), ('km', 'Khmer', 'ខ្មែរ'), ('rw', 'Kinyarwanda', 'Kinyarwanda'), ('gom', 'Konkani', 'कोंकणी'), ('ko', 'Korean', '한국어'),
    ('kri', 'Krio', 'Krio'), ('ku', 'Kurdish (Kurmanji)', 'Kurdî'), ('ckb', 'Kurdish (Sorani)', 'کوردی'), ('ky', 'Kyrgyz', 'Кыргызча'), ('lo', 'Lao', 'ລາວ'),
    ('la', 'Latin', 'Latina'), ('lv', 'Latvian', 'Latviešu'), ('ln', 'Lingala', 'Lingála'), ('lt', 'Lithuanian', 'Lietuvių'), ('lg', 'Luganda', 'Luganda'),
    ('lb', 'Luxembourgish', 'Lëtzebuergesch'), ('mk', 'Macedonian', 'Македонски'), ('mai', 'Maithili', 'मैथिली'), ('mg', 'Malagasy', 'Malagasy'), ('ms', 'Malay', 'Bahasa Melayu'),
    ('ml', 'Malayalam', 'മലയാളം'), ('mt', 'Maltese', 'Malti'), ('mi', 'Maori', 'Māori'), ('mr', 'Marathi', 'मराठी'), ('mni', 'Meiteilon (Manipuri)', 'ꯃꯩꯇꯩꯂꯣꯟ'),
    ('lus', 'Mizo', 'Mizo ṭawng'), ('mn', 'Mongolian', 'Монгол'), ('ne', 'Nepali', 'नेपाली'), ('no', 'Norwegian', 'Norsk'), ('or', 'Odia', 'ଓଡ଼ିଆ'),
    ('om', 'Oromo', 'Afaan Oromoo'), ('ps', 'Pashto', 'پښتو'), ('fa', 'Persian', 'فارسی'), ('pl', 'Polish', 'Polski'), ('pt-BR', 'Portuguese (Brazil)', 'Português (Brasil)'),
    ('pt-PT', 'Portuguese (Portugal)', 'Português (Portugal)'), ('pa', 'Punjabi', 'ਪੰਜਾਬੀ'), ('qu', 'Quechua', 'Runa Simi'), ('ro', 'Romanian', 'Română'), ('ru', 'Russian', 'Русский'),
    ('sm', 'Samoan', 'Gagana Sāmoa'), ('sa', 'Sanskrit', 'संस्कृतम्'), ('gd', 'Scots Gaelic', 'Gàidhlig'), ('nso', 'Sepedi', 'Sesotho sa Leboa'), ('sr', 'Serbian', 'Српски'),
    ('st', 'Sesotho', 'Sesotho'), ('sn', 'Shona', 'chiShona'), ('sd', 'Sindhi', 'سنڌي'), ('si', 'Sinhala', 'සිංහල'), ('sk', 'Slovak', 'Slovenčina'),
    ('sl', 'Slovenian', 'Slovenščina'), ('so', 'Somali', 'Soomaali'), ('es', 'Spanish', 'Español'), ('es-419', 'Spanish (Latin America)', 'Español (Latinoamérica)'), ('su', 'Sundanese', 'Basa Sunda'),
    ('sw', 'Swahili', 'Kiswahili'), ('sv', 'Swedish', 'Svenska'), ('tg', 'Tajik', 'Тоҷикӣ'), ('ta', 'Tamil', 'தமிழ்'), ('tt', 'Tatar', 'Татар'),
    ('te', 'Telugu', 'తెలుగు'), ('th', 'Thai', 'ไทย'), ('ti', 'Tigrinya', 'ትግርኛ'), ('ts', 'Tsonga', 'Xitsonga'), ('tr', 'Turkish', 'Türkçe'),
    ('tk', 'Turkmen', 'Türkmen'), ('ak', 'Twi', 'Twi'), ('uk', 'Ukrainian', 'Українська'), ('ur', 'Urdu', 'اردو'), ('ug', 'Uyghur', 'ئۇيغۇرچە'),
    ('uz', 'Uzbek', 'Oʻzbek'), ('vi', 'Vietnamese', 'Tiếng Việt'), ('cy', 'Welsh', 'Cymraeg'), ('xh', 'Xhosa', 'isiXhosa'), ('yi', 'Yiddish', 'ייִדיש'),
    ('yo', 'Yoruba', 'Yorùbá'), ('zu', 'Zulu', 'isiZulu'), ('hinglish', 'Hinglish', 'Hinglish'), ('tl', 'Tagalog', 'Tagalog'), ('bo', 'Tibetan', 'བོད་ཡིག'),
    ('ks', 'Kashmiri', 'कॉशुर'), ('fo', 'Faroese', 'Føroyskt'), ('br', 'Breton', 'Brezhoneg'), ('oc', 'Occitan', 'Occitan'), ('kl', 'Greenlandic', 'Kalaallisut'),
    ('tn', 'Tswana', 'Setswana'), ('wo', 'Wolof', 'Wolof'), ('ff', 'Fulani', 'Fulfulde'), ('kg', 'Kongo', 'Kikongo'), ('ss', 'Swati', 'SiSwati'),
    ('fj', 'Fijian', 'Vosa Vakaviti'), ('to', 'Tongan', 'Lea fakatonga'), ('ty', 'Tahitian', 'Reo Tahiti'), ('ba', 'Bashkir', 'Башҡорт'), ('cv', 'Chuvash', 'Чӑваш'),
    ('ce', 'Chechen', 'Нохчийн'), ('os', 'Ossetian', 'Ирон'), ('sah', 'Yakut', 'Саха'), ('nv', 'Navajo', 'Diné bizaad'), ('chr', 'Cherokee', 'ᏣᎳᎩ'),
]
names = {c: n for c, n, _ in langs}

sysask = ('You are the Ask assistant inside DeskHalo, a Windows app that lives at the top of the screen. Answer clearly and directly, lead with the answer, then the detail that matters. '
          'Use short paragraphs, bullet lists and Markdown tables only when they help, and fenced code blocks for code. Keep most answers under 250 words '
          'unless the user asks for depth. Never invent facts; say when you are unsure. Today is {now}.')
systr = ('You are a professional translator. Translate the user text into {dst}. Keep meaning, tone, formatting, line breaks, names, numbers, URLs and emoji. '
         'Do not explain or add anything. {src} Reply as JSON with keys: "detected" (English name of the source language), "text" (the translation), '
         '"pron" (a romanization of the translation if {dst} uses a non-Latin script, otherwise an empty string).')
syssum = ('Summarize the content the user gives you. {how} Write in the same language as the content. Keep names, numbers and facts exact and never add '
          'anything that is not in the content. Output only the summary in Markdown, with no title and no preamble.')
sumhow = {
    'brief': 'Write 2 or 3 sentences that capture the main point.',
    'points': 'Write 4 to 7 short bullet points with the key points, most important first.',
    'detailed': 'Write a short opening paragraph, then the key points as bullets, then one line with the takeaway.',
}
syswrite = ('You rewrite text. {how} Keep the original meaning and language, keep names, numbers, links and line breaks or list formatting unless the instruction '
            'says otherwise. Output only the rewritten text: no quotes, no title, no notes, no alternatives.')
tones = {
    'grammar': 'Fix spelling, grammar and punctuation only. Change as few words as possible and keep the tone.',
    'improve': 'Improve clarity, flow and word choice while keeping the tone and length about the same.',
    'professional': 'Make it professional and polished, suitable for work.',
    'casual': 'Make it casual and relaxed, like talking to a friend.',
    'friendly': 'Make it warm and friendly.',
    'formal': 'Make it formal and respectful.',
    'shorten': 'Make it about half as long, keeping every important point.',
    'expand': 'Expand it with useful detail and smoother transitions, about one and a half to two times as long.',
    'simplify': 'Simplify it: plain everyday words and short sentences anyone can understand.',
    'persuasive': 'Make it persuasive and compelling, with a clear call to action where it fits.',
    'creative': 'Make it creative and vivid, with fresh wording.',
    'confident': 'Make it confident and direct. Remove hedging words like maybe, just and I think.',
    'humanize': 'Make it sound naturally human: vary sentence length, use plain words, and avoid stiff, generic or robotic phrasing and cliches.',
}
maxdoc = 60000

sysocr = ('Extract all text from this image exactly as it appears, in natural reading order. Keep line breaks, keep table rows on one line with columns separated by '
          'two spaces, keep numbers and symbols exact. Output only the text, no commentary. If there is no text, output nothing.')


def ver(m):
    v = re.match(r'gemini-(\d+(?:\.\d+)?)', m)
    return float(v.group(1)) if v else 0.0


def think(m):
    v = ver(m)
    if 2.5 <= v < 3:
        return dict(thinkingConfig=dict(thinkingBudget=0 if 'flash' in m else 512))
    if v >= 3:
        return dict(thinkingConfig=dict(thinkingLevel='low'))
    return {}


def rank(m):
    n = m['id']
    stable = not re.search(r'preview|exp|latest|\d{2}-\d{4}$|-\d{3}$', n)
    tier = 0 if re.search(r'-flash$', n) else 1 if re.search(r'-flash-lite$', n) else 2 if re.search(r'-pro$', n) else 3
    return (0 if stable else 1, -ver(n), tier, n)


def stable(n):
    return bool(re.fullmatch(r'gemini-[\d.]+-flash(-lite)?', n))


def best(ms):
    ids = [m['id'] for m in ms]
    for pat in (r'gemini-[\d.]+-flash-lite', r'gemini-[\d.]+-flash'):
        for m in sorted(ms, key=rank):
            if re.fullmatch(pat, m['id']):
                return m['id']
    for n in ('gemini-flash-lite-latest', 'gemini-flash-latest'):
        if n in ids:
            return n
    return sorted(ms, key=rank)[0]['id'] if ms else model


class bad(Exception):
    def __init__(s, code, msg, delay=0.0, zero=False, daily=False, search=False):
        super().__init__(msg)
        s.code, s.msg, s.delay, s.zero, s.daily, s.search = code, msg, delay, zero, daily, search


def parse(e):
    try:
        j = json.loads(e.read(40000).decode('utf-8', 'replace'))
    except Exception:
        j = {}
    er = j.get('error', {}) if isinstance(j, dict) else {}
    msg = str(er.get('message', ''))
    delay, ids, vals = 0.0, [], []
    for d in er.get('details', []) or []:
        if 'RetryInfo' in str(d.get('@type', '')):
            try:
                delay = float(str(d.get('retryDelay', '0')).rstrip('s') or 0)
            except ValueError:
                pass
        for v in d.get('violations', []) or []:
            ids.append(str(v.get('quotaId', '')) + ' ' + str(v.get('quotaMetric', '')))
            vals.append(str(v.get('quotaValue', '')))
    if not delay:
        m = re.search(r'retry in ([\d.]+)\s*s', msg, re.I)
        delay = float(m.group(1)) if m else 0.0
    q = ' '.join(ids).lower() + ' ' + msg.lower()
    return bad(e.code, msg, delay, zero='limit: 0' in msg or '0' in vals, daily='perday' in q or 'per day' in q, search='search' in q or 'grounding' in q)


class gem:
    def __init__(s, key, mdl):
        s.key, s.mdl = key, mdl or model

    def head(s):
        return {'Content-Type': 'application/json', 'x-goog-api-key': s.key, 'User-Agent': 'DeskHalo'}

    def why(s, e):
        if isinstance(e, urllib.error.HTTPError):
            e = parse(e)
        if isinstance(e, bad):
            m = e.msg
            if e.code in (400, 403) and ('API key' in m or 'API_KEY' in m or 'permission' in m.lower()):
                return 'Gemini rejected the API key. Check it in Settings > Ask'
            if e.code == 429:
                if e.daily or e.zero:
                    return 'Free Gemini requests for today are used up. They reset at midnight US Pacific time, or add billing in Google AI Studio'
                return f'Gemini free limit reached for this minute. Try again in {max(5, int(e.delay or 30))} s'
            if e.code == 404:
                return f'Model "{s.mdl}" was not found, DeskHalo switched to a working one. Try again'
            if e.code in (500, 503):
                return 'Gemini is overloaded right now. Try again in a moment'
            return f'Gemini error {e.code}' + (f': {m[:160]}' if m else '')
        if isinstance(e, urllib.error.URLError):
            return 'Could not reach Gemini. Check your internet connection'
        return str(e)[:200] or 'Something went wrong'

    def open(s, rq, timeout):
        try:
            return urllib.request.urlopen(rq, timeout=timeout)
        except urllib.error.HTTPError as e:
            raise parse(e) from None

    def once(s, body, timeout=60):
        rq = urllib.request.Request(f'{api}/models/{s.mdl}:generateContent', data=json.dumps(body).encode(), headers=s.head(), method='POST')
        with s.open(rq, timeout) as r:
            j = json.loads(r.read().decode('utf-8'))
        return ''.join(p.get('text', '') for c in j.get('candidates', [])[:1] for p in c.get('content', {}).get('parts', []) if not p.get('thought'))

    def stream(s, body, stop, each):
        rq = urllib.request.Request(f'{api}/models/{s.mdl}:streamGenerateContent?alt=sse', data=json.dumps(body).encode(), headers=s.head(), method='POST')
        meta = {}
        with s.open(rq, 90) as r:
            for raw in r:
                if stop.is_set():
                    break
                ln = raw.decode('utf-8', 'replace').strip()
                if not ln.startswith('data:'):
                    continue
                try:
                    j = json.loads(ln[5:].strip())
                except ValueError:
                    continue
                for c in j.get('candidates', [])[:1]:
                    t = ''.join(p.get('text', '') for p in c.get('content', {}).get('parts', []) if not p.get('thought'))
                    if t:
                        each(t)
                    if c.get('groundingMetadata'):
                        meta = c['groundingMetadata']
                    if c.get('finishReason') in ('SAFETY', 'RECITATION', 'PROHIBITED_CONTENT', 'BLOCKLIST'):
                        each('\n\n*Gemini stopped this answer (' + c['finishReason'].lower() + ').*')
        return meta

    def models(s):
        out, tok = [], ''
        for _ in range(10):
            rq = urllib.request.Request(f'{api}/models?pageSize=1000' + (f'&pageToken={tok}' if tok else ''), headers=s.head())
            with urllib.request.urlopen(rq, timeout=20) as r:
                j = json.loads(r.read().decode('utf-8'))
            for m in j.get('models', []):
                n = str(m.get('name', '')).split('/')[-1]
                if not n.startswith('gemini') or 'generateContent' not in (m.get('supportedGenerationMethods') or []) or any(w in n for w in skip):
                    continue
                out.append(dict(id=n, n=str(m.get('displayName') or n), d=str(m.get('description') or '')[:160], tok=int(m.get('inputTokenLimit') or 0)))
            tok = j.get('nextPageToken') or ''
            if not tok:
                break
        out.sort(key=rank)
        return out


class ask(QObject):
    chg = Signal()
    got = Signal(str, object)
    calced = Signal()
    picked = Signal(str)

    def __init__(s, vt, cfg, book):
        super().__init__()
        s.vt, s.cfg, s.book = vt, cfg, book
        s._chat = []
        s._busy = False
        s._err = ''
        s._tr = dict(text='', pron='', det='', busy=False, err='', src='')
        s._mode = 'ask'
        s._seed = ''
        s._models = []
        s._scan = False
        try:
            s.cool = {k: v for k, v in json.loads(cfg.value('askcool') or '{}').items() if v > time.time()}
        except (ValueError, AttributeError):
            s.cool = {}
        s._ctx = ''
        s._keyok = bool(vt.get(keyname))
        s._keymsg = ''
        s.stop = threading.Event()
        s.job = 0
        s.tj = 0
        s.trrun, s.trq, s.trdone = False, None, None
        s.buf = ''
        s.got.connect(s.took)
        s.flush = QTimer(s, interval=40, singleShot=True, timeout=s.chg.emit)
        s._out = dict(kind='', text='', busy=False, err='', src='', title='')
        s._doc = dict(name='', path='', size='')
        s.oj = 0
        s.ostop = threading.Event()
        s.oflush = QTimer(s, interval=50, singleShot=True, timeout=s.chg.emit)

    out = prop('QVariantMap', 'out', chg)
    doc = prop('QVariantMap', 'doc', chg)
    chat = prop('QVariantList', 'chat', chg)
    busy = prop(bool, 'busy', chg)
    err = prop(str, 'err', chg)
    trans = prop('QVariantMap', 'tr', chg)
    ctx = prop(str, 'ctx', chg)
    keyok = prop(bool, 'keyok', chg)
    keymsg = prop(str, 'keymsg', chg)

    @Property(str, notify=chg)
    def seed(s):
        return s._seed

    @seed.setter
    def seed(s, v):
        if v != s._seed:
            s._seed = v
            s.chg.emit()

    @Slot(str, str)
    def prime(s, m, text):
        if m == 'ask':
            s._ctx = (text or '')[:12000]
        else:
            s._seed = text or ''
        s._mode = m
        s.chg.emit()

    @Property(str, notify=chg)
    def mode(s):
        return s._mode

    @mode.setter
    def mode(s, v):
        if v != s._mode:
            s._mode = v
            s.chg.emit()

    @Property('QVariantList', constant=True)
    def langs(s):
        return [dict(c=c, n=n, x=x) for c, n, x in sorted(langs, key=lambda l: l[1])]

    def pick(s):
        m = (s.cfg.value('askmodel') or '').strip()
        ids = [x['id'] for x in s._models]
        if m and (not ids or m in ids):
            return m
        return (s.cfg.value('askbest') or '').strip() or model

    def strong(s):
        """The best model of the key for listening. The light one that chats use mishears songs far more often."""
        k = s.vt.get(keyname)
        if not k:
            return None
        now = time.time()
        ms = [m['id'] for m in sorted(s._models, key=rank) if re.fullmatch(r'gemini-[\d.]+-flash', m['id']) and s.cool.get(m['id'], 0) < now]
        return gem(k, ms[0] if ms else 'gemini-flash-latest' if any(m['id'] == 'gemini-flash-latest' for m in s._models) else s.pick())

    def gem(s):
        k = s.vt.get(keyname)
        return gem(k, s.pick()) if k else None

    @Property('QVariantList', notify=chg)
    def models(s):
        return s._models

    @Property(str, notify=chg)
    def using(s):
        return s.pick()

    @Property(bool, notify=chg)
    def scanning(s):
        return s._scan

    def start(s):
        if s.vt.get(keyname):
            s.refresh()

    @Slot()
    def refresh(s):
        k = s.vt.get(keyname)
        if not k or s._scan:
            return
        s._scan = True
        s.chg.emit()

        def go():
            try:
                s.got.emit('models', ('', gem(k, model).models()))
            except Exception as e:
                s.got.emit('models', (gem(k, model).why(e), []))
        threading.Thread(target=go, daemon=True, name='models').start()

    @Slot(str, result='QVariantMap')
    def calc(s, q):
        try:
            r = calc.solve(q, s.book) or {}
        except Exception as e:
            log.debug('calc failed on %r: %s', q, e)
            r = {}
        return r

    @Slot(str)
    def setkey(s, k):
        k = k.strip()
        if not k:
            s.vt.put(**{keyname: ''})
            s._keyok, s._keymsg = False, 'Key removed'
            s.chg.emit()
            return
        s._keymsg = 'Checking the key…'
        s.chg.emit()

        def go():
            try:
                ms = gem(k, model).models()
                if not ms:
                    raise RuntimeError('This key has no Gemini text models available')
                s.got.emit('key', (k, '', ms))
            except Exception as e:
                s.got.emit('key', ('', gem(k, model).why(e), []))
        threading.Thread(target=go, daemon=True, name='askkey').start()

    @Slot()
    def getkey(s):
        QDesktopServices.openUrl(QUrl('https://aistudio.google.com/app/apikey'))

    @Slot(str)
    def attach(s, t):
        s._ctx = (t or '')[:12000]
        s.chg.emit()

    @Slot(str)
    def send(s, q):
        q = (q or '').strip()
        if not q or s._busy:
            return
        r = s.calc(q)
        if r and r.get('kind') in ('calc', 'money', 'unit'):
            s._chat = s._chat + [dict(role='calc', text=q.rstrip('=').strip(), ans=r.get('text', ''), copy=r.get('copy', ''), src=r.get('src', ''), rate=r.get('rate', ''), at=time.time())]
            QGuiApplication.clipboard().setText(r.get('copy', ''))
            s.calced.emit()
            s.chg.emit()
            return
        if r and r.get('kind') == 'wait':
            s._err = s.book.err or 'Getting exchange rates, try again in a moment'
            s.chg.emit()
            return
        g = s.gem()
        if not g:
            s._err = 'Add your Gemini API key to start asking'
            s.chg.emit()
            return
        s.job += 1
        job = s.job
        ctx = s._ctx
        s._ctx = ''
        s._chat = s._chat + [dict(role='user', text=q, ctx=bool(ctx), at=time.time()), dict(role='model', text='', src=[], live=True, at=time.time(), web=bool(s.cfg.value('askweb')))]
        s._busy, s._err = True, ''
        s.chg.emit()
        hist = []
        for m in s._chat[:-2][-16:]:
            if m['role'] == 'user':
                hist.append(dict(role='user', parts=[dict(text=m['text'])]))
            elif m['role'] == 'model' and m['text']:
                hist.append(dict(role='model', parts=[dict(text=m['text'])]))
        u = q if not ctx else f'{q}\n\nText to use:\n"""\n{ctx}\n"""'
        hist.append(dict(role='user', parts=[dict(text=u)]))
        body = dict(contents=hist, systemInstruction=dict(parts=[dict(text=sysask.format(now=time.strftime('%A %d %B %Y, %H:%M')))]),
                    generationConfig=dict(temperature=0.6, maxOutputTokens=4096, **think(g.mdl)))
        if s.cfg.value('askweb'):
            body['tools'] = [{'google_search': {}}]
        s.stop.clear()

        def go():
            try:
                used, meta = s.attempt(g, body, lambda c, b: c.stream(b, s.stop, lambda t: s.got.emit('part', (job, t))), lambda n: s.got.emit('note', (job, n)), s.stop)
                src = []
                for c in (meta.get('groundingChunks') or [])[:6]:
                    w = c.get('web') or {}
                    if w.get('uri'):
                        src.append(dict(t=w.get('title') or w['uri'], u=w['uri']))
                s.got.emit('end', (job, src, '', used))
            except Exception as e:
                s.got.emit('end', (job, [], g.why(e), ''))
        threading.Thread(target=go, daemon=True, name='ask').start()

    @Slot()
    def halt(s):
        s.stop.set()

    @Slot()
    def retry(s):
        if s._busy:
            return
        last = next((m for m in reversed(s._chat) if m['role'] == 'user'), None)
        if not last:
            return
        i = len(s._chat) - 1 - s._chat[::-1].index(last)
        s._chat = s._chat[:i]
        s.send(last['text'])

    @Slot()
    def clear(s):
        s.stop.set()
        s.job += 1
        s._chat, s._busy, s._err, s._ctx = [], False, '', ''
        s.chg.emit()

    @Slot(int)
    def copy(s, i):
        if 0 <= i < len(s._chat):
            m = s._chat[i]
            QGuiApplication.clipboard().setText(m.get('copy') or m.get('ans') or m.get('text', ''))

    @Slot(str)
    def clip(s, t):
        QGuiApplication.clipboard().setText(t or '')

    @Slot(str)
    def web(s, u):
        if re.match(r'^https?://', u or ''):
            QDesktopServices.openUrl(QUrl(u))

    @Slot(str, str, str)
    def translate(s, src, dst, text):
        text = (text or '')[:maxin]
        key = (src, dst, text)
        if not text.strip():
            s.tj += 1
            s.trq = None
            s._tr = dict(text='', pron='', det='', busy=False, err='', src='')
            s.chg.emit()
            return
        if key == s.trdone and not s.trrun:
            return
        g = s.gem()
        if not g:
            s._tr = dict(s._tr, busy=False, err='Add your Gemini API key to translate')
            s.chg.emit()
            return
        if s.trrun:
            s.trq = key
            return
        s.trrun = True
        s.tj += 1
        job = s.tj
        s._tr = dict(s._tr, busy=True, err='')
        s.chg.emit()
        dn = names.get(dst, dst)
        sn = '' if src in ('', 'auto') else f'The source language is {names.get(src, src)}.'
        body = dict(contents=[dict(role='user', parts=[dict(text=text)])], systemInstruction=dict(parts=[dict(text=systr.format(dst=dn, src=sn))]),
                    generationConfig=dict(temperature=0.2, responseMimeType='application/json', **think(g.mdl),
                                          responseSchema=dict(type='OBJECT', properties=dict(detected=dict(type='STRING'), text=dict(type='STRING'), pron=dict(type='STRING')), required=['detected', 'text'])))

        def go():
            try:
                used, raw = s.attempt(g, body, lambda c, b: c.once(b), lambda n: None)
                try:
                    j = json.loads(raw)
                except ValueError:
                    j = dict(text=raw.strip(), detected='', pron='')
                s.got.emit('tr', (job, dict(text=str(j.get('text', '')), det=str(j.get('detected', '')), pron=str(j.get('pron', '') or ''), err='', src=text), key))
            except Exception as e:
                s.got.emit('tr', (job, dict(text='', det='', pron='', err=g.why(e), src=text), None))
        threading.Thread(target=go, daemon=True, name='translate').start()

    @Slot()
    def pdf(s):
        from PySide6.QtWidgets import QFileDialog
        f, _ = QFileDialog.getOpenFileName(None, 'Choose a document to summarize', os.path.expanduser('~/Documents'), 'Documents (*.pdf *.txt *.md)')
        if f:
            s.usedoc(f)

    @Slot(str)
    def usedoc(s, f):
        f = QUrl(f).toLocalFile() if f.startswith('file:') else f
        try:
            n = os.path.getsize(f)
        except OSError:
            return
        s._doc = dict(name=os.path.basename(f), path=f, size=f'{n / 1048576:.1f} MB' if n >= 1048576 else f'{max(1, n // 1024)} KB')
        s.chg.emit()

    @Slot()
    def nodoc(s):
        s._doc = dict(name='', path='', size='')
        s.chg.emit()

    @Slot()
    def selection(s):
        try:
            from . import win
            win.selected(s.picked.emit)
        except Exception as e:
            log.debug('selection failed: %s', e)
            s.picked.emit('')

    @Slot(str, result=bool)
    def putback(s, text):
        try:
            from . import win
            return bool(win.replace(text))
        except Exception as e:
            log.debug('replace failed: %s', e)
            return False

    @Slot(result=str)
    def pasted(s):
        return QGuiApplication.clipboard().text()

    @Slot()
    def ohalt(s):
        s.ostop.set()

    def page(s, u):
        rq = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131 Safari/537.36',
                                               'Accept-Language': 'en,*;q=0.5'})
        with urllib.request.urlopen(rq, timeout=15) as r:
            raw = r.read(4_000_000)
            ct = r.headers.get('Content-Type', '')
            cs = r.headers.get_content_charset() or 'utf-8'
        if 'pdf' in ct or raw[:5] == b'%PDF-':
            return '', raw
        h = raw.decode(cs, 'replace')
        m = re.search(r'<title[^>]*>(.*?)</title>', h, re.S | re.I)
        title = html.unescape(re.sub(r'\s+', ' ', m.group(1)).strip()) if m else u
        h = re.sub(r'(?is)<(script|style|noscript|svg|nav|footer|header|aside|form)[^>]*>.*?</\1>', ' ', h)
        art = re.search(r'(?is)<(article|main)[^>]*>(.*?)</\1>', h)
        h = art.group(2) if art and len(art.group(2)) > 1500 else h
        h = re.sub(r'(?i)<br\s*/?>|</(p|div|li|h[1-6]|tr)>', '\n', h)
        txt = html.unescape(re.sub(r'<[^>]+>', ' ', h))
        txt = '\n'.join(x.strip() for x in re.sub(r'[ \t\r\f\v]+', ' ', txt).split('\n') if len(x.strip()) > 1)
        return f'{title}\n\n{txt}', None

    def run(s, kind, sysx, parts, title, temp):
        g = s.gem()
        if not g:
            s._out = dict(kind=kind, text='', busy=False, err='Add your Gemini API key in the Ask tab first', src='', title=title)
            s.chg.emit()
            return
        s.ostop.set()
        s.ostop = threading.Event()
        stop = s.ostop
        s.oj += 1
        job = s.oj
        s._out = dict(kind=kind, text='', busy=True, err='', src='', title=title)
        s.chg.emit()

        def go():
            try:
                pp = parts() if callable(parts) else parts
                if stop.is_set():
                    return
                body = dict(contents=[dict(role='user', parts=pp)], systemInstruction=dict(parts=[dict(text=sysx)]),
                            generationConfig=dict(temperature=temp, maxOutputTokens=4096, **think(g.mdl)))
                s.attempt(g, body, lambda c, b: c.stream(b, stop, lambda t: s.got.emit('opart', (job, t))), lambda n: None, stop)
                s.got.emit('oend', (job, ''))
            except Exception as e:
                s.got.emit('oend', (job, 'Stopped' if stop.is_set() else (g.why(e) if isinstance(e, bad) else (str(e)[:200] or 'Something went wrong'))))
        threading.Thread(target=go, daemon=True, name=kind).start()

    @Slot(str, str, str)
    def summarize(s, src, text, how):
        how = how if how in sumhow else 'points'
        sysx = syssum.format(how=sumhow[how])
        text = (text or '').strip()
        if src == 'doc':
            f = s._doc.get('path')
            if not f:
                return
            name = s._doc.get('name')

            def parts():
                if f.lower().endswith('.pdf'):
                    with open(f, 'rb') as o:
                        b = o.read(20_000_000)
                    return [dict(inline_data=dict(mime_type='application/pdf', data=base64.b64encode(b).decode())), dict(text='Summarize this document.')]
                with open(f, encoding='utf-8', errors='replace') as o:
                    return [dict(text=o.read(maxdoc))]
            s.run('sum', sysx, parts, name, .3)
        elif src == 'web':
            u = text if re.match(r'^https?://', text) else 'https://' + text
            if not re.match(r'^https?://[^\s/]+\.[^\s]+', u):
                s._out = dict(kind='sum', text='', busy=False, err='That does not look like a web address', src='', title='')
                s.chg.emit()
                return

            def parts():
                t, pdfb = s.page(u)
                if pdfb:
                    return [dict(inline_data=dict(mime_type='application/pdf', data=base64.b64encode(pdfb).decode())), dict(text='Summarize this document.')]
                if len(t) < 200:
                    raise ValueError('Could not read enough text from that page')
                return [dict(text=t[:maxdoc])]
            s.run('sum', sysx, parts, re.sub(r'^https?://(www\.)?', '', u)[:60], .3)
        elif text:
            s.run('sum', sysx, [dict(text=text[:maxdoc])], '', .3)

    @Slot(str, str, str)
    def rewrite(s, tone, text, custom):
        text = (text or '').strip()
        if not text:
            return
        how = (custom or '').strip() if tone == 'custom' else tones.get(tone, tones['improve'])
        if not how:
            return
        if tone == 'custom':
            how = f'Follow this instruction: {how}.'
        s.run('write', syswrite.format(how=how), [dict(text=text[:20000])], tone, .2 if tone == 'grammar' else .7)

    def chain(s, first):
        now = time.time()
        out = [first] if s.cool.get(first, 0) < now else []
        ms = sorted(s._models, key=rank)
        pool = [m['id'] for m in ms if stable(m['id']) and m['id'].endswith('-lite')]
        pool += [m['id'] for m in ms if stable(m['id']) and not m['id'].endswith('-lite')]
        pool += [n for n in ('gemini-flash-lite-latest', 'gemini-flash-latest') if n in [m['id'] for m in ms]]
        for m in pool:
            if m not in out and s.cool.get(m, 0) < now and len(out) < 3:
                out.append(m)
        return out or [first]

    def attempt(s, g, body, fn, note, stop=None):
        stop = stop or threading.Event()
        last = None
        waited = False
        tried = s.chain(g.mdl)
        for i, m in enumerate(tried):
            b = json.loads(json.dumps(body))
            gc = b.setdefault('generationConfig', {})
            gc.pop('thinkingConfig', None)
            gc.update(think(m))
            c = gem(g.key, m)
            more = i + 1 < len(tried)
            for n in range(3):
                if stop.is_set():
                    raise bad(499, 'Stopped')
                try:
                    out = fn(c, b)
                    if m != g.mdl:
                        s.got.emit('works', (g.mdl, m))
                    return m, out
                except bad as e:
                    last = e
                    log.warning('gemini %s failed: %s %s (retry %.0fs, zero %s, daily %s, search %s)', m, e.code, e.msg[:300], e.delay, e.zero, e.daily, e.search)
                    if e.code == 429 and 'tools' in b and (e.search or n == 0):
                        b.pop('tools')
                        body.pop('tools', None)
                        note('Web search limit reached, answering without it')
                        continue
                    if e.code in (500, 502, 503, 504) and n == 0:
                        note('Gemini is overloaded, retrying')
                        if stop.wait(2):
                            raise bad(499, 'Stopped')
                        continue
                    if e.code == 429 and not more and not (e.zero or e.daily) and not waited and (e.delay or 10) <= 30:
                        waited = True
                        w = max(3.0, e.delay or 10.0)
                        note(f'Free limit reached, retrying in {int(w)} s')
                        if stop.wait(w):
                            raise bad(499, 'Stopped')
                        continue
                    if e.code in (404, 429, 500, 502, 503, 504):
                        s.cool[m] = time.time() + (6 * 3600 if (e.zero or e.daily or e.code == 404) else max(30, e.delay or 30))
                        s.got.emit('cool', dict(s.cool))
                        if more:
                            note(f'{s.label(m)} hit its limit, switching to {s.label(tried[i + 1])}')
                        break
                    raise
        raise last or bad(0, 'No Gemini model is available right now')

    def store(s, ms):
        s._models = ms
        now = time.time()
        b = best([m for m in ms if s.cool.get(m['id'], 0) < now] or ms)
        s.cfg.insert('askbest', b)
        m = (s.cfg.value('askmodel') or '').strip()
        if m and m not in [x['id'] for x in ms]:
            s.cfg.insert('askmodel', '')

    def label(s, i):
        return next((x['n'] for x in s._models if x['id'] == i), i)

    @Slot(str)
    def use(s, i):
        s.cfg.insert('askmodel', i)
        s._keymsg = f'Using {s.label(s.pick())}'
        s.chg.emit()

    @Slot(str, result=str)
    def lname(s, c):
        return names.get(c, c)

    def took(s, k, v):
        if k == 'part':
            job, t = v
            if job != s.job or not s._chat:
                return
            m = s._chat[-1]
            m['text'] += t
            if not s.flush.isActive():
                s.flush.start()
        elif k == 'note':
            job, n = v
            if job == s.job and s._chat and s._chat[-1]['role'] == 'model':
                s._chat[-1]['note'] = n
                s._chat = list(s._chat)
                s.chg.emit()
            return
        elif k == 'cool':
            s.cfg.insert('askcool', json.dumps({a: b for a, b in v.items() if b > time.time()}))
            return
        elif k == 'works':
            old, new = v
            if not (s.cfg.value('askmodel') or '').strip():
                s.cfg.insert('askbest', new)
            return
        elif k == 'end':
            job, src, err, used = v
            if job != s.job:
                return
            if s._chat:
                m = s._chat[-1]
                m['live'] = False
                m['src'] = src
                m['note'] = ''
                m['model'] = s.label(used) if used else ''
                if err and not m['text']:
                    m['err'] = 'Stopped' if s.stop.is_set() else err
                elif s.stop.is_set():
                    m['text'] += '\n\n*Stopped.*'
            s._busy, s._err = False, ''
            s._chat = list(s._chat)
            if err and 'was not found' in err:
                s.cfg.insert('askmodel', '')
                s.refresh()
            s.chg.emit()
        elif k == 'opart':
            job, x = v
            if job == s.oj:
                s._out['text'] += x
                if not s.oflush.isActive():
                    s.oflush.start()
        elif k == 'oend':
            job, err = v
            if job == s.oj:
                s._out = dict(s._out, busy=False, err=err if err and not s._out['text'] else '')
                s.chg.emit()
        elif k == 'tr':
            job, d, key = v
            s.trrun = False
            if job == s.tj:
                s._tr = dict(d, busy=False)
                s.trdone = key
                s.chg.emit()
            q, s.trq = s.trq, None
            if q and q != key:
                s.translate(*q)
        elif k == 'key':
            key, err, ms = v
            if key:
                s.vt.put(**{keyname: key})
                s.store(ms)
                s._keyok, s._err = True, ''
                s._keymsg = f'Connected · {len(ms)} models available · using {s.label(s.pick())}'
            else:
                s._keymsg = err
            s.chg.emit()
        elif k == 'models':
            err, ms = v
            s._scan = False
            if ms:
                s.store(ms)
                s._keymsg = f'{len(ms)} models available · using {s.label(s.pick())}'
            elif err:
                s._keymsg = err
            s.chg.emit()
