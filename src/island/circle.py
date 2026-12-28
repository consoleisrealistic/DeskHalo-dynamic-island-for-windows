"""Circle something on the screen and ask what it is. The picture goes to Gemini only when you circle, and is not kept."""
import re
import base64
import logging
import threading
import urllib.parse

from PySide6.QtCore import QObject, Signal, Slot, QUrl
from PySide6.QtGui import QDesktopServices, QImage

from .base import prop
from .lang import tr
from . import lang
from .lens import png, winocr

log = logging.getLogger('island.circle')

how = '''The person drew a circle around something on their screen, and this picture is that part. Say what matters about it, right away:
- a thing, place, animal, plant, logo: what it is, and the one or two facts people want. For a product also the usual price range. Never name a person from their face.
- text in another language: the translation first, then a short note if needed.
- an error or a setting: what it means and the exact fix, as short steps.
- code, maths or a table: what it does, or the worked-out answer.
- a joke or a meme: why it is funny.
Write in {lang}. The first line is a title of at most 6 words, without marks. Then at most 70 words of plain text; **bold** and short "- " lists are fine.
The last line is exactly: SEARCH: and the best web search for it. If you are not sure what it is, say so and give your best guess.'''


class circle(QObject):
    chg = Signal()
    want = Signal()
    shut = Signal()
    got = Signal(object)

    st = prop(str, 'st', chg)
    title = prop(str, 'title', chg)
    text = prop(str, 'text', chg)
    msg = prop(str, 'msg', chg)
    words = prop(str, 'words', chg)
    asks = prop('QVariantList', 'asks', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s.img, s.talk, s.hunt, s.job = None, [], '', 0
        s.off = threading.Event()
        s._st = s._title = s._text = s._msg = s._words = ''
        s._asks = []
        s.got.connect(lambda f: f())

    def stop(s):
        s.off.set()

    def start(s, img):
        """A new circle: forget the last one and look at this picture."""
        s.close()
        s.img = QImage(img)
        s.read()
        if s.demo:
            return
        if s.h.ask.gem() is None:
            s._st, s._msg = 'text', tr('Add a free Gemini key in Settings › Ask & Translate and this tells you what you circled')
            s.chg.emit()
            return
        b = base64.b64encode(png(s.img)).decode()
        s.talk = [dict(role='user', parts=[dict(inline_data=dict(mime_type='image/png', data=b)), dict(text='What is this?')])]
        s.go()

    def read(s):
        """The words in the picture, read by Windows on this PC."""
        job, img = s.job, QImage(s.img)

        def work():
            try:
                t = winocr(img)[0].strip()
            except Exception as e:
                log.info('no text read: %s', e)
                t = ''
            s.got.emit(lambda: job == s.job and (setattr(s, '_words', t), s.chg.emit()))
        threading.Thread(target=work, name='circletext', daemon=True).start()

    def go(s):
        s.job += 1
        s.off = threading.Event()
        s._st, s._text, s._msg = 'think', '', ''
        s.chg.emit()
        threading.Thread(target=s.run, args=(s.job, s.off, list(s.talk), len(s.talk) == 1), name='circle', daemon=True).start()

    def run(s, job, off, talk, first):
        g = s.h.ask.gem()
        name = lang.named()
        body = dict(systemInstruction=dict(parts=[dict(text=how.replace('{lang}', name) if first else 'Answer the question about the picture in at most 90 words, in the language of the question. '
                                                       'Plain text, **bold** and short "- " lists only. No title. The last line is exactly: SEARCH: and the best web search for it.')]),
                    contents=talk, generationConfig=dict(temperature=.3))
        if s.h.cfg.value('askweb'):
            body['tools'] = [dict(google_search={})]
        acc = ['']

        def each(t):
            acc[0] += t
            x = acc[0]
            s.got.emit(lambda: job == s.job and s.show(x, first))

        def once(c, b):
            acc[0] = ''
            return c.stream(b, off, each)
        try:
            s.h.ask.attempt(g, body, once, lambda n: None, off)
            s.got.emit(lambda: job == s.job and s.end(acc[0], first))
        except Exception as e:
            if off.is_set():
                return
            m = g.why(e)
            log.info('circle: %s', m)
            s.got.emit(lambda: job == s.job and (setattr(s, '_st', 'no'), setattr(s, '_msg', tr(m)), s.chg.emit()))

    def show(s, x, first):
        m = re.search(r'\n?\s*\**SEARCH:?\**:?\s*(.*)$', x, re.S)
        if m:
            s.hunt = m.group(1).strip(' *"\n')[:200]
            x = x[:m.start()]
        else:
            # The start of the last line is not shown while it is still coming in.
            x = re.sub(r'\n\s*\**S(?:E(?:A(?:R(?:C(?:H)?)?)?)?)?$', '', x)
        if first:
            a, _, b = x.lstrip().partition('\n')
            s._title = re.sub(r'[*#_`]', '', a).strip()[:80]
            x = b
        s._text = x.strip()
        s._st = 'on'
        s.chg.emit()

    def end(s, x, first):
        s.show(x, first)
        s.talk.append(dict(role='model', parts=[dict(text=x)]))
        s._st = 'ok' if s._text or s._title else 'no'
        if s._st == 'no':
            s._msg = tr('No answer came back. Try a larger circle')
        s.chg.emit()

    @Slot(str)
    def more(s, q):
        q = q.strip()
        if not q or not s.talk or s._st in ('think', 'on'):
            return
        if s.talk[-1]['role'] == 'user':
            s.talk.pop()
        s.talk.append(dict(role='user', parts=[dict(text=q[:1000])]))
        s._asks = s._asks + [q[:200]]
        s.go()

    @Slot()
    def again(s):
        if s.talk and s.talk[-1]['role'] == 'user':
            s.go()

    @Slot()
    def translate(s):
        s.more('Translate all text in the picture into ' + lang.named() + '. Only the translation.')
        s._asks = s._asks[:-1] + [tr('Translate')]
        s.chg.emit()

    @Slot(result=bool)
    def copy(s):
        t = (s._title + '\n' + s._text).strip()
        if t:
            s.h.clip.copy(re.sub(r'\*\*', '', t))
        return bool(t)

    @Slot(result=bool)
    def copywords(s):
        if s._words:
            s.h.clip.copy(s._words)
        return bool(s._words)

    @Slot()
    def web(s):
        q = s.hunt or s._title or s._words[:200]
        if q:
            QDesktopServices.openUrl(QUrl('https://www.google.com/search?q=' + urllib.parse.quote(q)))
            s.shut.emit()

    @Slot()
    def setup(s):
        s.shut.emit()
        s.h.act('prefs:ask')

    @Slot()
    def close(s):
        s.off.set()
        s.job += 1
        s.img, s.talk, s.hunt = None, [], ''
        s._st = s._title = s._text = s._msg = s._words = ''
        s._asks = []
        s.chg.emit()
