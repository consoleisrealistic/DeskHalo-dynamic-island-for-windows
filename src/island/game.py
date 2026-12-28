import os
import ntpath
import logging

from PySide6.QtCore import QObject, Signal, Slot, QTimer
from PySide6.QtWidgets import QFileDialog

from . import win
from .base import prop

log = logging.getLogger('island.game')
libs = ('\\steamapps\\common\\', '\\epic games\\', '\\riot games\\', '\\ubisoft', '\\ea games\\', '\\origin games\\', '\\gog games\\',
        '\\gog galaxy\\games\\', '\\xboxgames\\', '\\battle.net\\', '\\rockstar games\\', '\\games\\')
never = ('explorer.exe', 'chrome.exe', 'msedge.exe', 'firefox.exe', 'brave.exe', 'opera.exe', 'vlc.exe', 'mpv.exe', 'powerpnt.exe', 'obs64.exe')
poses = ['Top left', 'Top', 'Top right', 'Bottom left', 'Bottom', 'Bottom right']
modes = ['Hide', 'Mini', 'Normal']


class games(QObject):
    chg = Signal()

    name = prop(str, 'name', chg)
    mode = prop(int, 'mode', chg)
    pos = prop(int, 'pos', chg)
    manual = prop(bool, 'manual', chg)
    items = prop('QVariantList', 'items', chg)

    def __init__(s, st, cfg):
        super().__init__()
        s.st = st
        s.cfg = cfg
        s.rows = [r for r in st.get('games', []) if isinstance(r, dict) and r.get('k')]
        s._name = ''
        s._mode = 0
        s._pos = 1
        s._manual = False
        s._items = []
        s.cur = None
        s.tm = QTimer(s, interval=3000, timeout=s.scout)
        s.show()

    def start(s):
        if win.on:
            s.tm.start()

    def show(s):
        s._items = [dict(k=r['k'], n=r['n'], m='Default' if r.get('m', -1) < 0 else modes[r['m']], p='Default' if r.get('p', -1) < 0 else poses[r['p']], live=bool(s.cur and s.cur['k'] == r['k'])) for r in s.rows]
        rec = s.get(s.cur['k']) if s.cur else None
        s._name = rec['n'] if rec else 'Gaming mode' if s._manual else ''
        m = rec.get('m', -1) if rec else -1
        p = rec.get('p', -1) if rec else -1
        s._mode = m if m >= 0 else int(s.cfg.value('gmode'))
        s._pos = p if p >= 0 else int(s.cfg.value('gpos'))
        s.chg.emit()

    def save(s):
        s.st.put('games', s.rows)
        s.show()

    def get(s, k):
        return next((r for r in s.rows if r['k'] == k), None)

    def end(s):
        if s.cur:
            log.info('game closed: %s', s.cur['k'])
            s.cur = None
            s.show()

    def scout(s):
        if s.cur:
            if not win.alive(s.cur['pid']):
                s.end()
            return
        f = win.fore()
        if not f:
            return
        path = f['path'].lower()
        exe = ntpath.basename(path)
        key = path or ('title:' + f['title'].lower() if f['title'] else '')
        if not key or exe in never:
            return
        rec = s.get(key) or next((r for r in s.rows if exe and ntpath.basename(r['k']) == exe), None)
        if not rec and s.cfg.value('gauto') and f['full']:
            if any(x in path for x in libs) or win.state() == 3:
                rec = dict(k=key, n=ntpath.splitext(ntpath.basename(f['path']))[0] if path else f['title'], m=-1, p=-1)
                s.rows.append(rec)
                s.st.put('games', s.rows)
        if rec:
            log.info('game detected: %s', rec['k'])
            s.cur = dict(pid=f['pid'], k=rec['k'])
            s.show()

    @Slot()
    def flip(s):
        s._manual = not s._manual
        s.show()

    @Slot()
    def browse(s):
        fs, _ = QFileDialog.getOpenFileNames(None, 'Add games', os.environ.get('ProgramFiles', ''), 'Games (*.exe)')
        for f in fs:
            k = ntpath.normpath(f).lower()
            if not s.get(k):
                s.rows.append(dict(k=k, n=ntpath.splitext(ntpath.basename(f))[0], m=-1, p=-1))
        if fs:
            s.save()

    @Slot(str)
    def turn(s, k):
        r = s.get(k)
        if r:
            r['m'] = (r.get('m', -1) + 2) % 4 - 1
            s.save()

    @Slot(str)
    def move(s, k):
        r = s.get(k)
        if r:
            r['p'] = (r.get('p', -1) + 2) % 7 - 1
            s.save()

    @Slot(str)
    def rm(s, k):
        s.rows = [r for r in s.rows if r['k'] != k]
        if s.cur and s.cur['k'] == k:
            s.cur = None
        s.save()
