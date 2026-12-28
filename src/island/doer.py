"""Tell DeskHalo what to do: one line with several jobs in it. Simple orders are understood on the PC, the rest by Gemini."""
import re
import json
import time
import logging
import threading
import urllib.error
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Property, Signal, Slot, QTimer, QUrl
from PySide6.QtGui import QDesktopServices

from . import win, pc
from .base import prop
from .lang import tr
from .seek import fold, score, pages, secs
from .tile import zones, sets

log = logging.getLogger('island.doer')
most = 12
# What a step is called and its picture. The keys are also what Gemini may answer with.
kinds = dict(open=('Open', 'apps'), url=('Open', 'globe'), web=('Search the web', 'search'), page=('Open the page', 'home'), set=('Open in Settings', 'set'), song=('Play', 'note'), music=('Music', 'note'),
             volume=('Volume', 'vol'), mute=('Sound', 'mute'), bright=('Brightness', 'sun'), timer=('Timer', 'timer'), watch=('Stopwatch', 'timer'), focus=('Focus', 'timer'), remind=('Reminder', 'bell'),
             task=('Add a task', 'todo'), note=('Write a note', 'notes'), snap=('Place', 'wins'), pair=('Side by side', 'wins'), close=('Close', 'x'), hide=('Minimize', 'down'), front=('Switch to', 'win'),
             desktop=('Show the desktop', 'screen'), radio=('', 'set'), warm=('Night light', 'moon'), awake=('Keep awake', 'sun'), sleepmusic=('Stop the music later', 'moon'), lock=('Lock the PC', 'lock'),
             shot=('Screenshot', 'shot'), copytext=('Copy text from screen', 'scan'), circle=('Circle and ask', 'region'), find=('Name this song', 'song'), water=('Water', 'water'), look=('', 'set'), power=('Power', 'power'), full=('Fullscreen lyrics', 'lines'))
radios = dict(wifi='Wi-Fi', bt='Bluetooth', air='Airplane mode', hot='Hotspot', dark='Dark mode')
looks = dict(floaton='Mini player', wally='Wallpaper lyrics', tnote='App notifications', eyes='Eyes', ambrim='Edge light')
sites = dict(youtube='https://www.youtube.com', gmail='https://mail.google.com', chatgpt='https://chatgpt.com', github='https://github.com', whatsapp='https://web.whatsapp.com', instagram='https://www.instagram.com',
             insta='https://www.instagram.com', facebook='https://www.facebook.com', twitter='https://x.com', x='https://x.com', reddit='https://www.reddit.com', netflix='https://www.netflix.com', amazon='https://www.amazon.com',
             google='https://www.google.com', gemini='https://gemini.google.com', claude='https://claude.ai', maps='https://maps.google.com',
             drive='https://drive.google.com', linkedin='https://www.linkedin.com', discord='https://discord.com/app', telegram='https://web.telegram.org', spotify='https://open.spotify.com', wikipedia='https://www.wikipedia.org')
sites.update({'google maps': sites['maps'], 'google drive': sites['drive'], 'youtube music': 'https://music.youtube.com'})
alias = {'vs code': 'visual studio code', 'vscode': 'visual studio code', 'code': 'visual studio code', 'chrome': 'google chrome', 'edge': 'microsoft edge', 'files': 'file explorer', 'explorer': 'file explorer',
         'calc': 'calculator', 'cmd': 'command prompt', 'task manager': 'task manager', 'ppt': 'powerpoint', 'browser': 'google chrome'}
part = {'left': 'left', 'right': 'right', 'top': 'top', 'bottom': 'bottom', 'upar': 'top', 'neeche': 'bottom', 'niche': 'bottom', 'baaye': 'left', 'baye': 'left', 'daaye': 'right', 'daye': 'right', 'full': 'max', 'full screen': 'max',
        'fullscreen': 'max', 'full size': 'max', 'middle': 'mid', 'center': 'mid', 'centre': 'mid', 'beech': 'mid', 'bich': 'mid', 'top left': 'tl', 'top right': 'tr', 'bottom left': 'bl', 'bottom right': 'br'}

num = r'(\d+(?:\.\d+)?)'
span = r'(?:hours?|hrs?|h|ghant[ae]|minutes?|mins?|min|m|seconds?|secs?|sec|s)'
# The ways "do it" is said at the end of a Hinglish order.
kd = r'(?:\s+(?:kar|kr|karo|kro|kardo|krdo|karde|krde|karna|krna|do|de|dena|dijiye|laga|lga|lagao|lgao|lagado|lagade|jara|zara|na|ho|jaye))*'
fill = re.compile(r'^(?:(?:hey|ok|okay|please|plz|pls|zara|jara|bhai|yaar|can you|could you|deskhalo|island|and|aur|then|phir|fir|ab|now|also)\b[\s,]*)+|(?:[\s,]+(?:please|plz|pls|bhai|yaar|for me))+$', re.I)
tight = re.compile(r'\s*(?:[;\n]|,(?!\d)|\b(?:and then|then|phir se|phir|fir|uske baad)\b)\s*', re.I)
loose = re.compile(r'\s*(?:\b(?:and|aur|plus)\b|&|\+)\s*', re.I)


def secs_of(t):
    """'1 h 30 min', 'half an hour' or 'aadha ghanta' in seconds, 0 when there is no length of time."""
    t = t.lower()
    if re.search(r'\bhalf an? hour\b|\baadh[ae] ghant[ae]\b|\badha ghanta\b', t):
        return 1800.0
    t = re.sub(r'\b(?:an|a|one|ek)\s+(?=hour|ghanta|minute|min\b)', '1 ', t)
    n = 0.0
    for v, u in re.findall(num + r'\s*(' + span + r')\b', t):
        n += float(v) * (3600 if u[0] in 'hg' else 1 if u[0] == 's' else 60)
    return n


def plain(n):
    n = int(round(n))
    h, m, s = n // 3600, n % 3600 // 60, n % 60
    return ' '.join(x for x in (f'{h} h' if h else '', f'{m} min' if m else '', f'{s} s' if s else '') if x)


def off(t):
    return bool(re.search(r'\b(?:off|band|bandh|disable|hata|hatao|hatado|hatade|stop|mat)\b', t, re.I))


def step(k, a='', o='', **kv):
    return dict(k=k, a=a, o=str(o)[:120], st='wait', m='', **kv)


order_ai = '''You turn one spoken or typed request into steps for DeskHalo, a Windows app. The request may be English, Hindi, Hinglish or another language.
Reply with JSON only: {"steps":[{"k":"...","a":"...","b":"..."}],"say":"..."}.
Steps run in order. Use only these, with "a" and "b" as strings:
open a=app name | url a=https address | web a=words to search | page a=one of {pages} | song a=song, artist or mood, b="song" or "playlist" | music a=play, pause, next or prev |
volume a=0 to 100, "+10" or "-10" | mute a=on or off | bright a=0 to 100, "+10" or "-10" | timer a=seconds | watch | focus a=minutes | remind a=text, b=local time as YYYY-MM-DD HH:MM | task a=text | note a=text |
snap a=app name, b=one of left, right, top, bottom, tl, tr, bl, br, l3, m3, r3, max, mid | pair a=app names joined with | (2 to 4, puts them side by side and opens them when needed, so no separate open step) |
close a=app name | hide a=app name | front a=app name | desktop | radio a=wifi, bt, air, hot or dark, b=on or off | warm a=0 to 100 | awake a=on or off | sleepmusic a=minutes | lock | shot | copytext | water a=ml |
look a=one of floaton (mini player), wally (lyrics on the wallpaper), tnote (app notifications), eyes, ambrim (edge light), b=on or off | full | power a=sleep, shutdown or restart
Prefer an app from this list when it fits: {apps}.
Never add a step that was not asked for. If something cannot be done with these, leave it out and say so in "say" in at most 12 words, in the language of the request. Otherwise "say" is "".
If it is a question and not something to do, reply {"steps":[],"say":"ask"}. Now it is {now}.'''


class doer(QObject):
    chg = Signal()
    later = Signal(object)
    done = Signal(bool)

    st = prop(str, 'st', chg)
    steps = prop('QVariantList', 'steps', chg)
    said = prop(str, 'said', chg)
    msg = prop(str, 'msg', chg)
    question = Property(bool, lambda s: s.asked, notify=chg)
    kinds = Property('QVariantMap', lambda s: {k: list(v) for k, v in kinds.items()}, constant=True)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._st, s._steps, s._said, s._msg = '', [], '', ''
        s.gen, s.asked = 0, False
        s.later.connect(lambda f: f())

    # Understanding, on this PC

    def app(s, q):
        """The installed app a name means, or None."""
        q = fold(q.strip(' .!"\''))
        q = re.sub(r'\s+(?:app|ko|wala|window)$', '', re.sub(r'^(?:the|my|mera)\s+', '', q))
        if len(q) < 2:
            return None
        for name in dict.fromkeys((alias.get(q, q), q)):
            ws, got = name.split(), []
            for x in s.h.apps.wide():
                n = score(name, ws, fold(x['n']))
                if n >= 50:
                    got.append((-n, len(x['n']), x['n'], x))
            if got:
                return min(got, key=lambda g: g[:3])[3]
        return None

    def named(s, q):
        x = s.app(q)
        return x['n'] if x else q.strip(' .!"\'')

    def opened(s, q):
        """'open ...': an app, a page of DeskHalo, or a site."""
        q = re.sub(r'^(?:the|my|mera)\s+', '', q.strip(' .!"\''), flags=re.I)
        if not q or len(q) > 60:
            return None
        f = fold(q)
        m = re.fullmatch(r'(?:https?://)?((?:[\w-]+\.)+[a-z]{2,}(?:/\S*)?)', q, re.I)
        if m:
            return step('url', 'https://' + m.group(1), m.group(1))
        x = s.app(q)
        if x:
            return step('open', x['p'], x['n'])
        f2 = re.sub(r'\s+(?:page|tab|settings?)$', '', f)
        sett = f != f2 and 'setting' in f
        for table, k in (((secs, 'set'), (pages, 'page')) if sett else ((pages, 'page'), (secs, 'set'))):
            for key, name, _ in table:
                if f2 in (name.lower(), fold(tr(name)), key):
                    return step(k, key, name, loc=True)
        if f in ('setting', 'settings', 'deskhalo settings'):
            return step('set', 'general', 'General', loc=True)
        if f in sites:
            return step('url', sites[f], q)
        return None

    def one(s, t):
        """One order as a list of steps, None when it is not understood."""
        t = fill.sub('', t.strip(' .!')).strip(' .!')
        if not t:
            return []
        f = t.lower()
        full, find = (lambda p: re.fullmatch(p, t, re.I)), (lambda p: re.search(p, t, re.I))
        if not full(r'.{1,400}'):
            return None

        # Things with a text of their own go first: their words may look like any other order.
        m = full(r'(?:add |new |naya )?(?:a )?(?:task|todo|to-do)\b\s*[: -]*\s*(.+)') or full(r'add (.+?) to (?:my )?(?:tasks?|to-?do(?: list)?|list)') or full(r'(.+?) (?:task|todo|list) (?:me|mein|main) (?:daal|dal|add|likh)\w*' + kd)
        if m:
            return [step('task', m.group(1), m.group(1))]
        m = full(r'(?:note down|note|take a note|write down|likh lo|likho|likh)\b\s*[: -]*\s*(.+)') or full(r'(.+?) (?:note|likh)(?: lo| le| do| de)?' + kd)
        if m and len(m.group(1)) > 1:
            return [step('note', m.group(1), m.group(1))]
        m = full(r'remind me\s+(?:to |about |that )?(.+)') or full(r'(.+?)\s*(?:yaad (?:dila|dilana|dilao|dila dena|dila do|dila de|dilwana|kara|karana)\w*)' + kd) or full(r'(?:yaad (?:dila|dilana|dilao|kara)\w*)' + kd + r'\s+(.+)')
        if m:
            x, n = m.group(1), secs_of(m.group(1))
            if n and find(r'\b(?:in|after|baad|me|mein)\b'):
                x = re.sub(r'(?:\b(?:in|after)\s+)?(?:half an? hour|aadh[ae] ghant[ae]|(?:an?|one|ek)\s+(?:hour|ghanta|min\w*)|(?:' + num + r'\s*' + span + r'\b\s*)+)(?:\s*(?:baad|me|mein)\b)?', ' ', x, flags=re.I)
                at = time.time() + n
            else:
                from .todo import parse
                r = parse(x)
                if not r['due'] or not r['tm']:
                    return None
                x, at = r['t'], r['due']
            x = re.sub(r'^(?:to|that|ki|ke)\s+|\s+(?:to|ka|ki|ke|ko|ke liye)$', '', re.sub(r'\s+', ' ', x).strip(' ,'), flags=re.I) or tr('Reminder')
            return [step('remind', x, x, at=at)]

        n = secs_of(t)
        if find(r'\bstop\s?watch\b'):
            return [step('watch', '', tr('Start'))]
        if n and find(r'\b(?:stop|band|pause|sleep timer)\b') and find(r'\b(?:music|song|gaan[ae]|gan[ae]|sleep timer)\b'):
            return [step('sleepmusic', max(1, round(n / 60)), plain(n))]
        if find(r'\btimer\b'):
            return [step('timer', n, plain(n))] if n else None
        if find(r'\b(?:focus|pomodoro)\b') and (n or full(r'(?:start |begin )?(?:the |a )?(?:focus|pomodoro)(?: mode| session| timer)?(?: on| start| shuru| chalu)?' + kd)):
            return [step('focus', round(n / 60) or int(s.h.cfg.value('pfocus') or 25), plain(n or 60 * int(s.h.cfg.value('pfocus') or 25)))]

        up = bool(find(r'\b(?:up|louder|increase|raise|badha|bada|badhao|bdha|bdhao|zyada|jyada|tez|brighter)\b'))
        down = bool(find(r'\b(?:down|lower|decrease|reduce|quieter|kam|ghata|ghatao|dheere|dheema|dimmer)\b'))
        for k, words in (('volume', r'\b(?:volume|awaa?z|sound)\b'), ('bright', r'\b(?:brightness|roshni)\b')):
            if find(words) or (k == 'volume' and full(r'(?:make it )?(?:louder|quieter)')):
                m = find(num + r'\s*(?:%|percent|pe|par|to|kar|kr|$)')
                if m and not ((up or down) and find(r'\bby\b')):
                    v = min(100, float(m.group(1)))
                    return [step(k, str(int(v)), f'{int(v)}%')]
                if up or down:
                    d = int(float(m.group(1))) if m else 15
                    return [step(k, f'{"+" if up else "-"}{d}', f'{"+" if up else "-"}{d}%')]
                if find(r'\b(?:full|max|maximum|poora|pura)\b'):
                    return [step(k, '100', '100%')]
                if k == 'volume' and find(r'\b(?:off|band|mute)\b'):
                    return [step('mute', 'on', tr('Off'))]
                return None
        if full(r'(?:un ?mute|mute off)(?: (?:the )?(?:pc|sound|audio|volume))?' + kd):
            return [step('mute', 'off', tr('On'))]
        if full(r'mute(?: (?:the )?(?:pc|sound|audio|volume|everything))?' + kd):
            return [step('mute', 'on', tr('Off'))]

        no = off(f)
        word = tr('Off') if no else tr('On')
        for k, p in (('dark', r'\bdark (?:mode|theme)\b'), ('wifi', r'\bwi-?fi\b'), ('bt', r'\bbluetooth\b'), ('air', r'\b(?:airplane|aeroplane|flight) mode\b'), ('hot', r'\bhotspot\b')):
            if find(p):
                return [step('radio', k, radios[k], b='off' if no else 'on', loc=True, w=word)]
        if find(r'\blight (?:mode|theme)\b'):
            return [step('radio', 'dark', radios['dark'], b='on' if no else 'off', loc=True, w=tr('On') if no else tr('Off'))]
        if find(r'\bnight ?light\b'):
            m = find(num)
            v = 0 if no else int(min(100, float(m.group(1)))) if m else 40
            return [step('warm', v, f'{v}%')]
        for k, p in (('wally', r'\bwallpaper\b.*\blyrics\b|\blyrics\b.*\bwallpaper\b|\bdesktop lyrics\b'), ('floaton', r'\b(?:mini|floating) player\b'), ('tnote', r'\bnotifications?\b'), ('ambrim', r'\bedge light\b')):
            if find(p) and (no or find(r'\b(?:on|show|start|enable|chalu|dikha\w*|laga\w*|lga\w*|kar|kr|karo|kro|open|khol\w*)\b') or full(p)):
                if k == 'tnote' and not (no or find(r'\b(?:on|enable|chalu)\b')):
                    break
                return [step('look', k, looks[k], b='off' if no else 'on', loc=True, w=word)]
        if find(r'\b(?:keep|stay) (?:the pc |my pc |it )?awake\b') or full(r'(?:pc |computer )?(?:ko )?(?:sone|sleep) mat (?:de|do|dena|hone)\w*(?: (?:de|dena|do))?'):
            return [step('awake', 'on', '')]
        if full(r'(?:lock|lock (?:the |my )?(?:pc|computer|laptop|screen)|(?:pc|computer|laptop) (?:ko )?lock)' + kd):
            return [step('lock')]
        if full(r'(?:take |le |ek )?(?:a )?screen ?shot(?: le| lo| le lo| le le| of the screen)?' + kd):
            return [step('shot')]
        if full(r'copy (?:the )?text from (?:the )?screen'):
            return [step('copytext')]
        if full(r'(?:shut ?down|turn off|band)(?: (?:the |my )?(?:pc|computer|laptop))|(?:pc|computer|laptop) (?:ko )?(?:band|off|shut ?down)' + kd + r'|shut ?down'):
            return [step('power', 'shutdown', tr('Shut down'))]
        if full(r'(?:restart|reboot)(?: (?:the |my )?(?:pc|computer|laptop))?|(?:pc|computer|laptop) (?:ko )?(?:restart|reboot)' + kd):
            return [step('power', 'restart', tr('Restart'))]
        if full(r'(?:put (?:the |my )?(?:pc|computer|laptop) to )?sleep(?: (?:the |my )?(?:pc|computer|laptop))?|(?:pc|computer|laptop) (?:ko )?(?:sleep|sula)(?: mode)?(?: me| mein)?(?: daal| dal)?' + kd):
            return [step('power', 'sleep', tr('Sleep'))]
        if full(r'(?:show (?:the )?desktop|minimi[sz]e (?:all|everything|all windows)|sab(?: windows?)? (?:minimi[sz]e|chhoti|chhupa|hata)\w*' + kd + r'|desktop dikha\w*' + kd + r')'):
            return [step('desktop')]
        m = full(num + r'\s*ml(?: (?:water|paani|pani))?(?:\s+\w+){0,4}') or (find(r'\b(?:water|paani|pani)\b') and find(num + r'\s*ml\b'))
        if m:
            return [step('water', int(float(m.group(1))), f'{int(float(m.group(1)))} ml')]
        if full(r'(?:i )?(?:drank|had) (?:a glass of |some )?water|(?:paani|pani) (?:pi|pee) (?:liya|lia|li)|log (?:a glass of )?water'):
            return [step('water', int(s.h.cfg.value('wcup') or 250), f'{int(s.h.cfg.value("wcup") or 250)} ml')]
        if full(r'(?:open |show |start )?(?:full ?screen (?:lyrics|music|player)|lyrics full ?screen)(?: open| khol\w*| dikha\w*)?' + kd):
            return [step('full')]
        if full(r'circle (?:and|to) (?:ask|search)|circle to search'):
            return [step('circle')]
        if full(r'(?:what(?:\'?s| is)?|which|name|find|detect|recogni[sz]e|identify|shazam)(?: (?:the|this|that|is|name|of|song|music|track|playing|gaana|gana))*(?: (?:song|music|track|gaana|gana))(?: (?:is|this|that|playing|now|name))*|shazam(?: (?:it|this))?|(?:ye|yeh|yah|wo|vo)?\s*(?:kaun ?sa|konsa|kon ?sa|kounsa) (?:gaana|gana|song|music)(?: (?:h|hai|he|hain|chal raha|baj raha))*|(?:ye|yeh|is) (?:gaana|gana|gaane|gane|song)(?: (?:ka|kaun ?sa|konsa|kon ?sa|naam|name|kya))+(?: (?:h|hai|he|bata\w*))*'):
            return [step('find')]

        tune = r'(?:the |my |this )?(?:music|songs?|gaan[aeo]|gan[ae]|playback|spotify)'
        if full(r'(?:pause|stop)(?: ' + tune + r')?|' + tune + r' (?:ko )?(?:pause|stop|band|rok)\w*' + kd):
            return [step('music', 'pause', tr('Pause'))]
        if full(r'play|(?:play|resume|continue) ' + tune + r'|(?:play )?(?:some )?music|' + tune + r' (?:chala|baja|chalu|play|start|resume)\w*' + kd):
            return [step('music', 'play', tr('Play'))]
        if full(r'(?:next|skip|agla|agle)(?: ' + tune + r'| one| track)?' + kd + r'|skip this(?: song)?|(?:gaana|song) (?:badal|change|next)\w*' + kd):
            return [step('music', 'next', tr('Next song'))]
        if full(r'(?:previous|prev|last|pichh?la|pichh?le)(?: ' + tune + r'| one| track)?' + kd):
            return [step('music', 'prev', tr('Previous song'))]
        m = full(r'play (?:some |the song |song |the )?(.+?)(?: on spotify)?') or full(r'(.+?) (?:chala|baja|bja|chla|sunao|suna|play)(?:o|do|de|na|dena| do| de| dena| kar| kr| karo| kardo| krde)*' + r'(?:\s+(?:na|jara|zara))?')
        if m and len(m.group(1)) > 1 and m.group(1).lower() != 'store':
            q = re.sub(r'\s+(?:ka|ke|ki|wala|wale)?\s*(?:gaan[ae]|gan[ae]|songs?|music)$', '', m.group(1), flags=re.I).strip()
            x = s.app(q) if not t.lower().startswith('play') else None
            if x:
                return [step('open', x['p'], x['n'])]
            mood = bool(re.search(r'\b(?:lo-?fi|chill|party|workout|gym|sad|romantic|focus|study|sleep|playlist|mix|hits|jazz|phonk|bhajan|ghazal|relax\w*|songs|gaane|gane)\b', m.group(1), re.I))
            return [step('song', q or m.group(1), q or m.group(1), b='playlist' if mood else 'song')]

        m = full(r'(?:put |place |open |snap |keep )?(.+?)[\s,]+(?:side by side|aas ?paas|ek saath|saath saath|sath sath|split(?: screen)?)(?: me| mein| pe)?(?: (?:laga|lga|rakh|rkh|khol|kar|kr|open|put|dikha)\w*)?' + kd)
        if m:
            ns = [x for x in re.split(r'\s*(?:,|&|\+|\b(?:and|aur|with|plus)\b)\s*', m.group(1), flags=re.I) if x]
            if 2 <= len(ns) <= 4:
                ns = [s.named(re.sub(r'\s+ko$', '', x)) for x in ns]
                return [step('pair', '|'.join(ns), ' + '.join(ns))]
        ps = '|'.join(sorted(part, key=len, reverse=True))
        m = (full(r'(?:put|move|snap|place|keep|send|make)\s+(.+?)\s+(?:(?:to|on|in|at) )?(?:the )?(' + ps + r')(?: (?:half|side))?')
             or full(r'(.+?)\s+(?:ko )?(' + ps + r')(?: (?:half|side))?(?: (?:me|mein|main|pe|par|ko))?(?: (?:laga|lga|rakh|rkh|bhej|kar|kr|dal|daal|le ja)\w*)' + kd))
        if m:
            x = s.named(re.sub(r'^(?:open)\s+|\s+ko$', '', m.group(1), flags=re.I))
            return [step('snap', x, x, b=part[m.group(2).lower()])]
        m = full(r'(close|minimi[sz]e|hide|switch to|go to|bring up)\s+(.+)') or full(r'(.+?)\s+(?:ko )?(close|minimi[sz]e|hide|band|chhota|hatao|hata|bandh)' + kd)
        if m:
            a, b = m.group(1), m.group(2)
            verb, x = (a.lower(), b) if re.match(r'(?:close|minimi|hide|switch|go to|bring)', a, re.I) else (b.lower(), a)
            k = 'close' if verb.startswith(('close', 'band')) else 'front' if verb.startswith(('switch', 'go', 'bring')) else 'hide'
            x = s.named(x)
            if len(x) < 40:
                return [step(k, x, x)]
        m = full(r'(?:google|search(?: the web)?(?: for)?|look up)\s+(.+)') or full(r'(.+?)\s+(?:search|google)' + kd)
        if m:
            return [step('web', m.group(1), m.group(1))]
        m = full(r'(?:open(?: up)?|launch|start|run|go to|kholo|khol)\s+(.+)') or full(r'(.+?)\s+(?:khol|kholo|kholna|kholdo|kholde|open|launch|chalu|start)' + kd)
        if m:
            q = re.sub(r'\s+ko$', '', m.group(1), flags=re.I)
            x = s.opened(q)
            if x:
                return [x]
            xs = [s.opened(y) for y in loose.split(q) if y]
            return xs if len(xs) > 1 and all(xs) else None
        return None

    def read(s, text):
        """The whole line as steps, None when a part of it needs Gemini."""
        out = []
        for a in tight.split(text.strip()):
            if not a:
                continue
            bits = [b for b in loose.split(a) if b]
            whole = s.one(a)
            # "milk and eggs" belongs to one task, "play lofi and start a focus" is two orders.
            if whole and (len(bits) < 2 or whole[0]['k'] in ('task', 'note', 'remind')):
                out += whole
                continue
            got = [s.one(b) for b in bits] if len(bits) > 1 else [None]
            if all(got):
                out += [x for g in got for x in g]
                continue
            # "chrome aur code side by side aur lofi chala": names join up with what follows until they make sense.
            run, i = [], 0
            while i < len(bits):
                for j in range(i + 1, len(bits) + 1):
                    x = s.one(' and '.join(bits[i:j])) if j - i < len(bits) else None
                    if x:
                        run += x
                        i = j
                        break
                else:
                    break
            if i < len(bits):
                run = whole
            if not run:
                return None
            out += run
        return out[:most] or None

    @Slot(str, result=str)
    def hint(s, text):
        """What a typed line would do, for the search page. Empty when it is not an order."""
        if len(text) < 4 or len(text) > 300 or not s.h.cfg.value('wtell'):
            return ''
        try:
            got = s.read(text)
        except Exception as e:
            log.debug('order: %s', e)
            return ''
        return ' · '.join(' '.join(y for y in (tr(kinds[x['k']][0]) if kinds[x['k']][0] else '', tr(x['o']) if x.get('loc') else x['o'], x.get('w', '')) if y) for x in got) if got else ''

    def could(s, text):
        """Long enough to be an order Gemini could work out."""
        return bool(s.h.cfg.value('wtell')) and s.h.ask.gem() is not None and len(text.split()) >= 3

    # Understanding, with Gemini

    def think(s, text, g):
        names = [x['n'] for x in s.h.apps.all][:180]
        pg = ', '.join(k for k, _, _ in pages)
        sysx = order_ai.replace('{pages}', pg).replace('{apps}', ', '.join(names)).replace('{now}', time.strftime('%A %Y-%m-%d %H:%M'))
        body = dict(systemInstruction=dict(parts=[dict(text=sysx)]), contents=[dict(role='user', parts=[dict(text=text[:1000])])], generationConfig=dict(temperature=0, responseMimeType='application/json'))
        why, got, say = '', None, ''
        gm = s.h.ask.gem()
        try:
            t = s.h.ask.attempt(gm, body, lambda c, b: c.once(b, timeout=30), lambda n: None)[1]
            got, say = s.clean(json.loads(re.sub(r'^```\w*\s*|\s*```$', '', t.strip())))
        except ValueError:
            why = 'That could not be turned into steps. Try saying it another way'
        except Exception as e:
            why = gm.why(e)
        s.later.emit(lambda: s.thought(g, got, say, why))

    def clean(s, j):
        """Only known steps with sensible values get through."""
        out = []
        for x in (j.get('steps') if isinstance(j, dict) else None) or []:
            if not isinstance(x, dict):
                continue
            k, a, b = str(x.get('k', '')), str(x.get('a') or '').strip()[:400], str(x.get('b') or '').strip()[:60]
            try:
                y = s.fit(k, a, b)
            except (ValueError, KeyError):
                y = None
            if y:
                out.append(y)
        return out[:most], str((j.get('say') if isinstance(j, dict) else '') or '')[:160]

    def fit(s, k, a, b):
        if k == 'open':
            return s.opened(a)
        if k == 'url':
            return step('url', a, re.sub(r'^https?://(?:www\.)?', '', a)) if re.match(r'https?://[\w.-]+\.\w', a) else None
        if k == 'page':
            return next((step('page', key, n, loc=True) for key, n, _ in pages if key == a), None)
        if k in ('web', 'task', 'note'):
            return step(k, a, a) if a else None
        if k == 'song':
            return step(k, a, a, b='playlist' if b == 'playlist' else 'song') if a else None
        if k == 'music':
            return step(k, a, tr(dict(play='Play', pause='Pause', next='Next song', prev='Previous song')[a]))
        if k in ('volume', 'bright'):
            v = int(float(a))
            rel = a[0] in '+-'
            v = max(-100 if rel else 0, min(100, v))
            return step(k, f'{v:+d}' if rel else str(v), f'{v:+d}%' if rel else f'{v}%')
        if k in ('mute', 'awake'):
            return step(k, 'off' if a == 'off' else 'on', (tr('On') if a == 'off' else tr('Off')) if k == 'mute' else tr('Off') if a == 'off' else '')
        if k == 'timer':
            n = min(86400.0, float(a))
            return step(k, n, plain(n)) if n > 0 else None
        if k in ('focus', 'sleepmusic'):
            n = max(1, min(240, int(float(a))))
            return step(k, n, plain(n * 60))
        if k == 'remind':
            at = time.mktime(time.strptime(b, '%Y-%m-%d %H:%M'))
            return step(k, a, a, at=at) if a and at > time.time() - 60 else None
        if k == 'snap':
            return step(k, s.named(a), s.named(a), b=b) if a and b in zones else None
        if k == 'pair':
            ns = [s.named(x) for x in a.split('|') if x.strip()][:4]
            return step(k, '|'.join(ns), ' + '.join(ns)) if len(ns) > 1 else None
        if k in ('close', 'hide', 'front'):
            return step(k, s.named(a), s.named(a)) if a else None
        if k == 'radio':
            return step(k, a, radios[a], b='off' if b == 'off' else 'on', loc=True, w=tr('Off') if b == 'off' else tr('On'))
        if k == 'look':
            return step(k, a, looks[a], b='off' if b == 'off' else 'on', loc=True, w=tr('Off') if b == 'off' else tr('On'))
        if k == 'warm':
            v = max(0, min(100, int(float(a))))
            return step(k, v, f'{v}%')
        if k == 'water':
            v = max(10, min(3000, int(float(a))))
            return step(k, v, f'{v} ml')
        if k == 'power':
            return step(k, a, tr(dict(sleep='Sleep', shutdown='Shut down', restart='Restart')[a]))
        if k in ('watch', 'desktop', 'lock', 'shot', 'copytext', 'full'):
            return step(k)
        return None

    def thought(s, g, got, say, why):
        if g != s.gen:
            return
        if why or not got:
            s._st, s._steps = 'no', []
            s._msg = tr(why) if why else tr('That is a question. Ask can answer it') if say == 'ask' else say or tr('DeskHalo cannot do that yet')
            s.asked = not why and say == 'ask'
            s.chg.emit()
            return
        s._msg = say
        s.set(got, True)

    # Running

    def set(s, got, ai=False):
        s._steps = got
        # Closing something Gemini chose, and turning off the PC, wait for a yes.
        if any(x['k'] == 'power' or (ai and x['k'] == 'close') for x in got):
            s._st = 'sure'
            s.chg.emit()
        else:
            s.sure()

    @Slot(str)
    def tell(s, text):
        text = re.sub(r'\s+', ' ', text).strip()
        if not text:
            return
        s.gen += 1
        s.asked = False
        s._said, s._msg, s._steps = text, '', []
        try:
            got = s.read(text)
        except Exception as e:
            log.warning('order not read: %s', e)
            got = None
        if got:
            s.set(got)
            return
        if s.h.ask.gem() is None:
            s._st, s._msg = 'no', tr('Add a free Gemini key in Ask, and DeskHalo understands longer requests too')
            s.chg.emit()
            return
        s._st = 'think'
        s.chg.emit()
        threading.Thread(target=s.think, args=(text, s.gen), name='doer', daemon=True).start()

    @Slot()
    def sure(s):
        s._st = 'run'
        s.chg.emit()
        QTimer.singleShot(260, lambda g=s.gen: s.next(g, 0))

    @Slot()
    def clear(s):
        s.gen += 1
        s._st, s._steps, s._msg, s._said = '', [], '', ''
        s.chg.emit()

    @Slot()
    def toask(s):
        """The words go to Ask, which answers questions."""
        t = s._said
        s.clear()
        s.h.islandpage.emit('ask')
        s.h.ask.send(t)

    def mark(s, i, st, m=''):
        r = list(s._steps)
        r[i] = dict(r[i], st=st, m=m)
        s._steps = r
        s.chg.emit()

    def next(s, g, i):
        if g != s.gen:
            return
        if i >= len(s._steps):
            bad = sum(x['st'] == 'bad' for x in s._steps)
            s._st = 'done'
            s.chg.emit()
            s.done.emit(not bad)
            return
        s.mark(i, 'run')
        t0, once = time.monotonic(), [False]

        def end(ok=True, m=''):
            # Each step stays visible for a moment, so the ticks can be followed.
            if g != s.gen or once[0]:
                return
            once[0] = True
            QTimer.singleShot(max(0, int(340 - (time.monotonic() - t0) * 1000)), lambda: g == s.gen and (s.mark(i, 'ok' if ok else 'bad', m), s.next(g, i + 1)))
        x = s._steps[i]
        try:
            if s.demo:
                QTimer.singleShot(420, end)
            else:
                getattr(s, 'do_' + x['k'])(x, end)
        except Exception as e:
            log.warning('step %s failed: %s', x['k'], e)
            end(False, tr('This did not work'))

    def do_open(s, x, end):
        end(bool(s.h.apps.run(x['a'])), '')

    def do_url(s, x, end):
        end(QDesktopServices.openUrl(QUrl(x['a'])))

    def do_web(s, x, end):
        end(QDesktopServices.openUrl(QUrl('https://www.google.com/search?q=' + urllib.parse.quote(x['a']))))

    def do_page(s, x, end):
        end()
        QTimer.singleShot(900, lambda: s.h.islandpage.emit(x['a']))

    def do_set(s, x, end):
        s.h.act('prefs:' + x['a'])
        end()

    def do_music(s, x, end):
        m, a = s.h.media, x['a']
        if not m._has:
            return end(False, tr('Nothing is playing'))
        if a in ('next', 'prev'):
            getattr(m, a)()
        elif bool(m._play) != (a == 'play'):
            m.tog()
        end()

    def do_song(s, x, end):
        q, nu = x['a'], s.h.nextup
        if nu._linked:
            def go():
                try:
                    s.spotify(q, x.get('b') == 'playlist')
                    s.later.emit(end)
                except Exception as e:
                    log.info('song: %s', str(e)[:120])
                    m = nu.why(e) if not isinstance(e, LookupError) else tr('Nothing found')
                    s.later.emit(lambda: s.find_song(q, end, m))
            threading.Thread(target=go, name='doersong', daemon=True).start()
        else:
            s.find_song(q, end, '')

    def find_song(s, q, end, why):
        """Without a linked Spotify no app may start a song, so the results open and one press is left."""
        if s.app('spotify') and win.run('spotify:search:' + urllib.parse.quote(q)):
            return end(True, why or tr('Found in Spotify. Press play there'))
        end(QDesktopServices.openUrl(QUrl('https://music.youtube.com/search?q=' + urllib.parse.quote(q))), tr('Found on YouTube Music. Press play there'))

    def spotify(s, q, many):
        nu = s.h.nextup

        def put(way, path, body):
            rq = urllib.request.Request('https://api.spotify.com/v1' + path, method=way, data=json.dumps(body).encode(), headers={'Authorization': 'Bearer ' + nu.grant(), 'Content-Type': 'application/json'})
            urllib.request.urlopen(rq, timeout=10).read()
        k = 'playlist' if many else 'track'
        rows = [r for r in ((nu.call('GET', '/search', q=q, type=k, limit=5).get(k + 's') or {}).get('items') or []) if r]
        if not rows:
            raise LookupError(q)
        body = dict(context_uri=rows[0]['uri']) if many else dict(uris=[rows[0]['uri']])
        try:
            put('PUT', '/me/player/play', body)
            return
        except urllib.error.HTTPError as e:
            if e.code != 404:
                from .nextup import nope
                raise nope(e.code)
        # No player is awake: open Spotify, wait for it and hand it the song.
        win.run('spotify:')
        for _ in range(12):
            time.sleep(1)
            ds = [d for d in nu.call('GET', '/me/player/devices').get('devices') or [] if d.get('type') == 'Computer' and d.get('id')]
            if ds:
                put('PUT', '/me/player/play?device_id=' + urllib.parse.quote(ds[0]['id']), body)
                return
        from .nextup import nope
        raise nope(404)

    def level(s, a, cur):
        return max(0.0, min(1.0, cur + float(a) / 100 if a[0] in '+-' else float(a) / 100))

    def do_volume(s, x, end):
        v = s.level(x['a'], s.h.vol._v)
        if s.h.vol._mute and v > 0:
            s.h.vol.tog()
        s.h.vol.set(v)
        end()

    def do_mute(s, x, end):
        if bool(s.h.vol._mute) != (x['a'] == 'on'):
            s.h.vol.tog()
        end()

    def do_bright(s, x, end):
        v = s.h.bri._v
        if v is None or v < 0:
            return end(False, tr('This screen does not let apps change its brightness'))
        s.h.bri.set(s.level(x['a'], v / 100))
        end()

    def do_timer(s, x, end):
        s.h.tmr.go(float(x['a']))
        end()

    def do_watch(s, x, end):
        s.h.tmr.up()
        end()

    def do_focus(s, x, end):
        s.h.live.focuson(int(x['a']), s.h.live._focus.get('sound', ''))
        end()

    def do_remind(s, x, end):
        s.h.rem.add(x['a'], float(x['at']), '')
        t = time.localtime(x['at'])
        end(True, time.strftime('%H:%M', t) if s.h.cfg.value('h24') else time.strftime('%I:%M %p', t).lstrip('0'))

    def do_task(s, x, end):
        end(bool(s.h.todo.add(x['a'])))

    def do_note(s, x, end):
        s.h.phone('note', x['a'])
        end()

    def do_sleepmusic(s, x, end):
        s.h.phone('sleep', x['a'])
        end()

    def do_water(s, x, end):
        s.h.water.add(int(x['a']))
        end()

    def do_warm(s, x, end):
        s.h.ctl('warm', x['a'] / 100)
        end()

    def do_awake(s, x, end):
        if bool(s.h._awake) != (x['a'] == 'on'):
            s.h.act('awake')
        end()

    def do_radio(s, x, end):
        q, k, want = s.h.qs, x['a'], x['b'] == 'on'
        if q.st.get(k) == (1 if want else 0):
            return end()

        def go():
            try:
                if k == 'dark':
                    q.setdark(want)
                elif k == 'hot':
                    q.sethot(want)
                else:
                    q.setradio(k, want)
                q.scan()
                s.later.emit(end)
            except Exception as e:
                m = str(e)[:90] or 'Windows did not allow this'
                s.later.emit(lambda: end(False, tr(m)))
        threading.Thread(target=go, name='doerswitch', daemon=True).start()

    def do_look(s, x, end):
        s.h.put(x['a'], x['b'] == 'on')
        end()

    def do_full(s, x, end):
        end()
        QTimer.singleShot(900, lambda: s.h.act('ambient'))

    def soon(s, what, end):
        # The island is on the screen, so it closes before a picture is taken.
        end()
        QTimer.singleShot(400, s.clear)
        QTimer.singleShot(1100, what)

    def do_shot(s, x, end):
        s.soon(lambda: s.h.act('shot'), end)

    def do_copytext(s, x, end):
        s.soon(lambda: s.h.act('ocr'), end)

    def do_circle(s, x, end):
        s.soon(lambda: s.h.act('circle'), end)

    def do_find(s, x, end):
        if not s.h.cfg.value('wsong'):
            return end(False, tr('Song finder is off. Turn it on in Settings › Widgets'))
        s.soon(s.h.hear.tog, end)

    def do_lock(s, x, end):
        end()
        QTimer.singleShot(900, win.lock)

    def do_power(s, x, end):
        end()
        QTimer.singleShot(1200, lambda: s.h.ctl('power', x['a']))

    def do_desktop(s, x, end):
        win.typed(key='win+d')
        end()

    # Windows of other apps

    def wnds(s, name):
        """Open windows of an app, the newest first."""
        n = fold(name)
        ws = [w for w in re.split(r'[^\w]+', n) if len(w) > 1 and w not in ('google', 'microsoft', 'app', 'the')] or [n]
        x = s.app(name)
        exe = ''
        if x and x['p'].lower().endswith('.exe'):
            exe = re.split(r'[\\/]', x['p'])[-1][:-4].lower()
        out = []
        for w in pc.windows():
            a, t = fold(w['a']), fold(w['t'])
            tail = t.split(' - ')[-1]
            pts = 3 if exe and a == exe else 2 if all(k in tail for k in ws) or n.replace(' ', '') == a or a in ws else 1 if all(k in t or k in a for k in ws) else 0
            if pts:
                out.append((-pts, w))
        return [w for _, w in sorted(out, key=lambda g: g[0])]

    def when(s, names, then, end, t0=None, seen=None):
        """Waits until every app has a window, opening those that have none."""
        seen = {} if seen is None else seen
        first, t0 = t0 is None, t0 or time.monotonic()
        used = set()
        for i, n in enumerate(names):
            w = next((w for w in s.wnds(n) if w['h'] not in used), None)
            if w:
                seen[i] = w['h']
                used.add(w['h'])
            elif first:
                x = s.app(n)
                if not x or not s.h.apps.run(x['p']):
                    return end(False, tr('Not open, and no app with that name: ') + n)
        if len(seen) == len(names):
            # A new window needs a moment before it accepts a size.
            QTimer.singleShot(0 if first else 700, lambda: then([seen[i] for i in range(len(names))]))
        elif time.monotonic() - t0 > 20:
            end(False, tr('It took too long to open'))
        else:
            QTimer.singleShot(350, lambda g=s.gen: g == s.gen and s.when(names, then, end, t0, seen))

    def do_snap(s, x, end):
        def go(hs):
            ok = s.h.tile.put(int(hs[0]), x['b'])
            pc.wact(int(hs[0]), 'focus')
            end(ok, '' if ok else tr('That window cannot be moved'))
        s.when([x['a']], go, end)

    def do_pair(s, x, end):
        def go(hs):
            from .tile import u
            mon = u.MonitorFromWindow(int(hs[0]), 2)
            ok = [s.h.tile.put(int(a), z, mon) for a, z in zip(hs, sets[len(hs)])]
            for a in reversed(hs):
                pc.wact(int(a), 'focus')
            end(all(ok), '' if all(ok) else tr('That window cannot be moved'))
        s.when(x['a'].split('|'), go, end)

    def each(s, x, end, a, all_=True):
        ws = s.wnds(x['a'])
        if not ws:
            return end(False, tr('It is not open'))
        for w in ws if all_ else ws[:1]:
            pc.wact(w['h'], a)
        end()

    def do_close(s, x, end):
        s.each(x, end, 'close')

    def do_hide(s, x, end):
        s.each(x, end, 'min')

    def do_front(s, x, end):
        s.each(x, end, 'focus', False)
