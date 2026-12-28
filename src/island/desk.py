import os
import json
import time
import uuid
import logging

from PySide6.QtCore import QObject, Signal, Slot, Property, QUrl, Qt, QTimer, QPoint, QTimeZone, QDateTime
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQuick import QQuickView

from .base import bury

log = logging.getLogger('island.desk')

kinds = ('clock', 'wx', 'media', 'sys', 'cal', 'stime', 'greet', 'bat', 'disk', 'net', 'note', 'todo', 'tick', 'cd', 'prog', 'moon',
         'world', 'focus', 'water', 'photo', 'dock', 'next', 'score', 'git', 'vis', 'quote')
pages = ('wx', 'game', 'ctl', 'time', 'cal', 'feed', 'live', 'notes', 'clip', 'timer', 'apps', 'speed', 'conv', 'stats', 'home')
typing = ('notes', 'clip', 'timer', 'apps', 'conv', 'live')
write = ('note',)
# City names people look for, with the time zone each one keeps.
cities = {'New York': 'America/New_York', 'Los Angeles': 'America/Los_Angeles', 'Chicago': 'America/Chicago', 'Denver': 'America/Denver', 'Toronto': 'America/Toronto', 'Vancouver': 'America/Vancouver',
          'Mexico City': 'America/Mexico_City', 'São Paulo': 'America/Sao_Paulo', 'Buenos Aires': 'America/Argentina/Buenos_Aires', 'London': 'Europe/London', 'Lisbon': 'Europe/Lisbon', 'Paris': 'Europe/Paris',
          'Berlin': 'Europe/Berlin', 'Madrid': 'Europe/Madrid', 'Rome': 'Europe/Rome', 'Amsterdam': 'Europe/Amsterdam', 'Stockholm': 'Europe/Stockholm', 'Warsaw': 'Europe/Warsaw', 'Athens': 'Europe/Athens',
          'Istanbul': 'Europe/Istanbul', 'Kyiv': 'Europe/Kiev', 'Moscow': 'Europe/Moscow', 'Cairo': 'Africa/Cairo', 'Lagos': 'Africa/Lagos', 'Nairobi': 'Africa/Nairobi', 'Johannesburg': 'Africa/Johannesburg',
          'Dubai': 'Asia/Dubai', 'Riyadh': 'Asia/Riyadh', 'Tehran': 'Asia/Tehran', 'Karachi': 'Asia/Karachi', 'New Delhi': 'Asia/Kolkata', 'Mumbai': 'Asia/Kolkata', 'Kathmandu': 'Asia/Kathmandu', 'Dhaka': 'Asia/Dhaka',
          'Bangkok': 'Asia/Bangkok', 'Jakarta': 'Asia/Jakarta', 'Singapore': 'Asia/Singapore', 'Hong Kong': 'Asia/Hong_Kong', 'Shanghai': 'Asia/Shanghai', 'Manila': 'Asia/Manila', 'Seoul': 'Asia/Seoul', 'Tokyo': 'Asia/Tokyo',
          'Perth': 'Australia/Perth', 'Sydney': 'Australia/Sydney', 'Auckland': 'Pacific/Auckland', 'Honolulu': 'Pacific/Honolulu'}


class desk(QObject):
    chg = Signal()

    def __init__(s, h, icon):
        super().__init__()
        s.h = h
        s.icon = icon
        s.vs = {}
        s.items = s.prepare(h.st.get('desk', []), repair=True)
        s.st = QTimer(singleShot=True, interval=600, timeout=s.save)
        s.qml = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'Desk.qml')
        h.cfg.valueChanged.connect(s.tune)

    def valid(s, k):
        return isinstance(k, str) and (k in kinds or (k.startswith('p:') and k[2:] in pages))

    @Property(str, constant=True)
    def who(s):
        n = (os.environ.get('USERNAME') or os.environ.get('USER') or '').strip()
        return n[:1].upper() + n[1:] if n and n.lower() not in ('admin', 'administrator', 'user', 'root') else ''

    @Property('QVariantList', notify=chg)
    def list(s):
        return [dict(d) for d in s.items]

    def prepare(s, widgets, repair=False):
        if not isinstance(widgets, list):
            raise ValueError('Expected a desktop widget list')
        result, seen = [], set()
        bounds = {'x': (100, -2147483648, 2147483647), 'y': (100, -2147483648, 2147483647),
                  'sc': (1.0, .5, 2.0), 'op': (1.0, .2, 1.0), 'sty': (0, 0, 2147483647), 'col': (0, 0, 9)}
        for widget in widgets:
            if not isinstance(widget, dict) or not s.valid(widget.get('k')):
                if repair:
                    continue
                raise ValueError('Unknown desktop widget')
            row = dict(widget)
            widget_id = row.get('id')
            if not isinstance(widget_id, str) or not widget_id or widget_id in seen:
                widget_id = uuid.uuid4().hex[:10]
            row['id'] = widget_id
            seen.add(widget_id)
            for key, (default, minimum, maximum) in bounds.items():
                value = row.get(key, default)
                if (isinstance(value, bool) or not isinstance(value, (int, float))
                        or not minimum <= value <= maximum):
                    if not repair:
                        raise ValueError(f'Invalid desktop widget {key}')
                    value = default
                row[key] = type(default)(value)
            note = row.get('txt')
            if note is not None:
                row['txt'] = note[:4000] if isinstance(note, str) else ''
            result.append(row)
        return result

    def load(s, rows):
        s.stop()
        old = {d['id']: d['txt'] for d in s.items if 'txt' in d}
        for row in rows:
            if row['id'] in old:
                row['txt'] = old[row['id']]
        s.items = rows
        s.save()
        s.chg.emit()
        if s.h.cfg.value('dwon'):
            for d in s.items:
                s.spawn(d)
        s.mon()

    def save(s):
        s.st.stop()
        s.h.st.put('desk', s.items)

    def find(s, i):
        for d in s.items:
            if d['id'] == i:
                return d
        return None

    def start(s):
        if s.h.cfg.value('dwon'):
            for d in s.items:
                s.spawn(d)
        s.mon()

    def stop(s):
        if s.st.isActive():
            s.save()
        for v in list(s.vs.values()):
            s.kill(v)
        s.vs = {}

    def mon(s):
        s.h.mon.desk = (bool(s.vs) and any(d['k'] in ('sys', 'bat', 'disk', 'net', 'p:game', 'p:stats') for d in s.items if d['id'] in s.vs))

    def tune(s, k, v):
        if k == 'dwon':
            if v:
                for d in s.items:
                    if d['id'] not in s.vs:
                        s.spawn(d)
            else:
                s.stop()
            s.mon()
        elif k == 'dtop':
            for d in s.items:
                v2 = s.vs.get(d['id'])
                if v2 is not None:
                    s.flags(v2, d)
                    v2.show()

    @Slot(str, result=str)
    @Slot(str, int, result=str)
    @Slot(str, int, int, result=str)
    def add(s, k, sty=0, col=0):
        if not s.valid(k):
            return ''
        scr = QGuiApplication.primaryScreen()
        g = scr.availableGeometry() if scr else None
        n = len(s.items)
        x, y = (g.x() + 80 + (n % 6) * 36, g.y() + 120 + (n % 6) * 36) if g else (100, 100)
        d = dict(id=uuid.uuid4().hex[:8], k=k, x=x, y=y, sc=1.0, op=1.0, sty=max(0, sty), col=max(0, min(9, col)), t=time.time())
        s.items.append(d)
        s.save()
        s.chg.emit()
        if not s.h.cfg.value('dwon'):
            s.h.put('dwon', True)
        else:
            s.spawn(d)
        s.mon()
        return d['id']

    @Slot(str)
    def remove(s, i):
        d = s.find(i)
        if d is None:
            return
        s.items.remove(d)
        v = s.vs.pop(i, None)
        if v is not None:
            QTimer.singleShot(0, lambda: s.kill(v))
        s.save()
        s.chg.emit()
        s.mon()

    @Slot(str, str, 'QVariant')
    def set(s, i, key, val):
        d = s.find(i)
        if d is None or key not in ('sc', 'op', 'sty', 'col', 'lock', 'txt'):
            return
        if key in ('sc', 'op'):
            val = max(.5 if key == 'sc' else .2, min(2.0 if key == 'sc' else 1.0, float(val)))
        elif key == 'sty':
            val = max(0, int(val))
        elif key == 'col':
            val = max(0, min(9, int(val)))
        elif key == 'txt':
            val = str(val)[:4000]
        else:
            val = bool(val)
        d[key] = val
        s.save()
        s.chg.emit()
        v = s.vs.get(i)
        if v is not None and v.rootObject() is not None and (key != 'txt' or d['k'] not in write):
            v.rootObject().setProperty('d', dict(d))

    @Slot(str, str)
    def edit_note(s, i, text):
        d = s.find(i)
        text = text[:4000]
        if d is not None and d.get('txt', '') != text:
            d['txt'] = text
            s.st.start()

    @Slot(result='QStringList')
    def zones(s):
        return list(cities)

    @Slot(str, result=int)
    def offset(s, city):
        """Seconds a city is ahead of UTC right now, daylight saving included."""
        z = QTimeZone(cities.get(city, 'UTC').encode())
        return z.offsetFromUtc(QDateTime.currentDateTimeUtc()) if z.isValid() else 0

    @Slot(str)
    def photo(s, i):
        d = s.find(i)
        if d is None:
            return
        from PySide6.QtWidgets import QFileDialog
        home = os.path.join(os.path.expanduser('~'), 'Pictures')
        fs, _ = QFileDialog.getOpenFileNames(None, 'Choose photos', home, 'Photos (*.jpg *.jpeg *.png *.webp *.bmp *.gif)')
        if fs:
            s.pictures(i, fs)

    def pictures(s, i, files):
        rows = []
        for f in files[:40]:
            if len(json.dumps(rows + [QUrl.fromLocalFile(f).toString()])) > 3900:
                break
            rows.append(QUrl.fromLocalFile(f).toString())
        s.set(i, 'txt', json.dumps(rows))

    @Slot(str)
    def moved(s, i):
        d = s.find(i)
        v = s.vs.get(i)
        if d is None or v is None:
            return
        d['x'], d['y'] = v.x(), v.y()
        s.st.start()

    @Slot(str)
    def drag(s, i):
        v = s.vs.get(i)
        if v is not None:
            v.startSystemMove()

    def flags(s, v, d):
        f = Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint
        f |= Qt.WindowStaysOnTopHint if s.h.cfg.value('dtop') else Qt.WindowStaysOnBottomHint
        if d['k'][2:] not in typing and d['k'] not in write:
            f |= Qt.WindowDoesNotAcceptFocus
        v.setFlags(f)

    def place(s, v, d):
        p = QPoint(int(d.get('x', 100)), int(d.get('y', 100)))
        scr = QGuiApplication.screenAt(p + QPoint(20, 20))
        if scr is None:
            scr = QGuiApplication.primaryScreen()
            g = scr.availableGeometry()
            p = QPoint(g.x() + 80, g.y() + 120)
            d['x'], d['y'] = p.x(), p.y()
        v.setScreen(scr)
        v.setPosition(p)

    def spawn(s, d):
        if d['id'] in s.vs:
            return
        v = QQuickView()
        f = v.format()
        f.setAlphaBufferSize(8)
        v.setFormat(f)
        v.setColor(QColor(0, 0, 0, 0))
        s.flags(v, d)
        v.setTitle('DeskHalo widget')
        v.setIcon(s.icon)
        for n, o in s.h.ctx().items():
            v.rootContext().setContextProperty(n, o)
        v.rootContext().setContextProperty('desk', s)
        v.setInitialProperties({'d': dict(d)})
        v.setResizeMode(QQuickView.SizeViewToRootObject)
        v.setSource(QUrl.fromLocalFile(s.qml))
        if v.status() != QQuickView.Ready:
            for e in v.errors():
                log.error('desk qml: %s', e.toString())
            v.deleteLater()
            return
        s.place(v, d)
        s.vs[d['id']] = v
        v.xChanged.connect(lambda _: s.moved(d['id']))
        v.yChanged.connect(lambda _: s.moved(d['id']))
        v.show()
        log.info('desktop widget %s shown', d['k'])

    def kill(s, v):
        try:
            bury(v)
        except RuntimeError:
            pass
