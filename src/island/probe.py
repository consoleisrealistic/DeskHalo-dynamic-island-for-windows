import sys
import json
import time
import subprocess

smi = ['nvidia-smi', '--query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,fan.speed', '--format=csv,noheader,nounits']
idle = ('System Idle Process', 'Idle')
gap = 2.0


def num(x, df=-1.0):
    try:
        return float(x)
    except (TypeError, ValueError):
        return df


def gline(ln):
    v = [x.strip() for x in ln.split(',')]
    if len(v) < 5:
        return []
    return [v[0].replace('NVIDIA ', '').replace('GeForce ', ''), num(v[1], 0), num(v[2], 0), num(v[3], 0) / 1024, num(v[4], 0) / 1024,
            num(v[5]) if len(v) > 5 else -1.0, num(v[6]) if len(v) > 6 else -1.0]


class sensors:
    def __init__(s):
        s.cim = s.sto = None
        s.last = {}
        s.at = {}
        s.bad = set()
        if sys.platform == 'win32':
            try:
                import pythoncom
                import win32com.client
                pythoncom.CoInitialize()
                s.cim = win32com.client.GetObject('winmgmts:root\\cimv2')
                s.sto = win32com.client.GetObject('winmgmts:root\\Microsoft\\Windows\\Storage')
            except Exception:
                s.cim = s.sto = None

    def due(s, k, every):
        if k in s.bad or time.time() - s.at.get(k, 0) < every:
            return False
        s.at[k] = time.time()
        return True

    def q(s, ns, sql):
        return list(ns.ExecQuery(sql)) if ns is not None else []

    def read(s):
        o = s.last
        if s.due('cput', 4):
            try:
                ts = []
                for z in s.q(s.cim, 'SELECT HighPrecisionTemperature, Temperature FROM Win32_PerfFormattedData_Counters_ThermalZoneInformation'):
                    k = num(z.HighPrecisionTemperature, 0) / 10 or num(z.Temperature, 0)
                    if k > 250:
                        ts.append(k - 273.15)
                if ts:
                    o['cput'] = round(max(ts), 1)
                else:
                    s.bad.add('cput')
            except Exception:
                s.bad.add('cput')
        if s.due('cpuw', 3):
            try:
                ws = [(str(e.Name or ''), num(e.Power, 0)) for e in s.q(s.cim, 'SELECT Name, Power FROM Win32_PerfFormattedData_Counters_EnergyMeter')]
                pk = [w for n, w in ws if 'PKG' in n.upper() or 'PACKAGE' in n.upper()] or [w for n, w in ws if 'CPU' in n.upper() or 'CORE' in n.upper()]
                if pk:
                    o['cpuw'] = round(max(pk) / 1000, 1)
                else:
                    s.bad.add('cpuw')
            except Exception:
                s.bad.add('cpuw')
        if s.due('ssdt', 20):
            try:
                ts = [num(d.Temperature, 0) for d in s.q(s.sto, 'SELECT Temperature FROM MSFT_StorageReliabilityCounter')]
                ts = [x for x in ts if 0 < x < 120]
                if ts:
                    o['ssdt'] = max(ts)
                else:
                    s.bad.add('ssdt')
            except Exception:
                s.bad.add('ssdt')
        if s.due('wifi', 6) and sys.platform == 'win32':
            try:
                r = subprocess.run(['netsh', 'wlan', 'show', 'interfaces'], capture_output=True, text=True, timeout=4, creationflags=0x08000000)
                sig = rate = None
                for ln in r.stdout.splitlines():
                    k, _, v = ln.partition(':')
                    k = k.strip().lower()
                    if k == 'signal':
                        sig = num(v.strip().rstrip('%'), -1)
                    elif k.startswith('receive rate'):
                        rate = num(v.strip(), -1)
                o['wsig'] = sig if sig is not None else -1
                o['wrate'] = rate if rate is not None else -1
            except Exception:
                s.bad.add('wifi')
        return dict(o)


def card(st):
    if not st['nv']:
        return []
    try:
        r = subprocess.run(smi, capture_output=True, text=True, timeout=4, creationflags=0x08000000 if sys.platform == 'win32' else 0)
        return gline(r.stdout.strip().splitlines()[0])
    except FileNotFoundError:
        st['nv'] = False
    except Exception:
        pass
    return []


def main():
    import psutil
    boss = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    n = psutil.cpu_count() or 1
    st = dict(nv=True)
    sn = sensors()
    for p in psutil.process_iter(['cpu_percent']):
        pass
    while not boss or psutil.pid_exists(boss):
        time.sleep(gap)
        try:
            rows = []
            for p in psutil.process_iter(['name', 'cpu_percent', 'memory_info']):
                i = p.info
                if i['name'] and i['memory_info'] and p.pid:
                    rows.append(dict(n=i['name'].removesuffix('.exe'), c=(i['cpu_percent'] or 0.0) / n, m=i['memory_info'].rss / 1048576))
            top = sorted((r for r in rows if r['n'] not in idle), key=lambda r: (r['c'], r['m']), reverse=True)[:6]
            drives = []
            for dp in psutil.disk_partitions():
                try:
                    u = psutil.disk_usage(dp.mountpoint)
                    drives.append(dict(n=dp.device.rstrip('\\') if sys.platform == 'win32' else dp.mountpoint, p=u.percent, f=u.free / 1073741824, t=u.total / 1073741824))
                except OSError:
                    continue
            sys.stdout.write(json.dumps(dict(procs=top, count=len(rows), drives=drives[:6], gpu=card(st), sens=sn.read())) + '\n')
            sys.stdout.flush()
        except (BrokenPipeError, OSError):
            return 0
        except Exception:
            continue
    return 0


if __name__ == '__main__':
    sys.exit(main())
