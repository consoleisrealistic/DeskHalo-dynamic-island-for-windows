"""Checks on a real Windows what cannot be tried elsewhere: a video with sound, and the lock screen picture after a forced end.

python tools/wincheck.py [path of the built exe]"""
import math
import os
import array
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
bad = 0
if len(sys.argv) > 2:
    # Inside the Store package there is no console, and the data folder is a private copy of the real one.
    sys.stdout = open(sys.argv[2], 'w', buffering=1, encoding='utf-8')
    tempfile.tempdir = os.path.join(os.environ['APPDATA'], 'island')
    os.makedirs(tempfile.tempdir, exist_ok=True)


def say(name, fn):
    global bad
    try:
        print('ok  ', name, fn() or '')
    except Exception as e:
        bad += 1
        print('FAIL', name, type(e).__name__, e)


def video():
    from island.mp4 import writer
    p = os.path.join(tempfile.mkdtemp(), 'a.mp4')
    n = 48000 * 3
    a = array.array('h', bytes(n * 4))
    for i in range(n):
        a[i * 2] = a[i * 2 + 1] = int(9000 * math.sin(i / 48000 * 440 * 6.283))
    w = writer(p, 1080, 1920, 30, sound=a.tobytes())
    t = time.time()
    for k in range(90):
        w.frame(bytes([k * 2, 90, 160, 255]) * (1080 * 1920))
    w.end()
    b = open(p, 'rb').read()
    assert b'avc1' in b and b'mp4a' in b, 'a stream is missing'
    if os.environ.get('KEEP'):
        os.replace(p, os.environ['KEEP'])
    return f'{len(b)} bytes in {time.time() - t:.1f} s'


def silent():
    from island.mp4 import writer
    p = os.path.join(tempfile.mkdtemp(), 'b.mp4')
    w = writer(p, 1080, 1920, 30)
    for k in range(30):
        w.frame(bytes(1080 * 1920 * 4))
    w.end()
    b = open(p, 'rb').read()
    assert b'avc1' in b and b'mp4a' not in b
    return f'{len(b)} bytes'


def lock(cmd):
    from island import lockback, wrt
    d = tempfile.mkdtemp()
    pics = lockback.spare()
    try:
        wrt.lockget(os.path.join(d, lockback.own))
    except OSError as e:
        print('     no picture to read here:', e)
    open(os.path.join(d, lockback.flag), 'w').close()
    v = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(90)'])
    subprocess.Popen(cmd + ['start', str(v.pid), d])
    time.sleep(8)
    assert os.path.exists(os.path.join(d, lockback.flag)), 'put back too early'
    v.kill()
    for k in range(40):
        time.sleep(.5)
        if not os.path.exists(os.path.join(d, lockback.flag)):
            return f'back after {k / 2 + .5} s, Windows pictures: {len(pics)}'
    raise OSError('the picture did not come back')


def net():
    from island import win
    import psutil
    a, b = win.netio(), psutil.net_io_counters()
    assert a[0] > 0 and abs(a[1] - b.bytes_recv) < b.bytes_recv * .05, (a, b)
    return f'sent {a[0]}, received {a[1]}; psutil says {b.bytes_sent}, {b.bytes_recv}'


say('network counters', net)
say('video with sound', video)
say('video without sound', silent)
from island import lockback
say('lock screen after a forced end, from source', lambda: lock([sys.executable, os.path.abspath(lockback.__file__)]))
if len(sys.argv) > 1:
    say('lock screen after a forced end, built app', lambda: lock([os.path.abspath(sys.argv[1]), '--helper', 'lockback']))
if len(sys.argv) > 2:
    from island import win
    say('runs with the identity of the Store package', lambda: win.packaged() or 1 / 0)
print('done', bad)
sys.exit(bad)
