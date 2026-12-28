"""Knows when a call is on: a calling app that is using the microphone. Nothing is recorded or listened to."""
import re
import time
import logging

from PySide6.QtCore import QObject, Property, QTimer, Signal, Slot

from . import win

log = logging.getLogger('island.calls')
# How the program is named -> what people call it, its colour, and the letter for its badge.
apps = (('discord', 'Discord', '#5865f2'), ('whatsapp', 'WhatsApp', '#25d366'), ('ms-teams', 'Teams', '#6264a7'), ('ms teams', 'Teams', '#6264a7'), ('msteams', 'Teams', '#6264a7'), ('teams', 'Teams', '#6264a7'), ('zoom', 'Zoom', '#2d8cff'),
        ('telegram', 'Telegram', '#2aabee'), ('ayugram', 'Telegram', '#2aabee'), ('slack', 'Slack', '#e01e5a'), ('skype', 'Skype', '#00aff0'), ('webex', 'Webex', '#07c1e4'), ('ciscocollab', 'Webex', '#07c1e4'), ('atmgr', 'Webex', '#07c1e4'),
        ('signal', 'Signal', '#3a76f0'), ('viber', 'Viber', '#7360f2'), ('line', 'LINE', '#06c755'), ('phoneexperiencehost', 'Phone Link', '#0a84ff'), ('phone link', 'Phone Link', '#0a84ff'), ('messenger', 'Messenger', '#0a7cff'), ('gotomeeting', 'GoTo', '#f68d2e'), ('g2mlauncher', 'GoTo', '#f68d2e'))
exact = ('line',)
browsers = ('chrome', 'msedge', 'microsoft edge', 'edge', 'firefox', 'brave', 'opera', 'vivaldi', 'arc', 'zen')
pages = ((r'\bmeet\b\s*[-–—:]|[-–—]\s*google meet|^google meet', 'Google Meet', '#00ac47'), (r'microsoft teams', 'Teams', '#6264a7'), (r'\bzoom\b', 'Zoom', '#2d8cff'), (r'discord', 'Discord', '#5865f2'), (r'whatsapp', 'WhatsApp', '#25d366'),
         (r'webex', 'Webex', '#07c1e4'), (r'messenger', 'Messenger', '#0a7cff'), (r'\bslack\b', 'Slack', '#e01e5a'), (r'telegram', 'Telegram', '#2aabee'))


def which(names, titles=None):
    """The calling app among the programs using the microphone, as (name, colour, program), or None."""
    low = [str(n).strip() for n in names]
    for n in low:
        k = n.lower().removesuffix('.exe').removesuffix('.root')
        for key, nm, c in apps:
            if k == key or (key not in exact and k.startswith(key)):
                return nm, c, n
    for n in low:
        k = n.lower().removesuffix('.exe')
        if k not in browsers:
            continue
        # A browser uses the microphone for many things; only a call page in its title counts.
        for t in (titles(n) if titles else []):
            for pat, nm, c in pages:
                if re.search(pat, t, re.I):
                    return nm, c, n
    return None


class calls(QObject):
    chg = Signal()
    tick = Signal()

    def __init__(s, cfg, vol, demo=False):
        super().__init__()
        s.cfg, s.vol, s.demo = cfg, vol, demo
        s._on, s._app, s._tint, s.exe = False, '', '#30d158', ''
        s.tm = QTimer(s, interval=1000, timeout=s.tick.emit)
        s.chg.connect(lambda: s.tm.start() if s._on else s.tm.stop())
        s.t0, s.hits, s.miss, s.cut, s.muted = 0.0, 0, 0, '', False

    on = Property(bool, lambda s: s._on, notify=chg)
    app = Property(str, lambda s: s._app, notify=chg)
    tint = Property(str, lambda s: s._tint, notify=chg)
    secs = Property(int, lambda s: int(max(0, time.time() - s.t0)) if s._on else 0, notify=tick)

    def seen(s, names):
        """Called every two seconds with the programs that use the microphone right now."""
        got = which(names, win.titles) if s.cfg.value('tcall') and names else None
        if got:
            s.miss = 0
            s.hits += 1
            # Two looks in a row, so a microphone test or a voice message start does not flash the pill.
            if not s._on and s.hits >= 2 and got[0] != s.cut:
                s._on, s.t0, s.muted = True, time.time() - 2, False
                s._app, s._tint, s.exe = got
                log.info('call started in %s', got[0])
                s.chg.emit()
                s.tick.emit()
            elif s._on and got[0] != s._app:
                s._app, s._tint, s.exe = got
                s.chg.emit()
        else:
            s.hits = 0
            s.cut = ''
            if s._on:
                s.miss += 1
                if s.miss >= 2 or not s.cfg.value('tcall'):
                    s.end()

    def end(s):
        if not s._on:
            return
        s._on = False
        log.info('call ended')
        # The pill turned the microphone off, so it turns it back on; a mute made elsewhere is left alone.
        if s.muted and s.vol._mic:
            s.vol.hush()
        s.muted = False
        s.chg.emit()

    @Slot()
    def mute(s):
        s.vol.hush()
        s.muted = bool(s.vol._mic)

    @Slot()
    def show(s):
        if s._on and not s.demo:
            win.raiseapp(s.exe)

    @Slot()
    def dismiss(s):
        """Hides the pill for this call only."""
        if s._on:
            s.cut = s._app
            s._on = False
            s.muted = False
            s.chg.emit()
