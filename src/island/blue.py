"""Bluetooth devices that are paired with this PC: which are connected, how full they are, and connecting audio ones."""
import re
import json
import logging
import threading

from PySide6.QtCore import QObject, Signal, Slot, QUrl
from PySide6.QtGui import QDesktopServices

from . import win
from .base import prop

log = logging.getLogger('island.blue')
# Every device node of the Bluetooth class with its address, whether it is connected and its battery.
query = ("$c='{83DA6326-97A6-4088-9453-A1923F573B29} 15';$b='{104EA319-6EE2-4701-BD47-8DDBF425BBE5} 2';"
         "$o=@(Get-PnpDevice -Class Bluetooth -EA SilentlyContinue|?{$_.InstanceId -match '^BTH(ENUM|LE)\\\\(DEV_|\\{)'}|%{"
         "$p=@{};Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName $c,$b -EA SilentlyContinue|%{$p[$_.KeyName]=$_.Data};"
         "@{n=$_.FriendlyName;i=$_.InstanceId;c=$p[$c];b=$p[$b]}});"
         "ConvertTo-Json -Compress -InputObject $o")
tail = re.compile(r"\s*(?:\(?(?:Avrcp Transport|Hands-?Free(?: AG)?(?: Audio)?|Stereo|LE_|Low Energy)\)?)\s*$", re.I)
kinds = (('head', r'head|buds|airpod|ear|wh-|wf-|bose|jbl|sony|boat|beats|jabra|soundcore|galaxy buds|freebuds|noise|boult|realme|oneplus'), ('vol', r'speaker|soundbar|echo|flip|charge|boom|stanmore|home'), ('mouse', r'mouse|mx master|mx anywhere|trackpad'),
         ('keyb', r'keyboard|keychron|k380|mx keys'), ('game', r'controller|xbox|dualsense|dualshock|gamepad|joy-con|8bitdo'), ('phone', r'phone|galaxy|pixel|redmi|poco|iqoo|vivo|oppo|nothing|moto|sm-'), ('time', r'watch|band|fit'), ('pen', r'pen|stylus'))


def kind(n):
    return next((k for k, r in kinds if re.search(r, n, re.I)), 'bt')


def tidy(rows):
    """One row a device out of the several nodes Windows keeps for each."""
    dev = {}
    for r in rows:
        m = re.search(r'(?:DEV_|[&_])([0-9A-F]{12})(?:[_\\&]|$)', str(r.get('i') or ''), re.I)
        if not m or m.group(1) == '0' * 12:
            continue
        d = dev.setdefault(m.group(1).upper(), dict(n='', on=False, b=-1, audio=False))
        n = str(r.get('n') or '').strip()
        node = str(r['i']).upper()
        if '\\DEV_' in node and n:
            d['n'] = n
        elif not d['n'] and n:
            d['n'] = tail.sub('', n)
        # 110B is stereo sound, 1108 and 111E are headsets.
        if re.search(r'\{0000(110B|1108|111E)-', node):
            d['audio'] = True
        if '\\DEV_' in node and r.get('c') is True:
            d['on'] = True
        try:
            if r.get('b') is not None:
                d['b'] = max(0, min(100, int(r['b'])))
        except (TypeError, ValueError):
            pass
    out = [dict(id=k, n=v['n'], on=v['on'], b=v['b'] if v['on'] else -1, audio=v['audio'], ic=kind(v['n'])) for k, v in dev.items() if v['n']]
    return sorted(out, key=lambda x: (not x['on'], x['ic'] == 'bt', x['n'].lower()))


def link(addr, name, want):
    """Asks the sound driver to connect or let go of a headset or speaker. Returns how many of its endpoints took the request."""
    import ctypes
    from ctypes import wintypes
    import comtypes
    from comtypes import GUID, COMMETHOD, HRESULT, IUnknown, CLSCTX_ALL
    from pycaw.pycaw import AudioUtilities

    class IKsControl(IUnknown):
        _iid_ = GUID('{28F54685-06FD-11D2-B27A-00A0C9223196}')
        _methods_ = [COMMETHOD([], HRESULT, 'KsProperty', (['in'], ctypes.c_void_p, 'p'), (['in'], wintypes.ULONG, 'n'), (['in'], ctypes.c_void_p, 'd'), (['in'], wintypes.ULONG, 'm'), (['in'], ctypes.POINTER(wintypes.ULONG), 'got'))]

    class IConnector(IUnknown):
        _iid_ = GUID('{9C2C4058-23F5-41DE-877A-DF3AF236A09E}')

    IConnector._methods_ = [COMMETHOD([], HRESULT, 'GetType', (['in'], ctypes.POINTER(ctypes.c_int), 'a')), COMMETHOD([], HRESULT, 'GetDataFlow', (['in'], ctypes.POINTER(ctypes.c_int), 'a')),
                            COMMETHOD([], HRESULT, 'ConnectTo', (['in'], ctypes.POINTER(IConnector), 'a')), COMMETHOD([], HRESULT, 'Disconnect'), COMMETHOD([], HRESULT, 'IsConnected', (['in'], ctypes.POINTER(wintypes.BOOL), 'a')),
                            COMMETHOD([], HRESULT, 'GetConnectedTo', (['out'], ctypes.POINTER(ctypes.POINTER(IConnector)), 'a')), COMMETHOD([], HRESULT, 'GetConnectorIdConnectedTo', (['out'], ctypes.POINTER(wintypes.LPWSTR), 'a')),
                            COMMETHOD([], HRESULT, 'GetDeviceIdConnectedTo', (['out'], ctypes.POINTER(wintypes.LPWSTR), 'a'))]

    class IDeviceTopology(IUnknown):
        _iid_ = GUID('{2A07407E-6497-4A18-9787-32F79BD0D98F}')
        _methods_ = [COMMETHOD([], HRESULT, 'GetConnectorCount', (['out'], ctypes.POINTER(wintypes.UINT), 'a')), COMMETHOD([], HRESULT, 'GetConnector', (['in'], wintypes.UINT, 'i'), (['out'], ctypes.POINTER(ctypes.POINTER(IConnector)), 'a'))]

    class prop_(ctypes.Structure):
        _fields_ = [('set', GUID), ('id', wintypes.ULONG), ('flags', wintypes.ULONG)]
    hits = 0
    comtypes.CoInitialize()
    try:
        en = AudioUtilities.GetDeviceEnumerator()
        # Every endpoint, also those of devices that are away right now.
        col = en.EnumAudioEndpoints(2, 15)
        for i in range(col.GetCount()):
            try:
                d = col.Item(i)
                top = d.Activate(IDeviceTopology._iid_, CLSCTX_ALL, None).QueryInterface(IDeviceTopology)
                far = str(top.GetConnector(0).GetDeviceIdConnectedTo() or '')
                if 'bth' not in far.lower():
                    continue
                own = ''
                try:
                    own = AudioUtilities.CreateDevice(d).FriendlyName or ''
                except Exception:
                    pass
                if addr.lower() not in far.lower() and name.lower() not in own.lower():
                    continue
                ks = en.GetDevice(far).Activate(IKsControl._iid_, CLSCTX_ALL, None).QueryInterface(IKsControl)
                p = prop_(GUID('{7FA06C40-B8F6-4C7E-8556-E8C33A12E54D}'), 0 if want else 1, 1)
                n = wintypes.ULONG(0)
                ks.KsProperty(ctypes.addressof(p), ctypes.sizeof(p), None, 0, ctypes.byref(n))
                hits += 1
            except Exception as e:
                log.debug('endpoint %d: %s', i, e)
    finally:
        comtypes.CoUninitialize()
    return hits


class blue(QObject):
    chg = Signal()
    later = Signal(object)

    rows = prop('QVariantList', 'rows', chg)
    busy = prop(bool, 'busy', chg)
    wait = prop(str, 'wait', chg)
    known = prop(bool, 'known', chg)

    def __init__(s, h, demo=False):
        super().__init__()
        s.h, s.demo = h, demo
        s._rows, s._busy, s._wait, s._known = [], False, '', False
        s.later.connect(lambda f: f())
        if demo:
            s._rows, s._known = [dict(id='A', n='WH-1000XM5', on=True, b=82, audio=True, ic='head'), dict(id='B', n='MX Master 3S', on=True, b=45, audio=False, ic='mouse'), dict(id='C', n='Xbox Wireless Controller', on=True, b=14, audio=False, ic='game'),
                                 dict(id='D', n='JBL Flip 6', on=False, b=-1, audio=True, ic='vol'), dict(id='E', n='Galaxy Watch6', on=False, b=-1, audio=False, ic='time')], True

    def read(s):
        from .hw import shell
        js = json.loads(shell(query, 25) or '[]')
        return tidy(js if isinstance(js, list) else [js])

    @Slot()
    def look(s):
        if s.demo or not win.on or s._busy:
            return
        s._busy = True
        s.chg.emit()

        def work():
            try:
                got = s.read()
            except Exception as e:
                log.info('bluetooth list: %s', e)
                got = None
            s.later.emit(lambda: s.take(got))
        threading.Thread(target=work, name='blue', daemon=True).start()

    def take(s, got):
        s._busy = False
        if got is not None:
            s._rows, s._known = got, True
        s.chg.emit()

    @Slot(str)
    def tog(s, i):
        d = next((x for x in s._rows if x['id'] == i), None)
        if not d or not d['audio'] or s._wait:
            return
        want = not d['on']
        if s.demo:
            s._rows = [dict(x, on=want, b=70 if want else -1) if x['id'] == i else x for x in s._rows]
            s.chg.emit()
            return
        s._wait = i
        s.chg.emit()

        def work():
            import time
            rows, ok = None, False
            try:
                n = link(i, d['n'], want)
                log.info('bluetooth %s: %d endpoints asked', 'connect' if want else 'disconnect', n)
                for _ in range(5 if n else 0):
                    time.sleep(1.2)
                    rows = s.read()
                    ok = any(x['id'] == i and x['on'] == want for x in rows)
                    if ok:
                        break
            except Exception as e:
                log.info('bluetooth connect: %s', e)
            s.later.emit(lambda: s.done(d, want, ok, rows))
        threading.Thread(target=work, name='bluelink', daemon=True).start()

    def done(s, d, want, ok, rows):
        s._wait = ''
        s.take(rows)
        if not ok:
            s.h.say('copy', 'bt', d['n'], 'Could not connect' if want else 'Could not disconnect', -1.0, '#ff9f0a', 'Is it switched on and close by?' if want else '')

    @Slot()
    def settings(s):
        QDesktopServices.openUrl(QUrl('ms-settings:bluetooth'))
