"""Real notifications on real Windows: are they all seen, how fast, and how much does Windows write meanwhile?

python tools/notifcheck.py <folder of the app> [seconds of idle]"""
import os
import subprocess
import sys
import threading
import time
import winreg

import psutil

sys.path.insert(0, os.path.abspath(sys.argv[1]))
idle = float(sys.argv[2]) if len(sys.argv) > 2 else 60
for k in (r'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener', r'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\userNotificationListener\NonPackaged'):
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, k) as h:
        winreg.SetValueEx(h, 'Value', 0, winreg.REG_SZ, 'Allow')
from PySide6.QtCore import QCoreApplication, Qt
from island import notif as mod

import logging
logging.basicConfig(level=logging.DEBUG, format='%(asctime)s %(name)s %(message)s', stream=sys.stdout)
app = QCoreApplication([])
ps = r"""
[void][Windows.UI.Notifications.ToastNotificationManager,Windows.UI.Notifications,ContentType=WindowsRuntime]
[void][Windows.Data.Xml.Dom.XmlDocument,Windows.Data.Xml.Dom,ContentType=WindowsRuntime]
$x=New-Object Windows.Data.Xml.Dom.XmlDocument
$x.LoadXml('<toast><visual><binding template="ToastGeneric"><text>TITLE</text><text>body</text></binding></visual></toast>')
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe').Show((New-Object Windows.UI.Notifications.ToastNotification $x))
"""


def toast(title):
    r = subprocess.run(['powershell', '-NoProfile', '-Command', ps.replace('TITLE', title)], capture_output=True, text=True)
    if r.stderr.strip():
        print('toast error', r.stderr[:400])
    return time.monotonic()


def service():
    for x in psutil.win_service_iter():
        if x.name().lower().startswith('wpnuserservice_') and x.status() == 'running':
            return psutil.Process(x.pid())


def wrote():
    p = service()
    c = p.io_counters() if p else None
    return (p.pid, c.write_count, c.write_bytes) if c else None


n = mod.notif()
calls = []
got = {}
n.got.connect(lambda a, t, b, i: got.setdefault(t, time.monotonic()), Qt.ConnectionType.DirectConnection)
from winrt.windows.ui.notifications.management import UserNotificationListener as lis
print('access', lis.current.get_access_status())
if hasattr(mod, 'stamp'):
    print('signal at first', mod.stamp())
for i in range(3):
    toast(f'before {i}')
n.start()
end = time.time() + 6
while time.time() < end:
    app.processEvents(); time.sleep(.05)
mark = getattr(mod, 'stamp', lambda: None)
a, r0, m0 = wrote(), getattr(n, 'reads', None), mark()
time.sleep(idle)
b, r1, m1 = wrote(), getattr(n, 'reads', None), mark()
print('idle', idle, 's: service', a, '->', b, '| reads', r0, '->', r1, '| signal', m0, '->', m1)
if a and b:
    print(f'RESULT idle writes: {b[1] - a[1]} operations, {(b[2] - a[2]) / 1024:.0f} KB')
bad = 0
for i in range(5):
    t = f'new {i}'
    at = toast(t)
    end = time.monotonic() + 40
    while t not in got and time.monotonic() < end:
        time.sleep(.02)
    print(f'RESULT {t}:', f'{got[t] - at:.2f} s after it was sent' if t in got else 'NOT SEEN', mark())
    bad += t not in got
    time.sleep(3)
for i in range(4):
    threading.Thread(target=toast, args=(f'burst {i}',)).start()
time.sleep(12)
print('RESULT burst seen', sum(f'burst {i}' in got for i in range(4)), 'of 4')
print('RESULT reads in all', getattr(n, 'reads', None))
n.stop()
sys.stdout.flush()
os._exit(bad)
