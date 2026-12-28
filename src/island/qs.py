import sys
import asyncio
import logging
import threading
from PySide6.QtCore import QObject, Signal, Slot, Property
from .base import oneshell

log = logging.getLogger(__name__)
on = sys.platform == 'win32'


class qs(QObject):
    chg = Signal()
    note = Signal(str, str, str)

    def __init__(s, demo=False):
        super().__init__()
        s.demo = demo
        s.st = dict(wifi=-1, bt=-1, air=-1, hot=-1, dark=-1)
        s.busy = set()
        s.keep = {}
        s.how = ''
        s.lk = threading.Lock()
        if demo or not on:
            s.st = dict(wifi=1, bt=1, air=0, hot=0, dark=1)

    def _g(k, c=chg):
        return Property(int, lambda s: s.st.get(k, -1), notify=c)

    wifi = _g('wifi')
    bt = _g('bt')
    air = _g('air')
    hot = _g('hot')
    dark = _g('dark')
    del _g

    @Property('QVariant', notify=chg)
    def wait(s):
        return list(s.busy)

    def bg(s, f, *a):
        threading.Thread(target=f, args=a, name='qs', daemon=True).start()

    @Slot()
    def peek(s):
        if s.demo or not on:
            return
        s.bg(s.scan)

    def scan(s):
        with s.lk:
            rs = s.radios()
            w = [x for x in rs if x[0] == 1]
            b = [x for x in rs if x[0] == 3]
            s.st['wifi'] = (1 if any(x[1] == 1 for x in w) else 0) if w else -1
            s.st['bt'] = (1 if any(x[1] == 1 for x in b) else 0) if b else -1
            s.st['air'] = (1 if all(x[1] != 1 for x in rs) else 0) if rs else -1
            s.st['hot'] = s.tether()
            s.st['dark'] = s.isdark()
        s.chg.emit()

    def ps(s, body, t=20):
        import subprocess
        pre = ("$ErrorActionPreference='Stop';Add-Type -AssemblyName System.Runtime.WindowsRuntime;"
               "$as=([System.WindowsRuntimeSystemExtensions].GetMethods()|?{$_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'})[0];"
               "function Aw($o,$r){$x=$as.MakeGenericMethod($r).Invoke($null,@($o));$x.Wait(-1)|Out-Null;$x.Result};"
               "[Windows.Devices.Radios.Radio,Windows.System.Devices,ContentType=WindowsRuntime]|Out-Null;"
               "[Windows.Networking.Connectivity.NetworkInformation,Windows.Networking.Connectivity,ContentType=WindowsRuntime]|Out-Null;"
               "[Windows.Networking.NetworkOperators.NetworkOperatorTetheringManager,Windows.Networking.NetworkOperators,ContentType=WindowsRuntime]|Out-Null;"
               "function Rs{Aw ([Windows.Devices.Radios.Radio]::RequestAccessAsync()) ([Windows.Devices.Radios.RadioAccessStatus])|Out-Null;"
               "Aw ([Windows.Devices.Radios.Radio]::GetRadiosAsync()) ([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]])};"
               "function Tm{$p=[Windows.Networking.Connectivity.NetworkInformation]::GetInternetConnectionProfile();if(!$p){return $null};"
               "[Windows.Networking.NetworkOperators.NetworkOperatorTetheringManager]::CreateFromConnectionProfile($p)};")
        with oneshell:
            r = subprocess.run(['powershell', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', pre + body],
                               capture_output=True, text=True, timeout=t, creationflags=0x08000000)
        if r.returncode:
            raise RuntimeError((r.stderr or r.stdout).strip().splitlines()[-1] if (r.stderr or r.stdout).strip() else 'powershell failed')
        return r.stdout.strip()

    def radios(s):
        try:
            from winrt.windows.devices.radios import Radio, RadioAccessStatus

            async def go():
                if await Radio.request_access_async() != RadioAccessStatus.ALLOWED:
                    return None
                return [(int(x.kind), int(x.state), str(x.name)) for x in await Radio.get_radios_async()]
            rs = asyncio.run(go())
            if rs:
                s.how = 'py'
                return rs
        except Exception as e:
            log.debug('winrt radios: %s', e)
        try:
            out = s.ps("Rs|%{'{0}|{1}|{2}' -f [int]$_.Kind,[int]$_.State,$_.Name}")
            s.how = 'ps'
            return [(int(a), int(b), c) for a, b, c in (ln.split('|', 2) for ln in out.splitlines() if ln.count('|') >= 2)]
        except Exception as e:
            log.info('radios unavailable: %s', e)
            return []

    def tether(s):
        # The connection-profile and tethering calls are blocking WinRT calls that keep Python's lock
        # while Windows works (seconds on some PCs), which froze the island. PowerShell runs them in
        # its own process instead.
        try:
            out = s.ps("$m=Tm;if(!$m){'-1'}else{[int]$m.TetheringOperationalState}")
            v = int(out.splitlines()[-1]) if out else -1
            return -1 if v < 0 else 1 if v == 1 else 0
        except Exception as e:
            log.info('hotspot unavailable: %s', e)
            return -1

    def isdark(s):
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize') as k:
                return 0 if int(winreg.QueryValueEx(k, 'AppsUseLightTheme')[0]) else 1
        except OSError:
            return 1

    @Slot(str)
    def tog(s, k):
        if k not in s.st or k in s.busy:
            return
        if s.demo or not on:
            s.st[k] = 0 if s.st[k] == 1 else 1
            s.chg.emit()
            return
        s.busy.add(k)
        s.chg.emit()
        s.bg(s.flip, k)

    def flip(s, k):
        want = s.st.get(k) != 1
        try:
            if k == 'dark':
                s.setdark(want)
            elif k == 'hot':
                s.sethot(want)
            else:
                s.setradio(k, want)
        except Exception as e:
            log.info('quick toggle %s failed: %s', k, e)
            n = dict(wifi='Wi-Fi', bt='Bluetooth', air='Airplane mode', hot='Hotspot', dark='Dark mode')[k]
            m = str(e).strip()
            s.note.emit(n, m if 0 < len(m) < 90 else 'Windows did not allow this', dict(wifi='wifi', bt='bt', air='plane', hot='hot', dark='half')[k])
        s.busy.discard(k)
        s.scan()

    def setradio(s, k, want):
        rs = s.radios()
        if not rs:
            raise RuntimeError('No radios found. Check Settings › Privacy › Radios')
        if k == 'air':
            if want:
                s.keep = {n: st == 1 for _, st, n in rs}
                tgt = {n: False for _, st, n in rs if st == 1}
            else:
                tgt = {n: True for kk, st, n in rs if st != 1 and (s.keep.get(n, False) if s.keep else kk == 1)}
        else:
            kd = 1 if k == 'wifi' else 3
            tgt = {n: want for kk, _, n in rs if kk == kd}
            if not tgt:
                raise RuntimeError(f"No {'Wi-Fi' if kd == 1 else 'Bluetooth'} adapter found on this PC")
        if not tgt:
            return
        try:
            from winrt.windows.devices.radios import Radio, RadioState

            async def go():
                for x in await Radio.get_radios_async():
                    if str(x.name) in tgt:
                        await x.set_state_async(RadioState.ON if tgt[str(x.name)] else RadioState.OFF)
            asyncio.run(go())
            return
        except Exception as e:
            log.debug('winrt set radio: %s', e)
        on_ = ','.join("'" + n.replace("'", "''") + "'" for n, v in tgt.items() if v) or "''"
        off = ','.join("'" + n.replace("'", "''") + "'" for n, v in tgt.items() if not v) or "''"
        s.ps(f"$on=@({on_});$off=@({off});Rs|%{{if($on -contains $_.Name){{Aw ($_.SetStateAsync('On')) ([Windows.Devices.Radios.RadioAccessStatus])|Out-Null}}elseif($off -contains $_.Name){{Aw ($_.SetStateAsync('Off')) ([Windows.Devices.Radios.RadioAccessStatus])|Out-Null}}}}")

    def sethot(s, want):
        out = s.ps("$m=Tm;if(!$m){'nonet'}else{$r=Aw ($m." + ("Start" if want else "Stop") + "TetheringAsync()) ([Windows.Networking.NetworkOperators.NetworkOperatorTetheringOperationResult]);'{0}|{1}' -f [int]$r.Status,$r.AdditionalErrorMessage}", 40)
        if out == 'nonet':
            raise RuntimeError('Connect to the internet first')
        c, _, m = out.partition('|')
        if c.strip() != '0':
            raise RuntimeError(m.strip() or 'Hotspot could not start')

    def setdark(s, want):
        import ctypes
        import winreg
        v = 0 if want else 1
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 0, winreg.KEY_SET_VALUE) as k:
            winreg.SetValueEx(k, 'AppsUseLightTheme', 0, winreg.REG_DWORD, v)
            winreg.SetValueEx(k, 'SystemUsesLightTheme', 0, winreg.REG_DWORD, v)
        r = ctypes.c_ulong()
        ctypes.windll.user32.SendMessageTimeoutW(0xFFFF, 0x001A, 0, 'ImmersiveColorSet', 0x0002, 1000, ctypes.byref(r))
