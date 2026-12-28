"""Finds a one-time code in the text of a notification. Runs only on this PC and keeps nothing."""
import re

# Words that say "this number is a code", in the languages such messages usually come in.
word = re.compile(r"""(?ix)
    \b(?:otp|o\.t\.p|2fa|mfa|totp|tan|one[\s-]?time|passcode|pass\s?code|security\s+code|verification|verify|verif\w*|authenti\w+|confirm\w*|
    access\s+code|login\s+code|log[\s-]?in\s+code|sign[\s-]?in\s+code|code|codes|pin|c[oó]digo|codice|kod|kodu|kode|m[aã]\s+x[aá]c|sicherheitscode|einmal\w*|
    koodi|k[oó]d|doğrulama)\b
    |код|пароль|κωδικ|رمز|كود|کد|קוד|ओटीपी|ओ\.टी\.पी|कोड|ওটিপি|কোড|ஓடிபி|குறியீடு|ఓటీపీ|కోడ్|รหัส|验证码|驗證碼|校验码|动态码|認証|確認コード|コード|인증|확인\s?코드|코드
""")
# "code" also means other things; these numbers are not for signing in.
other = re.compile(r"""(?ix)
    \b(?:promo\w*|coupon|discount|voucher|referral|invite|gift|zip|postal|area|country|dial(?:l?ing)?|error|status|exit|source|qr|bar|booking|tracking|order|ifsc|swift|hsn|product|dress|colou?r)[\s-]*code\b
    |\bcode\s*(?:review|base|freeze|editor|quality|coverage)\b
    |\bpin\s?code\s*[:\-]?\s*\d{6}\b(?=.*\b(?:address|deliver\w*|area|city)\b)
    |\b(?:use|apply)\s+(?:promo\s+|coupon\s+)?code\s+[A-Z]+\d*\b(?=.*(?:off|%|sale|save|discount))
""")
num = re.compile(r"""(?x)
    (?<![\w.,/:\-#@+₹$€£¥*])            # not the tail of a price, date, phone number or link
    (?: (?P<g>[A-Z]{1,3})-(?P<gn>\d{4,8})   # G-123456
      | (?P<s>\d{3}[\s-]\d{3})(?![\s-]?\d)
      | (?P<n>\d{4,8})
      | (?P<a>(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{5,8}) )
    (?![\w@%₹$€£]|[.,:/]\d|-\d)
""")
money = re.compile(r'(?i)(?:rs\.?|inr|usd|eur|gbp|aed|₹|\$|€|£|¥|balance|amount|amt|bal)\s*[:.]?\s*$')
tail = re.compile(r'(?i)(?:ending(?:\s+(?:in|with))?|ends?\s+(?:in|with)|a/c|acct?|account|card|xx+|\*+|no\.?|number|order|ref\w*|txn|id|pr|issue|ticket|version|v|at|flight|train|room|call|dial|since|in|year|for|with|©)\s*[:#.]?\s*(?:no\.?\s*)?$')
unit = re.compile(r'(?i)^\s*(?:rs\b|inr\b|usd\b|mins?\b|minutes?\b|hours?\b|hrs?\b|sec\w*\b|days?\b|items?\b|people\b|unread\b|messages?\b|points?\b|km\b|mb\b|gb\b|likes?\b|users?\b|people\b|members?\b|views?\b|followers?\b)')


def find(title, body=''):
    """The code in a notification, or ''. Being quiet is better than showing a wrong number as a code."""
    txt = re.sub(r'\s+', ' ', f'{title or ""} \n {body or ""}').strip()[:600]
    if not txt or not re.search(r'\d', txt):
        return ''
    ws = [m for m in word.finditer(txt)]
    if not ws or other.search(txt):
        return ''
    # "Confirm" and "verify" alone are everyday words, so they need a six-digit number.
    weak = all(re.match(r'(?i)verif|confirm|authenti', w.group()) for w in ws)
    best, score = '', 1e9
    for m in num.finditer(txt):
        got = m.group('gn') or re.sub(r'[\s-]', '', m.group('s') or '') or m.group('n') or m.group('a')
        before, after = txt[max(0, m.start() - 24):m.start()], txt[m.end():m.end() + 14]
        if money.search(before) or tail.search(before) or unit.search(after):
            continue
        if m.group('a') and not re.search(r'(?i)(?:is|code|otp|:|-)\s*$', before):
            continue
        if weak and len(got) != 6:
            continue
        # The number closest to the word wins; one that comes right after it is the usual form.
        d = min((m.start() - w.end()) if m.start() >= w.end() else (w.start() - m.end()) + 3 for w in ws)
        if d > 70:
            continue
        if re.fullmatch(r'(?:19|20)\d\d', got) and d > 12:
            continue
        d -= {6: 12, 4: 4, 5: 3, 8: 2}.get(len(got), 0)
        if d < score:
            best, score = got, d
    return best


def pretty(c):
    return f'{c[:3]} {c[3:]}' if len(c) == 6 else f'{c[:4]} {c[4:]}' if len(c) == 8 else c
