import os
import time
import logging
import math
import threading
import re
from PySide6.QtGui import QGuiApplication, QImage, QDesktopServices, QColor

from PySide6.QtCore import QObject, Signal, Slot, Property, QCoreApplication, QTimer, QUrl
from PySide6.QtQml import QQmlPropertyMap

from . import win
from .base import prop, store, vault, flush, later
from .github import GitHub
from .media import media
from .link import link
from .live import live
from .conv import conv
from . import pc
from .audio import audio
from .mon import mon
from .notif import notif
from .hw import bright, plugs
from . import lang
from .apps import apps
from .rem import rem
from .game import games
from .weather import weather
from .meet import meet
from .misc import tmr, clip, shelf, drops, shots
from .notes import notes
from .update import updater
from .spot import spot
from .calls import calls as callpill
from .flight import flights
from .news import news
from .seek import seek
from .away import away
from .recap import recap
from .newyear import newyear
from .pray import pray
from .obs import obs
from .blue import blue
from .nextup import nextup
from .lockpic import lockpic
from .tile import tile
from .bday import bday
from .otp import otp
from .talk import talk
from .snips import snips
from .prompt import prompt
from . import codes
from .water import water
from .speed import speed
from .qs import qs
from .todo import todo
from .well import well
from .pet import pet
from .snap import snap
from .usage import called
from .agents.core import crew
from .ask import ask
from .lens import lens
from .doer import doer
from .circle import circle
from .hear import hear
from .wall import wall
from .reel import reel
from .curs import curs
from .usage import usage

log = logging.getLogger('island.hub')
# Countries with a holiday list.
holcodes = frozenset('''AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR
CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU
ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ
MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI
SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UK UM US UY UZ VA VC VE VG VI VN VU WF WS XK YE YT ZA ZM
ZW'''.split())
keyn = {1: 'kopen', 2: 'khide', 3: 'kcolour', 4: 'kshot', 5: 'kgame', 6: 'kamb', 7: 'ktext', 8: 'kask', 10: 'kvoice', 11: 'kdict', 12: 'kprompt', 13: 'kfind', 14: 'kfloat', 15: 'ksnapl', 16: 'ksnapr', 17: 'ksnapu', 18: 'ksnapd', 19: 'kwins', 20: 'klock', 21: 'ktell', 22: 'kcircle', 23: 'ksong'}
defs = dict(lang='', hangline=True, applist=False, linefor=7, ktell='', kcircle='', ksong='', dfrom='auto', wsong=True, wpet=True, pvoice=False, pleft=False, weyes=False, weyesm=20, wstretch=False, wstretchm=50, wellcall=True, wellsnd=True, tpet=True, petsnd=True, petvol=0.6, petfloor=False, petsize=1.0, hearsrc=0, wtell=True, wcircle=True, wally=False, wallsty=0, walldim=0.35, wallsize=1.0, wallblur=False, reelmark=True, reelsty=0, reelsnd=True, ksnapl='', ksnapr='', ksnapu='', ksnapd='', kwins='', klock='', snapkeys=True, snapgap=0, wwins=True, wcodes=True, codeshello=True, codesmin=2, codeshide=False, tbday=True, bdayat=9, bdaybefore=1, wbday=True, lockart=False, lockidle=0, ambfull='lyrics', kfind='', kfloat='', wfind=True, ffiles=True, taway=True, awaymin=10, trecap=True, obson=False, wpray=False, praym='', prayh=False, praysay=True, floaton=False, floatsty=2, floatpane='', uiopen=False, totp=True, otpcopy=False, tcall=True, twin=True, tfly=True, dmode='auto', dtidy=True, kdict='', kprompt='', snipon=False, wprompt=True, pspeed=130, psize=26, phide=True, pmirror=False, pwait=True, scale=1.0, ftask='', tlast='timer', tsort='smart', dock=False, nstyle=0, pstyle=0, sumsrc='text', sumlen='points', wtone='improve', wcustom='', bottom=False, theme=0, tint=0.78, line=True, anim=True,
            hover=True, delay=200, leave=True, idle=True, idlecustom=False, idleleft="eyes", idlecenter="clock", idleright="roll",
            idleleftwhen="always", idlecenterwhen="always", idlerightwhen="always", idlewidth=330,
            idleicons=True, idlecolor=True, idlerotate=6000, idleblocked="", idlepriority="", hidefs=True, hotkey=True, tray=True, boot=False, screen=0,
            np=True, linger=120, viz=True, lyrics=True, lroman=True, stats=True, netpill=False, h24=False,
            wtimer=True, wclip=True, wshelf=True, wnotes=True, wstats=True, wcal=True,
            tvol=True, ttrack=True, tdev=True, tbat=True, tdown=False, tsound=True, tdur=2400, notetone=0,
            led=1, wfeed=True, tnote=True, tcopy=True, tshot=True, tcaps=True, ver=8,
            ledm=0, ledbeat=False, ledlow=False, ledc=0, leds=1.0, ledb=1.0, ledw=2.0, ledg=14.0, ledn=3, led1=0.92, led2=0.52, led3=0.75,
            fps=0, ecob=False, close=500, wctl=True, wapps=True, wrem=True, tbri=True, tnet=True, thw=True,
            wgame=True, gauto=True, gmode=1, gpos=2, gidle=4, gperf=True, gnote=True,
            gndev=True, gnusb=True, gnpow=True, gntemp=True, gndown=True, gnapp=True,
            wwx=True, wxf=False, wxint=30, wxpill=True, twx=True, tdisc=True, ghud=True, eyes=True, wgithub=True, ghrepo="", eyestyle="classic", tick=True,
            amb=0, ambrim=True, ambpow=1.0, lyoff=0.0, pilltxt=0, fhold=1, hol=True, holcc='', links=False, aglimits=True, aglimalert=True, intro=True, newyear=True, tnum=True, tlang=True, ambpat=0, ambbub=0, rimth=1.0, rimanim=0, rimcol=0, rimc1='#ff375f', rimc2='#5e5ce6', ambhq=True, ambtilt=True, rimspd=2, rimshape=0, rimrad=0.0, lycol=0, lyc1='#ffffff', lyc2='#ffd60a', lyfont=0, lysize=1.0, hdart=True, wwater=True, twater=True, wgoal=2500, wcup=250, wsec=3600, wnag=120, wfrom=9, wto=22, wspeed=True, spdurl='', wtodo=True, ttodo=True, wshot=True, shotdir='', shotedit=True, shotcopy=True, shotfmt=0, wmname='', wmon=False, wmpos=3, wmdate=True, wmtime=True, wmday=True, wmstyle=0, wmo=0.9, wmframe=True, dodge=1, ghostdelay=1000, dodgeall=False, dodgeside=1, dodgeapps='', wask=True, askweb=True, askmodel='', askbest='', askcool='', trsrc='auto', trdst='en', trrec='', ocrcopy=True, ocrai=False, wagents=True, agon=True, agmini=True, agperm=True, agnstart=True, agndone=True, agnperm=True, agnerr=True, agnfile=True, agninput=True, agsnd=True, agfiles=True, agdiff=True, aghist=100, agidle=10, agauto=True, agimp='', agskip='', shotbg=0, shotpad=0.08, shotrad=0.02, shotsh=0.6, shotchrome=False, shotasp=0, wmeet=True, upauto=True, mlead=5, tmeet=True, mgmeet=True, mzoom=True, mteams=True, curpack='', cursize=32, sttrack=True, stidle=2, stkeep=90, wtime=True, kopen='', khide='', kcolour='', kshot='', kgame='', kamb='', ktext='', kask='', kvoice='', shothide='', shotq=92, shotscale=1.0, shotname=0, shotpre='', shotnum=1, shotsmall=False, wphone=True, wlive=True, wconv=True, pfocus=25, pbreak=5, plong=15, pcycles=4, pauto=True, lpriv=True, lprivtoast=True, lbuds=True, lscore=True, lscorecricket=True, lscoresoccer=True, lscorealert=True, ldl=True, ldldir='', lsmart=True, ltrans=True, ltranslang='en', lcur='INR', ticksyms='', ltick=True, tickalert=3, lcd=True, lnear=False, dwon=True, dtop=False, hello=False, anyw=False, fx=0.5, fy=0.0, sideidle=3000, homecards='', widgetorder='', tabgrid=False, lnews=True, newscc='', tabspots='', uisnd=False, uisv=0.5, focusblock='', linkpin=True, linkdir='', linkidle=30, linkinput=True, linkpower=True, linkscreen=True)
gate = dict(dev='gndev', hw='gnusb', power='gnpow', temp='gntemp', down='gndown', note='gnapp')
loud = ('otp', 'talk', 'timer', 'rem', 'shot', 'pick', 'vol', 'bri', 'meet', 'disc', 'update', 'sip', 'todo')
calls = ('discord', 'teams', 'whatsapp', 'telegram', 'skype', 'phone')
holds = ('pet', 'note', 'down', 'hw', 'dev', 'net', 'water', 'wx', 'update', 'agent', 'track', 'link')
feedmax = 40


def norm(got, df):
    if isinstance(df, str):
        return got if isinstance(got, str) else df
    if isinstance(df, bool):
        return got if isinstance(got, bool) else df
    if isinstance(got, bool) or not isinstance(got, (int, float)):
        return df
    try:
        if math.isfinite(got):
            return int(got) if isinstance(df, int) else float(got)
    except OverflowError:
        pass
    return df


def m_dur(m):
    return bool(m._dur)


class hub(QObject):
    chg = Signal()
    mixchg = Signal()
    moveme = Signal()
    activeChanged = Signal()
    toast = Signal(str, str, str, float, str, str)
    langchg = Signal()
    want = Signal(bool)
    bootv = Signal(bool)
    hzchg = Signal()
    hz = prop(float, 'hz', hzchg)
    holrev = Signal()
    qrrev = Signal()
    phoneshot = Signal()
    locknow = Signal()
    phoneopen = Signal()
    goto = ''
    snap = Signal()
    prefs = Signal()
    islandpage = Signal(str)
    crewview = Signal(str, str)
    timeview = Signal()
    hidei = Signal()
    panechg = Signal()
    rest = Signal()
    stage = Signal()

    awake = prop(bool, 'awake', chg)
    screens = prop(int, 'screens', chg)
    feed = prop('QVariantList', 'feed', chg)
    hot = prop(str, 'hot', chg)
    keys = prop('QVariantMap', 'keys', chg)
    taken = prop('QVariantList', 'taken', chg)
    blur = prop(int, 'blur', chg)
    active = prop(bool, 'active', activeChanged)

    def _setpane(s, v):
        if v != s._pane:
            s._pane = v
            s.panechg.emit()

    pane = Property(str, lambda s: s._pane, _setpane, notify=panechg)
    pkg = Property(bool, lambda s: s._pkg, constant=True)
    ending = False

    @Slot(result=bool)
    def going(s):
        return s.ending

    @Slot()
    def shutme(s):
        """Something closed the island's window. Alt + F4 only folds it, anything else (Windows, an installer) means quit."""
        if not win.down(0x12):
            log.info('asked to close')
            s.up.leave.emit()

    lrev = Property(int, lambda s: s._lrev, notify=langchg)
    lcode = Property(str, lambda s: lang.now.code, notify=langchg)
    lloc = Property(str, lambda s: lang.by[lang.now.code][3], notify=langchg)
    lname = Property(str, lambda s: lang.by[lang.now.code][1], notify=langchg)
    langs = Property('QVariantList', lambda s: [[a, b, c] for a, b, c, _ in lang.langs], constant=True)

    @Slot(str, result=str)
    def trn(s, x):
        return lang.trn(x)

    def speak(s, code=None):
        # Nothing picked yet: what was chosen in Setup, then the language Windows is shown in.
        want = code or str(s.cfg.value('lang') or '') or ('en' if s.isdemo else lang.chosen() or lang.system())
        if want == lang.now.code and s._lrev:
            return
        lang.now.use(want)
        s._lrev += 1
        s.langchg.emit()

    def __init__(s, d, demo=False):
        super().__init__()
        s._lrev = 0
        s._pkg = bool(win.on and not demo and win.packaged())
        s.dk = None
        s.st = store(d)
        s._awake = False
        s._active = False
        s._pane = ''
        s._recording_key = ''
        s._screens = 1
        s._hz = 60.0
        s._feed = []
        s._hot = ''
        s._keys = {}
        s._taken = []
        s._blur = win.frost()
        s.pm = None
        s.cap = win.caps()
        s.num, s.kl = win.numlock(), None
        s.held, s.fs = [], False
        s.cfg = QQmlPropertyMap(s)
        saved = s.st.get('cfg', {})
        for k, v in defs.items():
            s.cfg.insert(k, norm(saved.get(k, v), v))
        was = saved.get('ver', 1)
        was = int(was) if isinstance(was, (int, float)) and not isinstance(was, bool) else 1
        if saved and was < 7 and isinstance(saved.get('wevery'), (int, float)):
            s.cfg.insert('wsec', int(saved['wevery']) * 60)
        if saved and was < 2:
            s.cfg.insert('lyrics', True)
        if saved and was < 6 and saved.get('glass'):
            s.cfg.insert('theme', 3)
        if saved and was < 5:
            s.cfg.insert('h24', False)
        if saved and was < 8 and s.cfg.value('fps') == 3:
            # 60 was the start value. The light now always moves at the speed of the screen.
            s.cfg.insert('fps', 0)
        if saved and was < 3 and saved.get('led', 1) == 2:
            s.cfg.insert('led', 1)
            s.cfg.insert('ledm', 2)
        if saved.get('dodgeapps') == 'chrome.exe, msedge.exe, brave.exe, firefox.exe, opera.exe, vivaldi.exe, arc.exe, zen.exe, code.exe, cursor.exe, explorer.exe, windowsterminal.exe, notepad.exe':
            s.cfg.insert('dodgeapps', '')
        if saved and 'hello' not in saved:
            s.cfg.insert('hello', True)
        s.cfg.insert('ver', defs['ver'])
        if not demo:
            old_dock = s.st.get('dock', {})
            if old_dock.get('hid') and win.restore_taskbar(bool(old_dock.get('auto'))):
                s.st.put('dock', {'hid': False})
        s.dir = d
        s.isdemo = demo
        s.speak()
        lang.h24[0] = bool(s.cfg.value('h24'))
        s.cfg.valueChanged.connect(lambda k, v: s.speak() if k == 'lang' else s.clocks() if k == 'h24' else None)
        s.wav = os.path.join(d, 'chime.wav')
        threading.Thread(target=lambda: win.chime(s.wav), name='chime', daemon=True).start()
        s.cfg.insert('boot', False)
        s.bootv.connect(lambda v: s.cfg.insert('boot', v))
        threading.Thread(target=lambda: s.bootv.emit(bool(win.booted())), name='boot', daemon=True).start()
        s.cfgsave = QTimer(singleShot=True, interval=400, timeout=s.savecfg)
        s.cfg.valueChanged.connect(s.keep)
        art = os.path.join(d, 'art')
        os.makedirs(art, exist_ok=True)
        for f in os.listdir(art):
            try:
                os.remove(os.path.join(art, f))
            except OSError:
                pass
        s.media = media(art, demo)
        s.vol = audio(demo)
        s.mon = mon()
        s.tmr = tmr()
        s.clip = clip(s.st)
        s.shelf = shelf(s.st)
        s.conv = conv(s.st)
        s.conv.note.connect(lambda a, b, p: s.say('copy', 'image', a, b, -1.0, '#30d158', (p and f'{b}\x1fShow in folder=show:{p};Open=open:{p}') or ''))
        s.shelf.note.connect(lambda a, b: s.say('copy', 'shelf', a, b, -1.0, '#0a84ff', ''))
        s.notes = notes(s.st)
        s.drops = drops()
        s.shots = shots(s.st.d)
        s.spot = spot()
        s.spot.warn.connect(lambda: s.say('note', 'note', 'Spotify is hiding its tracks', 'Open Settings, then Widgets', -1.0, '#ff9f0a', ''))
        s.notif = notif(demo)
        s.bri = bright(demo)
        s.qs = qs(demo)
        s.qs.note.connect(lambda t, u, i: s.say('copy', i, t, u, -1.0, '#ff9f0a', ''))
        s.plugs = plugs(demo)
        s.apps = apps(s.st)
        s.rem = rem(s.st)
        s.water = water(s.st, s.cfg)
        s.water.due.connect(s.sip)
        s.water.nag.connect(s.resip)
        s.water.won.connect(lambda: s.say('water', 'water', 'Goal reached', f'{s.water._ml} ml', -1.0, '#30d158', ''))
        s.spd = speed(s.st, s.cfg, demo)
        s.todo = todo(s.st)
        s.pet = pet(s.st, s.cfg, d, demo)
        s.pet.calls.connect(lambda n, w: s.say('pet', 'pet', n, '', -1.0, '#ff8fc7', w + '\x1fVisit=pet:'))
        # Set by the window: shows the new screenshot on the line and says whether it did.
        s.hang = lambda p: False
        s.shot = snap(s.cfg)
        s.shot.quiet = lambda: (setattr(s.clip, 'skip', ''), setattr(s.clip, 'mute', time.monotonic() + 2.5))
        s.shot.saved.connect(lambda p, c: (s.hang(p) or s.say('shot', 'shot', 'Screenshot saved', 'Copied' if c else 'Click to show', -1.0, '#ffffff', QUrl.fromLocalFile(p).toString())) if p else s.say('copy', 'clip', 'Screenshot copied', 'Clipboard', -1.0, '#30d158', ''))
        s.todo.due.connect(s.task)
        s.game = games(s.st, s.cfg)
        s.vt = vault(d)
        s.github = GitHub(s.cfg, s.vt, demo)
        s.cur = curs(d, s.cfg)
        if s._pkg and s.cfg.value('curpack'):
            QTimer.singleShot(1200, lambda: s.cur.apply(s.cfg.value('curpack')) if s.cfg.value('curpack') else None)
        s.link = link(s.cfg, d)
        s.link.read = s.phonestate
        s.link.share = s.phonefiles
        s.link.act.connect(s.phone)
        s.link.got.connect(lambda p: (s.shelf.add([p]), s.say('copy', 'link', 'Received from phone', os.path.basename(p), -1.0, '#0a84ff', '')))
        s.live = live(s.cfg, s.st, d, s)
        s.calls = callpill(s.cfg, s.vol, demo)
        s.fly = flights(s.st, s.cfg, demo)
        s.news = news(s.cfg, demo)
        s.fly.note.connect(s.flown)
        s.talk = talk(s.cfg, d, s, demo)
        s.talk.fail.connect(lambda a, b: s.say('talk', 'mic', a, b, -1.0, '#ff9f0a', ''))
        s.talk.lost.connect(s.unsaid)
        s.snips = snips(s.st, s.cfg, demo)
        s.prompt = prompt(s.st, s.cfg)
        s._mix, s.warmv, s.sleepat = [], 0.0, 0.0
        s.btns = [x for x in s.st.get('pbtns', []) if isinstance(x, dict)]
        s.vol.mixed.connect(lambda m: (setattr(s, '_mix', m), s.mixchg.emit()))
        s.slt = QTimer(singleShot=True, timeout=s.sleepnow)
        s.vol.got.connect(lambda v, m, n, mm: s.live.outdev(n))
        s.crew = crew(s.st, s.cfg, d)
        s.use = usage(d, s.cfg, s.media)
        s.isdemo = demo
        if demo:
            s.use.demo()
        s.ask = ask(s.vt, s.cfg, s.apps.book)
        s.lens = lens(s.vt, s.cfg, s.ask)
        s.crew.note.connect(s.agent)
        s.crew.open_.connect(lambda k, f: s.crewview.emit(k, f))
        s.crew.asked.connect(lambda: win.beep(s.wav) if s.cfg.value('agsnd') else None)
        s.wx = weather(s.st, s.cfg)
        s.wx.demo = demo
        s.meet = meet(s.vt, s.cfg)
        s.up = updater(s.st, s.cfg)
        s.up.found.connect(lambda v: s.say('update', 'down', f'DeskHalo {v} is available', 'Open Settings, then Updates', -1.0, '#0a84ff', ''))
        s.wx.note.connect(lambda i, t, u, c: s.cfg.value('twx') and s.say('wx', i, t, u, -1.0, c, ''))
        s.vol.voice.connect(lambda v: s.cfg.value('tdisc') and s.say('disc', 'head', 'Joined voice' if v else 'Left voice', 'Discord', -1.0, '#5865f2' if v else '#98989f', ''))
        s.meet.due.connect(s.call)
        s.well = well(s.st, s.cfg, s, demo)
        s.well.due.connect(s.pause_)
        s.doer = doer(s, demo)
        s.talk.heard.connect(s.doer.tell)
        s.circle = circle(s, demo)
        s.hear = hear(s, d, demo)
        s.wall = wall(s, demo)
        s.reel = reel(s, demo)
        s.seek = seek(s, demo)
        s.seek.go.connect(s.goes)
        s.away = away(s, demo)
        s.recap = recap(s, demo)
        s.newyear = newyear(s, demo)
        s.pray = pray(s, demo)
        s.obs = obs(s, demo)
        s.blue = blue(s, demo)
        s.nextup = nextup(s, demo)
        s.lockpic = lockpic(s, demo)
        s.tile = tile(s, demo)
        s.bday = bday(s, demo)
        s.auth = otp(s, demo)
        s.game.chg.connect(s.sync)
        s.bri.bump.connect(lambda v: s.cfg.value('tbri') and s.say('bri', 'sun', '', f'{v}', v / 100, '#ffd60a', ''))
        s.plugs.note.connect(lambda i, t, u, c: s.say('hw', i, t, u, -1.0, c, ''))
        s.vol.plug.connect(lambda k, n, a: s.cfg.value('tdev') and s.say('dev', 'head' if k == 'out' else 'mic', n, 'Connected' if a else 'Disconnected', -1.0, '#30d158' if a else '#98989f', ''))
        s.rem.due.connect(s.remind)
        s.notif.got.connect(s.note)
        s.clip.copied.connect(s.copied)
        s.kt = QTimer(s, interval=500, timeout=s.capscheck)
        s.sync()
        s.media.swap.connect(s.track)
        s.vol.bump.connect(s.loud)
        s.vol.dev.connect(lambda n: s.cfg.value('tdev') and s.say('dev', 'head', n, 'Output', -1.0, '#0a84ff', ''))
        s.clip.pic.connect(s.shots.seen)
        s.shots.note.connect(lambda t, u, f: (t == 'Screenshot saved' and s.hang(QUrl(f).toLocalFile())) or s.say('shot', 'shot', t, u, -1.0, '#ffffff', f))
        s.drops.note.connect(lambda n: s.say('down', 'down', n, 'Downloaded', -1.0, '#0a84ff', ''))
        s.mon.note.connect(lambda i, t, u, c: s.cfg.value('tnet' if i == 'wifi' else 'tbat') and s.say('net' if i == 'wifi' else 'temp' if i == 'temp' else 'power', i, t, u, -1.0, c, ''))
        s.tmr.done.connect(s.rang)

    def ctx(s):
        return dict(hub=s, cfg=s.cfg, doer=s.doer, circle=s.circle, tune=s.hear, wall=s.wall, reel=s.reel, media=s.media, vol=s.vol, mon=s.mon, tmr=s.tmr, clipb=s.clip, shelf=s.shelf, notes=s.notes, bri=s.bri, apps=s.apps, rem=s.rem, game=s.game, wx=s.wx, meet=s.meet, upd=s.up, spot=s.spot, water=s.water, well=s.well, spd=s.spd, todo=s.todo, pet=s.pet, snap=s.shot, crew=s.crew, asker=s.ask, lens=s.lens, curs=s.cur, usage=s.use, link=s.link, live=s.live, news=s.news, github=s.github, conv=s.conv, desk=s.dk, qs=s.qs, calls=s.calls, fly=s.fly, talk=s.talk, snips=s.snips, prompt=s.prompt, seek=s.seek, back=s.away, recap=s.recap, newyear=s.newyear, pray=s.pray, obs=s.obs, blue=s.blue, upnext=s.nextup, lockpic=s.lockpic, tile=s.tile, bday=s.bday, otp=s.auth)

    def start(s):
        for x in (s.media, s.vol, s.mon, s.notif, s.bri, s.plugs, s.apps, s.rem, s.game, s.wx, s.meet, s.up, s.shots, s.spot, s.water, s.well, s.todo, s.pet, s.shot, s.crew, s.ask, s.live, s.fly, s.snips, s.wall, s.away, s.recap, s.newyear, s.pray, s.obs, s.lockpic, s.bday) + (() if s.isdemo else (s.use,)):
            x.start()
        if win.on:
            s.kt.start()
        s.qs.peek()

    def savecfg(s):
        s.cfgsave.stop()
        s.st.put('cfg', {x: norm(s.cfg.value(x), defs[x]) for x in defs})

    def stop(s):
        if s.cfgsave.isActive():
            s.savecfg()
        s.github.stop()
        s.cur.stop_previews()
        if s._pkg and s.cfg.value('curpack'):
            t = threading.Thread(target=s.cur.park, name='curpark', daemon=True)
            t.start()
            t.join(2.5)
        if s.warmv > 0:
            try:
                pc.warm(0.0)
            except Exception as e:
                log.debug('night light reset failed: %s', e)
        s.lockpic.stop()
        s.auth.lock()
        s.link.stop()
        s.live.stop()
        s.prompt.stop()
        s.pet.stop()
        s.talk.cancel()
        for x in (s.wall, s.reel, s.circle, s.hear, s.fly, s.snips, s.recap, s.obs, s.drops, s.shots):
            x.stop()
        for x in (s.media, s.vol, s.mon, s.notif, s.bri, s.crew, s.use):
            x.stop()
        s.notes.flush()
        win.awake(False)
        flush()

    def sync(s):
        c = s.cfg.value
        s.media.show = bool(c('np'))
        s.media.keep = int(c('linger'))
        on = bool(c('lyrics'))
        rom = bool(c('lroman'))
        if on != s.media.lyr or rom != s.media.roman:
            s.media.lyr, s.media.roman = on, rom
            if on:
                s.media.ask()
            else:
                s.media.gen += 1
                s.media.words((s.media._title, s.media._artist), [])
        s.media.off = float(c('lyoff') or 0.0)
        if bool(c('hdart')) != s.media.hdon:
            s.media.hdon = bool(c('hdart'))
            s.media.hdkey = None
            s.media.sharpen() if s.media.hdon else s.media.blur()
        s.clip.live = bool(c('wclip'))
        s.shots.live = bool(c('tshot'))
        s.drops.live = bool(c('tdown')) or (bool(s.game._name) and bool(c('gndown')))
        s.notif.live = bool(c('tnote')) or bool(c('wfeed'))
        s.bri.live = bool(c('tbri')) or bool(c('wctl'))
        s.plugs.live = bool(c('thw'))
        s.mon.netlive = bool(c('tnet'))
        s.wx.live = bool(c('wwx'))
        s.vol.chat = bool(c('tdisc'))
        s.mon.gpid = s.game.cur['pid'] if s.game.cur else 0
        s.meet.use = bool(c('wmeet'))
        s.mon.hot = bool(s.game._name) and bool(c('gperf'))

    def focused(s):
        m = int(s.cfg.value('fhold') or 0)
        if not m:
            return False
        return bool(s.game._name) or s.fs or (m == 2 and s.media._play)

    def hold(s, kind, i, t, u, v, c, b):
        if kind not in holds or kind == 'track' or (kind == 'note' and any(x in u.lower() for x in calls) and 'call' in (t + ' ' + b).lower()):
            return False
        if not s.focused():
            return False
        if s.game._name and kind != 'note' and kind in gate and s.cfg.value('gnote') and s.cfg.value(gate[kind]):
            return False
        s.held = (s.held + [(kind, i, t, u, v, c, b)])[-40:]
        if kind != 'note':
            # Windows notifications are already in the feed; put the rest there too, so the summary's
            # "Tap to see them" shows every alert that waited.
            app = dict(down='Downloads', hw='Devices', dev='Audio', net='Network', water='Water', wx='Weather', update='DeskHalo', agent='Agents',
                       link=u or 'Link').get(kind, 'DeskHalo')
            s.fid = getattr(s, 'fid', 0) + 1
            body = ' · '.join(x for x in (u if kind != 'link' else '', str(b).split('\x1f')[0]) if x)
            s._feed = ([dict(i=s.fid, a=app, t=t, b=body, h=lang.hm(), ic='')] + s._feed)[:feedmax]
            s.chg.emit()
        return True

    @Slot()
    def unhold(s):
        if not s.held or s.focused():
            return
        got, s.held = s.held, []
        if len(got) == 1:
            s.toast.emit(*got[0][1:])
            return
        names = {}
        for kind, i, t, u, v, c, b in got:
            n = (u if kind == 'note' else t) or 'Alert'
            names[n] = names.get(n, 0) + 1
        top = sorted(names.items(), key=lambda x: -x[1])
        txt = ' · '.join(f'{n} ×{k}' if k > 1 else n for n, k in top[:4]) + (f' +{len(top) - 4}' if len(top) > 4 else '')
        s.toast.emit('held', f'{len(got)} alerts while you were busy', 'Tap to see them', -1.0, '#ffd60a', txt)

    def goes(s, k, a):
        """A search result that lives inside DeskHalo."""
        if k == 'set':
            s.goto = a
            s.prefs.emit()
        elif k == 'note':
            s.islandpage.emit('notes')
        else:
            s.islandpage.emit('todo' if k == 'task' else a)

    def say(s, kind, i, t, u, v, c, b):
        if kind != 'note':
            s.away.saw(kind, t, u)
        if kind not in loud and s.hold(kind, i, t, u, v, c, b):
            return
        if s.game._name and kind not in loud:
            if not s.cfg.value('gnote') or kind not in gate or not s.cfg.value(gate[kind]):
                return
            if kind == 'note' and not any(x in u.lower() for x in calls):
                return
        s.toast.emit(i, t, u, v, c, b)

    def bind(s, v):
        v = v and not s._recording_key
        keys = {}
        for i, k in keyn.items():
            txt = str(s.cfg.value(k) or '')
            got = win.parse(txt) if txt else None
            if got:
                keys[i] = (got[0], got[1], txt)
        win.custom = keys
        win.muted = set() if s.cfg.value('snapkeys') else {15, 16, 17, 18}
        if s.pm is not None:
            s.pm.bind(v)
        else:
            s.bound({})

    @Slot(result=str)
    def holcountry(s):
        cc = str(s.cfg.value('holcc') or '').strip().upper()
        if not cc:
            from PySide6.QtCore import QLocale
            cc = QLocale.territoryToCode(QLocale.system().territory()).upper()
        return cc

    def holyear(s, y):
        if not s.cfg.value('hol'):
            return {}
        cc = s.holcountry()
        key = (cc, y)
        cache = s.__dict__.setdefault('_hol', {})
        if key not in cache:
            # The list of a country is a file of its own, and the first one takes a while to load.
            cache[key] = {}

            def go():
                import holidays
                return dict(holidays.country_holidays(cc, years=y, language='en_US') if cc else {})

            def done(r):
                cache[key] = r or {}
                if r:
                    s.holrev.emit()
            later(go, done, 'holidays')
        return cache[key]

    @Slot(str, int, result=str)
    def qr(s, t, rev=0):
        """A QR code as a picture address. The first time it is drawn in the background, and qrrev says when it is there."""
        c = s.__dict__.setdefault('_qrs', {})
        if t and t not in c:
            c[t] = ''

            def done(r):
                c[t] = r or ''
                s.qrrev.emit()
            later(lambda: s.link.code(t), done, 'qr')
        return c.get(t, '')

    @Slot(str)
    def copytext(s, t):
        QGuiApplication.clipboard().setText(str(t)[:20000])
        s.say('copy', 'check', 'Copied', 'Clipboard', -1.0, '#30d158', '')

    @Slot(int, int, result='QVariantList')
    def holmonth(s, y, m):
        return [{'d': d.day, 'n': n} for d, n in sorted(s.holyear(y).items()) if d.month == m]

    @Slot(result='QVariantMap')
    def holnext(s):
        import datetime as dt
        today = dt.date.today()
        for d, n in sorted([*s.holyear(today.year).items(), *s.holyear(today.year + 1).items()]):
            if d >= today:
                return {'n': n, 'days': (d - today).days, 'when': lang.day('%a %d %b', d).replace(' 0', ' ')}
        return {}

    @Slot(str, result=str)
    def holcheck(s, cc):
        cc = cc.strip().upper()
        if not cc:
            return s.holcountry() or ''
        return cc if cc in holcodes else ''

    @Slot(str, result=str)
    @Slot(str, bool, result=str)
    def shortcutLabel(s, key, default=False):
        if not default and s.cfg.value(key):
            return str(s.cfg.value(key))
        return next((win.label(win.homes.get(i, 3)).replace(' ', '') + '+' + name for i, _, name, _ in win.hots if keyn.get(i) == key), '')

    @Slot(str, str, result=str)
    def shortcutProblem(s, key, shortcut):
        parsed = win.parse(shortcut)
        if parsed is None:
            return 'Use Ctrl, Alt, Shift or Win with a key, or press F1–F24.'
        for other in keyn.values():
            if other != key and win.parse(s.shortcutLabel(other)) == parsed:
                return 'That shortcut is already assigned in DeskHalo.'
        return ''

    @Slot(str, bool)
    def captureShortcut(s, key, recording):
        if key not in keyn.values() or (not recording and key != s._recording_key):
            return
        value = key if recording else ''
        if value != s._recording_key:
            s._recording_key = value
            s.bind(bool(s.cfg.value('hotkey')))

    def bound(s, got):
        s._keys = {keyn[i]: (v[0] + ' + ' + v[1] if v[0] not in ('taken', '') else v[1]) for i, v in got.items() if i in keyn}
        s._taken = [keyn[i] for i, v in got.items() if v[0] == 'taken' and i in keyn]
        if not got:
            s._hot = 'Ctrl + Alt + Space open, H hide, C colour, S screenshot, G gaming, F ambient, T copy text, A ask' if not win.on else 'Shortcuts are off'
        else:
            ok = {i: v for i, v in got.items() if v[0] != 'taken'}
            base = max({v[0] for v in ok.values()}, key=lambda m: sum(1 for v in ok.values() if v[0] == m)) if ok else ''
            s._hot = ', '.join((f'{k} {w}' if m == base else f'{k} {w} (taken)' if m == 'taken' else f'{m} + {k} {w}') for m, k, w in (got[i] for i in sorted(got)))
            if base:
                s._hot = base + ' + ' + s._hot
        s.chg.emit()

    def unblur(s, n):
        if n < s._blur:
            s._blur = max(0, int(n))
            s.chg.emit()

    def call(s, i, t, u):
        if not s.cfg.value('tmeet'):
            return
        if s.cfg.value('tsound'):
            win.beep(s.wav)
        s.say('meet', 'meet', t, i, -1.0, '#0a84ff', u)

    def sip(s):
        if s.cfg.value('tsound'):
            win.beep(s.wav)
        w = s.water
        s.say('sip', 'sip', 'Time for some water', '', -1.0, '#40c8e0', f'{w._ml} of {w.goal()} ml today')

    def agent(s, kind, t, u, c):
        if not s.cfg.value('agon'):
            return
        if kind in ('done', 'error', 'input', 'perm') and s.cfg.value('agsnd'):
            win.beep(s.wav)
        s.say('agent', 'bot', t, u, -1.0, c, '')

    def task(s, i, t):
        if not s.cfg.value('ttodo') or not s.cfg.value('wtodo'):
            return
        if s.cfg.value('tsound'):
            win.beep(s.wav)
        s.say('todo', 'todo', t, i, -1.0, '#ff9f0a', 'Task due now')

    def pause_(s, ic, t, u, c, acts):
        """A break or one of your own reminders."""
        if s.cfg.value('tsound') and s.cfg.value('wellsnd'):
            win.beep(s.wav)
        s.say('rem', ic, t, '', -1.0, c, u + '\x1f' + acts)

    def resip(s):
        if s.cfg.value('tsound'):
            win.beep(s.wav)
        s.toast.emit('sip', 'Time for some water', '', -1.0, '#40c8e0', 'again')

    def remind(s, i, t):
        if s.cfg.value('tsound'):
            win.beep(s.wav)
        s.say('rem', 'rem', t, i, -1.0, '#ffd60a', 'Reminder')

    def capscheck(s):
        cap = win.caps()
        if cap != s.cap:
            s.cap = cap
            if s.cfg.value('tcaps'):
                s.say('caps', 'caps', 'Caps Lock', 'On' if cap else 'Off', -1.0, '#30d158' if cap else '#98989f', '')
        num = win.numlock()
        if num != s.num:
            s.num = num
            if s.cfg.value('tnum'):
                s.say('caps', 'num', 'Num Lock', 'On' if num else 'Off', -1.0, '#30d158' if num else '#98989f', '')
        if s.cfg.value('tlang'):
            kl = win.kblang()
            if kl:
                last, s.kl = s.kl, kl
                if last and last[0] == kl[0] and last[1] != kl[1]:
                    s.say('caps', 'lang', kl[2], 'Keyboard · ' + kl[3], -1.0, '#0a84ff', '')

    def copied(s, t):
        full = s.clip._items[0]['t'] if s.clip._items else t
        if s.live.smart(full):
            return
        if s.cfg.value('tcopy'):
            f, n = s.clip.frm, len(s.clip._items)
            later(lambda: called(f.get('path', ''), f.get('title', '')), lambda a: s.say('copy', 'copied', t, a or '', -1.0, '#f5b53d', str(n)), 'copyname')

    @Slot(str)
    def tact(s, cmd):
        if cmd == 'pet:':
            s.islandpage.emit('pet')
            return
        if cmd.startswith('well:'):
            s.well.tap(cmd)
            return
        s.live.act(cmd)

    def note(s, app, title, body, ic=''):
        if not ic:
            ic = s.appicon(app)
        u = QUrl.fromLocalFile(ic).toString() if ic else ''
        s.away.saw('note', title, app, body)
        s.fid = getattr(s, 'fid', 0) + 1
        s._feed = ([dict(i=s.fid, a=app, t=title, b=body, h=lang.hm(), ic=u)] + s._feed)[:feedmax]
        s.chg.emit()
        code = codes.find(title, body) if s.cfg.value('totp') else ''
        if code:
            s.otp(code, app, u)
        elif s.cfg.value('tnote'):
            s.say('note', 'app:' + u, title, app, -1.0, '#ffd60a', body)

    def otp(s, code, app, ic):
        """A sign-in code: always shown, big, with a copy button. It stays out of every clipboard history."""
        done = bool(s.cfg.value('otpcopy')) and win.hush(code)
        s.say('otp', 'otp:' + ic, code, app, -1.0, '#30d158', 'copied' if done else '')

    @Slot(str, result=bool)
    def otpcopy(s, code):
        if win.hush(code):
            return True
        s.clip.skip = code
        QGuiApplication.clipboard().setText(code)
        return True

    @Slot(str, result=str)
    def otpshow(s, code):
        return codes.pretty(code)

    def flown(s, ev, no, city):
        t = {'up': 'Took off', 'near': 'Landing in about 30 minutes', 'down': 'Landed'}[ev]
        s.say('rem' if ev == 'near' else 'fly', 'fly', f'{no} · {city}', t, -1.0, '#30d158' if ev == 'down' else '#64d2ff', '')

    def unsaid(s, text):
        # Typing it could end up in the wrong window, so offer it instead.
        s.say('talk', 'mic', 'You switched windows', '', -1.0, '#ff375f', ' '.join(text.split())[:160] + '\x1fCopy text=said:')
        s.said = text

    def appicon(s, app):
        k = (app or '').strip().lower()
        if not k:
            return ''
        if not hasattr(s, '_aic'):
            s._aic = {}
        if k in s._aic:
            return s._aic[k]
        out = ''
        try:
            rows = list(getattr(s.apps, 'all', []) or []) + list(s.apps._pins or [])
            hit = next((x for x in rows if x.get('n', '').lower() == k), None) or next((x for x in rows if k in x.get('n', '').lower() or x.get('n', '').lower() in k), None)
            if hit:
                f = s.apps.file(hit['p'])
                out = f if s.apps.pic(f) else ''
        except Exception as e:
            log.debug('app icon %s: %s', app, e)
        s._aic[k] = out
        return out

    @Slot()
    def hush(s):
        s._feed = []
        s.chg.emit()

    @Slot(int)
    def unnote(s, i):
        s._feed = [x for x in s._feed if x.get('i') != i]
        s.chg.emit()

    def rate(s, v):
        if v != s._hz:
            s._hz = v
            s.hzchg.emit()

    def seen(s, n):
        if n != s._screens:
            s._screens = n
            s.chg.emit()

    @Slot()
    def reset(s):
        for k, v in defs.items():
            if k not in ('boot', 'ver'):
                s.cfg.insert(k, v)
        s.keep('hotkey', True)
        s.keep('screen', 0)

    def put(s, k, v):
        s.cfg.insert(k, v)
        s.cfg.valueChanged.emit(k, v)

    @Property('QVariantList', notify=mixchg)
    def mix(s):
        return s._mix

    @Property(float, notify=mixchg)
    def warm(s):
        return s.warmv

    @Slot(str)
    def sfx(s, kind):
        if not s.cfg.value('uisnd') or s.isdemo or not win.on or kind not in ('open', 'close', 'toast'):
            return
        if s.game._name:
            return
        if kind != 'toast' and not s.cfg.value('uiopen'):
            return
        tone = int(s.cfg.value('notetone') or 0) if kind == 'toast' else 0
        if kind == 'toast' and tone == 3:
            return
        v = round(max(.1, min(1.0, float(s.cfg.value('uisv') or .5))), 1)
        threading.Thread(target=lambda: win.beep(win.sfx(s.dir, kind, v, tone)), name='sfx', daemon=True).start()

    def preview_notification(s):
        s.toast.emit('preview', 'DeskHalo notification', 'This is how a pop-up looks on your Island.', -1.0, '#a9bbff', '')

    looks = ('theme', 'nstyle', 'pstyle', 'dock', 'scale', 'anim', 'viz', 'led', 'ledm', 'ledc', 'leds', 'ledn', 'ledb', 'ledw', 'ledg', 'led1', 'led2', 'led3', 'ledbeat', 'ledlow', 'eyestyle',
             'amb', 'ambrim', 'ambpow', 'ambpat', 'ambbub', 'rimth', 'rimanim', 'rimcol', 'rimc1', 'rimc2', 'rimshape', 'rimrad', 'rimspd', 'lycol', 'lyc1', 'lyc2', 'lyfont', 'lysize',
              'idlecustom', 'idleleft', 'idlecenter', 'idleright', 'idleleftwhen', 'idlecenterwhen', 'idlerightwhen',
             'idlewidth', 'idleicons', 'idlecolor', 'idlerotate', 'idleblocked', 'idlepriority',
             'bottom', 'anyw', 'fx', 'fy', 'sideidle', 'widgetorder', 'tabgrid', 'tabspots', 'dwon', 'dtop')

    ranges = {'scale': (.88, 1.28), 'sideidle': (0, 60000), 'fx': (0.0, 1.0), 'fy': (0.0, 1.0)}

    def pack(s, keys, wid, txt=False):
        d = {k: s.cfg.value(k) for k in keys if k in defs}
        o = dict(app='DeskHalo', v=1, cfg=d)
        if wid and s.dk is not None:
            o['desk'] = [{k: x for k, x in w.items() if txt or k != 'txt'} for w in s.dk.items]
        return o

    def clamp(s, k, v):
        r = s.ranges.get(k)
        if r is None or isinstance(v, bool) or not isinstance(v, (int, float)):
            return v
        return type(defs[k])(min(r[1], max(r[0], v)))

    def unpack(s, o, keys=None, share=False):
        if not isinstance(o, dict) or o.get('app') != 'DeskHalo' or not isinstance(o.get('cfg'), dict):
            return -1
        widgets = None
        if 'desk' in o and s.dk is not None:
            try:
                widgets = s.dk.prepare(o['desk'])
            except ValueError as e:
                log.info('Desktop layout import rejected: %s', e)
                return -1
        n = 0
        for k, x in o['cfg'].items():
            if k in defs and k not in ('ver', 'hello', 'boot') and (keys is None or k in keys):
                v = s.clamp(k, norm(x, defs[k]))
                if v != s.cfg.value(k):
                    s.cfg.insert(k, v)
                    s.cfg.valueChanged.emit(k, v)
                n += 1
        if widgets is not None:
            if share:
                ids = {w['id'] for w in widgets}
                widgets += [dict(w) for w in s.dk.items if w.get('k') == 'note' and str(w.get('txt') or '').strip() and w['id'] not in ids]
            if widgets or not share:
                s.dk.load(widgets)
        return n

    @Slot(result=str)
    def backup(s):
        import json
        from PySide6.QtWidgets import QFileDialog
        f, _ = QFileDialog.getSaveFileName(None, 'Back up DeskHalo settings', os.path.join(os.path.expanduser('~'), 'Documents', 'DeskHalo settings.json'), 'DeskHalo backup (*.json)')
        if not f:
            return ''
        try:
            o = s.pack([k for k in defs if k not in ('ver', 'hello', 'boot')], True, True)
            with open(f, 'w', encoding='utf-8') as h:
                json.dump(o, h, indent=1, ensure_ascii=False)
            return os.path.basename(f)
        except OSError as e:
            log.info('backup failed: %s', e)
            return ''

    @Slot(result=int)
    def restore(s):
        import json
        from PySide6.QtWidgets import QFileDialog
        f, _ = QFileDialog.getOpenFileName(None, 'Restore DeskHalo settings', os.path.join(os.path.expanduser('~'), 'Documents'), 'DeskHalo backup (*.json)')
        if not f:
            return -2
        try:
            with open(f, encoding='utf-8-sig') as h:
                return s.unpack(json.load(h))
        except (OSError, ValueError) as e:
            log.info('restore failed: %s', e)
            return -1

    @Slot(result=str)
    def sharecode(s):
        import json
        import zlib
        import base64
        o = s.pack(s.looks, True)
        o['cfg'] = {k: v for k, v in o['cfg'].items() if v != defs.get(k)}
        b = zlib.compress(json.dumps(o, separators=(',', ':')).encode(), 9)
        c = 'DH1-' + base64.urlsafe_b64encode(b).decode().rstrip('=')
        QGuiApplication.clipboard().setText(c)
        return c

    @Slot(str, result=int)
    def usecode(s, c):
        import json
        import zlib
        import base64
        c = re.sub(r'\s+', '', str(c or ''))
        if not c.startswith('DH1-'):
            return -1
        try:
            b = c[4:]
            z = zlib.decompressobj()
            raw = z.decompress(base64.urlsafe_b64decode(b + '=' * (-len(b) % 4)), 1 << 20)
            if z.unconsumed_tail:
                return -1
            o = json.loads(raw.decode())
        except Exception:
            return -1
        if not isinstance(o, dict) or o.get('app') != 'DeskHalo':
            return -1
        settings = o.get('cfg')
        if not isinstance(settings, dict):
            return -1
        for k in s.looks:
            if k in defs:
                settings.setdefault(k, defs[k])
        return s.unpack(o, set(s.looks), True)

    @Slot(str, 'QVariant')
    def ctl(s, a, v=None):
        if a == 'power':
            if str(v) in ('sleep', 'shutdown', 'restart', 'cancel', 'screenoff', 'lock'):
                if str(v) == 'lock':
                    win.lock()
                else:
                    threading.Thread(target=win.power, args=(str(v),), name='power', daemon=True).start()
            return
        if a in ('mix', 'appvol', 'appmute', 'out', 'bri', 'warm', 'sleep'):
            s.phone(a, v)
            s.mixchg.emit()

    def phonestate(s):
        m = s.media
        cl = s.clip._items[0]['t'] if s.clip._items else ''
        mo, ap = s.mon, s.apps
        pins = (ap._pins or [])[:24]
        return dict(media=dict(title=m._title if m._has else '', artist=m._artist if m._has else '', play=bool(m._play), art=bool(m._has and m.file),
                               pos=round(float(m._pos), 1), dur=round(float(m._dur), 1), line=m._line or '', src=''),
                    _art=m.file if m._has else '',
                    _lyr=dict(k=f'{m._title}|{len(m._lines)}', l=list(m._lines), s=[float(x) for x in m._stamps]),
                    lk=f'{m._title}|{len(m._lines)}' if m._lines else '', now=round(float(m.now()) - float(s.cfg.value('lyoff') or 0), 2),
                    sys=dict(cpu=round(mo._cpu), ram=round(mo._ram), ramu=round(mo._ramu, 1), ramt=round(mo._ramt, 1), disk=round(mo._disk),
                             up=round(mo._up / 1024), down=round(mo._down / 1024), bat=int(mo._bat), plug=bool(mo._plug)),
                    apps=[dict(n=x['n'], i=i, ic=bool(x.get('i'))) for i, x in enumerate(pins)], _apps=[(x['p'], ap.file(x['p'])) for x in pins],
                    hist=[x['t'][:600] for x in s.clip._items[:20] if isinstance(x.get('t'), str) and x['t'].strip() and not x['t'].startswith('img:')],
                    wx=dict(city=getattr(s.wx, '_city', ''), temp=round(float(getattr(s.wx, '_temp', 0) or 0)), on=bool(getattr(s.wx, '_city', ''))),
                    mix=s._mix, outs=[dict(id=x['id'], n=x['n'], on=x['on']) for x in s.vol._outs], bri=round(s.bri._v / 100, 2) if s.bri._v is not None and s.bri._v >= 0 else -1,
                    warm=s.warmv, btns=[dict(n=b['n'], t=b['t'], v=b['v'][:80]) for b in s.btns], sleep=max(0, round(s.sleepat - time.time())) if s.sleepat else 0,
                    ctl=bool(s.cfg.value('linkinput')), scr=bool(s.cfg.value('linkscreen')), pwr=bool(s.cfg.value('linkpower')),
                    pc=os.environ.get('COMPUTERNAME', '') or 'PC',
                    vol=float(s.vol._v), mute=bool(s.vol._mute), clip=cl[:4000],
                    notes=[dict(title=n.get('title', ''), body=n.get('body', '')[:300]) for n in s.notes._items[:15]], timer=dict(mode=s.tmr._mode, val=s.tmr._val, run=s.tmr._run))

    def runbtn(s, b):
        t, v = b['t'], b['v']
        if t in ('keys', 'text', 'open') and not s.cfg.value('linkinput'):
            return
        if t == 'url' and re.match(r'^[a-z][a-z0-9+.-]*://', v, re.I) and not re.match(r'^https?://', v, re.I):
            return
        if t == 'keys':
            for k in v.split(','):
                win.typed(key=k.strip())
        elif t == 'text':
            win.typed(text=v)
        elif t == 'url':
            QDesktopServices.openUrl(QUrl(v if re.match(r'^[a-z]+://', v) else 'https://' + v))
        elif t == 'open':
            for x in v.split('|'):
                x = os.path.expandvars(x.strip().strip('"'))
                if x:
                    win.run(x)

    def sleepnow(s):
        s.sleepat = 0.0
        if s.media._has and s.media._play:
            s.media.tog()
        s.say('copy', 'moon', 'Sleep timer', 'Music paused. Good night', -1.0, '#5e5ce6', '')

    def phonefiles(s):
        out = [dict(p=x['p'], k='Shelf') for x in s.shelf._items]
        out += [dict(p=x['p'], k='Screenshot') for x in (s.shot._recent or [])[:10] if isinstance(x, dict) and x.get('p')]
        return out

    def phone(s, a, v):
        try:
            if a == 'play':
                s.media.tog()
            elif a == 'next':
                s.media.next()
            elif a == 'prev':
                s.media.prev()
            elif a == 'vol':
                s.vol.set(float(v))
            elif a == 'mute':
                s.vol.tog()
            elif a == 'shot':
                s.phoneshot.emit()
            elif a == 'lock':
                win.lock()
            elif a == 'open':
                s.phoneopen.emit()
            elif a == 'timer':
                if float(v or 0) > 0:
                    s.tmr.go(float(v))
                else:
                    s.tmr.stop()
            elif a == 'clip' and isinstance(v, str):
                QGuiApplication.clipboard().setText(v[:200000])
            elif a == 'note' and isinstance(v, str) and v.strip():
                import html
                i = s.notes.make()
                lines = v.strip().split('\n')
                s.notes.put(i, lines[0][:80], ''.join(f'<p>{html.escape(x)}</p>' for x in lines))
            elif a == 'seek' and m_dur(s.media):
                s.media.seek(min(max(float(v), 0.0), 1.0))
            elif a == 'url' and isinstance(v, str) and re.match(r'^https?://\S+$', v.strip()):
                QDesktopServices.openUrl(QUrl(v.strip()))
                s.say('copy', 'link', 'Opened from phone', v.strip()[:60], -1.0, '#0a84ff', '')
            elif a == 'say' and isinstance(v, str) and v.strip():
                s.say('copy', 'link', v.strip()[:80], 'From your phone', -1.0, '#30d158', '')
                win.beep(s.wav)
            elif a == 'ping':
                s.say('copy', 'link', 'Your phone is looking for you', 'Hi from your phone', -1.0, '#ff9f0a', '')
                for i in range(3):
                    QTimer.singleShot(i * 450, lambda: win.beep(s.wav))
            elif a == 'clipimg' and isinstance(v, str) and os.path.isfile(v):
                img = QImage(v)
                if not img.isNull():
                    QGuiApplication.clipboard().setImage(img)
                    s.say('copy', 'link', 'Photo copied on PC', 'Paste it anywhere', -1.0, '#30d158', '')
            elif a == 'pin':
                s.say('rem', 'lock', 'Phone pairing code', str(v), -1.0, '#30d158', f'Type {v} on your phone to connect')
            elif a == 'paired':
                s.say('copy', 'phone', 'Phone paired', 'It can now control this PC', -1.0, '#30d158', '')
            elif a == 'wact' and isinstance(v, dict) and s.cfg.value('linkinput'):
                pc.wact(int(v.get('h', 0)), str(v.get('a', '')))
            elif a == 'mix':
                s.vol.q.append(('mx', None))
            elif a == 'appvol' and isinstance(v, dict):
                s.vol.q.append(('sv', (str(v.get('k', '')), float(v.get('v', 0)))))
            elif a == 'appmute':
                s.vol.q.append(('sm', (str(v), None)))
            elif a == 'out' and isinstance(v, str):
                s.vol.use(v)
            elif a == 'bri':
                s.bri.set(float(v))
            elif a == 'warm':
                s.warmv = min(max(float(v), 0.0), 1.0)
                pc.warm(s.warmv)
            elif a == 'btnadd' and isinstance(v, dict) and str(v.get('t')) in ('keys', 'text', 'open', 'url') and str(v.get('n', '')).strip() and str(v.get('v', '')).strip():
                s.btns = (s.btns + [dict(n=str(v['n']).strip()[:24], t=str(v['t']), v=str(v['v']).strip()[:500])])[:24]
                s.st.put('pbtns', s.btns)
            elif a == 'btndel':
                i = int(v)
                if 0 <= i < len(s.btns):
                    s.btns = s.btns[:i] + s.btns[i + 1:]
                    s.st.put('pbtns', s.btns)
            elif a == 'btn':
                i = int(v)
                if 0 <= i < len(s.btns):
                    s.runbtn(s.btns[i])
            elif a == 'sleep':
                m = max(0, min(240, int(v)))
                s.sleepat = time.time() + m * 60 if m else 0.0
                s.slt.stop()
                if m:
                    s.slt.start(m * 60000)
                    s.say('copy', 'moon', f'Music stops in {m} min', 'Sleep timer', -1.0, '#5e5ce6', '')
            elif a == 'app':
                pins = s.apps._pins or []
                i = int(v)
                if 0 <= i < len(pins):
                    s.apps.run(pins[i]['p'])
            elif a == 'power' and str(v) in ('sleep', 'shutdown', 'restart', 'cancel', 'screenoff'):
                if s.cfg.value('linkpower'):
                    if str(v) in ('shutdown', 'restart'):
                        s.say('copy', 'link', 'Phone requested ' + str(v), 'In 5 seconds', -1.0, '#ff9f0a', '')
                    threading.Thread(target=win.power, args=(str(v),), name='power', daemon=True).start()
            elif a == 'joined':
                s.say('copy', 'link', 'Phone connected', str(v or ''), -1.0, '#30d158', '')
        except Exception as e:
            log.warning('phone action %s failed: %s', a, e)

    def prt(s):
        if not win.on or s._pkg:
            return
        on = str(s.cfg.value('kshot') or '').split('+')[-1].strip() == 'PrintScreen'
        was = s.st.get('prtwin', None)
        if on and was is None:
            cur = win.prtsc()
            s.st.put('prtwin', 1 if cur < 0 else cur)
            win.prtsc(0)
            QTimer.singleShot(1500, lambda: s.bind(bool(s.cfg.value('hotkey'))))
        elif on and win.prtsc() == 1:
            win.prtsc(0)
            QTimer.singleShot(1500, lambda: s.bind(bool(s.cfg.value('hotkey'))))
        elif not on and was is not None:
            win.prtsc(1)
            s.st.put('prtwin', None)
            s.st.put('prtfwd', True)
        win.fwd[0] = not on and bool(s.st.get('prtfwd', False)) and win.prtsc() == 1
        if not on:
            QTimer.singleShot(300, lambda: s.bind(bool(s.cfg.value('hotkey'))))

    @Slot(result=str)
    def eula(s):
        try:
            with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qml', 'EULA.txt'), encoding='utf-8') as f:
                return f.read().strip()
        except OSError:
            return 'The license text is in LICENSE.txt next to DeskHalo, and at deskhalo.online.'

    def clocks(s):
        """12 or 24 hours: writes the times that are already on a page again."""
        lang.h24[0] = bool(s.cfg.value('h24'))
        s.rem.show()
        s.meet.show()
        s.notes.sort()
        s.water.show()
        s.wx.again()

    def keep(s, k, v):
        if k == 'kshot':
            s.prt()
        s.cfgsave.start()
        s.sync()
        if k in ('gmode', 'gpos'):
            s.game.show()
        if k == 'snipon':
            s.snips.sync()
        if k == 'tcall' and not v:
            s.calls.end()
        if k == 'agon':
            s.crew.power(bool(v))
        if k == 'aghist':
            s.crew.save()
        if k in ('mgmeet', 'mzoom', 'mteams'):
            s.meet.show()
            s.meet.chg.emit()
        if k == 'wpet' and not s.cfg.value('wpet'):
            s.pet.home()
        if k == 'pvoice' and s.prompt._on:
            s.prompt.listen() if s.cfg.value('pvoice') else s.prompt.deaf()
        if k in ('weyes', 'weyesm', 'wstretch', 'wstretchm'):
            s.well.fresh()
        if k in ('twater', 'wwater', 'wgoal', 'wsec', 'wfrom', 'wto'):
            s.water.fresh()
        if k == 'wwx' and v:
            s.wx.tick()
        if k == 'boot':
            threading.Thread(target=win.boot, args=(bool(v),), name='boot', daemon=True).start()
        elif k == 'links' and win.on and not s.isdemo:
            threading.Thread(target=win.protocol, args=(bool(v),), name='links', daemon=True).start()
        elif k in ('hotkey', 'snapkeys') or k in keyn.values():
            s.bind(bool(s.cfg.value('hotkey')))

    def track(s):
        if s.cfg.value('ttrack'):
            s.say('track', 'art', s.media._title, s.media._artist, -1.0, QColor(s.media._accent).name(), '')

    def loud(s, v, m):
        if s.cfg.value('tvol'):
            s.say('vol', 'mute' if m or v <= 0 else 'vol', '', f'{round(v * 100)}', 0.0 if m else v, '#ffffff', '')

    def rang(s, n, tag):
        if s.cfg.value('tsound'):
            win.beep(s.wav)
        t = 'Focus done' if tag == 'focus' else 'Break over' if tag == 'break' else 'Timer done'
        b = 'Five minute break started' if tag == 'focus' else 'Back to it' if tag == 'break' else f'{n} is up, tap to dismiss'
        s.say('timer', 'timer', t, n, -1.0, '#ff9f0a', b)

    def focus(s, v):
        if v != s._active:
            s._active = v
            s.activeChanged.emit()

    @Slot()
    def doze(s):
        s.rest.emit()

    @Slot(bool)
    def grab(s, v):
        s.want.emit(v)

    @Slot(str)
    def act(s, n):
        log.debug('action %s', n)
        if n == 'move':
            s.put('anyw', True)
            if s.cfg.value('dock'):
                s.put('dock', False)
            s.moveme.emit()
        elif n.startswith('page:'):
            s.islandpage.emit(n[5:])
        elif n == 'awake':
            s._awake = not s._awake
            win.awake(s._awake)
            s.chg.emit()
        elif n == 'lock':
            win.lock()
        elif n == 'snip':
            win.run('ms-screenclip:')
        elif n == 'theme' and not s._pkg:
            win.theme()
        elif n == 'task':
            win.run('taskmgr.exe')
        elif n == 'shot':
            s.snap.emit()
        elif n == 'ocr':
            s.lens.want.emit()
        elif n == 'circle':
            s.circle.want.emit()
        elif n == 'song':
            s.hear.tog()
        elif n == 'reel':
            s.reel.open.emit()
        elif n == 'ambient':
            s.stage.emit()
        elif n == 'musiclock':
            s.lockpic.show.emit()
        elif n == 'locknow':
            s.locknow.emit()
        elif n == 'screentime':
            s.timeview.emit()
        elif n == 'keepshot':
            s.shots.keep(lambda p: p and win.reveal(p))
        elif n == 'line':
            QTimer.singleShot(350, s.hang)
        elif n == 'shots':
            s.shot.folder()
        elif n == 'notification-settings':
            win.run('ms-settings:notifications')
        elif n == 'sound':
            win.run('ms-settings:sound')
        elif n.startswith('prefs:'):
            s.goto = n[6:]
            s.prefs.emit()
        elif n == 'prefs':
            s.prefs.emit()
        elif n == 'phonefiles':
            win.run(s.link.inbox())
        elif n == 'hide':
            s.hidei.emit()
        elif n == 'quit':
            QCoreApplication.quit()
