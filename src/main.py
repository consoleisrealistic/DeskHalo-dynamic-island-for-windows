import gc
import os
import sys
import argparse
import importlib
import importlib.util
import queue
import logging
import subprocess
from logging.handlers import RotatingFileHandler

from island import ver

qtmin = (6, 9)
need = {
    'PySide6': 'PySide6-Essentials>=6.9',
    'psutil': 'psutil',
    'holidays': 'holidays',
    'comtypes': 'comtypes',
    'pycaw': 'pycaw',
    'winrt.runtime': 'winrt-runtime',
    'winrt.windows.foundation': 'winrt-Windows.Foundation',
    'winrt.windows.foundation.collections': 'winrt-Windows.Foundation.Collections',
    'winrt.windows.media': 'winrt-Windows.Media',
    'winrt.windows.media.control': 'winrt-Windows.Media.Control',
    'winrt.windows.storage.streams': 'winrt-Windows.Storage.Streams',
    'winrt.windows.applicationmodel': 'winrt-Windows.ApplicationModel',
    'winrt.windows.ui.notifications': 'winrt-Windows.UI.Notifications',
    'winrt.windows.ui.notifications.management': 'winrt-Windows.UI.Notifications.Management',
    'screen_brightness_control': 'screen-brightness-control',
    'segno': 'segno',
    'wmi': 'WMI',
    'pythoncom': 'pywin32',
    'winrt.windows.media.ocr': 'winrt-Windows.Media.Ocr',
    'winrt.windows.graphics.imaging': 'winrt-Windows.Graphics.Imaging',
    'winrt.windows.globalization': 'winrt-Windows.Globalization',
}
winonly = ('comtypes', 'pycaw', 'winrt', 'screen_brightness_control', 'wmi', 'pythoncom')

def args():
    p = argparse.ArgumentParser(prog='island', description='dynamic island for windows')
    p.add_argument('--debug', action='store_true', help='verbose logging')
    p.add_argument('--demo', action='store_true', help='fake media and audio, no system hooks')
    p.add_argument('--data', default=None, help='override the data folder')
    p.add_argument('--notray', action='store_true', help='skip the tray icon')
    p.add_argument('--nodeps', action='store_true', help='do not install missing packages on start')
    p.add_argument('--selftest', action='store_true', help=argparse.SUPPRESS)
    p.add_argument('--shot', default=None, metavar='DIR', help='render every state to DIR and exit')
    p.add_argument('--lang', default=None, help=argparse.SUPPRESS)
    p.add_argument('--version', action='version', version=ver)
    p.add_argument('--peek', default=None, metavar='TEXT', help='show TEXT on the running island and exit')
    p.add_argument('--open', default=None, metavar='PAGE', help='open PAGE on the running island and exit')
    p.add_argument('link', nargs='?', default=None, help='a deskhalo:// link, e.g. deskhalo://peek?text=Build%%20done')
    a, _ = p.parse_known_args()
    from urllib.parse import quote
    if a.peek is not None:
        a.link = 'deskhalo://peek?text=' + quote(a.peek)
    elif a.open:
        a.link = 'deskhalo://open/' + quote(a.open)
    if a.link and not str(a.link).lower().startswith('deskhalo:'):
        a.link = None
    return a


def logs(a):
    from island.base import home
    trimlog(os.path.join(home(a.data), 'crash.log'))
    lv = logging.DEBUG if a.debug else logging.INFO
    fmt = logging.Formatter('%(asctime)s %(levelname).1s %(name)s: %(message)s', '%H:%M:%S')
    hs = [RotatingFileHandler(os.path.join(home(a.data), 'island.log'), maxBytes=512_000, backupCount=1, encoding='utf-8')]
    if sys.stderr:
        hs.append(logging.StreamHandler(sys.stderr))
    for h in hs:
        h.setFormatter(fmt)
    # Lines go through a queue, so a busy disk never holds up whoever writes a log line.
    from logging.handlers import QueueHandler, QueueListener
    q = queue.SimpleQueue()
    ear = QueueListener(q, *hs)
    ear.start()
    to = QueueHandler(q)
    to.setFormatter(logging.Formatter('%(message)s'))
    logging.basicConfig(level=lv, handlers=[to])
    done = logging.shutdown

    def shutdown(*a):
        try:
            ear.stop()
        except Exception:
            pass
        done(*a)
    logging.shutdown = shutdown
    for quiet in ('comtypes', 'asyncio', 'urllib3'):
        logging.getLogger(quiet).setLevel(logging.WARNING)
    sys.excepthook = lambda t, v, tb: logging.getLogger('island').critical('crash', exc_info=(t, v, tb))
    try:
        import faulthandler
        global crashlog
        crashlog = open(os.path.join(home(a.data), 'crash.log'), 'a', encoding='utf-8')
        crashlog.write(f'--- start pid {os.getpid()} ---\n')
        crashlog.flush()
        faulthandler.enable(crashlog, all_threads=True)
    except Exception as e:
        logging.getLogger('island').warning('crash capture unavailable: %s', e)


def trimlog(p, most=512_000, keep=128_000):
    """Keeps the end of a log that has grown past most bytes."""
    try:
        if os.path.getsize(p) <= most:
            return
        with open(p, 'rb') as f:
            f.seek(-keep, os.SEEK_END)
            b = f.read()
        with open(p, 'wb') as f:
            f.write(b[b.find(b'\n') + 1:])
    except OSError:
        pass


def has(m):
    try:
        return importlib.util.find_spec(m) is not None
    except (ImportError, ValueError):
        return False


def deps():
    log = logging.getLogger('island.deps')
    miss = [p for m, p in need.items() if (sys.platform == 'win32' or not m.startswith(winonly)) and not has(m)]
    if has('PySide6') and need['PySide6'] not in miss:
        try:
            from PySide6 import __version_info__ as qv
            if tuple(qv[:2]) < qtmin:
                miss.append(need['PySide6'])
        except Exception as e:
            log.warning('could not read the Qt version: %s', e)
    if not miss:
        return True
    exe = sys.executable
    con = os.path.join(os.path.dirname(exe), 'python.exe')
    if os.path.basename(exe).lower().startswith('pythonw') and os.path.exists(con):
        exe = con
    log.info('installing into %s: %s', exe, ', '.join(miss))
    try:
        r = subprocess.run([exe, '-m', 'pip', 'install', '--upgrade', '--disable-pip-version-check', *miss],
                           capture_output=True, text=True, timeout=900,
                           creationflags=0x08000000 if sys.platform == 'win32' else 0)
    except Exception as e:
        log.error('pip could not run: %s', e)
        return False
    if r.returncode != 0:
        log.error('pip failed:\n%s', (r.stderr or r.stdout)[-2000:])
        return False
    importlib.invalidate_caches()
    log.info('packages installed')
    return True

frozen = getattr(sys, 'frozen', False)

def stdio():
    if sys.platform != 'win32':
        return
    import ctypes
    import msvcrt
    k32 = ctypes.windll.kernel32
    k32.GetStdHandle.restype = ctypes.c_void_p
    for attr, n, mode, flag in (('stdin', -10, 'r', os.O_RDONLY), ('stdout', -11, 'w', os.O_WRONLY)):
        if getattr(sys, attr) is not None:
            continue
        h = k32.GetStdHandle(n)
        if h in (None, 0, ctypes.c_void_p(-1).value):
            continue
        try:
            setattr(sys, attr, os.fdopen(msvcrt.open_osfhandle(h, flag | os.O_TEXT), mode, buffering=1, encoding='utf-8'))
        except OSError:
            pass

def helper():
    if len(sys.argv) < 3 or sys.argv[1] != '--helper' or sys.argv[2] not in ('probe', 'fps', 'hook', 'curs', 'lockback'):
        return None
    name = {'hook': 'agents.hook'}.get(sys.argv[2], sys.argv[2])
    sys.argv = [sys.argv[0]] + sys.argv[3:]
    stdio()
    mod = importlib.import_module('island.' + name)
    return mod.main() or 0

def main():
    if frozen:
        from island.dll import dlls
        dlls()
        code = helper()
        if code is not None:
            return code
    sys.setswitchinterval(0.0005)
    gc.set_threshold(100000, 50, 100)
    a = args()
    if a.shot:
        a.demo = True
    logs(a)
    if not frozen and not a.nodeps and not deps():
        logging.getLogger('island').warning('some packages are missing, features that need them stay off')
    code = 1
    try:
        from island.app import app
        code = app(a).run()
    except Exception:
        logging.getLogger('island').critical('startup failed', exc_info=True)
    try:
        from island.base import flush
        flush()
    except Exception:
        logging.getLogger('island').error('last save failed', exc_info=True)
    logging.shutdown()
    os._exit(code or 0)

if __name__ == '__main__':
    sys.exit(main())