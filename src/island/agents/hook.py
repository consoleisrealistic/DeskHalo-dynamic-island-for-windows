import os
import sys
import json
import time
import queue
import socket
import tempfile
import threading

names = {
    'BeforeTool': 'PreToolUse', 'BeforeToolSelection': 'PreToolUse', 'AfterTool': 'PostToolUse', 'BeforeAgent': 'UserPromptSubmit', 'AfterAgent': 'Stop',
    'startup': 'SessionStart', 'exit': 'SessionEnd', 'PreInvocation': 'UserPromptSubmit', 'PostInvocation': 'PostToolUse',
    'pre_tool_use': 'PreToolUse', 'post_tool_use': 'PostToolUse', 'user_prompt_submit': 'UserPromptSubmit', 'session_start': 'SessionStart', 'session_end': 'SessionEnd', 'stop': 'Stop',
    'sessionStart': 'SessionStart', 'userPromptSubmitted': 'UserPromptSubmit', 'agentStop': 'Stop', 'notification': 'Notification', 'preToolUse': 'PreToolUse',
    'postToolUse': 'PostToolUse', 'permissionRequest': 'PermissionRequest', 'sessionEnd': 'SessionEnd', 'beforeSubmitPrompt': 'UserPromptSubmit',
    'postToolUseFailure': 'PostToolUseFailure', 'subagentStart': 'SubagentStart', 'subagentStop': 'SubagentStop', 'errorOccurred': 'StopFailure',
}
alias = (('CommandLine', 'command'), ('FilePath', 'file_path'), ('TargetFile', 'file_path'), ('AbsolutePath', 'file_path'), ('Path', 'path'), ('Url', 'url'), ('Query', 'query'), ('Pattern', 'pattern'))
deciders = ('claude', 'claude-desktop', 'codex', 'copilot', 'opencode')
jsonish = ('gemini', 'antigravity', 'copilot')
drop = ('tool_response', 'tool_output')
cap = 2000
editcap = 256 * 1024
term = (('term_program', 'TERM_PROGRAM'), ('wt_session', 'WT_SESSION'), ('vscode_pid', 'VSCODE_PID'), ('wsl_distro', 'WSL_DISTRO_NAME'))


def pipe():
    u = os.environ.get('USERNAME') or os.environ.get('USER') or 'me'
    u = ''.join(c for c in u if c.isalnum() or c in '-_') or 'me'
    return 'island-agents-' + u


def stdio():
    if sys.platform != 'win32':
        return
    import ctypes
    import msvcrt
    k = ctypes.windll.kernel32
    k.GetStdHandle.restype = ctypes.c_void_p
    for attr, n, mode, flag in (('stdin', -10, 'rb', os.O_RDONLY), ('stdout', -11, 'wb', os.O_WRONLY)):
        if getattr(sys, attr) is not None and getattr(getattr(sys, attr), 'buffer', None) is not None:
            continue
        h = k.GetStdHandle(n)
        if h in (None, 0, ctypes.c_void_p(-1).value):
            continue
        try:
            f = os.fdopen(msvcrt.open_osfhandle(h, flag | os.O_BINARY), mode, buffering=0)
            setattr(sys, attr, type('w', (), {'buffer': f, 'write': lambda s, t, f=f: f.write(t.encode()), 'flush': lambda s: None, 'read': lambda s, f=f: f.read().decode('utf-8', 'replace')})())
        except OSError:
            pass


def slurp():
    try:
        return sys.stdin.buffer.read()
    except Exception:
        try:
            return sys.stdin.read().encode('utf-8')
        except Exception:
            return b''


def say(line):
    if line is None:
        return
    try:
        sys.stdout.buffer.write((line + '\n').encode('utf-8'))
        sys.stdout.buffer.flush()
    except Exception:
        try:
            sys.stdout.write(line + '\n')
            sys.stdout.flush()
        except Exception:
            pass


def argv(a):
    agent, ev, i = 'claude', '', 0
    while i < len(a):
        if a[i] == '--agent' and i + 1 < len(a):
            agent = a[i + 1].lower()
            i += 2
            continue
        if not a[i].startswith('--') and not ev:
            ev = a[i]
        i += 1
    return agent, ev


def text(m, k):
    v = m.get(k)
    return v if isinstance(v, str) and v else ''


def fields(m):
    tc = m.get('toolCall') if isinstance(m.get('toolCall'), dict) else {}
    if not text(m, 'tool_name'):
        n = text(m, 'toolName') or text(tc, 'name') or text(m, 'tool')
        if n:
            m['tool_name'] = n
    if not isinstance(m.get('tool_input'), dict):
        a = m.get('toolArgs')
        if isinstance(a, str):
            try:
                a = json.loads(a)
            except ValueError:
                a = None
        if not isinstance(a, dict) and isinstance(tc.get('args'), dict):
            a = dict(tc['args'])
        if isinstance(a, dict):
            for x, y in alias:
                if x in a and y not in a:
                    a[y] = a[x]
            m['tool_input'] = a
    if not text(m, 'session_id'):
        sid = next((text(m, k) for k in ('conversationId', 'conversation_id', 'sessionId', 'thread_id') if text(m, k)), '') or os.environ.get('GEMINI_SESSION_ID', '')
        if sid:
            m['session_id'] = sid
    if not text(m, 'cwd'):
        c = text(m, 'workdir')
        if not c:
            for k in ('workspacePaths', 'workspace_roots'):
                v = m.get(k)
                if isinstance(v, list) and v and isinstance(v[0], str):
                    c = v[0]
                    break
        m['cwd'] = c or os.getcwd()


def cut(v, n):
    if isinstance(v, str):
        return v if len(v) <= n else v[:n] + '\u2026'
    if isinstance(v, list):
        return [cut(x, n) for x in v[:200]]
    if isinstance(v, dict):
        return {k: cut(x, n) for k, x in list(v.items())[:200]}
    return v


def console():
    if sys.platform != 'win32':
        return 0
    try:
        import ctypes
        return int(ctypes.windll.kernel32.GetConsoleWindow() or 0)
    except Exception:
        return 0


def connect(wait=0.4):
    start = time.monotonic()
    end = start + wait
    while True:
        try:
            if sys.platform == 'win32':
                return open('\\\\.\\pipe\\' + pipe(), 'r+b', buffering=0)
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.settimeout(0.4)
            s.connect(os.path.join(tempfile.gettempdir(), pipe()))
            s.settimeout(None)
            return s.makefile('rwb', buffering=0)
        except OSError as e:
            # No pipe at all means DeskHalo is not running, so the agent goes on at once. A busy one is worth the wait.
            if time.monotonic() > (min(end, start + 0.06) if isinstance(e, FileNotFoundError) else end):
                return None
            time.sleep(0.03)


def talk(line, wait, q, patience=0.4):
    f = connect(patience)
    if f is None:
        q.put(None)
        return
    try:
        f.write(line.encode('utf-8'))
        f.flush()
        if not wait:
            q.put(None)
            return
        buf = b''
        while b'\n' not in buf:
            c = f.read(1) if sys.platform == 'win32' else f.read(256)
            if not c:
                break
            buf += c
        q.put(buf.decode('utf-8', 'replace').strip() or None)
    except Exception:
        q.put(None)


def reply(agent, ev, d, src):
    if ev != 'PermissionRequest':
        # An empty answer leaves Antigravity's own permission rules in charge. "ask" would add a prompt to every tool.
        return '{}' if agent in jsonish else None
    d = d if agent in deciders and d in ('allow', 'always', 'deny') else None
    if agent == 'copilot':
        return json.dumps({'permissionDecision': {'allow': 'allow', 'always': 'allow', 'deny': 'deny'}.get(d, 'ask')})
    if d is None:
        return None
    if d == 'deny':
        dec = {'behavior': 'deny', 'message': 'Denied from DeskHalo'}
    else:
        dec = {'behavior': 'allow'}
        if d == 'always' and agent in ('claude', 'claude-desktop') and isinstance(src.get('permission_suggestions'), list) and src['permission_suggestions']:
            dec['updatedPermissions'] = src['permission_suggestions']
        if src.get('tool_name') == 'ExitPlanMode' and isinstance(src.get('tool_input'), dict):
            dec['updatedInput'] = src['tool_input']
    return json.dumps({'hookSpecificOutput': {'hookEventName': 'PermissionRequest', 'decision': dec}})


def edits(m):
    t = (m.get('tool_name') or '').split(':')[-1].split('__')[-1].lower()
    return any(w in t for w in ('edit', 'write', 'replace', 'patch', 'create', 'delete', 'notebook', 'insert', 'move', 'rename')) and 'read' not in t


def limits(m):
    rl = m.get('rate_limits')
    if not isinstance(rl, dict) or not rl:
        return
    out = {}
    for k, v in rl.items():
        if isinstance(v, dict):
            out[str(k)[:40]] = {x: v.get(x) for x in ('used_percentage', 'resets_at') if isinstance(v.get(x), (int, float, str))}
    if not out:
        return
    msg = {'hook_event_name': 'Limits', 'island_agent': 'claude', 'rate_limits': out, 'island_wait': ''}
    t = threading.Thread(target=talk, args=(json.dumps(msg) + '\n', False, queue.Queue(), 0.15), daemon=True)
    t.start()
    return t


def gitbash(shutil):
    # Claude Code on Windows runs status lines with Git Bash. System32\bash.exe is WSL, so skip it.
    cands = [os.environ.get('CLAUDE_CODE_GIT_BASH_PATH', '')]
    g = shutil.which('git')
    if g:
        root = os.path.dirname(os.path.dirname(g))
        cands += [os.path.join(root, 'bin', 'bash.exe'), os.path.join(root, 'usr', 'bin', 'bash.exe')]
    for v in ('ProgramFiles', 'ProgramFiles(x86)', 'LOCALAPPDATA'):
        b = os.environ.get(v, '')
        if b:
            cands += [os.path.join(b, 'Git', 'bin', 'bash.exe'), os.path.join(b, 'Programs', 'Git', 'bin', 'bash.exe')]
    sysdir = os.path.normcase(os.environ.get('SystemRoot', 'C:\\Windows'))
    for c in cands:
        if c and os.path.isfile(c) and not os.path.normcase(c).startswith(sysdir):
            return c
    return None


def chain(prev, raw):
    import base64
    import shutil
    import subprocess
    try:
        cmd = base64.urlsafe_b64decode(prev + '=' * (-len(prev) % 4)).decode('utf-8')
    except Exception:
        return None
    sh = os.environ.get('SHELL') if sys.platform != 'win32' else gitbash(shutil)
    quiet = dict(creationflags=0x08000000) if sys.platform == 'win32' else {}
    try:
        if sh:
            r = subprocess.run([sh, '-c', cmd], input=raw, capture_output=True, timeout=8, **quiet)
        else:
            r = subprocess.run(cmd, shell=True, input=raw, capture_output=True, timeout=8, **quiet)
        return r.stdout
    except Exception:
        return None


def statusline(a):
    raw = slurp()
    if raw.startswith(b'\xef\xbb\xbf'):
        raw = raw[3:]
    try:
        m = json.loads(raw.decode('utf-8', 'replace'))
    except ValueError:
        m = {}
    m = m if isinstance(m, dict) else {}
    try:
        t = limits(m)
    except Exception:
        t = None
    prev = next((x[4:] for x in a if x.startswith('b64:')), '')
    out = chain(prev, raw) if prev else None
    if out is not None:
        try:
            sys.stdout.buffer.write(out)
            sys.stdout.buffer.flush()
        except Exception:
            pass
        if t:
            t.join(0.3)
        os._exit(0)
    model = m.get('model', {}).get('display_name', '') if isinstance(m.get('model'), dict) else ''
    cwd = os.path.basename(str((m.get('workspace') or {}).get('current_dir') or m.get('cwd') or '').rstrip('\\/'))
    rl = m.get('rate_limits') if isinstance(m.get('rate_limits'), dict) else {}
    parts = [x for x in (model, cwd) if x]
    for k, n in (('five_hour', '5h'), ('seven_day', '7d')):
        v = rl.get(k)
        if isinstance(v, dict) and isinstance(v.get('used_percentage'), (int, float)):
            parts.append(f"{n} {round(v['used_percentage'])}%")
    say(' · '.join(parts))
    if t:
        t.join(0.3)
    os._exit(0)


def main():
    stdio()
    agent, arg = argv(sys.argv[1:])
    if arg == 'statusline':
        statusline(sys.argv[1:])
    raw = slurp()
    if raw.startswith(b'\xef\xbb\xbf'):
        raw = raw[3:]
    try:
        m = json.loads(raw.decode('utf-8', 'replace'))
    except ValueError:
        m = None
    if not isinstance(m, dict):
        say(reply(agent, names.get(arg, arg), None, {}))
        os._exit(0)
    src = json.loads(json.dumps(m))
    ev = text(m, 'hook_event_name') or text(m, 'hookEventName') or arg
    ev = names.get(ev, ev)
    if ev == 'Stop' and m.get('status') == 'error':
        ev = 'StopFailure'
    if agent == 'claude' and os.environ.get('CLAUDE_CODE_ENTRYPOINT') == 'claude-desktop':
        agent = 'claude-desktop'
    fields(m)
    for k in drop:
        m.pop(k, None)
    m['hook_event_name'] = ev
    m['island_agent'] = agent
    m['island_pid'] = os.getpid()
    m['island_ppid'] = os.getppid()
    m['island_console'] = console()
    m['island_term'] = {k: os.environ.get(v, '') for k, v in term}
    if os.environ.get('CURSOR_TRACE_ID'):
        m['island_term']['editor'] = 'cursor'
    snap = ev == 'PreToolUse' and edits(m)
    keep = ev == 'PostToolUse' and edits(m)
    m = {k: (cut(v, editcap) if keep and k == 'tool_input' else cut(v, cap)) for k, v in m.items()}
    wait = ev == 'PermissionRequest' and agent in deciders
    m['island_wait'] = 'answer' if wait else 'ack' if snap else ''
    q = queue.Queue()
    threading.Thread(target=talk, args=(json.dumps(m) + '\n', wait or snap, q), daemon=True).start()
    try:
        d = q.get(timeout=110 if wait else 2.5 if snap else 2)
    except queue.Empty:
        d = None
    say(reply(agent, ev, d, src))
    os._exit(0)


if __name__ == '__main__':
    main()
