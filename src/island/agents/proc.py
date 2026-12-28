import os
import sys
import shutil
import logging
import subprocess

log = logging.getLogger('island.agents')
tops = {'explorer.exe', 'services.exe', 'wininit.exe', 'winlogon.exe', 'svchost.exe', 'smss.exe', 'csrss.exe', 'system', 'sihost.exe', 'userinit.exe',
        'systemd', 'init', 'sshd', 'login', 'gnome-shell', 'plasmashell'}
shells = {'bash', 'bash.exe', 'sh', 'sh.exe', 'zsh', 'fish', 'cmd.exe', 'powershell.exe', 'pwsh.exe', 'pwsh', 'conhost.exe', 'openconsole.exe', 'wsl.exe', 'wslhost.exe',
          'python', 'python.exe', 'pythonw.exe', 'python3', 'island.exe', 'dash', 'git-bash.exe', 'mintty.exe', 'env', 'timeout', 'timeout.exe'}


def chain(pid):
    try:
        import psutil
    except ImportError:
        return []
    out = []
    try:
        p = psutil.Process(pid)
        while p is not None and len(out) < 24:
            try:
                n = p.name().lower()
                out.append((p.pid, n, p.create_time()))
            except psutil.Error:
                break
            if n in tops or p.pid <= 4:
                break
            p = p.parent()
    except psutil.Error:
        pass
    return out


def owner(ch, agent):
    hint = {'claude': ('claude',), 'claude-desktop': ('claude',), 'codex': ('codex',), 'gemini': ('gemini', 'node'), 'copilot': ('copilot', 'node'),
            'cursor': ('cursor',), 'antigravity': ('antigravity', 'language_server'), 'opencode': ('opencode', 'bun', 'node'), 'amp': ('amp', 'node'),
            'hermes': ('hermes', 'python')}.get(agent, ())
    for pid, n, t in ch[1:]:
        if agent == 'hermes' and n.startswith('python'):
            return pid, t
        if any(h in n for h in hint) and not n.startswith('python'):
            return pid, t
    for pid, n, t in ch[1:]:
        if n not in shells and n not in tops:
            return pid, t
    return 0, 0.0


def alive(pid, t):
    if not pid:
        return True
    try:
        import psutil
        p = psutil.Process(pid)
        return abs(p.create_time() - t) < 1.0
    except ImportError:
        return True
    except Exception:
        return False


def windows():
    if sys.platform != 'win32':
        return []
    import ctypes
    from ctypes import wintypes
    u = ctypes.windll.user32
    out = []
    cb = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def each(h, _):
        if not u.IsWindowVisible(h) or u.GetWindow(h, 4):
            return True
        pid = wintypes.DWORD(0)
        u.GetWindowThreadProcessId(h, ctypes.byref(pid))
        b = ctypes.create_unicode_buffer(300)
        u.GetWindowTextW(h, b, 300)
        if b.value:
            out.append((int(h), pid.value, b.value))
        return True

    u.EnumWindows(cb(each), 0)
    return out


def raise_(h):
    if sys.platform != 'win32' or not h:
        return False
    import ctypes
    u = ctypes.windll.user32
    if not u.IsWindow(h):
        return False
    root = u.GetAncestor(h, 3) or h
    if u.IsIconic(root):
        u.ShowWindow(root, 9)
    u.keybd_event(0x12, 0, 0, 0)
    u.keybd_event(0x12, 0, 2, 0)
    u.SetForegroundWindow(root)
    return True


def focus(ancestors, console, folder):
    ws = windows()
    name = os.path.basename(folder.rstrip('\\/')).lower() if folder else ''
    for pid in ancestors:
        mine = [w for w in ws if w[1] == pid]
        if not mine:
            continue
        pick = next((w for w in mine if name and name in w[2].lower()), mine[0])
        return raise_(pick[0])
    return raise_(console)


def code():
    for n in ('code', 'code.cmd', 'cursor'):
        p = shutil.which(n)
        if p:
            return p
    la = os.environ.get('LOCALAPPDATA', '')
    for p in (os.path.join(la, 'Programs', 'Microsoft VS Code', 'bin', 'code.cmd'), r'C:\Program Files\Microsoft VS Code\bin\code.cmd'):
        if os.path.exists(p):
            return p
    return ''


def edit(path, line=0):
    c = code()
    if not c:
        return False
    target = f'{path}:{line}' if line else path
    flags = 0x08000000 if sys.platform == 'win32' else 0
    try:
        subprocess.Popen([c, '-g', target] if os.path.isfile(path) else [c, path], creationflags=flags, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return True
    except OSError as e:
        log.warning('vs code: %s', e)
        return False
