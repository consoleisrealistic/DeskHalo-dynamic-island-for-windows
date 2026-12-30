"""Starts the island on Windows and prints what it uses: memory as Task Manager shows it, processor share, and how fast it opens again."""
import os
import sys
import time
import json
import tempfile
import subprocess

import psutil

out = sys.argv[1] if len(sys.argv) > 1 else '.'
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
exe = [os.path.abspath(sys.argv[2])] if len(sys.argv) > 2 else [sys.executable, os.path.join(root, 'main.py'), '--nodeps']
cores = psutil.cpu_count() or 1


def private(p):
    """Private working set in MB, the number in Task Manager."""
    r = subprocess.run(['powershell', '-NoProfile', '-Command',
                        f'(Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess={p.pid}").WorkingSetPrivate'], capture_output=True, text=True)
    return int(r.stdout.strip() or 0) / 1048576


def all_of(p):
    return [p] + p.children(recursive=True)


def look(tag, p, secs):
    ps = all_of(p)
    c0 = {x.pid: sum(x.cpu_times()[:2]) for x in ps}
    th0 = {t.id: t.user_time + t.system_time for t in p.threads()}
    t0 = time.time()
    mem = []
    while time.time() - t0 < secs:
        time.sleep(max(1, secs / 6))
        mem.append(private(p))
    dt = time.time() - t0
    c1 = {}
    for x in ps:
        try:
            c1[x.pid] = sum(x.cpu_times()[:2])
        except psutil.Error:
            pass
    own = 100 * (c1[p.pid] - c0[p.pid]) / dt / cores
    kids = 100 * sum(c1[i] - c0[i] for i in c1 if i != p.pid) / dt / cores
    mi = p.memory_info()
    print(f'{tag:26} private {min(mem):.0f}-{max(mem):.0f} MB  end {mem[-1]:.0f}  ws {mi.rss / 1048576:.0f}  commit {mi.private / 1048576:.0f}  cpu {own:.2f}% (helpers {kids:.2f}%)  threads {p.num_threads()}  cores {cores}', flush=True)
    top = sorted(((t.user_time + t.system_time - th0.get(t.id, 0), t.id) for t in p.threads()), reverse=True)[:5]
    print('    busiest threads', ', '.join(f'{i}:{1000 * d / dt:.1f} ms/s' for d, i in top), flush=True)
    kid = [f'{x.name()} {private(x):.0f} MB' for x in ps[1:] if x.is_running()]
    if kid:
        print('    helpers', kid, flush=True)


def tell(d, *a):
    subprocess.run([*exe, '--data', d, *a], cwd=root, timeout=40)


def run(tag, cfg, spy=False, more=(), env=None):
    d = os.path.join(tempfile.mkdtemp(), 'data')
    os.makedirs(d)
    with open(os.path.join(d, 'cfg.json'), 'w', encoding='utf-8') as f:
        json.dump(dict(cfg, hello=True, links=True), f)
    p = psutil.Process(subprocess.Popen([*exe, '--debug', '--data', d, *more], cwd=root, stderr=open(os.path.join(out, f'err-{tag}.txt'), 'w'), env={**os.environ, 'QSG_INFO': '1', **(env or {})}).pid)
    print(f'--- {tag}', flush=True)
    time.sleep(25)
    look('25 s after start', p, 12)
    time.sleep(40)
    look('untouched', p, 60)
    if spy:
        subprocess.run(['py-spy', 'record', '-p', str(p.pid), '-d', '40', '-r', '50', '--format', 'raw', '-o', os.path.join(out, f'spy-{tag}.txt'), '--nonblocking', '--threads'], capture_output=True)
    for page in ('home', 'stats'):
        tell(d, '--open', page)
        time.sleep(3)
        look('open ' + page, p, 8)
    tell(d, '--open', 'home')
    time.sleep(1)
    time.sleep(25)
    look('closed again', p, 20)
    time.sleep(50)
    look('left alone after that', p, 20)
    for x in reversed(all_of(p)):
        try:
            x.kill()
        except psutil.Error:
            pass
    time.sleep(1)
    lg = os.path.join(d, 'island.log')
    with open(lg, encoding='utf-8', errors='replace') as f:
        t = f.read()
    with open(os.path.join(out, f'log-{tag}.txt'), 'w', encoding='utf-8') as f:
        f.write(t)
    for ln in t.splitlines():
        if any(k in ln for k in ('stalled', 'own usage', 'handed back')):
            print('   ', ln, flush=True)


def hook():
    """How long an agent waits for one event."""
    ts = []
    for _ in range(6):
        t = time.perf_counter()
        subprocess.run([*[x for x in exe if x != '--nodeps'], '--helper', 'hook', '--agent', 'claude'], input=b'{"hook_event_name": "PostToolUse", "tool_name": "Read", "session_id": "x"}',
                       capture_output=True, timeout=30)
        ts.append(round((time.perf_counter() - t) * 1000))
    print('agent hook, ms:', ts, flush=True)


if __name__ == '__main__':
    if len(exe) == 1:
        # While the island runs, as it does for real.
        p = subprocess.Popen([*exe, '--data', tempfile.mkdtemp()], cwd=root)
        time.sleep(40)
        hook()
        p.kill()
        time.sleep(2)
        print('and without the island:')
        hook()
        if 'hook' in sys.argv:
            sys.exit()
        run('plain', {})
        sys.exit()
    run('plain', {}, True)
    run('music', {}, more=('--demo',), env={'QSG_RENDER_LOOP': 'threaded'})
    run('music without glow', dict(led=0), more=('--demo',), env={'QSG_RENDER_LOOP': 'threaded'})
