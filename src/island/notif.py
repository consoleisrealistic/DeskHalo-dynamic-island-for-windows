import sys
import time
import asyncio
import ctypes
import logging
import threading
import os
import hashlib
import tempfile

from PySide6.QtCore import QObject, Signal

log = logging.getLogger('island.notif')


# States in which Windows counts its notifications. The first is from Windows 11, the second from Windows 10.
states = (0x0D83063EA3B8D035, 0x0D83063EA3BC1035)


def stamp():
    """Goes up when a notification comes or goes. None when this Windows does not tell. Asks only the kernel, so it costs nothing."""
    try:
        ask = ctypes.WinDLL('ntdll').NtQueryWnfStateData
    except (AttributeError, OSError):
        return None
    ask.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
    ask.restype = ctypes.c_long
    out = []
    buf = ctypes.create_string_buffer(4096)
    for x in states:
        name, at, size = ctypes.c_uint64(x), ctypes.c_ulong(), ctypes.c_ulong(len(buf))
        ok = ask(ctypes.byref(name), None, None, ctypes.byref(at), buf, ctypes.byref(size)) == 0
        out.append(at.value if ok else 0)
    return tuple(out) if any(out) else None


class pace:
    """When to read the list of notifications. Each read makes Windows write to its database, on some PCs many megabytes,
    so it is read when something changed. Reads that bring nothing new move further apart."""
    least = 0.8
    most = 30.0
    blind = 10.0

    def __init__(s):
        s.at = None
        s.mark = None
        s.gap = s.least

    def due(s, mark, now):
        if s.at is not None:
            if mark is not None and mark == s.mark:
                return False
            if now - s.at < min(s.gap, s.blind if mark is None else s.most):
                return False
        s.at, s.mark = now, mark
        return True

    def done(s, new):
        s.gap = s.least if new else min(s.gap * 2, s.most)

    def failed(s):
        s.mark = None
        s.gap = min(s.gap * 2, s.most)


class notif(QObject):
    got = Signal(str, str, str, str)

    def __init__(s, demo=False):
        super().__init__()
        s.demo = demo or sys.platform != 'win32'
        s.on = True
        s.live = True
        s.reads = 0
        s.icons = {}
        s.idir = os.path.join(tempfile.gettempdir(), 'deskhalo-icons')

    def start(s):
        if not s.demo:
            threading.Thread(target=s.spin, name='notif', daemon=True).start()

    def stop(s):
        s.on = False

    def spin(s):
        try:
            asyncio.new_event_loop().run_until_complete(s.loop())
        except ImportError as e:
            log.error('notifications are off, package missing: %s', e)
        except Exception as e:
            log.warning('notification listener stopped: %s', e)

    def read(s, n, bind):
        app = ''
        try:
            app = n.app_info.display_info.display_name or ''
        except Exception:
            pass
        tx = []
        try:
            v = n.notification.visual
            b = v.get_binding(bind)
            bs = [b] if b else list(v.bindings)
            for b in bs:
                tx = [x.text for x in b.get_text_elements() if x.text and x.text.strip()]
                if tx:
                    break
        except Exception as e:
            log.debug('notification text: %s', e)
        return app, tx[0] if tx else app, ' '.join(tx[1:])

    async def icon(s, n, app):
        try:
            ai = n.app_info
            k = (ai.app_user_model_id or '') or app
        except Exception:
            return ''
        if k in s.icons:
            return s.icons[k]
        out = ''
        try:
            from winrt.windows.foundation import Size
            from winrt.windows.storage.streams import Buffer, InputStreamOptions
            ref = ai.display_info.get_logo(Size(64, 64))
            st = await ref.open_read_async()
            sz = st.size
            if sz:
                buf = Buffer(sz)
                await st.read_async(buf, sz, InputStreamOptions.READ_AHEAD)
                b = bytes(memoryview(buf))[:buf.length]
                if len(b) > 64:
                    os.makedirs(s.idir, exist_ok=True)
                    out = os.path.join(s.idir, hashlib.sha1(k.encode('utf-8', 'replace')).hexdigest()[:16] + '.png')
                    with open(out, 'wb') as f:
                        f.write(b)
        except Exception as e:
            log.debug('notification icon for %s: %s', app, e)
        s.icons[k] = out
        return out

    async def loop(s):
        from winrt.windows.ui.notifications import NotificationKinds as kinds, KnownNotificationBindings as known
        from winrt.windows.ui.notifications.management import UserNotificationListener as lis
        from winrt.windows.ui.notifications.management import UserNotificationListenerAccessStatus as acc
        ls = lis.current
        st = await ls.request_access_async()
        if st != acc.ALLOWED:
            log.warning('windows denied notification access, allow it in Settings > Privacy > Notifications')
            # Windows asks only once. The switch in Settings can come later, so look again now and then.
            while s.on and ls.get_access_status() != acc.ALLOWED:
                await asyncio.sleep(10)
            if not s.on:
                return
        log.info('notification listener ready')
        bind = known.toast_generic
        seen = None
        recent = {}
        fails = 0
        look = pace()
        while s.on:
            if not s.live:
                seen = None
                look = pace()
                await asyncio.sleep(2.5)
                continue
            if not look.due(stamp(), time.monotonic()):
                await asyncio.sleep(0.4)
                continue
            try:
                ns = list(await ls.get_notifications_async(kinds.TOAST))
                s.reads += 1
                fails = 0
                ids = set()
                now = time.monotonic()
                for n in ns:
                    try:
                        i = n.id
                    except Exception:
                        continue
                    ids.add(i)
                    if seen is None or i in seen:
                        continue
                    try:
                        got = s.read(n, bind)
                    except Exception as e:
                        log.debug('notification parse failed: %s', e)
                        continue
                    k = '|'.join(got)
                    if now - recent.get(k, -99) < 4:
                        continue
                    recent[k] = now
                    ic = await s.icon(n, got[0])
                    s.got.emit(got[0], got[1], got[2], ic)
                if len(recent) > 200:
                    recent = {k: v for k, v in recent.items() if now - v < 60}
                look.done(ids != seen)
                seen = ids
            except Exception as e:
                fails += 1
                look.failed()
                log.debug('notification read failed: %s', e)
                if fails == 5:
                    log.warning('reading notifications keeps failing: %s', e)
