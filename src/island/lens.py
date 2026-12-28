import sys
import time
import base64
import asyncio
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot, QBuffer, QByteArray, QIODevice, Qt
from PySide6.QtGui import QGuiApplication, QImage

from .base import prop
from . import ask as asker

log = logging.getLogger('island.lens')


def winocr(img):
    from winrt.windows.media.ocr import OcrEngine
    from winrt.windows.graphics.imaging import SoftwareBitmap, BitmapPixelFormat, BitmapAlphaMode
    from winrt.windows.storage.streams import DataWriter
    eng = OcrEngine.try_create_from_user_profile_languages()
    if eng is None:
        raise RuntimeError('Windows has no text recognition language installed')
    top = int(OcrEngine.max_image_dimension or 10000)
    if img.height() < 60:
        img = img.scaledToHeight(img.height() * 3, Qt.SmoothTransformation)
    elif img.height() < 140:
        img = img.scaledToHeight(img.height() * 2, Qt.SmoothTransformation)
    if max(img.width(), img.height()) > top:
        img = img.scaled(top, top, Qt.KeepAspectRatio, Qt.SmoothTransformation)
    img = img.convertToFormat(QImage.Format_ARGB32_Premultiplied)
    w, h = img.width(), img.height()
    raw = bytes(img.constBits())[:w * h * 4] if img.bytesPerLine() == w * 4 else b''.join(bytes(img.constScanLine(y))[:w * 4] for y in range(h))
    dw = DataWriter()
    try:
        dw.write_bytes(raw)
    except TypeError:
        dw.write_bytes(list(raw))
    bmp = SoftwareBitmap.create_copy_from_buffer(dw.detach_buffer(), BitmapPixelFormat.BGRA8, w, h, BitmapAlphaMode.PREMULTIPLIED)

    async def run():
        return await eng.recognize_async(bmp)

    res = asyncio.run(run())
    lines = [ln.text for ln in res.lines]
    lang = eng.recognizer_language.display_name if eng.recognizer_language else ''
    return '\n'.join(lines), lang


def png(img):
    if max(img.width(), img.height()) > 2400:
        img = img.scaled(2400, 2400, Qt.KeepAspectRatio, Qt.SmoothTransformation)
    ba = QByteArray()
    b = QBuffer(ba)
    b.open(QIODevice.WriteOnly)
    img.save(b, 'PNG')
    b.close()
    return bytes(ba)


class lens(QObject):
    chg = Signal()
    got = Signal(str, object)
    scanned = Signal()
    want = Signal()

    def __init__(s, vt, cfg, asker=None):
        super().__init__()
        s.vt, s.cfg, s.asker = vt, cfg, asker
        s.img = None
        s._res = {}
        s._busy = False
        s.job = 0
        s.got.connect(s.took)

    res = prop('QVariantMap', 'res', chg)
    busy = prop(bool, 'busy', chg)

    @Slot()
    def scan(s):
        s.want.emit()

    def take(s, img):
        s.img = QImage(img)
        s.job += 1
        job = s.job
        smart = bool(s.cfg.value('ocrai')) and bool(s.vt.get(asker.keyname))
        s._busy = True
        s._res = dict(text='', busy=True, err='', how='', lang='', w=img.width(), h=img.height(), ai=False)
        s.chg.emit()
        s.scanned.emit()
        threading.Thread(target=s.run, args=(job, QImage(img), smart), daemon=True, name='ocr').start()

    def run(s, job, img, smart):
        t0 = time.time()
        if not smart:
            try:
                if sys.platform != 'win32':
                    raise RuntimeError('offline text recognition needs Windows')
                txt, lang = winocr(img)
                s.got.emit('done', (job, dict(text=txt.strip(), err='' if txt.strip() else 'No text found in that area', how='Windows OCR · offline', lang=lang, ms=int((time.time() - t0) * 1000), ai=False)))
                return
            except ImportError:
                miss = 'Offline OCR needs the winrt OCR packages, restart DeskHalo once to install them'
            except Exception as e:
                log.info('windows ocr failed: %s', e)
                miss = str(e)[:160] or 'Windows OCR failed'
            if not s.vt.get(asker.keyname):
                s.got.emit('done', (job, dict(text='', err=miss, how='', lang='', ms=0, ai=False)))
                return
        s.gemini(job, img, t0)

    def gemini(s, job, img, t0):
        k = s.vt.get(asker.keyname)
        g = s.asker.gem() if s.asker else asker.gem(k, (s.cfg.value('askmodel') or '').strip() or asker.model)
        body = dict(contents=[dict(role='user', parts=[dict(inline_data=dict(mime_type='image/png', data=base64.b64encode(png(img)).decode())), dict(text=asker.sysocr)])],
                    generationConfig=dict(temperature=0, **asker.think(g.mdl)))
        try:
            txt = (s.asker.attempt(g, body, lambda c, b: c.once(b, timeout=90), lambda n: None)[1] if s.asker else g.once(body, timeout=90)).strip()
            if txt.startswith('```'):
                txt = txt.strip('`').split('\n', 1)[-1].rsplit('\n', 1)[0] if '\n' in txt else ''
            s.got.emit('done', (job, dict(text=txt, err='' if txt else 'No text found in that area', how='Gemini · smart', lang='', ms=int((time.time() - t0) * 1000), ai=True)))
        except Exception as e:
            s.got.emit('done', (job, dict(text='', err=g.why(e), how='', lang='', ms=0, ai=True)))

    @Slot()
    def smart(s):
        if s.img is None or s._busy:
            return
        if not s.vt.get(asker.keyname):
            s._res = dict(s._res, err='Add your Gemini key in Settings > Ask to use smart OCR')
            s.chg.emit()
            return
        s.job += 1
        job = s.job
        s._busy = True
        s._res = dict(s._res, busy=True, err='')
        s.chg.emit()
        threading.Thread(target=s.gemini, args=(job, QImage(s.img), time.time()), daemon=True, name='ocrai').start()

    @Slot()
    def copy(s):
        if s._res.get('text'):
            QGuiApplication.clipboard().setText(s._res['text'])

    @Slot()
    def forget(s):
        s.img = None
        s._res = {}
        s.chg.emit()

    def took(s, k, v):
        job, d = v
        if job != s.job:
            return
        s._busy = False
        s._res = dict(s._res, **d, busy=False, copied=False)
        if d.get('text') and s.cfg.value('ocrcopy'):
            QGuiApplication.clipboard().setText(d['text'])
            s._res['copied'] = True
        s.chg.emit()
