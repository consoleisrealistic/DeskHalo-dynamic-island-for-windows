import os
import sys
import json
import time
import atexit
import logging
import threading
import collections

from PySide6.QtCore import Property, QObject, Signal

log = logging.getLogger('island.base')


def prop(t, k, sig):
    return Property(t, lambda s: getattr(s, '_' + k), notify=sig)


def home(over=None):
    if over:
        d = over
    elif sys.platform == 'win32':
        d = os.path.join(os.environ.get('APPDATA') or os.path.expanduser('~'), 'island')
    else:
        d = os.path.join(os.path.expanduser('~'), '.config', 'island')
    os.makedirs(d, exist_ok=True)
    return d


# Several PowerShells at once hold up the start on a PC with two cores.
oneshell = threading.BoundedSemaphore(2)


# The window must never wait for a disk. A drive that wakes up, a virus scanner or a folder kept in the cloud can hold
# a single file call for many seconds, and Windows then reports the app as not responding.

class writer:
    """One thread that saves files in order. Saving the same file again replaces a save that has not started yet."""
    def __init__(s):
        s.jobs, s.now = collections.OrderedDict(), None
        s.cv = threading.Condition()
        s.th = None

    def put(s, key, fn):
        with s.cv:
            s.jobs[key] = fn
            if s.th is None:
                s.th = threading.Thread(target=s.run, name='disk', daemon=True)
                s.th.start()
            s.cv.notify_all()

    def run(s):
        while True:
            with s.cv:
                while not s.jobs:
                    s.cv.wait()
                key, fn = s.jobs.popitem(last=False)
                s.now = key
            try:
                fn()
            except Exception as e:
                log.warning('saving %s failed: %s', os.path.basename(str(key)), e)
            with s.cv:
                s.now = None
                s.cv.notify_all()

    def flush(s, t=6.0):
        """Waits until everything is on the disk. Only for the end of the program."""
        end = time.monotonic() + t
        with s.cv:
            while (s.jobs or s.now is not None) and s.th is not None and s.th.is_alive():
                left = end - time.monotonic()
                if left <= 0:
                    log.warning('leaving with %d unsaved files', len(s.jobs) + (s.now is not None))
                    return False
                s.cv.wait(left)
        return True


disk = writer()
flush = disk.flush
atexit.register(flush)


def write(p, data):
    """Writes next to the file and swaps, so a crash or a power cut never leaves half a file."""
    with open(p + '.tmp', 'wb') as f:
        f.write(data)
    for i in range(6):
        try:
            os.replace(p + '.tmp', p)
            return
        except PermissionError:
            # A virus scanner or a backup has the file open for a moment.
            if i == 5:
                raise
            time.sleep(.05 * 2 ** i)


class post(QObject):
    """Brings a result back to the window's own thread."""
    do = Signal(object)

    def __init__(s):
        super().__init__()
        s.do.connect(s.run)

    def run(s, f):
        try:
            f()
        except RuntimeError as e:
            # The part of the app that asked is already gone.
            log.debug('late result dropped: %s', e)


def bury(v):
    """Closes a window for good. It leaves the screen now and is taken apart once nothing in it is running any more: a button
    that closes its own window is still in its click handler here, and Qt ends the whole program when that goes away under it."""
    from PySide6.QtCore import QTimer, QUrl
    from shiboken6 import isValid

    def go():
        if isValid(v):
            v.setSource(QUrl())
            v.deleteLater()
    if isValid(v):
        v.hide()
        QTimer.singleShot(0, go)


home_ = []


def desk():
    """Call once in the window's thread before the first later()."""
    if not home_:
        home_.append(post())
    return home_[0]


def later(work, done=None, name='io'):
    """Runs work on its own thread and hands what it returns to done, in the window's thread. On an error done gets None."""
    to = desk()

    def go():
        try:
            r = work()
        except Exception as e:
            log.info('%s: %s', name, str(e)[:160])
            r = None
        if done is not None:
            try:
                to.do.emit(lambda: done(r))
            except RuntimeError:
                pass
    threading.Thread(target=go, name=name, daemon=True).start()


def fit(v, shape):
    """What is usable of a saved value. A damaged field is left out, and a row that lost a field it needs ('name!') is dropped.

    A shape is a type, [shape of each entry], {'field': shape, 'needed!': shape} or {'*': shape of every value}."""
    if isinstance(shape, list):
        return [x for x in (fit(x, shape[0]) for x in v) if x is not None] if isinstance(v, list) else None
    if isinstance(shape, dict):
        if not isinstance(v, dict):
            return None
        if '*' in shape:
            return {k: x for k, x in ((k, fit(x, shape['*'])) for k, x in v.items()) if x is not None}
        out = dict(v)
        for k, sh in shape.items():
            n = k.rstrip('!')
            got = fit(v[n], sh) if n in v else None
            if got is not None:
                out[n] = got
            elif n != k:
                return None
            else:
                out.pop(n, None)
        return out
    if shape in (int, float):
        good = isinstance(v, (int, float)) and not isinstance(v, bool) and abs(v) < 1e15
        return (v if shape is float else int(v)) if good else None
    return v if isinstance(v, shape) else None


num, text = float, str
place = {'c!': text, 'la!': num, 'lo!': num, 'city': text}
shapes = {
    'todo': {'items': [{'id!': text, 't!': text, 'done': bool, 'p': int, 'due': num, 'tm': bool, 'list': text, 'tags': [text], 'note': text, 'rep': text, 'made': num, 'fin': num, 'ord': num, 'rang': bool,
                        'subs': [{'t!': text, 'd': bool}]}], 'lists': [text], 'looks': dict},
    'rem': [{'id!': text, 't!': text, 'at!': num, 'rep': text, 'done': bool, 'rang': bool}],
    'cds': [{'n!': text, 't!': num}],
    'cdone': [text],
    'tickbase': {'*': num},
    'pomoday': {'*': int},
    'games': [{'k!': text, 'n!': text, 'm': int, 'p': int}],
    'bdays': [{'id!': text, 'n!': text, 'm!': int, 'd!': int, 'y': int, 'rel': text, 'tel': text, 'note': text, 'col': text}],
    'bdaytold': {'*': text},
    'flights': [{'no!': text, 'icao!': text, 'iata': text, 'line': text, 'a!': place, 'b!': place, 'st!': text, 'la!': num, 'lo!': num, 'left!': num, 'pct!': num, 'eta!': num, 'end': num, 'seen': num, 'gs!': num, 'at': num}],
    'notebook': [{'id!': text, 'title': text, 'html': text, 'tone': int, 'face': int, 'pin': bool, 't': num}],
    'notes': {'t': text},
    'plays': {'*': {'*': num}},
    'wxloc': {'n!': text, 'lat!': num, 'lon!': num},
    'wx': {'at!': num, 'js!': dict},
    'update': {'last': num, 'snooze': {'v': text, 'until': num}},
    'heard': [{'t!': text, 'a!': text, 'at!': num, 'u': text}],
    'agents': {'off': [text], 'hist': [{'key!': text}]},
    'limits': {'now': {'*': dict}, 'fired': [list]},
    'exepaths': {'*': text},
    'apps': {'pins': [text], 'recent': [text], 'hide': [text], 'show': [text]},
    'appindex': [{'p!': text, 'n!': text, 'x!': text, 'f!': text, 'c!': text, 't!': bool}],
    'rates': {'at': num, 'map': {'*': num}},
    'conv': {'fmt': text, 'q': int, 'mode': text, 'kb': int, 'size': text, 'dest': text},
    'speedhist': [{'down!': num, 'up!': num, 'ping!': num, 'jit!': num, 'at!': num, 'where': text}],
    'codes': {'n': int},
    'float': {'x': num, 'y': num},
    'shelves': {'*': list},
    'pins': [text],
    'pbtns': [{'n!': text, 't!': text, 'v!': text}],
    'well': [{'id!': text, 't!': text, 'ic': text, 'c': text, 'mode': text, 'h': int, 'm': int, 'days': [int], 'every': int, 'on': bool}],
    'water': {'day': text, 'met': text, 'log': [list], 'streak': int, 'hist': {'*': num}, 'rings': int},
    'pet': {'all': {'*': {'log': [list]}}, 'cur': text, 'spot': [num]},
    'lockpic': dict,
}


class store:
    def __init__(s, d):
        s.d = d
        # The text of every file once it was read or saved, so the disk is asked for each only once.
        s.kept, s.bad = {}, set()

    def path(s, k):
        return os.path.join(s.d, k + '.json')

    def get(s, k, df):
        try:
            if k not in s.kept:
                with open(s.path(k), encoding='utf-8') as f:
                    s.kept[k] = f.read()
            if s.kept[k] is None:
                return df
            v = json.loads(s.kept[k])
            if v is None:
                return df
            if k in shapes:
                v = fit(v, shapes[k])
            return df if v is None or df is not None and not isinstance(v, type(df)) else v
        except FileNotFoundError:
            s.kept[k] = None
            return df
        except Exception as e:
            log.warning('read %s failed, kept a copy: %s', k, e)
            s.kept[k] = None
            keep(s.path(k))
            return df

    def put(s, k, v):
        """Takes a copy now and saves it in the background. get() already sees the new value."""
        try:
            t = json.dumps(v, ensure_ascii=False, indent=1)
        except (TypeError, ValueError) as e:
            log.warning('write %s failed: %s', k, e)
            return
        if s.kept.get(k) == t and k not in s.bad:
            return
        s.kept[k] = t

        def go():
            s.bad.add(k)
            write(s.path(k), t.encode('utf-8'))
            s.bad.discard(k)
        disk.put(s.path(k), go)


def keep(p):
    try:
        import shutil
        shutil.copy2(p, f'{p}.bad-{int(time.time())}')
    except OSError as e:
        log.warning('could not keep %s: %s', p, e)


class vault:
    def __init__(s, d):
        s.p = os.path.join(d, 'vault.bin')
        s.d = {}
        try:
            from . import win
            with open(s.p, 'rb') as f:
                s.d = json.loads(win.crypt(f.read(), False).decode('utf-8'))
        except FileNotFoundError:
            pass
        except Exception as e:
            log.warning('vault unreadable, starting empty: %s', e)
            keep(s.p)

    def get(s, k, df=''):
        return s.d.get(k, df)

    def put(s, **kv):
        from . import win
        for k, v in kv.items():
            if v in ('', None):
                s.d.pop(k, None)
            else:
                s.d[k] = v
        t = json.dumps(s.d).encode('utf-8')
        disk.put(s.p, lambda: write(s.p, win.crypt(t, True)))


def shelf(kind, name):
    root = os.path.join(os.path.expanduser('~'), kind)
    old = os.path.join(root, 'Island ' + name)
    return old if os.path.isdir(old) else os.path.join(root, 'DeskHalo ' + name)
