"""Text shortcuts: type a short form such as ;addr anywhere and the full text takes its place.

Off until it is turned on. Keys are read with Windows raw input, which only watches and can never slow typing down.
The last few characters are kept in memory to compare with the short forms. They are never written down or sent anywhere.
"""
import re
import time
import logging
import threading
import datetime

from PySide6.QtCore import QObject, Property, Signal, Slot

from . import win, lang

log = logging.getLogger('island.snips')
keep = 40
most = 200


class matcher:
    """Follows what is typed and says which short form was just completed. No Windows in here."""

    def __init__(s):
        s.buf, s.last, s.keys = '', 0.0, {}

    def load(s, rows):
        s.keys = {r['k']: r['t'] for r in rows}
        s.buf = ''

    def clear(s):
        s.buf = ''

    def back(s):
        s.buf = s.buf[:-1]

    def add(s, ch, now=None):
        """One typed character. Returns (short form, the end character that has to be typed again) or None."""
        now = time.monotonic() if now is None else now
        if now - s.last > 20:
            s.buf = ''
        s.last = now
        s.buf = (s.buf + ch)[-keep:]
        if ch in ' \t\r\n.,!?':
            hit = s.find(s.buf[:-1])
            if hit:
                s.buf = ''
                return hit, ch
            if ch in '\t\r\n':
                s.buf = ''
            return None
        hit = s.find(s.buf)
        # ;a must not fire while ;addr is being typed, and a plain word waits for the space after it.
        if hit and not hit[0].isalnum() and not any(k != hit and k.startswith(hit) for k in s.keys):
            s.buf = ''
            return hit, ''
        return None

    def find(s, t):
        best = ''
        for k in s.keys:
            if len(k) > len(best) and t.endswith(k):
                b = t[-len(k) - 1:-len(k)]
                if not b or not (b.isalnum() or b == '_') or not k[0].isalnum() and b not in (k[0],) and not b.isalnum():
                    best = k
        return best


def fill(t, now=None, clip=''):
    """Puts the date, time and clipboard in, and finds where the cursor should end up: (text, steps left)."""
    now = now or datetime.datetime.now()
    d = lang.now.loc.toString(now.date(), lang.now.loc.dateFormat(lang.now.loc.FormatType.ShortFormat)) if lang.now.code != 'en' else f'{now.day} {now:%B %Y}'
    t = t.replace('\r', '').replace('{date}', d).replace('{time}', lang.hm(now.timetuple())).replace('{day}', lang.day('%A', now.date())).replace('{clipboard}', clip)
    i = t.find('{cursor}')
    if i < 0:
        return t, 0
    t = t[:i] + t[i + 8:].replace('{cursor}', '')
    return t, len(t) - i


def good(k):
    k = str(k or '').strip()
    if len(k) < 2 or len(k) > 24:
        return '', 'Use 2 to 24 characters for the short form'
    if re.search(r'\s', k):
        return '', 'The short form cannot have spaces'
    return k, ''


class snips(QObject):
    chg = Signal()
    hit = Signal(str, str)

    def __init__(s, st, cfg, demo=False):
        super().__init__()
        s.st, s.cfg, s.demo = st, cfg, demo
        got = st.get('snips', None)
        s.rows = [dict(k=str(x['k']), t=str(x['t'])) for x in got if isinstance(x, dict) and x.get('k') and x.get('t')][:most] if isinstance(got, list) else []
        s._err = ''
        s.th = None
        s.hit.connect(s.put)

    items = Property('QVariantList', lambda s: [dict(x) for x in s.rows], notify=chg)
    err = Property(str, lambda s: s._err, notify=chg)

    def start(s):
        s.sync()

    def sync(s):
        want = bool(s.cfg.value('snipon')) and bool(s.rows) and win.on and not s.demo
        if want and s.th is None:
            s.th = watcher(lambda k, e: s.hit.emit(k, e))
            s.th.load(s.rows)
            s.th.start()
        elif not want and s.th is not None:
            s.th.quit()
            s.th = None
        elif s.th is not None:
            s.th.load(s.rows)

    def stop(s):
        if s.th is not None:
            s.th.quit()
            s.th = None

    def save(s):
        s.st.put('snips', s.rows)
        s.sync()
        s.chg.emit()

    @Slot(str, str, str, result=bool)
    def put_(s, was, k, t):
        k, s._err = good(k)
        t = str(t or '').replace('\r', '')
        if not s._err and not t.strip():
            s._err = 'Write the full text too'
        if not s._err and len(t) > 5000:
            s._err = 'The full text can have up to 5,000 characters'
        if not s._err and k != was and any(x['k'] == k for x in s.rows):
            s._err = 'That short form is already used'
        if not s._err and not was and len(s.rows) >= most:
            s._err = 'That is the most shortcuts you can have'
        if s._err:
            s.chg.emit()
            return False
        i = next((i for i, x in enumerate(s.rows) if x['k'] == was), -1)
        if i >= 0:
            s.rows[i] = dict(k=k, t=t)
        else:
            s.rows = [dict(k=k, t=t)] + s.rows
        s.save()
        return True

    @Slot(str)
    def remove(s, k):
        s.rows = [x for x in s.rows if x['k'] != k]
        s._err = ''
        s.save()

    @Slot()
    def calm(s):
        s._err = ''
        s.chg.emit()

    def put(s, k, end):
        t = next((x['t'] for x in s.rows if x['k'] == k), '')
        if t:
            threading.Thread(target=s.swap, args=(k, t, end), name='snip', daemon=True).start()

    def swap(s, k, t, end):
        try:
            if password():
                return
            h = win.foreground()
            t, left = fill(t, clip=(win.cliptext() or '') if '{clipboard}' in t else '')
            if end in ('\r', '\n', '\t'):
                # Enter or Tab already did something in that app, so the short form is no longer at the cursor.
                return
            if win.foreground() != h:
                return
            win.held()
            # Whatever was typed in the meantime is taken back too and typed again after the text. All of it goes out
            # in one piece, which Windows never mixes with keys you press at that moment.
            more = s.th.since() if s.th is not None else ''
            cut = len(k) + len(end) + len(more)
            tail = '' if left else end + more
            if '\n' in t or len(t) > 1500:
                win.typed(back=cut)
                time.sleep(.03)
                win.putpaste(t)
                win.typed(text=tail, left=left)
            else:
                win.typed(back=cut, text=t + tail, left=left)
            if left and more:
                win.typed(text=more)
        except Exception as e:
            log.warning('text shortcut: %s', e)


def password():
    """True when the cursor is in a password box."""
    import ctypes
    from ctypes import wintypes

    class gui(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('flags', wintypes.DWORD), ('active', wintypes.HWND), ('focus', wintypes.HWND), ('capture', wintypes.HWND), ('menu', wintypes.HWND), ('move', wintypes.HWND), ('caret', wintypes.HWND), ('rc', wintypes.RECT)]
    g = gui(size=ctypes.sizeof(gui))
    if win.u32.GetGUIThreadInfo(0, ctypes.byref(g)) and g.focus:
        cls = ctypes.create_unicode_buffer(64)
        win.u32.GetClassNameW(wintypes.HWND(g.focus), cls, 64)
        if 'edit' in cls.value.lower() and win.u32.GetWindowLongPtrW(g.focus, -16) & 0x20:
            return True
    # Browsers and modern apps draw their own boxes; Windows' accessibility service knows which one is for a password.
    ole = ctypes.windll.ole32
    mine = ole.CoInitializeEx(None, 0) in (0, 1)

    def guid(x):
        g = (ctypes.c_byte * 16)()
        ole.CLSIDFromString(ctypes.c_wchar_p(x), g)
        return g

    def call(o, i, *a, types=()):
        t = ctypes.cast(o, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p)))[0][i]
        return ctypes.WINFUNCTYPE(ctypes.c_long, ctypes.c_void_p, *types)(t)(o, *a)
    ui, el = ctypes.c_void_p(), ctypes.c_void_p()
    try:
        if ole.CoCreateInstance(guid('{ff48dba4-60ef-4201-aa87-54103eef594e}'), None, 1, guid('{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}'), ctypes.byref(ui)) or not ui:
            return False
        if call(ui, 8, ctypes.byref(el), types=(ctypes.c_void_p,)) or not el:
            return False
        v = (ctypes.c_ushort * 12)()
        return call(el, 10, 30019, ctypes.byref(v), types=(ctypes.c_int, ctypes.c_void_p)) == 0 and v[0] == 11 and v[4] != 0
    except Exception as e:
        log.debug('focused field: %s', e)
        return False
    finally:
        for o in (el, ui):
            if o:
                call(o, 2)
        if mine:
            ole.CoUninitialize()


class watcher(threading.Thread):
    def __init__(s, got):
        super().__init__(name='snipkeys', daemon=True)
        s.got, s.m, s.tid, s.fg = got, matcher(), 0, 0
        s.lk = threading.Lock()
        s.up = threading.Event()

    def load(s, rows):
        with s.lk:
            s.m.load(rows)

    def since(s):
        with s.lk:
            t = s.m.buf
            s.m.clear()
            return t

    def quit(s):
        if s.up.wait(3) and s.tid:
            win.u32.PostThreadMessageW(s.tid, 0x0012, 0, 0)

    def run(s):
        import ctypes
        from ctypes import wintypes
        u, k = win.u32, win.k32

        class dev(ctypes.Structure):
            _fields_ = [('page', wintypes.USHORT), ('usage', wintypes.USHORT), ('flags', wintypes.DWORD), ('target', wintypes.HWND)]

        class head(ctypes.Structure):
            _fields_ = [('type', wintypes.DWORD), ('size', wintypes.DWORD), ('device', wintypes.HANDLE), ('wp', wintypes.WPARAM)]

        class keyb(ctypes.Structure):
            _fields_ = [('make', wintypes.USHORT), ('flags', wintypes.USHORT), ('res', wintypes.USHORT), ('vk', wintypes.USHORT), ('msg', wintypes.UINT), ('extra', wintypes.ULONG)]

        class raw(ctypes.Structure):
            _fields_ = [('h', head), ('kb', keyb), ('pad', ctypes.c_byte * 16)]
        u.GetRawInputData.argtypes = [ctypes.c_void_p, wintypes.UINT, ctypes.c_void_p, ctypes.POINTER(wintypes.UINT), wintypes.UINT]
        u.GetRawInputData.restype = wintypes.UINT
        u.ToUnicodeEx.argtypes = [wintypes.UINT, wintypes.UINT, ctypes.c_void_p, wintypes.LPWSTR, ctypes.c_int, wintypes.UINT, ctypes.c_void_p]
        u.GetKeyboardLayout.restype = ctypes.c_void_p
        u.GetKeyboardLayout.argtypes = [wintypes.DWORD]

        def key(vk, make):
            fg = u.GetForegroundWindow()
            # A click since the last key may have moved the cursor.
            if fg != s.fg or [c for c in (1, 2) if u.GetAsyncKeyState(c) & 1]:
                s.fg = fg
                s.m.clear()
            if vk in (0x10, 0x11, 0x12, 0x5B, 0x5C, 0x14, 0x90, 0x91, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xFF, 0):
                return
            dn = lambda c: bool(u.GetAsyncKeyState(c) & 0x8000)
            ctrl, alt = dn(0x11), dn(0x12)
            if vk == 0x08:
                s.m.clear() if ctrl else s.m.back()
                return
            if vk in (0x1B, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x2D, 0x2E) or dn(0x5B) or dn(0x5C) or ctrl != alt:
                s.m.clear()
                return
            st = (ctypes.c_ubyte * 256)()
            for c in (0x10, 0x11, 0x12):
                if dn(c):
                    st[c] = 0x80
            if u.GetKeyState(0x14) & 1:
                st[0x14] = 1
            out = ctypes.create_unicode_buffer(8)
            tid = u.GetWindowThreadProcessId(fg, None) if fg else 0
            # Flag 4 leaves the keyboard's own state alone, so accents typed with dead keys still work.
            n = u.ToUnicodeEx(vk, make, st, out, 8, 4, u.GetKeyboardLayout(tid))
            if n <= 0:
                return
            for ch in out.value[:n]:
                if ch < ' ' and ch not in '\t\r\n':
                    continue
                hit = s.m.add(ch)
                if hit:
                    s.got(*hit)

        def handle(h, m, w, l):
            if m == 0x00FF:
                r, n = raw(), wintypes.UINT(ctypes.sizeof(raw))
                try:
                    if u.GetRawInputData(l, 0x10000003, ctypes.byref(r), ctypes.byref(n), ctypes.sizeof(head)) not in (0, 0xFFFFFFFF):
                        with s.lk:
                            if r.h.type == 1 and r.h.device and not r.kb.flags & 1:
                                key(r.kb.vk, r.kb.make)
                except Exception as e:
                    log.debug('raw key: %s', e)
            return u.DefWindowProcW(h, m, w, l)
        try:
            s.tid = k.GetCurrentThreadId()
            s.proc = win.wndproc(handle)
            wc = win.wndclass()
            wc.proc, wc.inst, wc.name = s.proc, k.GetModuleHandleW(None), f'islandsnips{s.tid}'
            u.RegisterClassW(ctypes.byref(wc))
            hw = u.CreateWindowExW(0, wc.name, 'island', 0, 0, 0, 0, 0, wintypes.HWND(-3), None, wc.inst, None)
            ds = (dev * 1)(dev(1, 6, 0x100, hw))
            if not u.RegisterRawInputDevices(ds, 1, ctypes.sizeof(dev)):
                log.warning('text shortcuts could not watch the keyboard: %s', k.GetLastError())
            else:
                log.info('text shortcuts on')
            msg = wintypes.MSG()
            u.PeekMessageW(ctypes.byref(msg), None, 0, 0, 0)
            s.up.set()
            while u.GetMessageW(ctypes.byref(msg), None, 0, 0) > 0:
                u.TranslateMessage(ctypes.byref(msg))
                u.DispatchMessageW(ctypes.byref(msg))
            ds = (dev * 1)(dev(1, 6, 0x1, None))
            u.RegisterRawInputDevices(ds, 1, ctypes.sizeof(dev))
            u.DestroyWindow(wintypes.HWND(hw))
            log.info('text shortcuts off')
        except Exception as e:
            log.warning('text shortcuts stopped: %s', e)
            s.up.set()
