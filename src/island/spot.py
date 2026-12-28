import os
import sys
import glob
import time
import shutil
import logging
import threading
import subprocess

from PySide6.QtCore import QObject, Signal, Slot

from .base import prop

log = logging.getLogger('island.spot')
key = 'ui.system_media_controls_enabled'
exe = 'Spotify.exe'


def roots():
    out = []
    ad, la = os.environ.get('APPDATA', ''), os.environ.get('LOCALAPPDATA', '')
    if ad:
        out.append((os.path.join(ad, 'Spotify'), 'desktop'))
    if la:
        for d in glob.glob(os.path.join(la, 'Packages', 'SpotifyAB.SpotifyMusic_*', 'LocalState', 'Spotify')):
            out.append((d, 'store'))
    return [(d, k) for d, k in out if os.path.isdir(d)]


def files():
    out = []
    for d, kind in roots():
        for p in [os.path.join(d, 'prefs')] + sorted(glob.glob(os.path.join(d, 'Users', '*', 'prefs'))):
            if os.path.isfile(p):
                out.append((p, kind))
    return out


def read(p):
    with open(p, encoding='utf-8', errors='replace') as f:
        for ln in f:
            k, sep, v = ln.partition('=')
            if sep and k.strip() == key:
                return v.strip().strip('"').lower()
    return None


def running():
    try:
        import psutil
        return any((p.info['name'] or '').lower() == exe.lower() for p in psutil.process_iter(['name']))
    except Exception as e:
        log.debug('process check failed: %s', e)
        return False


def patch(p):
    with open(p, encoding='utf-8', errors='replace', newline='') as f:
        text = f.read()
    nl = '\r\n' if '\r\n' in text else '\n'
    rows, hit = text.split(nl), False
    for i, ln in enumerate(rows):
        k, sep, _ = ln.partition('=')
        if sep and k.strip() == key:
            rows[i] = f'{key}=true'
            hit = True
    if not hit:
        if rows and rows[-1] == '':
            rows.insert(len(rows) - 1, f'{key}=true')
        else:
            rows.append(f'{key}=true')
    bak = p + '.island.bak'
    if not os.path.exists(bak):
        shutil.copy2(p, bak)
    tmp = p + '.island.tmp'
    with open(tmp, 'w', encoding='utf-8', newline='') as f:
        f.write(nl.join(rows))
    os.replace(tmp, p)


class spot(QObject):
    chg = Signal()
    got = Signal(str, str, bool)
    warn = Signal()

    state = prop(str, 'state', chg)
    msg = prop(str, 'msg', chg)
    busy = prop(bool, 'busy', chg)

    def __init__(s):
        super().__init__()
        s._state = ''
        s._msg = ''
        s._busy = False
        s.bad = []
        s.told = False
        s.got.connect(s.take)

    def start(s):
        s.look()

    @Slot()
    def look(s):
        if sys.platform != 'win32' or s._busy:
            return
        threading.Thread(target=s.scan, name='spotify-check', daemon=True).start()

    def scan(s):
        try:
            fs = files()
            if not fs:
                s.got.emit('none', '', False)
                return
            s.bad = [p for p, _ in fs if read(p) == 'false']
            s.got.emit('off' if s.bad else 'ok', '', False)
        except Exception as e:
            log.debug('spotify check failed: %s', e)
            s.got.emit('', '', False)

    def take(s, state, msg, busy):
        first = state == 'off' and s._state != 'off' and not s.told
        s._state, s._msg, s._busy = state, msg, busy
        s.chg.emit()
        if state == 'off':
            log.info('spotify has media controls turned off in %s file(s)', len(s.bad))
        if first:
            s.told = True
            s.warn.emit()

    @Slot()
    def fix(s):
        if s._busy or not s.bad or sys.platform != 'win32':
            return
        s._busy = True
        s._msg = 'Closing Spotify…'
        s.chg.emit()
        threading.Thread(target=s.apply, args=(list(s.bad),), name='spotify-fix', daemon=True).start()

    def apply(s, paths):
        try:
            was = running()
            if was:
                subprocess.run(['taskkill', '/IM', exe], capture_output=True, timeout=10, creationflags=0x08000000)
                for _ in range(40):
                    if not running():
                        break
                    time.sleep(.25)
                else:
                    s.got.emit('off', 'Spotify did not close. Quit Spotify yourself, then press Enable and apply again', False)
                    return
                time.sleep(.6)
            done = 0
            for p in paths:
                try:
                    patch(p)
                    done += 1
                except OSError as e:
                    log.warning('could not update %s: %s', p, e)
            if not done:
                s.got.emit('off', 'Could not change the Spotify settings file. Use the Spotify setting instead', False)
                return
            log.info('spotify media controls enabled in %s file(s), backups saved as prefs.island.bak', done)
            if was:
                try:
                    os.startfile('spotify:')
                except OSError as e:
                    log.info('could not relaunch spotify: %s', e)
            s.bad = [p for p in paths if read(p) == 'false']
            s.got.emit('off' if s.bad else 'ok', 'Done. Spotify media controls are on' + (', Spotify is restarting' if was else ''), False)
        except Exception as e:
            log.warning('spotify fix failed: %s', e)
            s.got.emit('off', 'Something went wrong. Use the Spotify setting instead', False)
