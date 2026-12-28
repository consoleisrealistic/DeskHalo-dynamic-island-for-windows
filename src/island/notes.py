import os
import time
import uuid
import logging

from PySide6.QtCore import QObject, Signal, Slot, QTimer, QMarginsF, QSizeF
from PySide6.QtGui import QTextCursor, QTextFormat, QTextCharFormat, QTextBlockFormat, QTextListFormat, QFont, QColor, QBrush, QTextDocument, QPageSize, QPageLayout
from PySide6.QtQuick import QQuickTextDocument

from .base import shelf as folder, prop, later
from . import lang
from .lang import day as day_, trn

log = logging.getLogger(__name__)

tones = ['', '#77172e', '#692b17', '#7c4a03', '#264d3b', '#0c625d', '#256377', '#284255', '#472e5b', '#6c394f', '#4b443a', '#232427']
faces = ['', 'Georgia', 'Cascadia Mono', 'Segoe Print', 'Ink Free']


def plain(html):
    d = QTextDocument()
    d.setHtml(html or '')
    return d.toPlainText()


class notes(QObject):
    chg = Signal()
    saveRequested = Signal()
    out = Signal(str)
    items = prop('QVariantList', 'items', chg)
    text = prop(str, 'text', chg)

    def __init__(s, st):
        super().__init__()
        s.st = st
        raw = st.get('notebook', [])
        if not raw and not os.path.isfile(st.path('notebook')):
            old = (st.get('notes', {}) or {}).get('t', '')
            if old.strip():
                d = QTextDocument()
                d.setPlainText(old)
                raw.append(dict(id=uuid.uuid4().hex[:10], title='', html=d.toHtml(), tone=0, face=0, pin=False, t=time.time()))
        s.book = [n for n in raw if isinstance(n, dict) and n.get('id')]
        s._text = ''
        s._items = []
        s.tm = QTimer(s, interval=700, singleShot=True, timeout=s.flush)
        s.sort()

    def sort(s):
        s.book.sort(key=lambda n: (not n.get('pin'), -float(n.get('t') or 0)))
        out = []
        for n in s.book:
            p = plain(n.get('html', ''))
            out.append(dict(id=n['id'], title=n.get('title', ''), body=p.strip()[:400], tone=tones[n.get('tone', 0) % len(tones)] or '', ti=n.get('tone', 0) % len(tones), face=faces[n.get('face', 0) % len(faces)], fi=n.get('face', 0) % len(faces),
                            pin=bool(n.get('pin')), t=float(n.get('t') or 0), when=s.ago(float(n.get('t') or 0)), words=len(p.split()), checks=p.count('☐') + p.count('☑')))
        s._items = out
        s.chg.emit()

    def ago(s, t):
        d = time.time() - t
        if d < 60:
            return 'Just now'
        if d < 3600:
            return trn(f'{int(d // 60)} min ago')
        if time.localtime(t)[:3] == time.localtime()[:3]:
            return lang.hm(t)
        if d < 6 * 86400:
            return day_('%a', time.localtime(t))
        return day_('%d %b', time.localtime(t))

    def flush(s):
        s.tm.stop()
        s.st.put('notebook', s.book)

    def finish(s):
        s.saveRequested.emit()
        s.flush()

    def find(s, i):
        return next((n for n in s.book if n['id'] == i), None)

    @Slot(result=str)
    def make(s):
        n = dict(id=uuid.uuid4().hex[:10], title='', html='', tone=0, face=0, pin=False, t=time.time())
        s.book.insert(0, n)
        s.sort()
        s.tm.start()
        return n['id']

    @Slot(str, result='QVariantMap')
    def get(s, i):
        n = s.find(i)
        return dict(n) if n else {}

    @Slot(str, str, str)
    def put(s, i, title, html):
        n = s.find(i)
        if not n or (n.get('title') == title and n.get('html') == html):
            return
        n['title'], n['html'], n['t'] = title, html, time.time()
        s.sort()
        s.tm.start()

    @Slot(str, str, 'QVariant')
    def prop(s, i, k, v):
        n = s.find(i)
        if not n or k not in ('tone', 'face', 'pin'):
            return
        n[k] = bool(v) if k == 'pin' else int(v)
        s.sort()
        s.tm.start()

    @Slot(str)
    def drop(s, i):
        n = s.find(i)
        if n:
            s.trash = n
            s.book.remove(n)
            s.sort()
            s.tm.start()

    @Slot()
    def undrop(s):
        n = getattr(s, 'trash', None)
        if n and not s.find(n['id']):
            s.book.append(n)
            s.trash = None
            s.sort()
            s.tm.start()

    @Slot(str, result=str)
    def copy(s, i):
        n = s.find(i)
        if not n:
            return ''
        c = dict(n, id=uuid.uuid4().hex[:10], t=time.time(), pin=False, title=(n.get('title') or 'Note') + ' copy')
        s.book.insert(0, c)
        s.sort()
        s.tm.start()
        return c['id']

    @Slot(str, result=str)
    def plaintext(s, i):
        n = s.find(i)
        if not n:
            return ''
        b = plain(n.get('html', ''))
        return (n.get('title', '') + '\n\n' + b).strip() if n.get('title') else b

    @Slot(str, str)
    def export(s, i, kind):
        """Writes a note to Documents. out carries where it went, or '' when it did not work."""
        n = s.find(i)
        if not n:
            s.out.emit('')
            return
        html, title = n.get('html', ''), n.get('title', '').strip()
        later(lambda: s.paper(html, title, kind), lambda p: s.out.emit(p or ''), 'noteexport')

    @staticmethod
    def paper(html, title, kind):
        d = QTextDocument()
        d.setHtml(html)
        name = ''.join(c for c in title if c not in '<>:"/\\|?*').strip()[:60] or time.strftime('Note %Y-%m-%d %H.%M')
        dr = folder('Documents', 'Notes')
        os.makedirs(dr, exist_ok=True)
        ext = {'txt': 'txt', 'md': 'md', 'html': 'html', 'pdf': 'pdf'}.get(kind, 'txt')
        p = os.path.join(dr, f'{name}.{ext}')
        k = 2
        while os.path.exists(p):
            p = os.path.join(dr, f'{name} ({k}).{ext}')
            k += 1
        if title and ext in ('pdf', 'html'):
            c = QTextCursor(d)
            c.movePosition(QTextCursor.Start)
            c.insertHtml(f'<h1>{title.replace("&", "&amp;").replace("<", "&lt;")}</h1>')
            c.insertBlock()
        if ext == 'pdf':
            from PySide6.QtGui import QPdfWriter
            w = QPdfWriter(p)
            w.setPageSize(QPageSize(QPageSize.A4))
            w.setPageMargins(QMarginsF(18, 18, 18, 18), QPageLayout.Millimeter)
            w.setTitle(title or 'Note')
            d.setPageSize(QSizeF(w.width(), w.height()))
            d.print_(w)
        else:
            text = (title + '\n\n' if title else '') + d.toPlainText() if ext == 'txt' else (f'# {title}\n\n' if title else '') + d.toMarkdown() if ext == 'md' else d.toHtml()
            with open(p, 'w', encoding='utf-8') as f:
                f.write(text)
        return p

    @Slot()
    def save(s):
        if s.book:
            s.export(s.book[0]['id'], 'txt')

    @Slot(str)
    def set(s, t):
        pass

    def cur(s, qd, a, b):
        if not isinstance(qd, QQuickTextDocument):
            return None
        c = QTextCursor(qd.textDocument())
        c.setPosition(max(0, a))
        c.setPosition(max(0, b), QTextCursor.KeepAnchor)
        return c

    @Slot(QObject, int, int, result='QVariantMap')
    def state(s, qd, a, b):
        c = s.cur(qd, a, b)
        if c is None:
            return {}
        f = c.charFormat()
        if c.hasSelection() and a != b:
            k = QTextCursor(c.document())
            k.setPosition(min(a, b) + 1)
            f = k.charFormat()
        bl = c.blockFormat()
        ls = c.currentList()
        st = ls.format().style() if ls else 0
        return dict(b=f.fontWeight() >= 600, i=f.fontItalic(), u=f.fontUnderline(), s=f.fontStrikeOut(), h=bl.headingLevel(),
                    ul=st == QTextListFormat.ListDisc, ol=st == QTextListFormat.ListDecimal, ck=bl.marker() != QTextBlockFormat.MarkerType.NoMarker,
                    al=int(bl.alignment() & 0xf), col=f.foreground().color().name() if f.hasProperty(QTextFormat.ForegroundBrush) else '', mark=f.background().color().name() if f.hasProperty(QTextFormat.BackgroundBrush) else '')

    @Slot(QObject, int, int, str, str)
    def fmt(s, qd, a, b, op, v):
        c = s.cur(qd, a, b)
        if c is None:
            return
        st = s.state(qd, a, b)
        c.beginEditBlock()
        if not c.hasSelection() and op in ('b', 'i', 'u', 's', 'col', 'mark', 'clear'):
            c.select(QTextCursor.WordUnderCursor)
        f = QTextCharFormat()
        if op == 'b':
            f.setFontWeight(QFont.Normal if st.get('b') else QFont.Bold)
        elif op == 'i':
            f.setFontItalic(not st.get('i'))
        elif op == 'u':
            f.setFontUnderline(not st.get('u'))
        elif op == 's':
            f.setFontStrikeOut(not st.get('s'))
        elif op == 'col':
            f.setForeground(QBrush(QColor(v)) if v else QBrush())
        elif op == 'mark':
            f.setBackground(QBrush(QColor(v)) if v else QBrush())
        if op in ('b', 'i', 'u', 's', 'col', 'mark'):
            c.mergeCharFormat(f)
        elif op == 'clear':
            c.setCharFormat(QTextCharFormat())
        elif op == 'h':
            lv = int(v or 0)
            lv = 0 if st.get('h') == lv else lv
            doc = c.document()
            x, y = c.selectionStart(), c.selectionEnd()
            k = QTextCursor(doc)
            k.setPosition(doc.findBlock(x).position())
            e = doc.findBlock(y)
            k.setPosition(e.position() + max(0, e.length() - 1), QTextCursor.KeepAnchor)
            bf = c.blockFormat()
            bf.setHeadingLevel(lv)
            k.setBlockFormat(bf)
            hf = QTextCharFormat()
            hf.setFontWeight(QFont.Bold if lv else QFont.Normal)
            hf.setProperty(QTextFormat.FontPixelSize, {0: 14, 1: 24, 2: 19, 3: 16}[lv])
            k.mergeCharFormat(hf)
            c.setPosition(c.position())
            c.mergeBlockCharFormat(hf)
        elif op in ('ul', 'ol', 'ck'):
            ls = c.currentList()
            want = {'ul': QTextListFormat.ListDisc, 'ol': QTextListFormat.ListDecimal, 'ck': QTextListFormat.ListDisc}[op]
            bf = c.blockFormat()
            if op == 'ck' and st.get('ck'):
                bf.setMarker(QTextBlockFormat.MarkerType.Checked if bf.marker() == QTextBlockFormat.MarkerType.Unchecked else QTextBlockFormat.MarkerType.Unchecked)
                c.setBlockFormat(bf)
            elif ls and ls.format().style() == want and (op != 'ck' or st.get('ck')):
                for k in range(ls.count() - 1, -1, -1):
                    blk = ls.item(k)
                    if c.selectionStart() <= blk.position() + blk.length() and blk.position() <= max(c.selectionEnd(), c.position()):
                        ls.remove(blk)
                bf = c.blockFormat()
                bf.setIndent(0)
                bf.setMarker(QTextBlockFormat.MarkerType.NoMarker)
                c.setBlockFormat(bf)
            else:
                lf = QTextListFormat()
                lf.setStyle(want)
                lf.setIndent(1)
                c.createList(lf)
                bf = c.blockFormat()
                bf.setMarker(QTextBlockFormat.MarkerType.Unchecked if op == 'ck' else QTextBlockFormat.MarkerType.NoMarker)
                c.setBlockFormat(bf)
        elif op == 'al':
            bf = c.blockFormat()
            bf.setAlignment({'l': 0x1, 'c': 0x4, 'r': 0x2}.get(v, 0x1))
            c.setBlockFormat(bf)
        elif op == 'hr':
            c.insertHtml('<hr/>')
        c.endEditBlock()

    @Slot(QObject, int, result=bool)
    def tick(s, qd, pos):
        if not isinstance(qd, QQuickTextDocument):
            return False
        c = QTextCursor(qd.textDocument())
        c.setPosition(max(0, min(pos, qd.textDocument().characterCount() - 1)))
        bf = c.blockFormat()
        m = bf.marker()
        if m == QTextBlockFormat.MarkerType.NoMarker:
            return False
        bf.setMarker(QTextBlockFormat.MarkerType.Checked if m == QTextBlockFormat.MarkerType.Unchecked else QTextBlockFormat.MarkerType.Unchecked)
        c.setBlockFormat(bf)
        return True

    @Slot(QObject, int, result=bool)
    def enter(s, qd, pos):
        if not isinstance(qd, QQuickTextDocument):
            return False
        c = QTextCursor(qd.textDocument())
        c.setPosition(pos)
        bf = c.blockFormat()
        if bf.marker() == QTextBlockFormat.MarkerType.NoMarker:
            return False
        ls = c.currentList()
        if not c.block().text().strip():
            if ls:
                ls.remove(c.block())
            bf.setMarker(QTextBlockFormat.MarkerType.NoMarker)
            bf.setIndent(0)
            c.setBlockFormat(bf)
            return True
        c.insertBlock()
        nb = c.blockFormat()
        nb.setMarker(QTextBlockFormat.MarkerType.Unchecked)
        c.setBlockFormat(nb)
        return True

    @Slot(QObject, int, result=int)
    def bstart(s, qd, pos):
        if not isinstance(qd, QQuickTextDocument):
            return 0
        return qd.textDocument().findBlock(pos).position()
