import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Item {
    id: root
    width: 780
    height: 560
    focus: true

    signal zoned(real x, real y, real w, real h)
    signal shaded(bool on, real x, real y, real w, real h, real r, int cut)

    readonly property real k: edgeSide ? Math.min(cfg.scale, (width - 30) / 720, (height - 30) / 472) : cfg.scale
    property string st: "idle"
    property string page: "home"
    property string prevpage: "home"
    property int pdir: 1
    signal pageTick()
    signal grab()
    signal drop()
    function pagego() {
        var a = tabs.indexOf(prevpage), b = tabs.indexOf(page)
        pdir = b >= a ? 1 : -1
        prevpage = page
        pageTick()
    }
    property string sec: "general"
    property bool show: true
    property bool hid: false
    property string dodge: ""
    property bool ghost: false
    property bool ghostReady: false
    property bool off: false
    property bool hold: false
    property bool kb: false
    // The teleprompter listens to Space and the arrows after you clicked it.
    property bool pkb: false
    property bool latch: false
    property bool free: false
    property var tst: null
    property var nq: []
    onTstChanged: { if (tst === null && nq.length) nqt.restart(); if (tst !== null) hub.sfx("toast") }
    Connections {
        target: prompt
        function onState() { if (!prompt.on) root.pkb = false; if (prompt.on) { root.off = false; root.tst = null; root.shut() } else { root.latch = root.hov; if (root.nq.length) nqt.restart() } }
    }
    onGoneChanged: if (!gone && tst === null && nq.length) nqt.restart()
    Timer {
        id: nqt
        interval: 280
        onTriggered: {
            if (!root.nq.length || root.tst !== null || root.st === "open" || root.gone || root.sip || prompt.on) return
            const q = root.nq.slice(), n = q.shift()
            root.nq = q
            hub.toast(n.i, n.t, n.s, n.v, n.c, n.b)
        }
    }
    property string fold: ""
    property bool ocr: false
    property bool held: false
    onHeldChanged: if (held && st === "open") shut()
    readonly property var pq: crew.ask
    readonly property bool pc: cfg.agon && cfg.agperm && !!pq.id && fold !== pq.id
    readonly property real pch: 178 + (pq.files && pq.files.length ? 26 : 0) + (pq.ctx || pq.manual ? 18 : 0)
    property var tv: ({ i: "", t: "", s: "", v: -1, c: "#ffffff", b: "" })
    property bool inside: false
    property bool veto: false
    property point eye: Qt.point(390, 300)
    readonly property bool gaze: (cfg.idlecustom ? [cfg.idleleftwhen, cfg.idlecenterwhen, cfg.idlerightwhen].some((when, i) => idleKeys[i] === "eyes" && IdleBarLayout.shown(when, hov)) : cfg.eyes) && mini === "clock" && st === "idle" && !away && !sideCircle
    property real acc: 0
    signal purged()
    property bool calm: false
    property date now: new Date()
    property rect zl: Qt.rect(0, 0, 0, 0)

    readonly property bool gaming: game.name !== ""
    readonly property bool tiny: gaming && game.mode === 1
    property int edgeSide: 0
    property bool sideRest: false
    readonly property bool sideIdle: edgeSide !== 0 && cfg.sideidle > 0 && st === "idle" && (mini === "clock" || mini === "media")
                                     && !hov && !moving && !held && !gone && !alarm
    readonly property bool sideCircle: sideRest && sideIdle
    onSideIdleChanged: if (!sideIdle) sideRest = false
    Timer { interval: Math.max(1, cfg.sideidle); running: root.sideIdle && !root.sideRest; onTriggered: root.sideRest = true }
    readonly property bool attached: cfg.dock && edgeSide === 0
    readonly property int side: edgeSide || (tiny ? game.pos % 3 - 1 : dodge === "corner" && st !== "open" ? (cfg.dodgeside === 0 ? -1 : 1) : 0)
    readonly property bool gone: off || (((hid && !gaming) || (gaming && game.mode === 0)) && st === "idle")
    readonly property bool hast: tmr.mode !== "" && IdleBarLayout.enabled(cfg, "timer")
    // Everything going on, most important first. The pill shows one, the bubble next to it the second.
    readonly property var doing: IdleBarLayout.activities(cfg, ({
        voice: live.voice.on || live.voice.busy,
        call: cfg.tcall && calls.on,
        flight: !!fly.top.no,
        agent: cfg.agon && cfg.agmini && crew.working,
        media: media.live,
        focus: live.focus.on && !live.focus.paused,
        dl: live.dls.length > 0,
        timer: hast,
        score: cfg.lscore && live.pinned.st === "in",
        obs: obs.rec || obs.air,
        hud: gaming && cfg.ghud
    }))
    property string lead: ""
    onDoingChanged: if (lead !== "" && doing.indexOf(lead) < 0) lead = ""
    readonly property string idleActivity: lead !== "" && doing.indexOf(lead) >= 0 ? lead : doing[0] || "clock"
    readonly property bool pairs: cfg.twin && edgeSide === 0 && !gaming
    readonly property string second: pairs ? doing.find(x => x !== idleActivity && x !== "hud") || "" : ""
    readonly property bool twin: second !== "" && mini === idleActivity && st === "idle" && !gone && show && dodge !== "slim" && !cardy
    // The pill makes room, so the pair stays in the middle.
    readonly property real shove: twin && side === 0 ? -20 : 0
    property real shift: shove
    Behavior on shift { enabled: cfg.anim && !calm; SpringAnimation { spring: 3.6; damping: .42; epsilon: .02 } }
    // A timer sits inside the music pill only when it has no bubble of its own.
    readonly property bool inl: hast && !(pairs && (second === "timer" || idleActivity === "timer"))
    property bool cardy: false
    readonly property bool wantcard: mini === "call" && st === "idle" && hov
    onWantcardChanged: if (wantcard) { cardt.stop(); cardy = true } else cardt.restart()
    Timer { id: cardt; interval: root.mini === "call" ? 350 : 1; onTriggered: root.cardy = root.wantcard }
    readonly property bool manned: mini === "prompt" || mini === "talk" || mini === "hear" || mini === "call" || mini === "back" || (mini === "year" && yc.card) || mini === "obs" || (mini === "toast" && pop.busy)
    readonly property bool hearing: tune.st === "pc" || tune.st === "mic" || tune.st === "think"
    readonly property string mini: prompt.on ? "prompt" : talk.st !== "" ? "talk" : hearing && st === "idle" ? "hear" : pc ? "perm" : ocr ? "ocr" : tst ? "toast" : newyear.st !== "" && !gaming ? "year" : back.on && !gaming ? "back" : tiny ? "tiny" : idleActivity
    readonly property var idleKeys: [cfg.idleleft, cfg.idlecenter, cfg.idleright]
    Timer { interval: 900000; repeat: true; triggeredOnStart: true; running: cfg.idlecustom && root.idleKeys.includes("github") && github.connected; onTriggered: github.streak() }
    readonly property var ph: ({ pet: 400, song: 372, find: 420, wins: 470, codes: 440, recap: 392, home: IslandLayout.home(cfg.homecards).some(key => !IslandLayout.defaults.includes(key)) ? 326 : 226, all: 418, timer: 400, conv: 350, clip: 360, shelf: 360, notes: 380, prompt: 400, stats: 400, cal: 318, feed: 318, ctl: 300, apps: 430, rem: 330, ask: 456, agents: 380, time: 360, todo: 384, shot: 392, phone: 334, live: 396, github: 396, water: 300, speed: 360, game: 400, wx: 340, disc: 258, meet: 318, set: 330 })
    readonly property var pname: ({ home: "Home", all: "All pages", find: "Search", song: "Song finder", pet: "Pet", wins: "Windows", codes: "Authenticator", recap: "Weekly recap", customizeHome: "Customize Home", tabOrder: "Reorder tabs", ask: "Ask AI", agents: "Agents", time: "Screen Time", meet: "Meetings", wx: "Weather", game: "Stats", ctl: "Controls", apps: "Apps", timer: "Timers", conv: "Converter", speed: "Speed Test", shot: "Screenshot", phone: "Phone", clip: "Clipboard", shelf: "Shelf", notes: "Notes", prompt: "Teleprompter", stats: "System", cal: "Calendar", feed: "Notifications", live: "Live", github: "GitHub", set: "Settings", todo: "Tasks", rem: "Reminders", water: "Water", mail: "Mail" })
    readonly property var tabs: ["home"].concat(IslandLayout.visibleTabs(cfg, meet.linked)).concat(["set"])
    readonly property bool bot: tiny ? game.pos >= 3 : cfg.bottom
    property bool moving: false
    property bool drg: false
    property point mp
    Connections { target: root.Window.window; function onClosing(e) { if (hub.going()) return; e.accepted = false; root.shut(); hub.shutme() } }
    Connections { target: hub; function onMoveme() { root.shut(); root.moving = true; mvt.restart() } }
    Timer { id: mvt; interval: 20000; onTriggered: root.moving = false }
    readonly property bool away: gone || !show
    readonly property bool tuck: ((!cfg.idle && mini === "clock") || (dodge === "slim" && ["clock", "media", "agent", "timer", "hud"].indexOf(mini) >= 0)) && st === "idle" && !hov && edgeSide === 0
    readonly property bool lit: !away && !(tiny && st === "idle") && ((hub.pane === "glow") || (cfg.led === 2) || (cfg.led === 1 && media.play && media.live))
    readonly property bool alarm: !!tst && (tv.i === "timer" || tv.i === "rem" || tv.i === "meet" || tv.i === "sip" || tv.i === "todo")
    readonly property bool sip: !!tst && tv.i === "sip"
    readonly property bool nt: String(tv.i || "").indexOf("app:") === 0
    readonly property var tparts: String(tv.b || "").split("\u001f")
    readonly property string tbody: tparts[0]
    // Our own words are translated; song titles, messages, tasks and copied text are shown as they are.
    function said(x) { return ["track", "art", "rem", "todo", "meet", "clip", "agent"].indexOf(String(tv.i)) >= 0 && ["Copied", "Reminder", "Task due", "Task due now", "Again"].indexOf(x) < 0 ? x : Ui.tr(x) }
    readonly property var tacts: tparts.length > 1 ? tparts[1].split(";").filter(x => x.indexOf("=") > 0).map(x => [x.slice(0, x.indexOf("=")), x.slice(x.indexOf("=") + 1)]) : []
    readonly property bool two: tbody !== "" && tv.i !== "shot"
    readonly property bool plain: tv.v < 0 && !tall && !nt && ["sip", "art", "shot", "copied"].indexOf(tv.i) < 0
    readonly property bool tall: tacts.length > 0 || tv.i === "rem" || tv.i === "meet" || tv.i === "sip" || tv.i === "todo"
    readonly property bool lyr: cfg.lyrics && media.line !== "" && !inl && cfg.pilltxt === 0
    readonly property bool pilln: !inl && !lyr && media.title !== "" && (cfg.pilltxt === 1 || (cfg.pilltxt === 0 && (!cfg.lyrics || media.lines.length === 0 || media.at < 0)))
    readonly property rect body: gone ? Qt.rect(0, 0, 0, 0) : !show ? Qt.rect(ox(tw), bot ? height - 3 : 0, tw * k, 3) : Qt.rect(ox(pod.width) + shift * k, bot ? height - (gap + pod.height) * k : 0, pod.width * k, (gap + pod.height) * k)
    readonly property int ow: ({ pet: 720, song: 720, find: 720, wins: 720, codes: 720, recap: 720, home: 700, all: 700, shelf: 700, clip: 700, notes: 720, prompt: 720, wx: 700, phone: 700, timer: 720, conv: 720, live: 720, github: 720, ask: 700, stats: 700, speed: 700, apps: 700, agents: 700, game: 700, ctl: 700, shot: 700, time: 700, cal: 700, feed: 700 })[page] || 548
    readonly property real tw: st === "open" ? ow : sideCircle ? 34 : mini === "perm" ? 520 : mini === "ocr" ? 500 : mini === "year" ? yc.ww : mini === "back" ? 440 : mini === "obs" ? 236 : mini === "agent" ? (crew.top.count > 1 ? 326 : 300) : mini === "prompt" ? 660 : mini === "talk" ? 250 : mini === "hear" ? 262 : mini === "call" ? (cardy ? 372 : 212) : mini === "flight" ? 330 : mini === "toast" ? (tv.i === "sip" ? 470 : pop.ww) : mini === "tiny" ? (cfg.ghud ? hudrow.implicitWidth + 22 : 62) : mini === "hud" ? hudrow.implicitWidth + 28 : mini === "media" ? (inl ? 262 : lyr || (pilln && cfg.pilltxt === 0) ? 460 : pilln ? 380 : 214) : mini === "timer" ? 172 : mini === "voice" ? 214 : mini === "focus" ? 206 : mini === "dl" ? 316 : mini === "score" ? Math.max(260, scrow.implicitWidth + 30) : cfg.idlecustom ? IdleBarLayout.widthFor(cfg.idlewidth) : (cfg.eyes ? 244 : 210) + (cfg.netpill ? 158 : 0)
    readonly property real th: st === "open" ? ph[page] : mini === "perm" ? pch : mini === "ocr" ? 214 : mini === "year" ? yc.hh : mini === "back" ? bk.hh : mini === "prompt" ? pr.hh : mini === "talk" || mini === "hear" ? 42 : mini === "call" ? (cardy ? 64 : 34) : mini === "toast" ? (tv.i === "sip" ? 104 : pop.hh) : mini === "tiny" ? 22 : 34
    readonly property real gap: root.attached ? 0 : cfg.pstyle === 2 ? 16 : 8
    readonly property bool hov: inside || (hh.hovered && !veto && !gaming) || drop.containsDrag || lure.ok
    readonly property int pace: cfg.ecob && !mon.plug ? 2 : cfg.fps
    readonly property bool busy: !away && ((media.play && cfg.viz && (mini === "media" || (st === "open" && page === "home"))) || lit || alarm)
    property real beat: 0
    property bool still: false
    onStillChanged: mon.speed(wantnet && !still)
    readonly property bool wantmon: (st === "open" && (page === "stats" || page === "game")) || hub.pane !== "" || ((cfg.idlecustom ? idleKeys.some(key => ["cpu", "ram", "roll", "battery", "network"].includes(key)) : cfg.stats || cfg.netpill) && mini === "clock") || tiny || mini === "hud"
    readonly property bool wantpos: st === "open" && page === "home"
    readonly property bool wantkb: st === "open" && (page === "notes" || page === "ask" || page === "prompt" || page === "all" || page === "find" || page === "wins" || kb) || pkb && prompt.on
    readonly property rect zt: gone ? Qt.rect(width / 2, 0, 1, 1) : !show ? Qt.rect(ox(tw), bot ? height - 3 : 0, tw * k, 3) : zr(tw, th, st === "open" ? Math.max(48, 16 + cfg.ledg) : lit || alarm ? 16 + cfg.ledg : 12)
    property real op: st === "open" ? 1 : 0
    Behavior on op { enabled: cfg.anim; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

    readonly property real edgeAnchor: edgeSide < 0 ? 14 : width - 14
    function ox(w) { return edgeSide ? edgeAnchor - (edgeSide > 0 ? w * k : 0) : side < 0 ? width / 2 - 274 * k : side > 0 ? width / 2 + 274 * k - w * k : width / 2 - w * k / 2 }
    function zr(w, h, p) { var e = (gap + h) * k + p, q = p + (pairs && st !== "open" ? 46 * k : 0); return Qt.rect(ox(w) - q, bot ? height - e : 0, w * k + 2 * q, e) }
    function fit() { zl = zt; zoned(zl.x, zl.y, zl.width, zl.height) }
    function turn() { calm = true; ct.restart(); fit() }
    property string tpane: ""
    function open(p) { if (p === "set") { hub.act("prefs"); return } if (held) return; if (p === "rem" || p === "water" || p === "todo") { tpane = p; p = "timer" } if (p) page = p; else if (tiny && cfg.wgame) page = "game"; off = false; tst = null; free = !hov; st = "open" }
    function shut() { st = "idle"; hold = false; kb = false; latch = hov }
    property string livetab: ""
    function openlive(t) { livetab = t; open("live") }
    function flip() { st === "open" ? shut() : open() }
    function span(s) { const m = Math.max(1, Math.round(s / 60)); return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60 ? m % 60 + " min" : "") : m + " min" }
    function time(d) { return cfg.h24 ? Qt.formatTime(d, "HH:mm") : Qt.formatTime(d, "hh:mm AP") }

    onHovChanged: { if (hov) free = false; else latch = false; if (tst && !sip) { if (hov) tt.stop(); else tt.restart() } }
    onPageChanged: { kb = false; if (page === "set") { page = "home"; shut(); hub.act("prefs"); return } pagego() }
    onStChanged: { if (st === "open" || st === "idle") hub.sfx(st === "open" ? "open" : "close"); mon.idle(st === "idle"); if (st === "idle") Qt.callLater(ask); if (st === "idle" && tst === null && nq.length) nqt.restart() }
    onInsideChanged: if (!inside) veto = true; else if (gaming) veto = false
    onWantmonChanged: mon.want(wantmon)
    readonly property bool frost: false
    readonly property bool clear: cfg.theme > 0
    readonly property var themeColors: IslandThemes.get(cfg.theme)
    readonly property color accent: themeColors[3]
    readonly property color skin: cfg.theme === 5 ? Qt.rgba(.02 + media.accent.r * .2, .02 + media.accent.g * .2, .02 + media.accent.b * .2, 1) : themeColors[1]
    property string shk: ""
    function shadow() {
        var on = frost && !gone && !calm && stage.opacity > .99
        var p = on ? isl.mapToItem(root, 0, 0, isl.width, isl.height) : Qt.rect(0, 0, 0, 0)
        var sc = on && isl.width > 0 ? p.width / isl.width : 1
        var cut = root.attached ? (bot ? 1 : -1) : 0
        var key = on ? [Math.round(p.x * 2), Math.round(p.y * 2), Math.round(p.width * 2), Math.round(p.height * 2), Math.round(isl.radius * sc), cut, cfg.theme].join(",") : "off"
        if (key === shk)
            return
        shk = key
        shaded(on, p.x, p.y, p.width, p.height, isl.radius * sc, cut)
    }
    onFrostChanged: shadow()
    Timer { interval: 16; repeat: true; running: root.frost; onTriggered: root.shadow() }
    readonly property bool wantnet: (cfg.idlecustom ? idleKeys.includes("network") : cfg.netpill) && mini === "clock" && st === "idle" && !away
    onWantnetChanged: mon.speed(wantnet && !still)
    onWantposChanged: media.look(wantpos)
    readonly property bool wantlive: st === "open" && page === "live"
    onWantliveChanged: live.look(wantlive)
    onTabsChanged: if (tabs.indexOf(page) < 0 && page !== "all" && page !== "game") page = "home"
    onTuckChanged: if (!tuck) show = true
    onBotChanged: turn()
    onSideChanged: turn()
    onTinyChanged: if (tiny && st === "open") shut()
    onWantkbChanged: hub.grab(wantkb)
    onZtChanged: {
        var a = zl, b = zt, x = Math.min(a.x, b.x), y = Math.min(a.y, b.y)
        zl = a.width > 0 ? Qt.rect(x, y, Math.max(a.x + a.width, b.x + b.width) - x, Math.max(a.y + a.height, b.y + b.height) - y) : b
        zoned(zl.x, zl.y, zl.width, zl.height)
        zs.restart()
    }
    Component.onCompleted: { zl = zt; zoned(zl.x, zl.y, zl.width, zl.height) }
    Keys.onEscapePressed: shut()

    Timer { interval: 40000; running: root.st === "idle" && !root.hov; onTriggered: { root.purged(); hub.doze() } }
    readonly property bool fluid: root.alarm || root.pace === 0 || root.pace === 3
    // The glow moves by itself on the render thread. This clock is only for the bars, for light that follows the music.
    // The bars do the same. Only light that follows the music, and the saving modes, need a clock here.
    readonly property bool glide: pace === 0 || pace === 3
    readonly property bool ticks: busy && (media.play && (cfg.ledbeat || cfg.ledm === 8 || (cfg.viz && !glide)) || (alarm || lit) && !glide)
    property real hz: 60
    FrameAnimation {
        running: root.ticks && root.fluid
        onTriggered: {
            root.acc += frameTime
            if (root.pace !== 3 || root.alarm || root.acc > 1 / 70) { root.beat += Math.min(.1, root.acc); root.acc = 0 }
        }
    }
    Timer {
        property real last: 0
        interval: 33
        repeat: true
        running: root.ticks && !root.fluid && root.pace !== 2
        onRunningChanged: last = Date.now()
        onTriggered: { var n = Date.now(); root.beat += Math.min(.1, (n - last) / 1000); last = n }
    }
    Timer { id: ct; interval: 320; onTriggered: { root.calm = false; if (root.st !== "open") root.fit() } }
    Timer { id: zs; interval: 750; onTriggered: { if (root.st === "open") return; root.zl = root.zt; root.zoned(root.zl.x, root.zl.y, root.zl.width, root.zl.height) } }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Timer { id: tt; interval: cfg.tdur; onTriggered: if (!root.sip) { root.tst = null; root.ask() } }
    property int ping: 0
    function ask() {
        if (water.pend && !tst && st === "idle") { tv = { i: "sip", t: Ui.tr("Time for some water"), s: "", v: -1, c: "#40c8e0", b: "" }; tst = tv }
    }
    Connections {
        target: lens
        function onScanned() { root.ocr = true; root.off = false; if (root.st === "open") root.shut() }
    }
    Timer { id: ocrt; interval: 12000; running: root.ocr && !root.hov && !lens.busy && !!lens.res.text; onTriggered: root.ocr = false }
    Connections {
        target: crew
        function onAsked() { if (!cfg.agperm) return; root.fold = ""; root.off = false; if (root.st === "open") root.shut() }
    }
    Connections {
        target: water
        function onChg() { if (!water.pend && root.sip) root.tst = null }
    }
    Timer { interval: root.dodge === "slim" ? 500 : 900; running: root.tuck; onTriggered: root.show = false }
    Timer { interval: root.dodge === "ghost" ? 1 : Math.max(1, cfg.delay); running: cfg.hover && !root.moving && !root.held && !root.tiny && root.st === "idle" && root.hov && (root.dodge !== "ghost" || root.ghostReady) && !root.latch && !root.gone && !root.alarm && root.mini !== "perm" && root.mini !== "ocr" && !root.manned && !(root.tst && root.tv.i === "mail"); onTriggered: root.open() }
    Timer { interval: root.tiny ? cfg.gidle * 1000 : Math.max(1, cfg.close); running: (cfg.leave || root.tiny) && root.st === "open" && !root.hov && !root.hold && !root.free && !root.wantkb; onTriggered: root.shut() }
    Timer { interval: 6000; running: root.free && root.st === "open" && !root.hold; onTriggered: root.free = false }

    Connections {
        target: hub
        function onToast(i, t, s, v, c, b) {
            if (String(i).startsWith("app:") && !IdleBarLayout.enabled(cfg, "appToast")) return
            if (i === "sip" && b === "again") { if (root.st === "idle" && !root.sip) root.ask(); root.ping++; return }
            if (prompt.on) {
                // Nothing covers the script: messages and codes wait until it ends.
                if (String(i).indexOf("app:") === 0 || String(i).indexOf("otp:") === 0 || i === "rem" || i === "meet" || i === "todo" || i === "timer") root.nq = root.nq.concat([{ i: i, t: t, s: s, v: v, c: c, b: b }]).slice(-6)
                return
            }
            if (root.sip && i !== "timer" && i !== "rem" && i !== "meet" && i !== "sip" && i !== "todo" && i !== "lock") return
            if (i === "lock" && root.st === "open" && root.page === "phone") return
            if (i === "preview" || i === "timer" || i === "rem" || i === "cake" || i === "pray" || i === "meet" || i === "sip" || i === "todo" || i === "lock" || String(b).indexOf("Done=well:") >= 0) { root.off = false; if (root.st === "open") root.shut() }
            else if (root.st === "open" || root.gone || (String(i).indexOf("app:") === 0 && !!root.tst && root.tst.i !== "sip") || (!!root.tst && pop.otp && String(i).indexOf("otp:") !== 0)) {
                if (String(i).indexOf("app:") === 0 || String(i).indexOf("otp:") === 0) {
                    const q = root.nq.filter(x => !(x.t === t && x.s === s && x.b === b))
                    q.push({ i: i, t: t, s: s, v: v, c: c, b: b })
                    root.nq = q.slice(-6)
                }
                return
            }
            root.tv = { i: i, t: t, s: s, v: v, c: c, b: b }
            if (i === "sip") { root.tst = root.tv; tt.stop(); root.ping++; return }
            tt.interval = String(b).indexOf("\u001f") >= 0 ? (String(b).indexOf("=well:") >= 0 ? (i === "awake" ? 21000 : 45000) : i === "nearby" || i === "cake" ? 45000 : Math.max(9000, cfg.tdur)) : i === "rem" || i === "cake" || i === "meet" || i === "todo" ? 45000 : i === "timer" ? 9000 : String(i).indexOf("otp:") === 0 ? 20000 : i === "shot" ? Math.max(4000, cfg.tdur) : cfg.tdur
            root.tst = root.tv
            tt.restart()
        }
        function onActiveChanged() { if (!hub.active) root.pkb = false; if (cfg.leave && !hub.active && root.st === "open" && !root.hov && !root.free) root.shut() }
    }

    component Sw: Item {
        property bool act: false
        anchors.fill: parent
        opacity: act ? 1 : 0
        scale: act ? 1 : .82
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
    }

    component Pg: Item {
        id: pg
        property string n
        property bool seen: n === "home"
        default property Component body
        readonly property bool act: root.page === n
        onActChanged: if (act && root.st === "open") seen = true
        Timer { interval: 8000; running: pg.seen && pg.n !== "home" && !(pg.act && root.st === "open"); onTriggered: pg.seen = false }
        Connections {
            target: root
            function onStChanged() { if (pg.act && root.st === "open") pg.seen = true }
            function onPurged() { if (pg.n !== "home") pg.seen = false }
        }
        Loader {
            id: pl
            anchors.fill: parent
            active: pg.seen
            asynchronous: true
            sourceComponent: pg.body
            opacity: status === Loader.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            onLoaded: { pg.lifts = []; if (pg.act) pg.rise() }
        }
        property var lifts: []
        function lift(c) {
            for (var i = 0; i < lifts.length; i++) if (lifts[i].c === c) return lifts[i].t
            return null
        }
        Component {
            id: riser
            SequentialAnimation {
                property QtObject tr: null
                property int d: 0
                PauseAnimation { duration: d }
                NumberAnimation { target: tr; property: "y"; to: 0; duration: 460; easing.type: Easing.OutQuint }
            }
        }
        function rise() {
            if (!cfg.anim || !pl.item) return
            var cs = []
            for (var i = 0; i < pl.item.children.length; i++) {
                var c = pl.item.children[i]
                if (!c.visible || c.width < 2 || c.height < 2) continue
                if (c.transform.length && !lift(c)) continue
                cs.push(c)
            }
            cs.sort((a, b) => (a.y - b.y) || (a.x - b.x))
            for (var j = 0; j < Math.min(cs.length, 10); j++) {
                var c2 = cs[j], tr = lift(c2)
                if (!tr) { tr = Qt.createQmlObject('import QtQuick; Translate {}', c2); c2.transform = [tr]; lifts.push({ c: c2, t: tr }) }
                tr.y = 14
                var a = riser.createObject(c2, { tr: tr, d: 30 + j * 36 })
                a.finished.connect(a.destroy)
                a.start()
            }
        }
        width: root.ow - 36
        height: root.ph[n] - 68
        opacity: 0
        visible: opacity > 0.001
        enabled: act
        Component.onCompleted: if (act) opacity = 1
        function move() {
            var d = root.pdir, on = root.page === n
            if (!on && opacity <= 0.001 && !enter.running) return
            if (!cfg.anim) { leave.stop(); enter.stop(); x = 0; scale = 1; opacity = on ? 1 : 0; return }
            if (on) { leave.stop(); enX.from = d * 26; enter.restart(); pg.rise() }
            else { enter.stop(); lvX.to = -d * 18; leave.restart() }
        }
        Connections { target: root; function onPageTick() { pg.move() } }
        ParallelAnimation {
            id: enter
            NumberAnimation { id: enX; target: pg; property: "x"; to: 0; duration: 420; easing.type: Easing.OutQuint }
            NumberAnimation { target: pg; property: "opacity"; to: 1; duration: 280; easing.type: Easing.OutCubic }
            NumberAnimation { target: pg; property: "scale"; from: .985; to: 1; duration: 420; easing.type: Easing.OutQuint }
        }
        ParallelAnimation {
            id: leave
            NumberAnimation { id: lvX; target: pg; property: "x"; duration: 200; easing.type: Easing.InCubic }
            NumberAnimation { target: pg; property: "opacity"; to: 0; duration: 150; easing.type: Easing.OutQuad }
        }
    }

    Rectangle {
        readonly property real w: Math.min(root.tw, 160) * root.k
        x: (root.width - w) / 2
        y: root.bot ? root.height - 4 : 1
        width: w
        height: 3
        radius: 1.5
        color: "#ffffff"
        opacity: !root.show && !root.gone && root.dodge === "slim" ? .55 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
    }

    Item {
        id: stage
        anchors.fill: parent
        scale: root.k
        transformOrigin: root.bot ? Item.Bottom : Item.Top
        opacity: root.calm ? 0 : root.ghost ? .1 : 1
        Behavior on opacity { enabled: !root.calm; NumberAnimation { duration: root.ghost ? 120 : 260 } }

        Twin {
            id: tw2
            objectName: "twin"
            on: root.twin
            kind: root.second
            west: root.side > 0
            d: root.attached ? 30 : 34
            x: west ? pod.x - (width + 6) * out + width * .4 * (1 - out) : pod.x + pod.width + 6 * out - width * (1 - out)
            y: pod.y + (root.attached ? (root.bot ? pod.height - height - 4 : 4) : (pod.height - height) / 2)
            transform: Translate { y: pod.sl }
        }
        Item {
            id: pod
            objectName: "pod"
            property real sl: root.away ? (root.th + 40) * (root.bot ? 1 : -1) : 0
            x: root.edgeSide ? parent.width / 2 + (root.edgeAnchor - parent.width / 2) / root.k - (root.edgeSide > 0 ? width : 0) : root.side < 0 ? parent.width / 2 - 274 : root.side > 0 ? parent.width / 2 + 274 - width : (parent.width - width) / 2 + root.shift
            y: root.bot ? parent.height - root.gap - height : root.gap
            width: root.tw
            height: root.th
            transformOrigin: root.bot ? Item.Bottom : Item.Top
            transform: Translate { y: pod.sl }
            scale: root.st !== "idle" ? 1 : base.pressed ? .95 : root.hov ? (root.tiny ? 1.15 : 1.05) : 1
            Behavior on sl { enabled: cfg.anim; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
            Behavior on scale { enabled: cfg.anim; SpringAnimation { spring: 5; damping: .36; epsilon: .0005 } }
            Behavior on width { enabled: cfg.anim && !root.calm; SpringAnimation { spring: 3.6; damping: .42; mass: 1; epsilon: .02 } }
            Behavior on height { enabled: cfg.anim && !root.calm; SpringAnimation { spring: 3.6; damping: .42; mass: 1; epsilon: .02 } }

            RectangularShadow {
                anchors.fill: parent
                radius: isl.radius
                blur: 40
                offset.y: root.bot ? -12 : 12
                color: Qt.rgba(0, 0, 0, .6)
                opacity: Math.max(root.op, !root.attached && cfg.pstyle === 2 ? .85 : 0)
            }
            RectangularShadow {
                visible: !root.attached && cfg.pstyle === 4
                anchors.fill: parent
                radius: isl.radius
                blur: 34
                spread: 2
                color: media.play ? media.accent : "#5e5ce6"
                opacity: .55 + .2 * root.op
                Behavior on color { ColorAnimation { duration: 600 } }
            }
            Repeater {
                id: ears
                model: root.attached && (cfg.nstyle === 1 || cfg.nstyle === 4) ? 2 : 0
                Shape {
                    id: ear
                    required property int index
                    readonly property bool wide: cfg.nstyle === 4
                    // A round sweep out of the side of the notch into the edge of the screen. It grows with the notch.
                    readonly property real eh: Math.min(pod.height * (wide ? .72 : .5), wide ? 22 + 14 * root.op : 15 + 13 * root.op)
                    readonly property real ew: eh * (wide ? 1.9 : 1)
                    width: ew + 1
                    height: eh
                    x: index === 0 ? -ew : pod.width - 1
                    y: root.bot ? pod.height - eh : 0
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true
                    transform: Scale { origin.x: ear.width / 2; origin.y: ear.eh / 2; xScale: ear.index === 0 ? 1 : -1; yScale: root.bot ? -1 : 1 }
                    ShapePath {
                        // The notch may be a gradient; at the edge of the screen it has the first colour of it.
                        fillColor: cfg.theme >= 6 ? root.themeColors[root.bot ? 2 : 1] : isl.color
                        strokeWidth: -1
                        startX: 0; startY: 0
                        PathLine { x: ear.ew + 1; y: 0 }
                        PathLine { x: ear.ew + 1; y: ear.eh }
                        PathLine { x: ear.ew; y: ear.eh }
                        PathCubic { x: 0; y: 0; control1X: ear.ew; control1Y: ear.eh * .4477; control2X: ear.ew * .5523; control2Y: 0 }
                    }
                }
            }
            Led {
                anchors.fill: parent
                shape: root.attached ? (root.bot ? 2 : 1) : 0
                rad: isl.radius
                ear: ears.count ? Qt.vector2d(ears.itemAt(0).ew, ears.itemAt(0).eh) : Qt.vector2d(0, 0)
                c: media.accent
                run: root.lit || root.alarm
                t: root.beat
                free: root.pace !== 2 && root.pace !== 1
                fast: root.alarm
            }

        Rectangle {
            id: isl
            anchors.fill: parent
            radius: root.sideCircle ? height / 2 : Math.min(height / 2, root.mini === "toast" && root.st !== "open" && !root.attached ? 30 : root.mini === "prompt" && root.st !== "open" ? 28 : root.attached && root.mini === "toast" && root.st !== "open" ? 24 : root.attached ? [13 + 25 * root.op, 12 + 20 * root.op, 6 + 10 * root.op, 40, 10 + 16 * root.op, 16 + 22 * root.op][cfg.nstyle] || 13 + 25 * root.op : cfg.pstyle === 3 ? 12 + 14 * root.op : 40)
            topLeftRadius: root.attached && !root.bot ? 0 : radius
            topRightRadius: root.attached && !root.bot ? 0 : radius
            bottomLeftRadius: root.attached && root.bot ? 0 : radius
            bottomRightRadius: root.attached && root.bot ? 0 : radius
            color: root.skin
            gradient: cfg.theme >= 6 ? paletteGradient : null
            Gradient {
                id: paletteGradient
                GradientStop { position: 0; color: root.themeColors[1] }
                GradientStop { position: 1; color: root.themeColors[2] }
            }
            border.width: root.lit ? 0 : root.attached ? (cfg.nstyle === 5 ? 1 : 0) : cfg.pstyle === 1 ? 1.5 : cfg.pstyle === 5 ? 1 : cfg.line ? 1 : 0
            border.color: cfg.theme >= 6 ? Qt.alpha(root.accent, .42) : cfg.pstyle === 1 && !root.attached ? (media.play ? Qt.rgba(media.accent.r, media.accent.g, media.accent.b, .75) : Qt.rgba(1, 1, 1, .3)) : (cfg.pstyle === 5 && !root.attached) || (root.attached && cfg.nstyle === 5) ? Qt.rgba(1, 1, 1, .22) : Qt.rgba(1, 1, 1, cfg.theme > 0 ? .16 : .08)
            clip: true
            Behavior on color { ColorAnimation { duration: 200 } }
            Rectangle {
                visible: root.moving
                anchors.fill: parent
                radius: isl.radius
                topLeftRadius: isl.topLeftRadius
                topRightRadius: isl.topRightRadius
                bottomLeftRadius: isl.bottomLeftRadius
                bottomRightRadius: isl.bottomRightRadius
                color: Qt.rgba(.04, .52, 1, .22)
                border.width: 1.5
                border.color: Qt.rgba(.4, .7, 1, .9)
                SequentialAnimation on opacity { running: root.moving; loops: Animation.Infinite; NumberAnimation { to: .55; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine } }
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Ico { n: "move"; s: 12; w: 2; c: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                    T { text: root.drg ? Ui.tr("Release to drop it here") : Ui.tr("Hold and drag to place  ·  click to cancel"); font.pixelSize: 11; font.weight: Font.Bold; color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Rectangle {
                visible: root.clear
                anchors.fill: parent
                radius: isl.radius
                topLeftRadius: isl.topLeftRadius
                topRightRadius: isl.topRightRadius
                bottomLeftRadius: isl.bottomLeftRadius
                bottomRightRadius: isl.bottomRightRadius
                color: "transparent"
                border.width: cfg.theme === 4 ? 1 : 0
                border.color: Qt.rgba(1, 1, 1, .14)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, root.attached && !root.bot ? 0 : cfg.theme === 4 ? .09 : .045) }
                    GradientStop { position: .55; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, root.attached && !root.bot ? (cfg.theme === 4 ? .07 : .035) : 0) }
                }
            }
            Rectangle {
                visible: (!root.attached && cfg.pstyle === 5) || (root.attached && cfg.nstyle === 5)
                anchors.fill: parent
                radius: isl.radius
                topLeftRadius: isl.topLeftRadius
                topRightRadius: isl.topRightRadius
                bottomLeftRadius: isl.bottomLeftRadius
                bottomRightRadius: isl.bottomRightRadius
                gradient: Gradient {
                    GradientStop { position: 0; color: root.attached && !root.bot ? "transparent" : Qt.rgba(1, 1, 1, .13) }
                    GradientStop { position: .45; color: "transparent" }
                    GradientStop { position: 1; color: root.attached && !root.bot ? Qt.rgba(1, 1, 1, .08) : "transparent" }
                }
            }


            HoverHandler { id: hh; onHoveredChanged: root.veto = false }

            MouseArea {
                id: base
                anchors.fill: parent
                anchors.topMargin: root.bot ? 0 : -root.gap
                anchors.bottomMargin: root.bot ? -root.gap : 0
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: (e) => root.mp = Qt.point(e.x, e.y)
                onPositionChanged: (e) => { if (root.moving && pressed && !root.drg && Math.abs(e.x - root.mp.x) + Math.abs(e.y - root.mp.y) > 3) { mvt.restart(); root.drg = true; root.grab() } }
                onReleased: if (root.drg) { root.drg = false; root.moving = false; root.drop() }
                onCanceled: if (root.drg) { root.drg = false; root.moving = false; root.drop() }
                onClicked: (e) => {
                    if (root.moving) { root.moving = false; return }
                    if (e.button === Qt.MiddleButton) root.flip()
                    else if (e.button === Qt.RightButton) { if (root.st === "idle" && media.live) media.tog() }
                    else if (root.tst !== null && root.tv.i === "shot" && root.tv.b.indexOf("clipshot-") >= 0) { hub.act("keepshot"); root.tst = null }
                    else if (root.tst !== null && root.tv.i === "copied") { root.tst = null; root.open("clip") }
                    else if (root.tst !== null && root.tv.i === "held") { root.tst = null; root.open("feed") }
                    else if (root.tst !== null && root.tv.i === "shot") { shelf.show(decodeURIComponent(root.tv.b.replace("file:///", "").replace("file://", ""))); root.tst = null }
                    else if (root.mini === "perm" || root.mini === "ocr" || root.mini === "back" || (root.mini === "year" && yc.card) || root.mini === "prompt" || root.mini === "talk" || root.mini === "hear") return
                    else if (root.tst !== null && pop.otp) return
                    else if (root.mini === "flight" && root.st === "idle") { root.openlive("fly") }
                    else if (root.mini === "agent" && root.pq.id && root.fold === root.pq.id) root.fold = ""
                    else if (root.mini === "agent" && root.st === "idle" && !root.hov) crew.focus(crew.top.key || "", "")
                    else if (root.sip) return
                    else if (root.alarm) root.tst = null
                    else if (root.st === "idle") root.open()
                }
                onDoubleClicked: (e) => { if (e.button === Qt.LeftButton && root.mini === "media" && media.has) { root.shut(); hub.act("ambient") } }
                onWheel: (e) => {
                    if (root.st === "idle" && Math.abs(e.angleDelta.x) > Math.abs(e.angleDelta.y)) { if (e.angleDelta.x < 0) media.next(); else media.prev() }
                    else if (e.angleDelta.y < 0 && root.st === "idle" && root.mini !== "prompt") root.open()
                    else if (e.angleDelta.y > 0 && root.st === "open" && e.y < 52 + root.gap) root.shut()
                }
            }

            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onEntered: (e) => { lure.n = e.urls.length; lure.ok = false; root.open("shelf") }
                onDropped: (e) => { lure.got = shelf.add(e.urls.map(u => u.toString())); lure.ok = true; okt.restart(); e.accept() }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 7
                height: width
                radius: width / 2
                color: root.accent
                opacity: root.sideCircle ? 1 : 0
                Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 150 } }
            }

            Item {
                id: small
                anchors.fill: parent
                opacity: root.sideCircle ? 0 : Math.max(0, 1 - root.op * 2.4)
                visible: opacity > 0

                Sw {
                    act: root.mini === "tiny" && !cfg.ghud
                    Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: mon.cpu > 90 ? Ui.red : Ui.green }
                    T { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: (mon.gpu.length && cfg.gperf ? Math.round(mon.gpu[2]) + "°" : Math.round(mon.cpu) + "%"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim }
                }

                Sw {
                    act: (root.mini === "tiny" && cfg.ghud) || root.mini === "hud"
                    Row {
                        id: hudrow
                        anchors.centerIn: parent
                        spacing: 11
                        component Stat: Row {
                            property string k
                            property string v
                            property color c: Ui.fg
                            property real vw: 30
                            spacing: 4
                            T { text: Ui.tr(parent.k); color: Ui.dim; font.pixelSize: 9; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                            T { text: parent.v; color: parent.c; font.pixelSize: 11; font.weight: Font.DemiBold; width: parent.vw; elide: Text.ElideNone }
                        }
                        Stat { visible: mon.fps > 0; k: "FPS"; v: mon.fps; c: mon.fps < 30 ? Ui.red : mon.fps < 55 ? Ui.orange : Ui.green; vw: 26 }
                        Stat { k: "CPU"; v: Math.round(mon.cpu) + "%"; c: mon.cpu > 90 ? Ui.red : Ui.fg }
                        Stat { visible: mon.gpu.length > 0; k: "GPU"; v: mon.gpu.length ? Math.round(mon.gpu[1]) + "%  " + Math.round(mon.gpu[2]) + "°" : ""; c: mon.gpu.length && mon.gpu[2] >= 85 ? Ui.red : "#bf5af2"; vw: 58 }
                        Stat { k: "RAM"; v: Math.round(mon.ram) + "%"; c: mon.ram > 90 ? Ui.red : Ui.blue }
                        Stat { visible: mon.online && mon.ping >= 0; k: "PING"; v: mon.ping; c: mon.ping > 120 ? Ui.orange : Ui.fg; vw: 22 }
                    }
                }

                Sw {
                    id: face
                    act: root.mini === "clock" && !cfg.idlecustom
                    readonly property var roll: {
                        var a = [Ui.fd(root.now, "d MMMM"), Ui.fd(root.now, "dddd")]
                        if (cfg.stats) {
                            a.push('<font color=Ui.dim>CPU</font> <font color="' + (mon.cpu > 85 ? "#ff453a" : "#30d158") + '">' + Math.round(mon.cpu) + '%</font>')
                            a.push('<font color=Ui.dim>RAM</font> <font color="' + (mon.ram > 85 ? "#ff453a" : "#0a84ff") + '">' + Math.round(mon.ram) + '%</font>')
                        }
                        if (cfg.wwx && cfg.wxpill && wx.ok) a.push(Ui.deg(wx.temp, cfg.wxf) + ' <font color=Ui.dim>' + Ui.wxt(wx.code) + '</font>')
                        if (cfg.wtodo && (todo.counts.today || 0) > 0) a.push('<font color="' + ((todo.counts.over || 0) > 0 ? "#ff453a" : Ui.dim) + '">' + Ui.tr("Tasks") + '</font> ' + todo.counts.today + Ui.tr(" today"))
                        if (mon.bat >= 0) a.push('<font color=Ui.dim>' + Ui.tr(mon.plug ? "Charging" : "Battery") + '</font> ' + mon.bat + '%')
                        if (cfg.wpray && pray.next.at) a.push('<font color="#6fd6a8">' + Ui.tr(pray.next.n) + '</font> ' + root.time(new Date(pray.next.at * 1000)))
                        if (live.roll) a = a.concat(live.roll.split("\u001f"))
                        return a
                    }
                    property int at: 0
                    property real lid: 1
                    SequentialAnimation {
                        id: blink
                        NumberAnimation { target: face; property: "lid"; to: .08; duration: 70 }
                        NumberAnimation { target: face; property: "lid"; to: 1; duration: 110 }
                    }
                    Timer {
                        interval: 4000 + Math.random() * 5000
                        running: root.gaze && !root.still && cfg.anim
                        repeat: true
                        onTriggered: { interval = 4000 + Math.random() * 5000; blink.restart() }
                        onRunningChanged: if (!running) { blink.stop(); face.lid = 1 }
                    }
                    CharacterEyes {
                        objectName: "idleEyes"
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        visible: cfg.eyes && !cfg.idlecustom && !root.sideCircle
                        character: cfg.eyestyle
                        lid: face.lid
                        animateGaze: root.gaze && cfg.anim
                        direction: {
                            if (!root.gaze) return Qt.point(0, 0)
                            const cx = root.ox(pod.width) + (x + width / 2) * root.k
                            const cy = (root.gap + 17) * root.k
                            const dx = root.eye.x - cx
                            const dy = root.eye.y - (root.bot ? root.height - cy : cy)
                            const range = Math.max(80, Math.sqrt(dx * dx + dy * dy))
                            return Qt.point(dx / range, dy / range)
                        }
                    }
                    T { x: cfg.eyes ? 48 : 14; anchors.verticalCenter: parent.verticalCenter; text: root.time(root.now); font.weight: Font.DemiBold; elide: Text.ElideNone }
                    Row {
                        anchors.right: rollbox.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9
                        visible: cfg.netpill
                        opacity: mon.nlow ? .32 : 1
                        Behavior on opacity { enabled: cfg.netpill && face.act; NumberAnimation { duration: 400 } }
                        Row {
                            spacing: 3
                            Ico { anchors.verticalCenter: parent.verticalCenter; n: "down"; s: 10; w: 2.6; c: "#40c8e0" }
                            T { width: 54; text: mon.nd; font.pixelSize: 11; font.weight: Font.Medium; font.features: { "tnum": 1 }; elide: Text.ElideNone }
                        }
                        Row {
                            spacing: 3
                            Ico { anchors.verticalCenter: parent.verticalCenter; n: "up"; s: 10; w: 2.6; c: Ui.green }
                            T { width: 54; text: mon.nu; font.pixelSize: 11; font.weight: Font.Medium; font.features: { "tnum": 1 }; elide: Text.ElideNone }
                        }
                    }
                    Item {
                        id: rollbox
                        anchors.right: parent.right
                        anchors.rightMargin: 13
                        width: 104
                        height: parent.height
                        clip: true
                        T {
                            id: line
                            anchors.right: parent.right
                            y: (parent.height - height) / 2 + off
                            property real off: 0
                            width: parent.width
                            horizontalAlignment: Text.AlignRight
                            textFormat: Text.StyledText
                            elide: Text.ElideNone
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 8
                            text: face.roll[face.at % face.roll.length] || ""
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                        SequentialAnimation {
                            id: flip
                            ParallelAnimation {
                                NumberAnimation { target: line; property: "off"; to: -15; duration: 110; easing.type: Easing.InCubic }
                                NumberAnimation { target: line; property: "opacity"; to: 0; duration: 100 }
                            }
                            ScriptAction { script: { face.at = (face.at + 1) % face.roll.length; line.off = 15 } }
                            ParallelAnimation {
                                NumberAnimation { target: line; property: "off"; to: 0; duration: 170; easing.type: Easing.OutCubic }
                                NumberAnimation { target: line; property: "opacity"; to: 1; duration: 150 }
                            }
                        }
                        Timer { interval: 6000; repeat: true; running: !cfg.idlecustom && cfg.tick && root.mini === "clock" && root.st === "idle" && !root.away && !root.still; onTriggered: flip.restart() }
                    }
                }

                Sw {
                    act: cfg.idlecustom && root.mini === "clock" && !root.sideCircle
                    IdleBarStrip {
                        objectName: "customIdleBar"
                        anchors.fill: parent
                        active: parent.act && root.st === "idle" && !root.away && !root.still
                        hovered: root.hov
                        motion: cfg.anim && !root.still
                        when: root.now
                        lid: face.lid
                        direction: {
                            if (!root.gaze) return Qt.point(0, 0)
                            const dx = root.eye.x - (root.ox(pod.width) + pod.width * root.k / 2)
                            const cy = (root.gap + 17) * root.k
                            const dy = root.eye.y - (root.bot ? root.height - cy : cy)
                            const range = Math.max(80, Math.sqrt(dx * dx + dy * dy))
                            return Qt.point(dx / range, dy / range)
                        }
                    }
                }

                Sw {
                    act: root.mini === "media"
                    Art { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; rad: 6; ico: 12; src: media.art }
                    T {
                        id: ly
                        x: 40
                        width: parent.width - 40 - 46
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        visible: root.lyr
                        text: media.line
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        onTextChanged: la.restart()
                        NumberAnimation { id: la; target: ly; property: "opacity"; from: 0; to: 1; duration: 300 }
                    }
                    Item {
                        id: pn
                        objectName: "pillName"
                        x: 40
                        width: parent.width - 40 - 46
                        height: parent.height
                        visible: root.pilln
                        readonly property string key: media.title + "\u0001" + media.artist
                        onKeyChanged: if (cfg.anim && visible) pa.restart()
                        NumberAnimation { id: pa; target: pn; property: "opacity"; from: 0; to: 1; duration: 300 }
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            T {
                                id: pnt
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, pn.width - (pna.visible ? pna.width + 6 : 0))
                                elide: Text.ElideRight
                                text: media.title
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            T {
                                id: pna
                                anchors.verticalCenter: parent.verticalCenter
                                visible: media.artist !== ""
                                width: Math.min(implicitWidth, pn.width * .42)
                                elide: Text.ElideRight
                                text: media.artist
                                color: Ui.dim
                                font.pixelSize: 12
                            }
                        }
                    }
                    Eq {
                        anchors.right: parent.right
                        anchors.rightMargin: 13
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.inl
                        c: media.accent
                        run: media.play && cfg.viz && root.pace !== 2
                        free: root.glide && root.mini === "media" && !root.away
                        t: visible && root.mini === "media" ? root.beat : 0
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.inl
                        spacing: 6
                        Ring { width: 14; height: 14; w: 2.2; c: Ui.orange; v: tmr.mode === "down" ? tmr.val / Math.max(1, tmr.total) : 1; anchors.verticalCenter: parent.verticalCenter }
                        T { text: Ui.clock(tmr.val); color: Ui.orange; font.weight: Font.DemiBold }
                    }
                    Eq {
                        x: 38
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.inl
                        c: media.accent
                        run: media.play && cfg.viz && root.pace !== 2
                        free: root.glide && root.mini === "media" && !root.away
                        t: visible && root.mini === "media" ? root.beat : 0
                    }
                }

                Sw {
                    act: root.mini === "timer"
                    Ring { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; w: 2.4; c: Ui.orange; v: tmr.mode === "down" ? tmr.val / Math.max(1, tmr.total) : 1 }
                    T { x: 34; anchors.verticalCenter: parent.verticalCenter; text: tmr.mode === "up" ? Ui.tr("Stopwatch") : Ui.tr("Timer"); color: Ui.dim; font.pixelSize: 12 }
                    T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: Ui.clock(tmr.val); color: tmr.run ? Ui.orange : Ui.dim; font.weight: Font.DemiBold }
                }

                Row {
                    z: 20
                    anchors.right: parent.right
                    anchors.rightMargin: root.mini === "toast" ? 9 : 6
                    y: 4
                    spacing: 3
                    visible: root.st !== "open" && cfg.lpriv && (live.cam.length > 0 || live.mic.length > 0)
                    Rectangle { width: 6; height: 6; radius: 3; color: "#30d158"; visible: live.cam.length > 0 }
                    Rectangle { width: 6; height: 6; radius: 3; color: "#ff9f0a"; visible: live.mic.length > 0 }
                }

                Sw {
                    act: root.mini === "voice"
                    Rectangle {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: "#ff375f"
                        opacity: live.voice.on && vbl.on ? .35 : 1
                        Timer { id: vbl; property bool on: false; interval: 700; repeat: true; running: live.voice.on && root.mini === "voice"; onTriggered: on = !on }
                    }
                    T { x: 32; anchors.verticalCenter: parent.verticalCenter; text: live.voice.busy ? Ui.tr("Saving note…") : Ui.tr("Recording note"); color: Ui.dim; font.pixelSize: 12 }
                    T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; visible: live.voice.on; text: Ui.clock(live.voice.secs || 0); color: "#ff375f"; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (live.voice.on) live.voicenote() }
                }

                Sw {
                    act: root.mini === "focus"
                    Ring { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; w: 2.4; c: live.focus.ph === "focus" ? "#bf5af2" : "#30d158"; v: live.focus.total ? live.focus.left / live.focus.total : 0 }
                    T { x: 34; anchors.verticalCenter: parent.verticalCenter; text: live.focus.paused ? Ui.tr("Paused") : live.focus.ph === "focus" ? Ui.tr("Focus ") + live.focus.cycle + "/" + live.focus.n : live.focus.ph === "long" ? Ui.tr("Long break") : Ui.tr("Break"); color: Ui.dim; font.pixelSize: 12 }
                    T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: Ui.clock(Math.round(live.focus.left || 0)); color: live.focus.ph === "focus" ? "#bf5af2" : "#30d158"; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                }

                Sw {
                    act: root.mini === "dl"
                    readonly property var d: live.dls.length ? live.dls[0] : ({})
                    Item {
                        x: 9; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18
                        Ring { anchors.fill: parent; w: 2.4; c: Ui.blue; v: .28; rotation: dlr.r }
                        QtObject { id: dlr; property real r: 0 }
                        NumberAnimation { target: dlr; property: "r"; from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: root.mini === "dl" }
                        Ico { anchors.centerIn: parent; n: "down"; s: 9; w: 2.6; c: Ui.blue }
                    }
                    T { x: 36; width: parent.width - 36 - dlx.width - 24; anchors.verticalCenter: parent.verticalCenter; text: parent.d.n || ""; font.pixelSize: 12; font.weight: Font.DemiBold }
                    T { id: dlx; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: (live.dls.length > 1 ? "+" + (live.dls.length - 1) + "  " : "") + (parent.d.sz || "") + " · " + (parent.d.sp || ""); color: Ui.dim; font.pixelSize: 11; font.features: { "tnum": 1 } }
                }

                Sw {
                    id: cl
                    act: root.mini === "call"
                    readonly property bool big: root.cardy
                    Rectangle {
                        x: cl.big ? 12 : 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: cl.big ? 40 : 22
                        height: width
                        radius: width / 2
                        color: calls.tint
                        Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Ico { anchors.centerIn: parent; n: "call"; s: parent.width * .52; w: 2.1; c: "#ffffff" }
                    }
                    T { x: cl.big ? 64 : 37; y: cl.big ? 14 : (parent.height - height) / 2; width: cl.big ? 130 : parent.width - 37 - cltm.width - 40; text: calls.app; font.pixelSize: cl.big ? 14 : 12; font.weight: Font.Bold }
                    T { id: cltm; x: cl.big ? 64 : parent.width - 36 - width; y: cl.big ? 33 : (parent.height - height) / 2; text: Ui.clock(calls.secs); color: Ui.green; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
                    Ico { visible: !cl.big; anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter; n: vol.mic ? "micoff" : "mic"; s: 14; w: 2; c: vol.mic ? Ui.red : Ui.dim }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        opacity: cl.big ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: cl.big ? 220 : 80 } }
                        Chip { anchors.verticalCenter: parent.verticalCenter; t: "Open"; height: 34; pad: 26; bg: "#26262a"; onTap: calls.show() }
                        Btn { n: vol.mic ? "micoff" : "mic"; s: 38; i: 17; bg: "#26262a"; sel: vol.mic; hi: "#ff6961"; onTap: calls.mute() }
                        Btn { anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 28; i: 11; c: Ui.dim; onTap: calls.dismiss() }
                    }
                }

                Sw {
                    id: tk
                    act: root.mini === "talk"
                    readonly property bool on: talk.st === "on"
                    Rectangle {
                        x: 8; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; radius: 13
                        color: tk.on ? "#ff375f" : "#26262a"
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Ico { anchors.centerIn: parent; n: "mic"; s: 14; w: 2.1; c: "#ffffff" }
                    }
                    Row {
                        x: 46
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        visible: tk.on
                        Repeater {
                            model: 14
                            Rectangle {
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4
                                radius: 2
                                height: 4 + 18 * (talk.levels[index] || 0)
                                color: "#ffffff"
                                opacity: .4 + .6 * index / 13
                                Behavior on height { NumberAnimation { duration: 70 } }
                            }
                        }
                    }
                    T { x: 46; anchors.verticalCenter: parent.verticalCenter; visible: talk.st === "busy"; text: Ui.tr("Writing it down…"); font.pixelSize: 12; font.weight: Font.DemiBold; color: "#d5d5da"
                        SequentialAnimation on opacity { running: talk.st === "busy"; loops: Animation.Infinite; NumberAnimation { to: .45; duration: 520; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine } }
                    }
                    T { visible: tk.on && cfg.dmode !== "auto" && !talk.order_; anchors.right: parent.right; anchors.rightMargin: 80; anchors.verticalCenter: parent.verticalCenter; text: cfg.dmode === "roman" ? "Hi" : cfg.dmode.slice(0, 3).replace("-", "").toUpperCase(); font.pixelSize: 11; font.weight: Font.Bold; color: "#ff8aa5"; elide: Text.ElideNone }
                    T { anchors.right: parent.right; anchors.rightMargin: 38; anchors.verticalCenter: parent.verticalCenter; visible: tk.on; text: Ui.clock(talk.secs); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim; elide: Text.ElideNone }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (tk.on) talk.tog() }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 26; i: 10; c: Ui.dim; onTap: talk.cancel() }
                }

                Sw {
                    id: hr
                    act: root.mini === "hear"
                    Hearing { x: 11; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; act: hr.act }
                    T {
                        x: 46
                        width: parent.width - 46 - 40
                        anchors.verticalCenter: parent.verticalCenter
                        text: tune.st === "think" ? Ui.tr("Finding the song…") : tune.st === "mic" ? Ui.tr("Listening to the room…") : Ui.tr("Listening…")
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.open("song") }
                    Btn { objectName: "hearStop"; anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 26; i: 10; c: Ui.dim; onTap: tune.stop() }
                }

                Sw {
                    id: fp
                    act: root.mini === "flight"
                    readonly property var f: fly.top
                    readonly property real p: f.pct || 0
                    T { id: fa; x: 16; anchors.verticalCenter: parent.verticalCenter; text: fp.f.a ? fp.f.a.c : ""; font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone }
                    Item {
                        id: fl
                        x: fa.x + fa.width + 14
                        width: fb.x - x - 14
                        height: parent.height
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: Qt.rgba(1, 1, 1, .16) }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * fp.p; height: 2; radius: 1; color: "#64d2ff" }
                        Rectangle { x: parent.width * fp.p - 11; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 20; color: root.themeColors[1] }
                        Ico { x: parent.width * fp.p - 9; anchors.verticalCenter: parent.verticalCenter; n: "fly"; s: 18; w: 1.7; c: "#64d2ff"; rotation: 90 }
                    }
                    T { id: fb; x: parent.width - 16 - fe.width - 12 - width; anchors.verticalCenter: parent.verticalCenter; text: fp.f.b ? fp.f.b.c : ""; font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone }
                    T { id: fe; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: root.span((fp.f.eta || 0) - root.now.getTime() / 1000); font.pixelSize: 12; font.weight: Font.DemiBold; color: "#64d2ff"; elide: Text.ElideNone }
                }

                Sw { act: root.mini === "back"; Back { id: bk; act: parent.act } }
                Sw { act: root.mini === "year"; Year { id: yc; act: parent.act } }

                Sw {
                    id: ob
                    act: root.mini === "obs"
                    Rectangle {
                        x: 13; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5
                        color: obs.paused && !obs.air ? "#ff9f0a" : "#ff453a"
                        SequentialAnimation on opacity { running: ob.act && !obs.paused && !root.still && cfg.anim; loops: Animation.Infinite; NumberAnimation { to: .3; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine } onRunningChanged: if (!running) parent.opacity = 1 }
                    }
                    T { x: 32; anchors.verticalCenter: parent.verticalCenter; text: obs.air ? Ui.tr("LIVE") : obs.paused ? Ui.tr("Paused") : "REC"; font.pixelSize: 12; font.weight: Font.Bold; color: obs.paused && !obs.air ? "#ff9f0a" : "#ff6961"; elide: Text.ElideNone }
                    T { x: 86; anchors.verticalCenter: parent.verticalCenter; text: Ui.clock(obs.secs); font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone; font.features: { "tnum": 1 } }
                    T { visible: obs.air; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: obs.rec ? "REC" : obs.drops > 0 ? obs.drops + Ui.tr("% lost") : "OBS"; font.pixelSize: 11; color: obs.drops > 2 ? Ui.orange : obs.rec ? "#ff6961" : Ui.dim; elide: Text.ElideNone }
                    Row {
                        visible: obs.rec && !obs.air
                        anchors.right: parent.right; anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Btn { objectName: "obsPause"; n: obs.paused ? "play" : "pause"; s: 26; i: 13; onTap: obs.pause() }
                        Btn { objectName: "obsStop"; n: "stop"; s: 26; i: 11; c: "#ff6961"; onTap: obs.finish() }
                    }
                }

                Sw { act: root.mini === "prompt"; Prompter { id: pr; anchors.fill: parent } }

                Sw {
                    act: root.mini === "score"
                    readonly property var m: live.pinned
                    Row {
                        id: scrow
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Rectangle { width: 6; height: 6; radius: 3; color: "#ff453a"; anchors.verticalCenter: parent.verticalCenter }
                        Badge { anchors.verticalCenter: parent.verticalCenter; visible: u !== ""; d: 18; u: parent.parent.m.la || ""; bg: parent.parent.m.ga || ""; t: parent.parent.m.a || "" }
                        T { text: (parent.parent.m.a || "") + "  " + (parent.parent.m.sa || "–"); font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 } }
                        T { text: "·"; color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
                        Badge { anchors.verticalCenter: parent.verticalCenter; visible: u !== ""; d: 18; u: parent.parent.m.lb || ""; bg: parent.parent.m.gb || ""; t: parent.parent.m.b || "" }
                        T { text: (parent.parent.m.b || "") + "  " + (parent.parent.m.sb || "–"); font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 } }
                        T { text: parent.parent.m.d || ""; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter }
                    }
                }

                Sw {
                    act: root.mini === "agent"
                    readonly property var a: crew.top
                    readonly property bool waits: !!root.pq.id && root.fold === root.pq.id
                    Bot { x: 8; anchors.verticalCenter: parent.verticalCenter; d: 22; ini: parent.waits ? (root.pq.ini || "?") : (parent.a.ini || "?"); tint: parent.waits ? (root.pq.tint || "#888") : (parent.a.tint || "#888"); live: true; hue: parent.waits ? "#ffd60a" : (parent.a.hue || Ui.blue) }
                    T {
                        x: 38
                        width: parent.width - 38 - ar.width - 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.waits ? Ui.tr("Waiting for permission") : (parent.a.act || parent.a.label || "")
                        color: parent.waits ? "#ffd60a" : Ui.fg
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    Row {
                        id: ar
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3
                            Repeater {
                                model: 3
                                Rectangle {
                                    required property int index
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: root.pq.id && root.fold === root.pq.id ? "#ffd60a" : (crew.top.hue || Ui.blue)
                                    SequentialAnimation on opacity {
                                        running: root.mini === "agent"
                                        loops: Animation.Infinite
                                        PauseAnimation { duration: index * 160 }
                                        NumberAnimation { from: .25; to: 1; duration: 320 }
                                        NumberAnimation { from: 1; to: .25; duration: 320 }
                                        PauseAnimation { duration: (2 - index) * 160 }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            visible: (crew.top.count || 0) > 1
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 18
                            radius: 9
                            color: Ui.hov
                            T { anchors.centerIn: parent; text: crew.top.count || ""; font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone }
                        }
                    }
                }

                Sw {
                    id: ocard
                    act: root.mini === "ocr"
                    readonly property var o: lens.res
                    MouseArea { anchors.fill: parent; onClicked: {} }
                    Rectangle {
                        x: 16; y: 14; width: 30; height: 30; radius: 10
                        color: "#26262a"
                        Ico { anchors.centerIn: parent; n: "scan"; s: 16; c: "#ffffff" }
                    }
                    Column {
                        x: 56; y: 13
                        width: parent.width - 56 - 50
                        T { text: ocard.o.busy ? Ui.tr("Reading text…") : ocard.o.err ? Ui.tr("No text copied") : ocard.o.copied ? Ui.tr("Text copied") : Ui.tr("Text found"); font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone }
                        T { width: parent.width; text: ocard.o.busy ? (cfg.ocrai ? Ui.tr("Gemini · smart") : Ui.tr("Windows OCR · offline")) : (ocard.o.how || "") + (ocard.o.text ? "  ·  " + ocard.o.text.split("\n").length + Ui.tr(" lines") : ""); color: Ui.dim; font.pixelSize: 11 }
                    }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 10; y: 12; n: "x"; s: 28; i: 11; c: Ui.dim; onTap: root.ocr = false }
                    Rectangle {
                        x: 16; y: 54
                        width: parent.width - 32
                        height: 100
                        radius: 12
                        color: "#0d0d0f"
                        T { x: 12; y: 10; width: parent.width - 24; height: parent.height - 20; visible: !ocard.o.busy; text: Ui.tr(ocard.o.err || ocard.o.text || ""); color: ocard.o.err ? "#ff6961" : "#ececf1"; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; lineHeight: 1.15 }
                        Column {
                            x: 12; y: 14; spacing: 9
                            visible: !!ocard.o.busy
                            Repeater { model: 3; Rectangle { required property int index; width: [300, 220, 260][index]; height: 11; radius: 5.5; color: "#26262a"; SequentialAnimation on opacity { loops: Animation.Infinite; running: root.mini === "ocr"; NumberAnimation { from: .35; to: 1; duration: 550 } NumberAnimation { from: 1; to: .35; duration: 550 } } } }
                        }
                        Rectangle {
                            visible: !!ocard.o.busy
                            x: 0; width: parent.width; height: 2; color: "#64d2ff"; opacity: .8
                            SequentialAnimation on y { loops: Animation.Infinite; running: root.mini === "ocr" && !!lens.res.busy; NumberAnimation { from: 6; to: 92; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { from: 92; to: 6; duration: 900; easing.type: Easing.InOutSine } }
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        spacing: 6
                        visible: !ocard.o.busy
                        Chip { visible: !ocard.o.ai; t: "\u2726 Smart"; height: 30; pad: 20; c: "#bf9bff"; bg: "#1c1630"; onTap: lens.smart() }
                        Chip { visible: !!ocard.o.text; t: "Translate"; height: 30; pad: 20; bg: Ui.hov; onTap: { asker.prime("translate", ocard.o.text); root.ocr = false; root.open("ask") } }
                        Chip { visible: !!ocard.o.text; t: "Ask"; height: 30; pad: 22; bg: Ui.hov; onTap: { asker.prime("ask", ocard.o.text); root.ocr = false; root.open("ask") } }
                        Chip { visible: !!ocard.o.text; t: "Copy"; height: 30; pad: 24; sel: true; c: Ui.fg; onTap: { lens.copy(); root.ocr = false } }
                        Chip { visible: !ocard.o.text; t: "Try again"; height: 30; pad: 22; sel: true; c: Ui.fg; onTap: { root.ocr = false; lens.scan() } }
                    }
                }

                Sw {
                    id: pcard
                    act: root.mini === "perm"
                    readonly property var p: root.pq
                    MouseArea { anchors.fill: parent; onClicked: {} }
                    Bot { x: 16; y: 16; d: 36; ini: pcard.p.ini || "?"; tint: pcard.p.tint || "#888"; live: true; hue: pcard.p.danger ? Ui.red : "#ffd60a" }
                    Column {
                        x: 64
                        y: 14
                        width: parent.width - 64 - 70
                        spacing: 1
                        T { width: parent.width; text: (pcard.p.name || "") + Ui.tr(" wants to"); color: Ui.dim; font.pixelSize: 11 }
                        T { width: parent.width; text: pcard.p.op || ""; font.pixelSize: 15; font.weight: Font.Bold; color: pcard.p.danger ? "#ff6961" : Ui.fg }
                        T { width: parent.width; text: (pcard.p.project || "") + (pcard.p.cwd ? "  ·  " + pcard.p.cwd : ""); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideMiddle }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 12
                        spacing: 2
                        T { anchors.verticalCenter: parent.verticalCenter; visible: crew.perms.length > 1; text: "1 of " + crew.perms.length; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
                        Btn { n: "up"; s: 26; i: 13; c: Ui.dim; onTap: root.fold = pcard.p.id || "" }
                    }
                    Rectangle {
                        x: 16
                        y: 66
                        width: parent.width - 32
                        height: 52
                        radius: 10
                        color: "#0d0d0f"
                        border.width: 1
                        border.color: pcard.p.danger ? Qt.rgba(1, .27, .23, .55) : Qt.rgba(1, 1, 1, .08)
                        T {
                            x: 10
                            y: 7
                            width: parent.width - 20
                            height: parent.height - 14
                            text: pcard.p.det || pcard.p.tool || ""
                            font.family: "Consolas"
                            font.pixelSize: 11
                            color: "#e6e6e6"
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                    }
                    Row {
                        x: 16
                        y: 124
                        spacing: 5
                        visible: !!(pcard.p.files && pcard.p.files.length)
                        Repeater {
                            model: (pcard.p.files || []).slice(0, 4)
                            Rectangle {
                                required property var modelData
                                width: Math.min(150, fl1.implicitWidth + 16)
                                height: 20
                                radius: 10
                                color: Ui.hov
                                T { id: fl1; anchors.centerIn: parent; width: Math.min(implicitWidth, 134); text: parent.modelData.n; font.pixelSize: 11; font.weight: Font.DemiBold }
                            }
                        }
                    }
                    T {
                        x: 16
                        y: 124 + (pcard.p.files && pcard.p.files.length ? 26 : 0)
                        width: parent.width - 32
                        visible: !!(pcard.p.ctx || pcard.p.manual)
                        text: pcard.p.manual ? pcard.p.manual : Ui.tr("Always allows: ") + pcard.p.ctx
                        color: Ui.dim
                        font.pixelSize: 11
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        spacing: 6
                        Chip { t: "Details"; height: 30; pad: 20; bg: Ui.hov; c: Ui.dim; onTap: crew.focus(pcard.p.key || "", "") }
                        Chip { t: "Deny"; height: 30; pad: 24; bg: "#3a1210"; c: "#ff6961"; onTap: crew.answer(pcard.p.id, "deny") }
                        Chip { visible: !!pcard.p.always; t: "Always allow"; height: 30; pad: 20; bg: Ui.hov; onTap: crew.answer(pcard.p.id, "always") }
                        Chip { t: "Allow"; height: 30; pad: 30; sel: true; c: Ui.green; onTap: crew.answer(pcard.p.id, "allow") }
                    }
                }

                Sw {
                    act: root.mini === "toast"
                    Pop { id: pop; anchors.fill: parent; visible: root.tv.i !== "sip" }
                    Item {
                        id: sipc
                        anchors.fill: parent
                        visible: root.tv.i === "sip"
                        property real t: 0
                        property real kick: 0
                        readonly property real f: Math.min(1, water.ml / Math.max(100, cfg.wgoal))
                        FrameAnimation { running: sipc.visible && root.sip; onTriggered: { sipc.t += frameTime; sipc.kick = Math.max(0, sipc.kick - frameTime * .7) } }
                        Connections { target: root; function onPingChanged() { sipc.kick = 1; ripple.restart() } }
                        function lit(v) { return v >= 1000 ? (v / 1000).toFixed(v % 1000 ? 2 : 0).replace(/0$/, "") + " L" : v + " ml" }
                        function wait(s) { return s < 60 ? Ui.tr("just now") : s < 3600 ? Math.floor(s / 60) + Ui.tr(" min ago") : Math.floor(s / 3600) + " h " + Math.floor(s % 3600 / 60) + Ui.tr(" min ago") }
                        Item {
                            id: sorb
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 72
                            height: 72
                            Rectangle {
                                id: sring
                                anchors.centerIn: parent
                                width: parent.width
                                height: width
                                radius: width / 2
                                color: "transparent"
                                border.width: 2
                                border.color: "#40c8e0"
                                opacity: 0
                                ParallelAnimation {
                                    id: ripple
                                    NumberAnimation { target: sring; property: "scale"; from: 1; to: 1.5; duration: 900; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: sring; property: "opacity"; from: .8; to: 0; duration: 900 }
                                }
                            }
                            Repeater {
                                model: 2
                                Rectangle {
                                    required property int index
                                    readonly property real p: (sipc.t * .45 + index * .5) % 1
                                    anchors.centerIn: parent
                                    width: parent.width * (1 + p * .38)
                                    height: width
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: 1.5
                                    border.color: "#40c8e0"
                                    opacity: (1 - p) * .45
                                }
                            }
                            RectangularShadow { anchors.fill: parent; anchors.margins: 6; radius: width / 2; blur: 26; color: "#40c8e0"; opacity: .45 + .3 * Math.sin(sipc.t * 3) }
                            ShaderEffect {
                                anchors.fill: parent
                                property vector2d size: Qt.vector2d(width, height)
                                property real t: sipc.t
                                property real level: sipc.f
                                property real slosh: .25 + sipc.kick * .75
                                property color c1: "#5ad8ff"
                                property color c2: "#0a5fd6"
                                fragmentShader: Qt.resolvedUrl("fx/water.frag.qsb")
                            }
                            T { anchors.centerIn: parent; text: Math.round(sipc.f * 100) + "%"; font.pixelSize: 15; font.weight: Font.Bold; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, .4); elide: Text.ElideNone }
                        }
                        Column {
                            x: 100
                            y: 12
                            width: parent.width - 116
                            spacing: 1
                            Row {
                                spacing: 7
                                T { text: water.rings > 1 && water.late > 600 ? Ui.tr("Still thirsty?") : Ui.tr("Time for some water"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: wl.implicitWidth + 12
                                    height: 18
                                    radius: 9
                                    color: "#0a2530"
                                    visible: water.late >= 60
                                    T { id: wl; anchors.centerIn: parent; text: sipc.wait(water.late); color: "#40c8e0"; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
                                }
                            }
                            T { width: parent.width; text: sipc.lit(water.ml) + Ui.tr(" of ") + sipc.lit(Math.max(100, cfg.wgoal)) + Ui.tr(" today  ·  ") + Math.max(0, Math.ceil((Math.max(100, cfg.wgoal) - water.ml) / Math.max(10, cfg.wcup))) + Ui.tr(" glasses to go"); color: Ui.dim; font.pixelSize: 12 }
                        }
                        Row {
                            x: 100
                            y: 60
                            spacing: 6
                            Chip { t: Ui.tr("Drank ") + cfg.wcup + Ui.tr(" ml"); height: 30; c: "#40c8e0"; sel: true; onTap: water.add(cfg.wcup) }
                            Chip { t: "+" + (cfg.wcup >= 500 ? 250 : 500); height: 30; c: "#40c8e0"; bg: "#0a2530"; onTap: water.add(cfg.wcup >= 500 ? 250 : 500) }
                            Chip { t: "10 min"; height: 30; bg: Ui.hov; onTap: water.snooze(600) }
                            Chip { t: "Skip"; height: 30; bg: Ui.hov; c: Ui.dim; onTap: water.skip() }
                        }
                    }
                }
            }

            Item {
                id: full
                x: root.side < 0 ? 0 : root.side > 0 ? parent.width - root.ow : (parent.width - root.ow) / 2
                width: root.ow
                height: parent.height
                opacity: Math.max(0, root.op * 2 - 1)
                scale: .93 + .07 * root.op
                transformOrigin: Item.Top
                visible: opacity > 0
                enabled: root.st === "open"

                Item {
                    id: nav
                    z: 5
                    y: 12
                    x: 18
                    width: root.ow - 36
                    height: 30
                    // A page that is not in the bar joins it while it is open.
                    readonly property var fav: ["home"].concat(IslandLayout.barTabs(cfg, meet.linked))
                    readonly property var list: root.page === "set" || root.page === "all" || fav.indexOf(root.page) >= 0 ? fav : fav.concat([root.page])
                    readonly property real lw: 30 + 8 + lm.advanceWidth(Ui.tr(root.pname[root.page] || "")) + 14
                    readonly property int endSpace: root.page === "home" ? 108 : 74
                    readonly property real rowWidth: (list.length - 1) * 34 + lw
                    readonly property bool more: rowWidth > width - endSpace
                    readonly property bool canGoLeft: more && tl.contentX > 1
                    readonly property bool canGoRight: more && tl.contentX < Math.max(0, tl.contentWidth - tl.width) - 1
                    property string hv: ""
                    property real hx: 0
                    FontMetrics { id: lm; font.family: Ui.font; font.pixelSize: 12; font.weight: Font.Bold }
                    readonly property real startWidth: width - endSpace - (more ? 34 : 0)
                    // The left arrow takes the place of the first tab in view, the way the right arrow has its own place.
                    readonly property int lead: canGoLeft ? 34 : 0
                    function limit(x) { return Math.max(0, Math.min(tl.contentWidth - tl.width, x)) }
                    function scrollTo(x) {
                        tla.stop()
                        tl.cancelFlick()
                        tla.to = limit(x)
                        if (cfg.anim) tla.restart()
                        else tl.contentX = tla.to
                    }
                    function slide(direction) {
                        if (direction < 0 ? canGoLeft : canGoRight)
                            scrollTo(tl.contentX + direction * (tl.width - 34) * .8)
                    }
                    function showCurrent() {
                        const index = list.indexOf(root.page)
                        if (index < 0 || root.st !== "open") return
                        tla.stop()
                        tl.cancelFlick()
                        const start = index * 34
                        const end = start + lw
                        let offset = limit(tl.contentX)
                        if (index === 0 || start - 34 < offset) offset = start - 34
                        else if (end > offset + tl.width) offset = end - tl.width
                        tl.contentX = limit(offset)
                    }
                    onListChanged: Qt.callLater(showCurrent)
                    onEndSpaceChanged: Qt.callLater(showCurrent)
                    Connections {
                        target: root
                        function onPageChanged() { Qt.callLater(nav.showCurrent) }
                        function onStChanged() { if (root.st === "open") Qt.callLater(nav.showCurrent) }
                    }
                    Btn {
                        objectName: "previousTabs"
                        z: 2
                        visible: nav.canGoLeft
                        enabled: visible
                        n: "left"; s: 30; i: 13; c: Ui.fg
                        onTap: nav.slide(-1)
                    }
                    Flickable {
                        id: tl
                        objectName: "islandTabScroller"
                        x: 0
                        width: nav.startWidth
                        height: 30
                        contentWidth: tabRow.implicitWidth
                        contentHeight: height
                        flickableDirection: Flickable.HorizontalFlick
                        clip: true
                        interactive: nav.more
                        boundsBehavior: Flickable.StopAtBounds
                        onContentWidthChanged: Qt.callLater(nav.showCurrent)

                        Row {
                            id: tabRow
                            spacing: 4
                            Repeater {
                                model: nav.list
                                delegate: Item {
                                    id: tb
                                    required property string modelData
                                    readonly property bool on: root.page === modelData
                                    width: on ? nav.lw : 30
                                    height: 30
                                    clip: true
                                    scale: tm.pressed ? .9 : 1
                                    // A tab that is cut by an arrow fades out instead of showing half an icon.
                                    readonly property real cut: nav.more && !on ? Math.max(nav.lead + tl.contentX - x, x + width - tl.contentX - tl.width) : 0
                                    opacity: Math.max(0, Math.min(1, 1 - (cut - 1) / 10))
                                    enabled: opacity > .5
                                    Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                                    Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 16
                                        color: tb.on ? (cfg.theme >= 6 ? root.accent : "#ffffff") : tm.containsMouse ? Ui.hov : "transparent"
                                        Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }
                                    Ico { x: 7.5; anchors.verticalCenter: parent.verticalCenter; n: tb.modelData; s: 15; c: tb.on ? "#000000" : tm.containsMouse ? Ui.fg : Ui.dim }
                                    T {
                                        x: tb.on ? 30 : 22
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Ui.tr(root.pname[tb.modelData] || tb.modelData)
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: "#000000"
                                        opacity: tb.on ? 1 : 0
                                        visible: opacity > 0
                                        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: tb.on ? 240 : 90; easing.type: Easing.OutCubic } }
                                        Behavior on x { enabled: cfg.anim; NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                                    }
                                    MouseArea {
                                        id: tm
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.page = tb.modelData
                                        onContainsMouseChanged: {
                                            if (containsMouse && !tb.on) { nav.hv = tb.modelData; nav.hx = tb.mapToItem(nav, tb.width / 2, 0).x }
                                            else if (nav.hv === tb.modelData) nav.hv = ""
                                        }
                                    }
                                }
                            }
                        }
                        NumberAnimation { id: tla; target: tl; property: "contentX"; duration: 260; easing.type: Easing.OutCubic }
                        WheelHandler {
                            enabled: nav.more
                            onWheel: (e) => {
                                tla.stop()
                                tl.cancelFlick()
                                tl.contentX = nav.limit(tl.contentX - (e.angleDelta.y || -e.angleDelta.x) * .6)
                            }
                        }
                    }
                    Btn {
                        objectName: "nextTabs"
                        x: nav.width - 34 - nav.endSpace
                        visible: nav.canGoRight
                        enabled: visible
                        n: "right"; s: 30; i: 13; c: Ui.fg
                        onTap: nav.slide(1)
                    }
                    Rectangle { x: nav.width - nav.endSpace + 3; y: 7; width: 1; height: 16; color: Qt.rgba(1, 1, 1, .12) }
                    Btn {
                        id: customizeHome
                        x: nav.width - 98
                        visible: root.page === "home"
                        n: "pen"; s: 30; i: 15; c: cfg.theme >= 6 ? root.accent : Ui.dim
                        onTap: hub.act("prefs:homeLayout")
                    }
                    HoverHandler {
                        id: customizeHover
                        parent: customizeHome
                        enabled: customizeHome.visible
                        onHoveredChanged: {
                            if (hovered) { nav.hv = "customizeHome"; nav.hx = customizeHome.x + 15 }
                            else if (nav.hv === "customizeHome") nav.hv = ""
                        }
                    }
                    Btn {
                        id: tabOrderButton
                        objectName: "tabOrderButton"
                        x: nav.width - 64
                        readonly property string to: cfg.tabgrid ? "all" : "tabOrder"
                        n: cfg.tabgrid ? "grid" : "sort"; s: 30; i: 15; c: Ui.dim; sel: root.page === "all"
                        Accessible.role: Accessible.Button
                        Accessible.name: Ui.tr(root.pname[to])
                        Accessible.onPressAction: tap()
                        activeFocusOnTab: true
                        Keys.onReturnPressed: tap()
                        Keys.onSpacePressed: tap()
                        onTap: { if (!cfg.tabgrid) hub.act("prefs:tabOrder"); else root.page = root.page === "all" ? "home" : "all" }
                    }
                    HoverHandler {
                        parent: tabOrderButton
                        onHoveredChanged: {
                            if (hovered) { nav.hv = tabOrderButton.to; nav.hx = tabOrderButton.x + 15 }
                            else if (nav.hv === tabOrderButton.to) nav.hv = ""
                        }
                    }
                    Btn { id: sb; x: nav.width - 30; n: "set"; s: 30; i: 15; c: Ui.dim; sel: root.page === "set"; onTap: root.page = "set" }
                    Rectangle {
                        id: tip
                        readonly property bool on: nav.hv !== "" && nav.hv !== root.page && root.st === "open"
                        property string tx: ""
                        onOnChanged: if (on) tx = root.pname[nav.hv] || nav.hv
                        Connections { target: nav; function onHvChanged() { if (nav.hv) tip.tx = root.pname[nav.hv] || nav.hv } }
                        z: 50
                        x: Math.max(-8, Math.min(nav.width - width + 8, nav.hx - width / 2))
                        y: 36
                        width: tipt.implicitWidth + 18
                        height: 24
                        radius: 12
                        color: "#f2f2f4"
                        opacity: on ? 1 : 0
                        scale: on ? 1 : .85
                        transformOrigin: Item.Top
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Behavior on x { enabled: tip.opacity > .5; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        visible: opacity > 0
                        Rectangle { x: Math.max(8, Math.min(parent.width - 16, nav.hx - parent.x - 4)); y: -3; width: 8; height: 8; rotation: 45; color: parent.color }
                        T { id: tipt; anchors.centerIn: parent; text: Ui.tr(tip.tx); font.pixelSize: 11; font.weight: Font.Bold; color: "#0d0d0f" }
                    }
                    MouseArea { x: sb.x; width: 30; height: 30; hoverEnabled: true; acceptedButtons: Qt.NoButton; onContainsMouseChanged: { if (containsMouse && root.page !== "set") { nav.hv = "set"; nav.hx = sb.x + 15 } else if (nav.hv === "set") nav.hv = "" } }
                }

                Item {
                    x: 18
                    y: 52
                    width: root.ow - 36
                    height: parent.height - 68
                    Pg { n: "home"; Component { Home {} } }
                    Pg { n: "all"; Component { Pages {} } }
                    Pg { n: "find"; Component { Find {} } }
                    Pg { n: "recap"; Component { Recap {} } }
                    Pg { n: "wins"; Component { Wins {} } }
                    Pg { n: "song"; Component { Song {} } }
                    Pg { n: "pet"; Component { PetPage {} } }
                    Pg { n: "codes"; Component { Codes {} } }
                    Pg { n: "timer"; Component { Timers {} } }
                    Pg { n: "clip"; Component { Clip {} } }
                    Pg { n: "shelf"; Component { Shelf {} } }
                    Pg { n: "notes"; Component { Notes {} } }
                    Pg { n: "prompt"; Component { Script {} } }
                    Pg { n: "stats"; Component { Stats {} } }
                    Pg { n: "cal"; Component { Cal {} } }
                    Pg { n: "feed"; Component { Feed {} } }
                    Pg { n: "ctl"; Component { Ctl {} } }
                    Pg { n: "apps"; Component { Apps {} } }
                    Pg { n: "rem"; Component { Rem {} } }
                    Pg { n: "ask"; Component { Ask {} } }
                    Pg { n: "agents"; Component { Agents {} } }
                    Pg { n: "todo"; Component { Todo {} } }
                    Pg { n: "water"; Component { Water {} } }
                    Pg { n: "time"; Component { Usage {} } }
                    Pg { n: "shot"; Component { Shot {} } }
                    Pg { n: "phone"; Component { Phone {} } }
                    Pg { n: "live"; Component { Live {} } }
                    Pg { n: "github"; Component { GitHub {} } }
                    Pg { n: "conv"; Component { Convert {} } }
                    Pg { n: "speed"; Component { Speed {} } }
                    Pg { n: "game"; Component { Game {} } }
                    Pg { n: "wx"; Component { Wx {} } }
                    Pg { n: "meet"; Component { Meet {} } }
                }
            }

            Item {
                id: lure
                anchors.fill: parent
                readonly property bool on: drop.containsDrag
                property int n: 0
                property int got: 0
                property bool ok: false
                property real t: 0
                readonly property color c: ok ? Ui.green : Ui.blue
                opacity: on || ok ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 240 } }
                Timer { id: okt; interval: 1100; onTriggered: lure.ok = false }
                FrameAnimation { running: lure.visible; onTriggered: lure.t += frameTime }
                Rectangle { anchors.fill: parent; radius: isl.radius; color: Qt.rgba(0, 0, 0, .92) }
                RectangularShadow {
                    x: drop.drag.x - width / 2
                    y: drop.drag.y - height / 2
                    width: 90
                    height: 90
                    radius: 45
                    blur: 110
                    color: Ui.blue
                    opacity: lure.on && !lure.ok ? .55 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        readonly property real f: (lure.t * .55 + index / 3) % 1
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -12
                        width: 56 + f * 330
                        height: 56 + f * 150
                        radius: height / 2
                        color: "transparent"
                        border.width: 1.5
                        border.color: lure.c
                        opacity: (1 - f) * (1 - f) * .55
                    }
                }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: lure.c
                        strokeWidth: 2
                        fillColor: "transparent"
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [5, 4]
                        dashOffset: -lure.t * 9
                        capStyle: ShapePath.RoundCap
                        PathRectangle { x: 9; y: 9; width: Math.max(1, lure.width - 18); height: Math.max(1, lure.height - 18); radius: Math.max(6, isl.radius - 9) }
                    }
                }
                Item {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -12
                    width: 58
                    height: 58
                    scale: lure.ok ? 1 : 1 + .05 * Math.sin(lure.t * 5)
                    RectangularShadow { anchors.fill: parent; radius: 20; blur: 46; color: lure.c; opacity: .6 }
                    Rectangle { anchors.fill: parent; radius: 20; color: Qt.rgba(lure.c.r * .28, lure.c.g * .28, lure.c.b * .28, 1); border.width: 1.5; border.color: lure.c; Behavior on color { ColorAnimation { duration: 200 } } }
                    Ico { anchors.centerIn: parent; anchors.verticalCenterOffset: lure.ok ? 0 : -3 + 5 * Math.abs(Math.sin(lure.t * 4)); n: lure.ok ? "check" : "down"; s: 26; w: 2.4; c: "#ffffff"; scale: lure.ok ? 1 : .96; Behavior on scale { SpringAnimation { spring: 6; damping: .25 } } }
                }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height / 2 + 30
                    text: lure.ok ? (lure.got > 0 ? Ui.tr("Parked ") + lure.got + (lure.got === 1 ? Ui.tr(" file") : Ui.tr(" files")) : Ui.tr("Already on the shelf")) : lure.n > 1 ? Ui.tr("Drop to park ") + lure.n + Ui.tr(" files") : Ui.tr("Drop to park it")
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 + 52; text: Ui.tr("It stays on the shelf until you drag it back out"); color: Ui.dim; font.pixelSize: 11; opacity: lure.ok ? 0 : 1 }
            }
        }
        }
    }
}
