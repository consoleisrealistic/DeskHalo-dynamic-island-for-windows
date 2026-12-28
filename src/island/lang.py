import os
import re
import time
import gzip
import json
import struct
import logging
import datetime

from PySide6.QtCore import QCoreApplication, QDate, QLocale, QTranslator

log = logging.getLogger('island.lang')
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assets', 'lang')
# code, own name, English name, locale used for dates
langs = [
    ('en', 'English', 'English', 'en_US'), ('hi', 'हिन्दी', 'Hindi', 'hi_IN'), ('bn', 'বাংলা', 'Bengali', 'bn_IN'), ('mr', 'मराठी', 'Marathi', 'mr_IN'),
    ('ta', 'தமிழ்', 'Tamil', 'ta_IN'), ('te', 'తెలుగు', 'Telugu', 'te_IN'), ('gu', 'ગુજરાતી', 'Gujarati', 'gu_IN'), ('kn', 'ಕನ್ನಡ', 'Kannada', 'kn_IN'),
    ('ml', 'മലയാളം', 'Malayalam', 'ml_IN'), ('pa', 'ਪੰਜਾਬੀ', 'Punjabi', 'pa_IN'), ('ur', 'اردو', 'Urdu', 'ur_PK'), ('ne', 'नेपाली', 'Nepali', 'ne_NP'),
    ('es', 'Español', 'Spanish', 'es_ES'), ('pt-BR', 'Português (Brasil)', 'Portuguese (Brazil)', 'pt_BR'), ('pt-PT', 'Português (Portugal)', 'Portuguese (Portugal)', 'pt_PT'),
    ('fr', 'Français', 'French', 'fr_FR'), ('de', 'Deutsch', 'German', 'de_DE'), ('it', 'Italiano', 'Italian', 'it_IT'), ('nl', 'Nederlands', 'Dutch', 'nl_NL'),
    ('ca', 'Català', 'Catalan', 'ca_ES'), ('pl', 'Polski', 'Polish', 'pl_PL'), ('ru', 'Русский', 'Russian', 'ru_RU'), ('uk', 'Українська', 'Ukrainian', 'uk_UA'),
    ('cs', 'Čeština', 'Czech', 'cs_CZ'), ('sk', 'Slovenčina', 'Slovak', 'sk_SK'), ('hu', 'Magyar', 'Hungarian', 'hu_HU'), ('ro', 'Română', 'Romanian', 'ro_RO'),
    ('bg', 'Български', 'Bulgarian', 'bg_BG'), ('el', 'Ελληνικά', 'Greek', 'el_GR'), ('sr', 'Српски', 'Serbian', 'sr_RS'), ('hr', 'Hrvatski', 'Croatian', 'hr_HR'),
    ('sl', 'Slovenščina', 'Slovenian', 'sl_SI'), ('lt', 'Lietuvių', 'Lithuanian', 'lt_LT'), ('lv', 'Latviešu', 'Latvian', 'lv_LV'), ('et', 'Eesti', 'Estonian', 'et_EE'),
    ('fi', 'Suomi', 'Finnish', 'fi_FI'), ('sv', 'Svenska', 'Swedish', 'sv_SE'), ('nb', 'Norsk bokmål', 'Norwegian', 'nb_NO'), ('da', 'Dansk', 'Danish', 'da_DK'),
    ('tr', 'Türkçe', 'Turkish', 'tr_TR'), ('az', 'Azərbaycanca', 'Azerbaijani', 'az_AZ'), ('kk', 'Қазақша', 'Kazakh', 'kk_KZ'), ('ka', 'ქართული', 'Georgian', 'ka_GE'),
    ('hy', 'Հայերեն', 'Armenian', 'hy_AM'), ('ar', 'العربية', 'Arabic', 'ar_EG'), ('he', 'עברית', 'Hebrew', 'he_IL'), ('fa', 'فارسی', 'Persian', 'fa_IR'),
    ('id', 'Bahasa Indonesia', 'Indonesian', 'id_ID'), ('ms', 'Bahasa Melayu', 'Malay', 'ms_MY'), ('fil', 'Filipino', 'Filipino', 'fil_PH'), ('vi', 'Tiếng Việt', 'Vietnamese', 'vi_VN'),
    ('th', 'ไทย', 'Thai', 'th_TH'), ('zh-CN', '简体中文', 'Chinese (Simplified)', 'zh_CN'), ('zh-TW', '繁體中文', 'Chinese (Traditional)', 'zh_TW'), ('ja', '日本語', 'Japanese', 'ja_JP'),
    ('ko', '한국어', 'Korean', 'ko_KR'), ('sw', 'Kiswahili', 'Swahili', 'sw_KE'), ('af', 'Afrikaans', 'Afrikaans', 'af_ZA'),
]
by = {x[0]: x for x in langs}
magic = bytes.fromhex('3cb86418caef9c95cd211cbf60a1bddd')


def pick(name):
    """The language we ship that is closest to a locale name such as pt-BR, zh-Hant-HK or no."""
    n = (name or '').replace('_', '-').lower()
    if not n:
        return ''
    if n.startswith('zh'):
        return 'zh-TW' if any(x in n for x in ('hant', '-tw', '-hk', '-mo')) else 'zh-CN'
    if n in ('no', 'nn') or n.startswith(('no-', 'nn-')):
        return 'nb'
    if n.startswith('pt'):
        return 'pt-PT' if n == 'pt-pt' else 'pt-BR'
    if n.startswith('tl'):
        return 'fil'
    for c in by:
        if n == c.lower():
            return c
    return n.split('-')[0] if n.split('-')[0] in by else ''


def system():
    """What Windows itself is shown in, not the region format."""
    try:
        got = QLocale.system().uiLanguages()
        for x in got:
            c = pick(x)
            if c:
                return c
    except Exception as e:
        log.debug('system language: %s', e)
    return 'en'


def chosen():
    """The language picked in Setup, saved next to the program."""
    import sys
    try:
        with open(os.path.join(os.path.dirname(sys.executable), 'lang.txt'), encoding='utf-8') as f:
            c = f.read(16).strip().lstrip('\ufeff')
        return c if c in by else ''
    except OSError:
        return ''


def words(code):
    if code == 'en' or code not in by:
        return {}
    try:
        with gzip.open(os.path.join(here, code + '.json.gz'), 'rt', encoding='utf-8') as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except Exception as e:
        log.warning('language %s could not be read: %s', code, e)
        return {}


def elf(b):
    h = 0
    for c in b:
        h = ((h << 4) + c) & 0xffffffff
        g = h & 0xf0000000
        if g:
            h ^= g >> 24
        h &= ~g & 0xffffffff
    return h or 1


def qm(d):
    """Qt's compiled translation format, so look-ups run inside Qt and never wait for Python."""
    body, idx = bytearray(), []
    for k, v in d.items():
        src, out = k.encode(), v.encode('utf-16-be')
        idx.append((elf(src), len(body)))
        body += struct.pack('>BI', 3, len(out)) + out + struct.pack('>BI', 6, len(src)) + src + b'\x01'
    idx.sort()
    hashes = b''.join(struct.pack('>II', *x) for x in idx)
    return magic + struct.pack('>BI', 0x42, len(hashes)) + hashes + struct.pack('>BI', 0x69, len(body)) + bytes(body)


class speaker:
    def __init__(s):
        s.code, s.d, s.t, s.raw = 'en', {}, None, b''
        s.loc = QLocale('en_US')

    def use(s, code):
        code = code if code in by else 'en'
        d = words(code)
        if code != 'en' and not d:
            code = 'en'
        if s.t is not None:
            QCoreApplication.removeTranslator(s.t)
            s.t = None
        s.code, s.d = code, d
        s.loc = QLocale(by[code][3])
        if d:
            s.raw = qm(d)
            s.t = QTranslator()
            if s.t.load(s.raw):
                QCoreApplication.installTranslator(s.t)
            else:
                log.warning('Qt refused the %s translation', code)
                s.t = None
        log.info('language %s, %d texts', code, len(d))
        return code


now = speaker()


def tr(x):
    return now.d.get(x, x)


def trn(x):
    """Like tr, for text that only differs by its numbers: '3 alerts' is stored as '{n} alerts'."""
    if x in now.d:
        return now.d[x]
    nums = re.findall(r'\d+(?:[.,:]\d+)*', x)
    if not nums:
        return x
    out = now.d.get(re.sub(r'\d+(?:[.,:]\d+)*', '{n}', x))
    if not out or out.count('{n}') != len(nums):
        return x
    for n in nums:
        out = out.replace('{n}', n, 1)
    return out


order = {'ja': 'M月d日', 'zh-CN': 'M月d日', 'zh-TW': 'M月d日', 'ko': 'M월 d일'}


def day(fmt, d):
    """strftime for %a %A %b %B %d only, in the chosen language."""
    if not isinstance(d, (datetime.date, datetime.datetime)):
        d = datetime.date(d.tm_year, d.tm_mon, d.tm_mday)
    q = {'%a': 'ddd', '%A': 'dddd', '%b': 'MMM', '%B': 'MMMM', '%d': 'dd'}
    if now.code == 'en':
        return d.strftime(fmt)
    if now.code in order:
        fmt = re.sub(r'%d %[bB]', '@', fmt)
    for a, b in q.items():
        fmt = fmt.replace(a, b)
    if now.code in order:
        fmt = fmt.replace('@', order[now.code])
    return latin(now.loc.toString(QDate(d.year, d.month, d.day), fmt))


# Whether the person reads 24-hour time. Set from the settings.
h24 = [False]


def hm(t=None, off=None):
    """A clock time as it is set in Settings, 17:05 or 5:05 PM. t is a moment or a struct_time, off the seconds from UTC of another place."""
    t = time.time() if t is None else t
    lt = t if isinstance(t, time.struct_time) else time.gmtime(t + off) if off is not None else time.localtime(t)
    return time.strftime('%H:%M', lt) if h24[0] else time.strftime('%I:%M %p', lt).lstrip('0')


def latin(x):
    """Native digits next to our own numbers look mixed, so dates keep 0-9."""
    return ''.join(str(int(c)) if c.isdigit() and not c.isascii() and c.isdecimal() else c for c in x)


def named():
    """The language DeskHalo is shown in, by its English name."""
    return by[now.code][2]
