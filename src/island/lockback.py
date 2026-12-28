"""Puts the person's own lock screen picture back. As a small program of its own it also does so when DeskHalo is ended by force.

lock-on.txt exists for as long as the picture of a song may be on the lock screen."""
import os
import sys

if __name__ == '__main__':
    # Run as a file, the folder of the package itself must not be searched: its modules have short names.
    sys.path[0] = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

import glob
import time
import ctypes
import logging
import subprocess

from island import wrt

log = logging.getLogger('island.lockback')
own, flag = 'lock-before.img', 'lock-on.txt'


def spare():
    """The picture Windows comes with, for when the own one was lost."""
    return sorted(glob.glob(os.path.join(os.environ.get('WINDIR', r'C:\Windows'), 'Web', 'Screen', '*.jpg')))[:1]


def back(d):
    """The own picture first, else the one of Windows. The flag goes only after Windows took one of them."""
    err = OSError('no picture to put back')
    p = os.path.join(d, own)
    for x in ([p] if os.path.exists(p) else []) + spare():
        try:
            wrt.lockset(x)
            break
        except OSError as e:
            err = e
            log.warning('%s was not taken: %s', os.path.basename(x), e)
    else:
        raise err
    if os.path.exists(os.path.join(d, flag)):
        os.remove(os.path.join(d, flag))


def cmd(*a):
    exe = sys.executable
    if getattr(sys, 'frozen', False):
        return [exe, '--helper', 'lockback', *a]
    con = os.path.join(os.path.dirname(exe), 'python.exe')
    if os.path.basename(exe).lower().startswith('pythonw') and os.path.exists(con):
        exe = con
    return [exe, os.path.abspath(__file__), *a]


def spawn(*a):
    kw = dict(stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, close_fds=True, cwd=os.path.expanduser('~'))
    try:
        # No window, and not in the job of whoever started DeskHalo, so it is not ended together with it.
        return subprocess.Popen(cmd(*a), creationflags=0x08000000 | 0x01000000, **kw)
    except OSError:
        return subprocess.Popen(cmd(*a), creationflags=0x08000000, **kw)


def watch(d):
    """Starts the program that waits for the end of this one."""
    spawn('start', str(os.getpid()), d)


def ended(pid):
    """Waits until a process is gone."""
    k = ctypes.WinDLL('kernel32')
    k.OpenProcess.restype = ctypes.c_void_p
    k.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    h = k.OpenProcess(0x00100000, 0, pid)
    if h:
        k.WaitForSingleObject(h, 0xFFFFFFFF)


def main():
    if len(sys.argv) < 4:
        return 2
    how, pid, d = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    if how == 'start':
        # Started once more, so that it no longer counts as a child: Task Manager ends children together with their parent.
        spawn('wait', str(pid), d)
        return 0
    ended(pid)
    for n in range(4):
        if not os.path.exists(os.path.join(d, flag)):
            return 0
        try:
            back(d)
            return 0
        except OSError:
            time.sleep(1.5)
    return 1


if __name__ == '__main__':
    sys.exit(main())
