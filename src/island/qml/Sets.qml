import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property var secs: [["general", "General"], ["look", "Appearance"], ["widgets", "Widgets"], ["desk", "Desktop widgets"], ["cursors", "Cursors"], ["shots", "Screenshots"], ["time", "Screen Time"], ["alerts", "Alerts"], ["game", "Gaming"], ["glow", "Glow"], ["link", "Connect"], ["updates", "Updates"], ["give", "Donate"]]

    function near(it, d) {
        var p = it.parent
        if (!p) return null
        var c = p.children, i = -1
        for (var k = 0; k < c.length; k++) if (c[k] === it) { i = k; break }
        for (var j = i + d; j >= 0 && j < c.length; j += d) {
            if (!c[j].visible || c[j].height === 0) continue
            return c[j]
        }
        return null
    }
    function edge(it, d) { var n = near(it, d); return !n || !n.grp }
    component Row1: Item {
        id: rw
        property string t
        property string d
        property real room: 132
        property bool grp: true
        readonly property bool first: { parent; visible; return r.edge(rw, -1) }
        readonly property bool last: { parent; visible; return r.edge(rw, 1) }
        property real cw: 0
        readonly property bool wrap: cw > 0 && tt.implicitWidth + cw + 52 > width
        readonly property real tw: wrap ? width - 36 : width - Math.max(room, cw + 44)
        width: r.width
        height: (d ? Math.max(66, 44 + dt.contentHeight) : 54) + (wrap ? 46 : 0)
        Rectangle {
            anchors.fill: parent
            color: hv.hovered ? "#1e1e21" : "#1e1e21"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
            topLeftRadius: rw.first ? 16 : 0
            topRightRadius: rw.first ? 16 : 0
            bottomLeftRadius: rw.last ? 16 : 0
            bottomRightRadius: rw.last ? 16 : 0
        }
        Rectangle { x: 18; width: parent.width - 36; height: 1; color: Qt.rgba(1, 1, 1, .05); visible: !rw.first }
        HoverHandler { id: hv }
        T { id: tt; x: 18; y: rw.d ? 14 : 18; width: Math.min(implicitWidth, rw.tw); text: Ui.tr(rw.t); font.pixelSize: 13; font.weight: Font.DemiBold }
        T { id: dt; x: 18; y: 36; width: rw.tw; visible: !!rw.d; text: Ui.tr(rw.d); color: Ui.dim; font.pixelSize: 11; lineHeight: 1.1; wrapMode: Text.WordWrap; maximumLineCount: 3 }
    }
    property real clock: 0
    FrameAnimation { running: root.presented && !root.minimized && (root.sec === "glow" || root.sec === "look"); onTriggered: r.clock += Math.min(.05, frameTime) }
    component Mini: Item {
        id: mi
        property bool notch: false
        property int ns: 0
        property int ps: 0
        property real light: -1
        readonly property real rr: notch ? [8, 8, 4, 11, 6, 10][ns] : ps === 3 ? 7 : 11
        width: Math.min(124, (parent ? parent.width : 100) - 36)
        height: 22
        Shape {
            id: fe
            readonly property real fh: mi.ns === 4 ? 13 : 11
            readonly property real fw: fh * (mi.ns === 4 ? 1.7 : 1)
            visible: mi.notch && (mi.ns === 1 || mi.ns === 4)
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#000000"
                strokeWidth: -1
                startX: -fe.fw; startY: 0
                PathLine { x: 0.5; y: 0 }
                PathLine { x: 0.5; y: fe.fh }
                PathCubic { x: -fe.fw; y: 0; control1X: 0.5; control1Y: fe.fh * .4477; control2X: -fe.fw * .4477; control2Y: 0 }
            }
            ShapePath {
                fillColor: "#000000"
                strokeWidth: -1
                startX: mi.width + fe.fw; startY: 0
                PathLine { x: mi.width - .5; y: 0 }
                PathLine { x: mi.width - .5; y: fe.fh }
                PathCubic { x: mi.width + fe.fw; y: 0; control1X: mi.width - .5; control1Y: fe.fh * .4477; control2X: mi.width + fe.fw * .4477; control2Y: 0 }
            }
        }
        RectangularShadow { visible: !mi.notch && mi.ps === 4; anchors.fill: parent; radius: mi.rr; blur: 14; spread: 1; color: "#5e5ce6"; opacity: .8 }
        RectangularShadow { visible: !mi.notch && mi.ps === 2; anchors.fill: parent; radius: mi.rr; blur: 12; offset.y: 4; color: "#000000" }
        Led { anchors.fill: parent; visible: mi.light >= 0; run: mi.light >= 0; mode: mi.light; shape: mi.notch ? 1 : 0; ear: fe.visible ? Qt.vector2d(fe.fw, fe.fh) : Qt.vector2d(0, 0); rad: mi.rr; t: r.clock; glow: 8; thick: 1.6; bright: 1 }
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            radius: mi.rr
            topLeftRadius: mi.notch ? 0 : radius
            topRightRadius: mi.notch ? 0 : radius
            border.width: !mi.notch && mi.ps === 1 ? 1 : (!mi.notch && mi.ps === 5) || (mi.notch && mi.ns === 5) ? 1 : 0
            border.color: !mi.notch && mi.ps === 1 ? Qt.rgba(1, 1, 1, .5) : Qt.rgba(1, 1, 1, .25)
            gradient: (!mi.notch && mi.ps === 5) ? shg : null
            Gradient { id: shg; GradientStop { position: 0; color: "#26262a" } GradientStop { position: .5; color: "#000000" } }
            Row {
                anchors.centerIn: parent
                spacing: 3
                Repeater { model: 3; Rectangle { width: 2; height: 4 + (index % 2) * 3; radius: 1; color: Qt.rgba(1, 1, 1, .5); anchors.verticalCenter: parent.verticalCenter } }
            }
        }
    }
    component Looks: Row1 {
        id: lk
        property string key
        property string kind
        property var opts: []
        property int cols: Math.min(width < 600 ? 2 : opts.length === 6 ? 3 : 4, opts.length)
        readonly property real cwid: (width - 28 - (cols - 1) * 10) / cols
        readonly property int rows: Math.ceil(opts.length / cols)
        height: (d ? 62 : 50) + rows * 128 + (rows - 1) * 10 + 4
        Grid {
            x: 14
            y: lk.d ? 60 : 48
            columns: lk.cols
            spacing: 10
            Repeater {
                model: lk.opts
                Rectangle {
                    id: cd
                    required property var modelData
                    readonly property bool on: typeof cfg[lk.key] === "boolean" ? cfg[lk.key] === !!modelData[1] : cfg[lk.key] === modelData[1]
                    width: lk.cwid
                    height: 128
                    radius: 12; scale: cm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    color: cm.containsMouse ? "#161618" : "#0d0d0f"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    border.width: on ? 2 : 1
                    border.color: on ? "#f2f2f4" : Qt.rgba(1, 1, 1, cm.containsMouse ? .12 : .06)
                    Item {
                        x: 8
                        y: 8
                        width: parent.width - 16
                        height: 58
                        clip: true
                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            gradient: Gradient { GradientStop { position: 0; color: "#26262a" } GradientStop { position: 1; color: "#161618" } }
                        }
                        Rectangle { visible: mi2.notch; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .1) }
                        Mini {
                            id: mi2
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: notch ? 0 : 16 + (ps === 2 ? 4 : 0)
                            notch: lk.kind === "notch" || (lk.kind === "shape" && !!cd.modelData[1]) || (lk.kind === "light" && cfg.dock)
                            ns: lk.kind === "notch" ? cd.modelData[1] : cfg.nstyle
                            ps: lk.kind === "pill" ? cd.modelData[1] : cfg.pstyle
                            light: lk.kind === "light" ? cd.modelData[1] : -1
                        }
                    }
                    Column {
                        x: 14
                        y: 76
                        width: parent.width - 28
                        spacing: 3
                        T { width: parent.width; text: Ui.tr(cd.modelData[0]); font.pixelSize: 13; font.weight: Font.Bold }
                        T { width: parent.width; text: Ui.tr(cd.modelData[2] || ""); font.pixelSize: 11; color: Ui.dim; wrapMode: Text.WordWrap; maximumLineCount: 2; lineHeight: 1.05 }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfg[lk.key] = typeof cfg[lk.key] === "boolean" ? !!cd.modelData[1] : cd.modelData[1] }
                }
            }
        }
    }
    component Opt: Row1 {
        property string key
        Tog { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; v: cfg[parent.key]; onFlip: (v) => cfg[parent.key] = v }
    }
    component Pick: Row1 {
        id: pk
        property string key
        property var opts: []
        cw: pr.width + 6
        Rectangle {
            x: pk.wrap ? 14 : pk.width - width - 12
            y: pk.wrap ? pk.height - height - 12 : (pk.height - height) / 2
            width: pr.width + 6
            height: 32
            radius: 10
            color: "#26262a"
            Rectangle {
                id: ph
                readonly property var it: { var k = pr.children; for (var i = 0; i < k.length; i++) if (k[i].on) return k[i]; return null }
                visible: !!it
                x: it ? it.x + 3 : 3
                y: 3
                width: it ? it.width : 0
                height: 26
                radius: 8
                color: "#3a3a40"
                Behavior on x { enabled: cfg.anim && ph.visible; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on width { enabled: cfg.anim && ph.visible; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            Row {
                id: pr
                x: 3
                y: 3
                Repeater {
                    model: pk.opts
                    Item {
                        required property var modelData
                        readonly property bool on: typeof modelData[1] === "string" ? cfg[pk.key] === modelData[1] : Math.abs(cfg[pk.key] - modelData[1]) < .001
                        width: pt.implicitWidth + (pk.opts.length > 5 ? 20 : 28)
                        height: 26
                        T { id: pt; anchors.centerIn: parent; text: Ui.tr(parent.modelData[0]); font.pixelSize: pk.opts.length > 5 ? 11 : 12; font.weight: parent.on ? Font.DemiBold : Font.Normal; color: parent.on ? Ui.fg : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } elide: Text.ElideNone }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg[pk.key] = typeof cfg[pk.key] === "boolean" ? !!parent.modelData[1] : parent.modelData[1] }
                    }
                }
            }
        }
    }
    component Slide: Row1 {
        property string key
        property real lo: 0
        property real hi: 1
        property string unit
        property int digits: 1
        property color tone: Ui.fg
        id: sd
        cw: 300
        Bar { id: sb; x: sd.wrap ? 18 : sd.width - width - 16; y: (sd.wrap ? sd.height - 34 : sd.height / 2) - height / 2; width: sd.wrap ? sd.width - 94 : 230; c: sd.tone; v: (cfg[sd.key] - sd.lo) / (sd.hi - sd.lo); onMoved: (v) => cfg[sd.key] = sd.lo + v * (sd.hi - sd.lo) }
        Rectangle {
            x: sd.wrap ? sd.width - width - 14 : sb.x - width - 10
            anchors.verticalCenter: sb.verticalCenter
            width: Math.max(46, sv.implicitWidth + 14)
            height: 22
            radius: 6
            color: "#26262a"
            T { id: sv; anchors.centerIn: parent; text: cfg[sd.key].toFixed(sd.digits) + sd.unit; color: Ui.fg; font.pixelSize: 11; font.weight: Font.DemiBold }
        }
    }
    component Field: Row1 {
        id: fd
        property string hint
        property bool secret: false
        property string save: "Save"
        property string saved: "Saved"
        property bool dirty: false
        // A handler that turns the text down sets this to false, and no tick is shown.
        property bool good: true
        room: 352
        cw: 332
        property alias text: fi.text
        signal done(string v)
        // Enter, the button and leaving the box all end here, and only something new is saved.
        function commit(ask) {
            if (!dirty && !(ask && fi.text.trim()))
                return
            dirty = false
            good = true
            const v = fi.text
            fd.done(v)
            if (good && (v.trim() || !ask)) told.restart()
        }
        Timer { id: told; interval: 1700 }
        Row {
            x: fd.wrap ? 14 : fd.width - width - 10
            y: fd.wrap ? fd.height - height - 12 : (fd.height - height) / 2
            spacing: 6
            Rectangle {
                width: (fd.wrap ? fd.width - 28 : 326) - 6 - go.width
                height: 32
                radius: 10
                color: fi.activeFocus ? "#0d0d0f" : "#26262a"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                border.width: fi.activeFocus ? 1 : 0
                border.color: Qt.rgba(.37, .55, 1, .7)
                TextInput {
                    id: fi
                    objectName: "fieldInput"
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Ui.fg
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    selectionColor: Ui.blue
                    echoMode: fd.secret ? TextInput.Password : TextInput.Normal
                    onActiveFocusChanged: { if (activeFocus) root.kb = true; else fd.commit(false) }
                    onTextEdited: { fd.dirty = true; told.stop() }
                    onAccepted: fd.commit(true)
                    T { anchors.verticalCenter: parent.verticalCenter; width: parent.width; visible: !fi.text; text: Ui.tr(fd.hint); color: Ui.dim; font.pixelSize: 12 }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; fi.forceActiveFocus(); e.accepted = false } }
            }
            Rectangle {
                id: go
                objectName: "fieldSave"
                readonly property bool lit: fd.dirty && fi.text.trim() !== ""
                readonly property bool ok: told.running
                width: Math.max(64, gl.implicitWidth + (ok ? 38 : 26))
                height: 32
                radius: 10
                activeFocusOnTab: true
                Keys.onSpacePressed: fd.commit(true)
                Keys.onReturnPressed: fd.commit(true)
                color: ok ? Qt.rgba(.19, .82, .35, .18) : lit ? (gm.containsMouse ? "#ffffff" : "#f2f2f4") : gm.containsMouse ? "#34343a" : "#26262a"
                border.width: activeFocus ? 2 : 0
                border.color: Qt.rgba(1, 1, 1, .5)
                scale: gm.pressed ? .96 : 1
                Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Ico { visible: go.ok; anchors.verticalCenter: parent.verticalCenter; n: "check"; s: 11; w: 2.6; c: Ui.green }
                    T { id: gl; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(go.ok ? fd.saved : fd.save); font.pixelSize: 12; font.weight: Font.DemiBold; color: go.ok ? Ui.green : go.lit ? "#111113" : Ui.dim; elide: Text.ElideNone }
                }
                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (!fi.text.trim() && !fd.dirty) { root.kb = true; fi.forceActiveFocus() } else fd.commit(true) } }
            }
        }
    }
    component ShortcutSetting: Row1 {
        id: shortcutSetting
        property alias shortcutKey: shortcut.shortcutKey
        property alias label: shortcut.title
        property alias description: shortcut.description
        property alias shortcutIcon: shortcut.iconName
        property alias showIcon: shortcut.showIcon
        height: Math.max(66, shortcut.implicitHeight)
        ShortcutRow {
            id: shortcut
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            shortcutKey: ""
            title: ""
            description: ""
        }
    }
    component Tag: T { property bool tag: true; color: Ui.dim; font.pixelSize: 11; font.weight: Font.DemiBold;  topPadding: 26; bottomPadding: 8; leftPadding: 4 }
    // A page is built the first time it is looked at, so opening Settings only waits for one of them.
    component Late: Loader {
        id: la
        property string n
        default property Component body
        readonly property bool page: true
        property bool seen: false
        // Built in small steps between frames while another page is open, so choosing it later costs nothing.
        property bool ahead: false
        asynchronous: ahead && !on
        readonly property bool on: root.sec === n
        function look() { if (on && root.presented) seen = true }
        onOnChanged: look()
        Component.onCompleted: { if (n === "general") seen = true; else look() }
        Connections { target: root; function onPresentedChanged() { la.look() } }
        width: r.width
        visible: on
        active: seen
        sourceComponent: body
    }
    component Sec: Column {
        id: sc
        property string n
        property real dy: 0
        width: r.width
        spacing: 0
        visible: root.sec === n
        transform: Translate { y: sc.dy }
        onVisibleChanged: {
            if (!visible) { enter.stop(); sc.opacity = 1; sc.dy = 0 }
            else if (cfg.anim && root.presented && !root.minimized) enter.restart()
        }
        Component.onCompleted: if (visible && cfg.anim && root.presented && !root.minimized) enter.restart()
        ParallelAnimation {
            id: enter
            NumberAnimation { target: sc; property: "opacity"; from: 0; to: 1; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { target: sc; property: "dy"; from: 8; to: 0; duration: 200; easing.type: Easing.OutQuint }
        }
    }

    function resetScroll() { glide.stop(); fl.cancelFlick(); fl.contentY = 0 }
    // One page after the other, only while Settings is open and nothing moves.
    Timer {
        interval: 60
        repeat: true
        running: root.presented && !root.minimized && root.k === 1 && !root.exiting
        onTriggered: {
            if (fl.moving || glide.busy) return
            for (const c of fl.contentItem.children) if (c.page && c.ahead && c.status === Loader.Loading) return
            for (const c of fl.contentItem.children) if (c.page && !c.seen) { c.ahead = true; c.seen = true; return }
            running = false
        }
    }
    Connections { target: root; function onSecChanged() { r.resetScroll(); if (root.sec === "agents") crew.recheck(); if (root.sec === "ask") asker.refresh(); if (root.sec === "cursors") curs.check() } }

    Flickable {
        id: fl
        objectName: "setsfl"
        acceptedButtons: Qt.NoButton
        flickableDirection: Flickable.VerticalFlick
        width: parent.width
        height: parent.height
        contentHeight: { for (const c of contentItem.children) if (c.page && c.visible) return c.height + 40; return 0 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Glide { id: glide; on: fl }

        Late { n: "time"; Sec {
            id: g13
            n: "time"
            Opt { t: "Track screen time"; d: "Notes which app is in front, once every 2 seconds. Window titles are never saved"; key: "sttrack" }
            Pick { t: "Count as away after"; d: "No mouse or keyboard for this long, unless something is playing"; key: "stidle"; opts: [["1 min", 1], ["2 min", 2], ["5 min", 5], ["10 min", 10]] }
            Opt { t: "Weekly recap"; d: "Says when the week's card is ready. The card is on the Screen Time page"; key: "trecap" }
            Pick { t: "Keep history for"; d: "Older days are deleted automatically"; key: "stkeep"; opts: [["30 days", 30], ["90 days", 90], ["1 year", 365]] }
            Row1 {
                t: "Screen Time"
                d: "Your full day, hour by hour"
                room: 130
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Open"; sel: true; height: 30; pad: 22; fs: 12; onTap: hub.act("screentime") }
            }
            Row1 {
                id: wipe
                property bool sure: false
                t: "Clear history"
                d: sure ? Ui.tr("This removes every day DeskHalo has recorded") : Ui.tr("Delete all screen time data on this PC")
                room: 170
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: wipe.sure ? Ui.tr("Yes, clear") : Ui.tr("Clear"); c: Ui.red; height: 30; pad: 22; fs: 12; onTap: { if (wipe.sure) { usage.clear(); wipe.sure = false } else wipe.sure = true } }
            }
        } }

        Late { n: "live"; Sec {
            id: g16
            n: "live"
            Tag { text: Ui.cap(Ui.tr("LIVE")) }
            Opt { t: "Live page"; d: "Scores, markets, countdowns and nearby share"; key: "wlive" }
            Opt { t: "Camera and mic dots"; d: "Green dot when an app uses the camera, orange for the mic"; key: "lpriv" }
            Opt { t: "Tell me when they turn on"; d: "Shows which app started using them"; key: "lprivtoast" }
            Opt { t: "Earbuds battery"; d: "Pops up battery level when Bluetooth audio connects"; key: "lbuds" }
            Opt { t: "Download progress"; d: "Browser downloads show in the island, with Open when done"; key: "ldl" }
            Opt { t: "Smart clipboard"; d: "Links, prices, JSON, colours and maths get quick actions when you copy"; key: "lsmart" }
            Opt { t: "Translate copied text"; d: "Foreign-language text is translated for you"; key: "ltrans" }
            Pick { t: "Convert prices to"; d: "Copied prices in other currencies get converted to this"; key: "lcur"; opts: [["₹ INR", "INR"], ["$ USD", "USD"], ["€ EUR", "EUR"], ["£ GBP", "GBP"], ["AED", "AED"]] }
            Pick { t: "Translate into"; d: "Copied text in another language is translated to this"; key: "ltranslang"; opts: [["English", "en"], ["Hindi", "hi"], ["Spanish", "es"], ["Japanese", "ja"]] }
            Opt { t: "Live scores"; d: "Cricket and football from ESPN"; key: "lscore" }
            Opt { t: "Cricket"; d: "Internationals, IPL and major leagues"; key: "lscorecricket" }
            Opt { t: "Football"; d: "Top leagues, cups and internationals"; key: "lscoresoccer" }
            Opt { t: "OBS Studio"; d: "Shows recording and streaming in the pill, with pause and stop. Uses the WebSocket server in OBS, on this PC only"; key: "obson" }
            Row1 { visible: cfg.obson; room: 130; t: "Connection to OBS"; d: obs.ok ? Ui.tr("Connected") : obs.state === "off" ? Ui.tr("In OBS, open Tools, then WebSocket Server Settings, and turn on the server") : obs.state === "pass" ? Ui.tr("OBS refused the password. Close and reopen OBS after changing it") : Ui.tr("Waiting for OBS to start")
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: obs.ok ? Ui.green : "#5c5c66" } }
            Opt { t: "News and trends"; d: "A News tab on the Live page, loaded only while you look at it"; key: "lnews" }
            Pick { t: "News from"; d: "Whose trending searches and headlines you see"; key: "newscc"; opts: [["Auto", ""], ["India", "IN"], ["US", "US"], ["UK", "GB"], ["Canada", "CA"], ["Australia", "AU"]] }
            Opt { t: "Goal and wicket alerts"; d: "For the match you pin"; key: "lscorealert" }
            Opt { t: "Market tickers in the island"; d: "Pick symbols on the Live page"; key: "ltick" }
            Pick { t: "Alert when a symbol moves"; d: "Pop-up when a market moves this much in a day"; key: "tickalert"; opts: [["2%", 2], ["3%", 3], ["5%", 5], ["Never", 1000]] }
            Opt { t: "Countdowns in the island"; d: "The next countdown rolls through the idle pill"; key: "lcd" }
            Tag { text: Ui.cap(Ui.tr("NEARBY")) }
            Opt { t: "Nearby share"; d: "Send Shelf files to other PCs running DeskHalo on your Wi‑Fi. You always accept first"; key: "lnear" }
        } }

        Late { n: "phone"; Sec {
            id: g17
            n: "phone"
            Tag { text: Ui.cap(Ui.tr("PHONE LINK")) }
            Opt { t: "Phone link in DeskHalo"; d: "Show the Phone page with the QR code"; key: "wphone" }
            Row1 {
                t: link.live ? Ui.tr("On") : Ui.tr("Off")
                d: link.live ? link.url : Ui.tr("Turn on, then scan the code on the Phone page")
                room: 140
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: link.live ? Ui.tr("Turn off") : Ui.tr("Turn on"); sel: true; c: link.live ? Ui.red : Ui.green; height: 30; pad: 20; fs: 12; onTap: link.toggle(!link.live) }
            }
            Pick { t: "Turn off when idle"; d: "Closes the link when no phone has used it for a while"; key: "linkidle"; opts: [["10 min", 10], ["30 min", 30], ["2 hours", 120], ["Never", 100000]] }
            Opt { t: "Mouse and keyboard from your phone"; d: "Trackpad, typing and slide remote"; key: "linkinput" }
            Opt { t: "Live screen view"; d: "Your phone can see this PC's screen while the Screen tab is open"; key: "linkscreen" }
            Opt { t: "Power controls"; d: "Sleep, restart and shut down from your phone, always with a confirm step"; key: "linkpower" }
            Opt { t: "Ask for a PIN on new phones"; d: "A 6-digit code shows on the island. Anyone else on your Wi‑Fi can't take control"; key: "linkpin" }
            Row1 {
                t: "Paired phones"
                d: "Phones you already approved connect without a PIN"
                room: 140
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Forget all"; onTap: link.forget() }
            }
            Row1 {
                t: "Files from your phone"
                d: "Saved to Downloads › DeskHalo and added to the file shelf"
                room: 120
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Open"; height: 28; pad: 16; fs: 12; onTap: hub.act("phonefiles") }
            }
            Row1 {
                t: "Privacy"
                d: "Works only on your own Wi-Fi. Each time you turn it on there's a new private code, so old links stop working"
            }
        } }

        Late { n: "shots"; Sec {
            id: g15
            n: "shots"
            Tag { text: Ui.cap(Ui.tr("CAPTURE")) }
            Opt { t: "Screenshots in DeskHalo"; d: "Show the Screenshot page with region, window and full-screen capture"; key: "wshot" }
            ShortcutSetting { label: "Screenshot shortcut"; description: "Capture a region from anywhere"; shortcutKey: "kshot"; showIcon: false }
            Row1 {
                visible: !hub.pkg
                t: "Use the Print Screen key"
                d: cfg.kshot === "PrintScreen" ? Ui.tr("PrtScn opens DeskHalo. The Windows Snipping Tool shortcut is off until you switch back") : Ui.tr("PrtScn opens DeskHalo instead of the Windows Snipping Tool. Switch back any time")
                room: 150
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; t: cfg.kshot === "PrintScreen" ? Ui.tr("Give it back to Windows") : Ui.tr("Use PrtScn"); sel: cfg.kshot === "PrintScreen"; c: Ui.blue; bg: "#26262a"; onTap: cfg.kshot = cfg.kshot === "PrintScreen" ? "" : "PrintScreen" }
            }
            Opt { t: "Open the editor after a capture"; d: "Off saves straight to your folder"; key: "shotedit" }
            Opt { t: "Copy to clipboard"; d: "Every saved screenshot is also ready to paste"; key: "shotcopy" }
            Opt { t: "Preview Windows screenshots"; d: "Show a preview when you press PrtScn or Win + PrtScn"; key: "tshot" }
            Tag { text: Ui.cap(Ui.tr("SCREENSHOT LINE")) }
            Opt { objectName: "lineOpt"; t: "Hang screenshots on a line"; d: "A new screenshot drops out of the island and is pegged onto a line with your last ones. Click one to edit it, or drag it into a chat"; key: "hangline" }
            Pick { visible: cfg.hangline; t: "Keep the line out for"; d: "It stays while the pointer is on it"; key: "linefor"; opts: [["4 s", 4], ["7 s", 7], ["15 s", 15], ["30 s", 30]] }
            Row1 {
                visible: cfg.hangline && snap.recent.length > 0
                t: "See it now"
                d: "Shows your last screenshots on the line"
                room: 130
                Chip { objectName: "lineTry"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Show"; bg: "#26262a"; onTap: { root.shut(); hub.act("line") } }
            }
            Tag { text: Ui.cap(Ui.tr("SAVE")) }
            Row1 {
                t: "Folder"
                d: snap.dir
                room: 240
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Chip { height: 28; t: "Open"; bg: "#26262a"; onTap: snap.folder() }
                    Chip { height: 28; t: "Change"; bg: "#26262a"; c: Ui.blue; onTap: snap.choose() }
                    Chip { height: 28; t: "Default"; bg: "#26262a"; c: Ui.dim; visible: !!cfg.shotdir; onTap: snap.reset() }
                }
            }
            Pick { t: "Format"; d: "File type for saved screenshots"; key: "shotfmt"; opts: [["PNG", 0], ["JPG", 1], ["WebP", 2], ["BMP", 3]] }
            Row1 {
                t: ["PNG keeps every pixel, best for text and UI", "JPG makes small files, best for photos", "WebP is small and sharp, works in browsers and most apps", "BMP is uncompressed, for old apps that need it"][cfg.shotfmt] || ""
                d: cfg.shotfmt === 0 ? (cfg.shotsmall ? Ui.tr("Smaller PNG files, saving takes a moment longer") : Ui.tr("Fast saving, larger files")) : cfg.shotfmt === 3 ? Ui.tr("Files are large") : Ui.tr("Quality ") + cfg.shotq + "%"
                room: 40
            }
            Opt { t: "Smaller PNG files"; d: "Maximum compression, same pixels"; key: "shotsmall"; visible: cfg.shotfmt === 0 }
            Slide { t: "Quality"; d: "Higher looks better, lower makes smaller files"; key: "shotq"; lo: 40; hi: 100; digits: 0; unit: "%"; visible: cfg.shotfmt === 1 || cfg.shotfmt === 2 }
            Pick { t: "Size"; d: "Scale the saved image"; key: "shotscale"; opts: [["100%", 1.0], ["75%", 0.75], ["50%", 0.5], ["25%", 0.25]] }
            Pick { t: "File name"; d: "How new screenshot files are named"; key: "shotname"; opts: [["Date", 0], ["App + date", 1], ["Prefix + date", 2], ["Numbered", 3]] }
            Field { t: "Prefix"; d: cfg.shotname === 3 ? Ui.tr("Next file: ") + (cfg.shotpre || Ui.tr("Screenshot")) + " " + cfg.shotnum : Ui.tr("Used before the date"); hint: "Screenshot"; visible: cfg.shotname >= 2; onDone: (v) => cfg.shotpre = v.trim(); Component.onCompleted: text = cfg.shotpre }
            Row1 {
                t: "Example"
                d: [Qt.formatDateTime(new Date(), "'Screenshot' yyyy-MM-dd 'at' HH.mm.ss"), "Chrome " + Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss"), (cfg.shotpre || "Shot") + " " + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss"), (cfg.shotpre || "Screenshot") + " " + cfg.shotnum][cfg.shotname] + "." + ["png", "jpg", "webp", "bmp"][cfg.shotfmt]
                room: 40
            }
            Tag { text: Ui.cap(Ui.tr("LIST")) }
            Row1 {
                t: "Hidden screenshots"
                d: cfg.shothide ? cfg.shothide.split("|").filter(x => x).length + Ui.tr(" hidden from the DeskHalo list. The files are still in your folder") : Ui.tr("Hover a screenshot in DeskHalo to hide it or move it to the Recycle Bin")
                room: 150
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; visible: !!cfg.shothide; t: "Show all again"; bg: "#26262a"; onTap: snap.unhide() }
            }
        } }
        Late { n: "cursors"; Sec {
            id: g12
            n: "cursors"
            Row1 {
                visible: !!curs.msg
                t: curs.msg
                height: 44
            }
            Item { width: 1; height: curs.msg ? 12 : 0 }
            Pick { t: "Pointer size"; d: "Bigger sizes stay sharp"; key: "cursize"; opts: [["Normal", 32], ["Large", 48], ["Huge", 64], ["Giant", 96], ["Max", 128]] }
            Connections { target: cfg; function onValueChanged(k, v) { if (k === "cursize") curs.resize() } }
            Row1 {
                t: "Windows cursors"
                d: cfg.curpack ? Ui.tr("Put back the pointers you had before DeskHalo") : Ui.tr("You are using your normal Windows pointers")
                room: 190
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; visible: !!cfg.curpack; t: "Restore"; height: 30; pad: 22; fs: 12; onTap: curs.restore() }
            }
            Tag { text: Ui.cap(Ui.tr("PACKS")) }
            Grid {
                id: cg
                columns: 2
                spacing: 12
                width: r.width
                Repeater {
                    model: curs.packs
                    Rectangle {
                        id: cc
                        required property var modelData
                        readonly property bool cur: cfg.curpack === modelData.id
                        readonly property bool going: curs.busy === modelData.id
                        width: (r.width - 12) / 2
                        height: 168
                        radius: 16
                        color: ch.hovered ? "#1e1e21" : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        border.width: cur ? 2 : 0
                        border.color: modelData.tone
                        HoverHandler { id: ch }
                        Rectangle {
                            anchors.fill: parent
                            radius: 16
                            opacity: ch.hovered || cc.cur ? .16 : .07; Behavior on opacity { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            gradient: Gradient {
                                GradientStop { position: 0; color: cc.modelData.tone }
                                GradientStop { position: 1; color: "transparent" }
                            }
                        }
                        Row {
                            x: 16
                            y: 16
                            spacing: 6
                            Image {
                                asynchronous: true
                                visible: !!cc.modelData.img && !cc.modelData.mine
                                source: cc.modelData.mine ? "" : cc.modelData.img
                                width: 228
                                height: 70
                                sourceSize: Qt.size(312, 96)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                scale: ch.hovered ? 1.06 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                transformOrigin: Item.Left
                            }
                            Image {
                                asynchronous: true
                                visible: !!cc.modelData.busy
                                source: cc.modelData.busy
                                width: 70
                                height: 70
                                sourceSize: Qt.size(96, 96)
                                smooth: true
                                mipmap: true
                                RotationAnimation on rotation { running: ch.hovered || cc.going; loops: Animation.Infinite; from: 0; to: 360; duration: 900 }
                            }
                            Repeater {
                                model: cc.modelData.mine ? [cc.modelData.img, cc.modelData.hand] : []
                                Image { asynchronous: true; required property var modelData; visible: !!modelData; source: modelData || ""; width: 48; height: 48; fillMode: Image.PreserveAspectFit; smooth: true }
                            }
                            T { visible: cc.modelData.mine && !cc.modelData.img; text: Ui.tr("Animated pack"); color: Ui.dim; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Column {
                            x: 16
                            y: 104
                            width: parent.width - 120
                            spacing: 3
                            T { text: cc.modelData.name; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideRight; width: parent.width }
                            T { text: Ui.tr(cc.modelData.tag); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                        }
                        Chip {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 16
                            t: cc.going ? Ui.tr("Applying") : cc.cur ? Ui.tr("In use") : Ui.tr("Use")
                            sel: !cc.cur
                            c: cc.cur ? cc.modelData.tone : Ui.blue
                            height: 30
                            pad: 22
                            fs: 12
                            onTap: if (!cc.cur && !curs.busy) curs.apply(cc.modelData.id)
                        }
                        Btn {
                            visible: cc.modelData.mine
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.top: parent.top
                            anchors.topMargin: 10
                            n: "x"
                            s: 24
                            i: 11
                            c: Ui.dim
                            onTap: curs.drop(cc.modelData.id)
                        }
                    }
                }
            }
            Tag { text: Ui.cap(Ui.tr("YOUR OWN")) }
            Row1 {
                t: "Add a cursor pack"
                d: "A .zip, a folder, an install.inf, or single .cur, .ani or .png files"
                room: 250
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Chip { t: "Folder"; height: 30; pad: 20; fs: 12; onTap: curs.pickdir() }
                    Chip { t: "Files"; height: 30; pad: 20; fs: 12; sel: true; onTap: curs.pickfile() }
                }
            }
        } }

        Late { n: "ask"; Sec {
            id: g11
            n: "ask"
            Tag { text: Ui.cap(Ui.tr("GEMINI")) }
            Field { t: "API key"; d: asker.keymsg || (asker.keyok ? Ui.tr("Connected. Ask, Translate and Smart OCR are ready") : Ui.tr("Stored encrypted on this PC")); secret: true; hint: asker.keyok ? Ui.tr("Saved, paste to replace") : "AIza…"; onDone: (v) => { if (v.trim()) { asker.setkey(v); text = "" } } }
            Row1 {
                t: "Get a free key"
                d: "Opens Google AI Studio in your browser"
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Chip { visible: asker.keyok; t: "Remove key"; height: 28; bg: "#3a1210"; c: Ui.red; onTap: asker.setkey("") }
                    Chip { t: "Open AI Studio"; height: 28; bg: Ui.hov; onTap: asker.getkey() }
                }
            }
            Tag { text: Ui.cap(Ui.tr("DO AND FIND OUT")) }
            Opt { objectName: "tellOpt"; t: "Tell DeskHalo"; d: "Several jobs in one line, typed in Search or spoken with Ctrl + Alt + J. Simple ones are understood on this PC. For the rest your words and the names of your apps go to Gemini"; key: "wtell" }
            Opt { t: "Circle and ask"; d: "Draw around anything on the screen with Ctrl + Alt + O to find out what it is. Only the circled part goes to Gemini"; key: "wcircle" }
            Tag { text: Ui.cap(Ui.tr("MODEL")) }
            Row1 {
                t: asker.keyok ? Ui.tr("Models from your key") : Ui.tr("Models")
                d: !asker.keyok ? Ui.tr("Add your key to load the models it can use") : asker.scanning ? Ui.tr("Checking which models work with this key…") : asker.models.length + Ui.tr(" text models available. Using ") + (asker.models.filter(x => x.id === asker.using)[0] || { n: asker.using }).n
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; visible: asker.keyok; t: asker.scanning ? Ui.tr("Checking…") : Ui.tr("Refresh"); height: 30; pad: 20; bg: "#26262a"; onTap: asker.refresh() }
            }
            Row1 {
                visible: asker.models.length > 0
                t: "Auto"
                d: Ui.tr("Flash-Lite, which has the most free requests a day, switching models when one hits its limit") + (cfg.askbest ? " · now " + cfg.askbest : "")
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: cfg.askmodel === "" ? Ui.blue : "transparent"; border.width: cfg.askmodel === "" ? 0 : 1.5; border.color: Ui.faint; Ico { anchors.centerIn: parent; visible: cfg.askmodel === ""; n: "check"; s: 11; w: 3; c: "#ffffff" } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: asker.use("") }
            }
            Repeater {
                model: asker.models
                Row1 {
                    required property var modelData
                    t: modelData.n
                    d: modelData.id + (modelData.tok ? "  ·  " + Math.round(modelData.tok / 1000) + "K context" : "") + (/preview|exp/.test(modelData.id) ? "  ·  preview, may change" : "")
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: cfg.askmodel === parent.modelData.id ? Ui.blue : "transparent"; border.width: cfg.askmodel === parent.modelData.id ? 0 : 1.5; border.color: Ui.faint; Ico { anchors.centerIn: parent; visible: cfg.askmodel === parent.parent.modelData.id; n: "check"; s: 11; w: 3; c: "#ffffff" } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: asker.use(parent.modelData.id) }
                }
            }
            Tag { text: "ASK" }
            Opt { t: "Search the web"; d: "Lets Gemini use Google Search for current answers and shows the sources"; key: "askweb" }
            Row1 {
                t: "Report an answer"
                d: Ui.tr("Answers are written live by Google Gemini and can be wrong. Tell us about one that is harmful or offensive")
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: Ui.tr("Report"); height: 30; pad: 20; bg: "#26262a"; onTap: asker.web("https://deskhalo.online/support") }
            }
            Opt { t: "Ask tab in DeskHalo"; d: "Ctrl + Alt + A opens it from anywhere"; key: "wask" }
            Tag { text: "COPY TEXT (OCR)" }
            Opt { t: "Copy automatically"; d: "Puts the recognised text on the clipboard right away"; key: "ocrcopy" }
            Opt { t: "Smart OCR with Gemini first"; d: "Better for tables, handwriting and messy layouts. Sends the selected area to Google. Off uses the offline Windows recognizer"; key: "ocrai" }
            T { width: r.width; wrapMode: Text.Wrap; color: Ui.faint; font.pixelSize: 11; topPadding: 10; leftPadding: 4; text: Ui.tr("Ctrl + Alt + T copies text from any part of the screen. Offline OCR reads the languages installed in Windows (Settings > Time & language > Language). Math and currency work without a key; exchange rates come from ExchangeRate-API once a day.") }
        } }
        Late { n: "agents"; Sec {
            id: g10
            n: "agents"
            Tag { text: Ui.cap(Ui.tr("MONITORING")) }
            Opt { t: "Monitor AI coding agents"; d: cfg.agon ? (crew.ok ? Ui.tr("Listening for agent events on this PC only") : (crew.err || Ui.tr("Not listening"))) : Ui.tr("Sessions, activity, file changes and permission requests from connected agents"); key: "agon" }
            Opt { t: "Show agents while DeskHalo is closed"; d: "A small live pill while an agent works"; key: "agmini"; visible: cfg.agon }
            Opt { t: "Notice when an agent closes"; d: "Checks the agent's process every 15 s while a session is open"; key: "agauto"; visible: cfg.agon }
            Pick { t: "Mark idle after"; d: "Agents quiet for this long show as idle"; key: "agidle"; visible: cfg.agon; opts: [["5 min", 5], ["10 min", 10], ["20 min", 20], ["30 min", 30], ["1 h", 60]] }
            Tag { text: Ui.cap(Ui.tr("AGENTS")) }
            Repeater {
                model: crew.agents
                Rectangle {
                    id: ac
                    required property var modelData
                    readonly property var a: modelData
                    readonly property bool open: crew.prev.id === a.id
                    property bool grp: true
                    readonly property bool first: { parent; visible; return r.edge(ac, -1) }
                    readonly property bool last: { parent; visible; return r.edge(ac, 1) }
                    width: r.width
                    height: 66 + (open ? pv.height + 10 : 0); Behavior on height { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    topLeftRadius: first ? 16 : 0
                    topRightRadius: first ? 16 : 0
                    bottomLeftRadius: last ? 16 : 0
                    bottomRightRadius: last ? 16 : 0
                    color: "#161618"
                    clip: true
                    Rectangle { x: 18; width: parent.width - 18; height: 1; color: Qt.rgba(1, 1, 1, .055); visible: !ac.first }
                    Bot { x: 14; y: 15; d: 36; ini: ac.a.ini; tint: ac.a.tint }
                    Column {
                        x: 62
                        y: 13
                        width: parent.width - 62 - 230
                        spacing: 2
                        Row {
                            spacing: 6
                            T { text: ac.a.name; font.weight: Font.DemiBold; elide: Text.ElideNone }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; visible: ac.a.linked; width: lk.implicitWidth + 12; height: 17; radius: 8.5; color: Qt.rgba(.19, .82, .35, .18); T { id: lk; anchors.centerIn: parent; text: Ui.tr("Connected"); color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold } }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; visible: !ac.a.present && !ac.a.linked; width: nf.implicitWidth + 12; height: 17; radius: 8.5; color: Ui.hov; T { id: nf; anchors.centerIn: parent; text: Ui.tr("Not found on this PC"); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold } }
                        }
                        T { width: parent.width; text: ac.a.shared ? ac.a.note : ac.a.decide ? (Ui.tr("Approve from DeskHalo") + (ac.a.always ? Ui.tr(", including Always allow") : "")) : (ac.a.manual + Ui.tr(". DeskHalo shows its activity")); color: Ui.dim; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 18
                        spacing: 8
                        Chip { visible: !ac.a.shared; t: ac.open ? Ui.tr("Cancel") : ac.a.linked ? Ui.tr("Disconnect") : Ui.tr("Connect"); height: 28; pad: 20; fs: 11; sel: !ac.a.linked && !ac.open; c: ac.a.linked || ac.open ? Ui.fg : "#f2f2f4"; bg: ac.a.linked ? "#3a1210" : Ui.hov; onTap: ac.open ? crew.unprev() : crew.preview(ac.a.id, !ac.a.linked) }
                        T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("On"); color: Ui.dim; font.pixelSize: 11 }
                        Tog { anchors.verticalCenter: parent.verticalCenter; v: ac.a.on; onFlip: (v) => crew.enable(ac.a.id, v) }
                    }
                    Column {
                        id: pv
                        visible: ac.open
                        x: 14
                        y: 66
                        width: parent.width - 28
                        spacing: 8
                        T { width: parent.width; visible: !!crew.prev.err; text: Ui.tr(crew.prev.err || ""); color: Ui.red; font.pixelSize: 12; wrapMode: Text.Wrap }
                        T { width: parent.width; visible: !crew.prev.err; text: crew.prev.empty ? Ui.tr("Nothing to change, it is already set up.") : (crew.prev.on ? Ui.tr("DeskHalo will add its hooks to these files. Everything else in them stays as it is, and a dated backup is saved next to each file first.") : Ui.tr("DeskHalo will remove only its own hooks from these files. A dated backup is saved first.")); color: Qt.rgba(1, 1, 1, .85); font.pixelSize: 12; wrapMode: Text.Wrap }
                        Rectangle {
                            visible: !!crew.prev.diff
                            width: parent.width
                            height: Math.min(240, dt.implicitHeight + 20)
                            radius: 10
                            color: "#0d0d0f"
                            Flickable { anchors.fill: parent; anchors.margins: 10; contentHeight: dt.implicitHeight; contentWidth: dt.implicitWidth; clip: true; boundsBehavior: Flickable.StopAtBounds; TextEdit { id: dt; readOnly: true; selectByMouse: true; text: crew.prev.diff || ""; color: "#d0d0d0"; font.family: "Consolas"; font.pixelSize: 11; selectionColor: "#0a84ff" } }
                        }
                        Row {
                            spacing: 6
                            Chip { visible: !crew.prev.err && !crew.prev.empty; t: crew.prev.on ? Ui.tr("Apply and connect") : Ui.tr("Apply and disconnect"); height: 30; pad: 24; sel: true; c: crew.prev.on ? Ui.green : Ui.red; onTap: res.text = crew.commit() }
                            Chip { t: "Close"; height: 30; pad: 22; bg: Ui.hov; onTap: crew.unprev() }
                        }
                        Item { width: 1; height: 4 }
                    }
                }
            }
            T { id: res; width: r.width; visible: text !== ""; wrapMode: Text.Wrap; color: Ui.green; font.pixelSize: 12; leftPadding: 4; topPadding: 4 }
            Row1 {
                t: "Check again"
                d: "Looks for installed agents and reads their config files. Nothing is changed"
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; t: "Refresh"; height: 28; bg: Ui.hov; onTap: { res.text = ""; crew.recheck() } }
            }
            Tag { text: Ui.cap(Ui.tr("USAGE LIMITS")) }
            Opt { objectName: "limOpt"; t: "Track AI usage limits"; d: "5-hour and weekly limits of Claude Code and Codex, on the Agents page and the idle bar"; key: "aglimits" }
            Opt { t: "Warn before you run out"; d: "A pop-up at 50, 75, 90 and 100% of a limit, with the time until it resets"; key: "aglimalert"; visible: cfg.aglimits }
            Repeater {
                model: cfg.aglimits && crew.limkind.id ? [crew.limkind] : []
                Rectangle {
                    id: ac
                    required property var modelData
                    readonly property var a: modelData
                    readonly property bool open: crew.prev.id === a.id
                    property bool grp: true
                    readonly property bool first: { parent; visible; return r.edge(ac, -1) }
                    readonly property bool last: { parent; visible; return r.edge(ac, 1) }
                    width: r.width
                    height: 66 + (open ? pv.height + 10 : 0); Behavior on height { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    topLeftRadius: first ? 16 : 0
                    topRightRadius: first ? 16 : 0
                    bottomLeftRadius: last ? 16 : 0
                    bottomRightRadius: last ? 16 : 0
                    color: "#161618"
                    clip: true
                    Rectangle { x: 18; width: parent.width - 18; height: 1; color: Qt.rgba(1, 1, 1, .055); visible: !ac.first }
                    Bot { x: 14; y: 15; d: 36; ini: ac.a.ini; tint: ac.a.tint }
                    Column {
                        x: 62
                        y: 13
                        width: parent.width - 62 - 230
                        spacing: 2
                        Row {
                            spacing: 6
                            T { text: ac.a.name; font.weight: Font.DemiBold; elide: Text.ElideNone }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; visible: ac.a.linked; width: lk.implicitWidth + 12; height: 17; radius: 8.5; color: Qt.rgba(.19, .82, .35, .18); T { id: lk; anchors.centerIn: parent; text: Ui.tr("Connected"); color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold } }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; visible: !ac.a.present && !ac.a.linked; width: nf.implicitWidth + 12; height: 17; radius: 8.5; color: Ui.hov; T { id: nf; anchors.centerIn: parent; text: Ui.tr("Not found on this PC"); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold } }
                        }
                        T { width: parent.width; text: ac.a.lim ? Ui.tr("Reads the 5-hour and weekly limits Claude Code gives its status line. Your own status line keeps working") : ac.a.shared ? ac.a.note : ac.a.decide ? (Ui.tr("Approve from DeskHalo") + (ac.a.always ? Ui.tr(", including Always allow") : "")) : (ac.a.manual + Ui.tr(". DeskHalo shows its activity")); color: Ui.dim; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 18
                        spacing: 8
                        Chip { visible: !ac.a.shared; t: ac.open ? Ui.tr("Cancel") : ac.a.linked ? Ui.tr("Disconnect") : Ui.tr("Connect"); height: 28; pad: 20; fs: 11; sel: !ac.a.linked && !ac.open; c: ac.a.linked || ac.open ? Ui.fg : "#f2f2f4"; bg: ac.a.linked ? "#3a1210" : Ui.hov; onTap: ac.open ? crew.unprev() : crew.preview(ac.a.id, !ac.a.linked) }
                                                                    }
                    Column {
                        id: pv
                        visible: ac.open
                        x: 14
                        y: 66
                        width: parent.width - 28
                        spacing: 8
                        T { width: parent.width; visible: !!crew.prev.err; text: Ui.tr(crew.prev.err || ""); color: Ui.red; font.pixelSize: 12; wrapMode: Text.Wrap }
                        T { width: parent.width; visible: !crew.prev.err; text: crew.prev.empty ? Ui.tr("Nothing to change, it is already set up.") : (crew.prev.on ? Ui.tr("DeskHalo will put itself in front of Claude Code's status line. A status line you already have is kept and still runs, and a dated backup is saved first.") : Ui.tr("DeskHalo will put your old status line back. A dated backup is saved first.")); color: Qt.rgba(1, 1, 1, .85); font.pixelSize: 12; wrapMode: Text.Wrap }
                        Rectangle {
                            visible: !!crew.prev.diff
                            width: parent.width
                            height: Math.min(240, dt.implicitHeight + 20)
                            radius: 10
                            color: "#0d0d0f"
                            Flickable { anchors.fill: parent; anchors.margins: 10; contentHeight: dt.implicitHeight; contentWidth: dt.implicitWidth; clip: true; boundsBehavior: Flickable.StopAtBounds; TextEdit { id: dt; readOnly: true; selectByMouse: true; text: crew.prev.diff || ""; color: "#d0d0d0"; font.family: "Consolas"; font.pixelSize: 11; selectionColor: "#0a84ff" } }
                        }
                        Row {
                            spacing: 6
                            Chip { visible: !crew.prev.err && !crew.prev.empty; t: crew.prev.on ? Ui.tr("Apply and connect") : Ui.tr("Apply and disconnect"); height: 30; pad: 24; sel: true; c: crew.prev.on ? Ui.green : Ui.red; onTap: resl.text = crew.commit() }
                            Chip { t: "Close"; height: 30; pad: 22; bg: Ui.hov; onTap: crew.unprev() }
                        }
                        Item { width: 1; height: 4 }
                    }
                }
            }
            T { id: resl; width: r.width; visible: text !== ""; wrapMode: Text.Wrap; color: Ui.green; font.pixelSize: 12; leftPadding: 4; topPadding: 4 }
            Row1 {
                visible: cfg.aglimits
                t: "Codex"
                d: crew.limits.some(l => l.id === "codex") ? Ui.tr("Read from Codex's own session logs. Nothing to connect") : Ui.tr("Read from Codex's own session logs, nothing to connect. Shows after your next Codex reply")
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; visible: crew.limits.length > 0; t: "Clear readings"; height: 28; bg: Ui.hov; onTap: crew.forgetlimits() }
            }
            Tag { text: Ui.cap(Ui.tr("PERMISSIONS")) }
            Opt { t: "Permission cards in DeskHalo"; d: "Allow or deny requests without switching to the terminal. Nothing is ever approved without your click"; key: "agperm" }
            Opt { t: "Sound for requests and results"; d: "A soft chime when an agent asks or finishes"; key: "agsnd" }
            Tag { text: Ui.cap(Ui.tr("NOTIFICATIONS")) }
            Opt { t: "Agent starts working"; d: "Pop-up when a session picks up a task"; key: "agnstart" }
            Opt { t: "Agent finishes a task"; d: "Pop-up with a short summary when it is done"; key: "agndone" }
            Opt { t: "Agent needs permission"; d: "Also covers agents that can only be approved in their own window"; key: "agnperm" }
            Opt { t: "Agent needs your input"; d: "Pop-up when it is waiting on you"; key: "agninput" }
            Opt { t: "Agent hits an error"; d: "Pop-up when a tool or command fails"; key: "agnerr" }
            Opt { t: "Agent changes an important file"; d: "Config, lock and env files"; key: "agnfile" }
            Tag { text: Ui.cap(Ui.tr("FILES AND DIFFS")) }
            Opt { t: "Track file changes"; d: "Reads a file just before and after an agent edits it"; key: "agfiles" }
            Opt { t: "Keep diffs to view"; d: "Kept in memory only, dropped an hour after the session ends"; key: "agdiff"; visible: cfg.agfiles }
            Field { t: "Important files"; d: "Patterns that trigger a notification, separated by commas"; hint: "package.json, .env*, Dockerfile, *.lock"; visible: cfg.agfiles && cfg.agnfile; onDone: (v) => cfg.agimp = v.trim(); Component.onCompleted: text = cfg.agimp }
            Field { t: "Ignore"; d: "Paths never tracked"; hint: "node_modules/*, dist/*, .git/*"; visible: cfg.agfiles; onDone: (v) => cfg.agskip = v.trim(); Component.onCompleted: text = cfg.agskip }
            Tag { text: Ui.cap(Ui.tr("HISTORY")) }
            Pick { t: "Sessions to keep"; d: "Older agent sessions are cleared from history"; key: "aghist"; opts: [["25", 25], ["50", 50], ["100", 100], ["250", 250], ["500", 500]] }
            Row1 {
                t: "Session history"
                d: crew.past.length + Ui.tr(" finished sessions saved on this PC")
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; t: "Clear"; height: 28; bg: "#3a1210"; c: Ui.red; onTap: crew.wipe() }
            }
            T { width: r.width; wrapMode: Text.Wrap; color: Ui.faint; font.pixelSize: 11; topPadding: 10; leftPadding: 4; text: Ui.tr("Agent hook formats follow Coucou by Louis Raillé (MIT licence). DeskHalo talks to agents only through their official hooks and plugins, and never approves anything by itself.") }
        } }
        Late { n: "general"; Sec {
            id: g1
            n: "general"
            Row1 {
                id: lr
                objectName: "langRow"
                property bool open: false
                t: "Language"
                d: "Changes every text, date and day name in DeskHalo right away"
                room: 230
                Rectangle {
                    objectName: "langBtn"
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: lrow.width + 24
                    height: 32
                    radius: 10
                    color: lbm.containsMouse ? "#303035" : "#26262a"
                    Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 140 } }
                    Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Row {
                        id: lrow
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        T { text: hub.lname; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
                        Ico { anchors.verticalCenter: parent.verticalCenter; n: "chev"; s: 11; w: 2.2; c: Ui.dim; rotation: lr.open ? -90 : 90; Behavior on rotation { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
                    }
                    MouseArea { id: lbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lr.open = !lr.open }
                }
            }
            Item {
                property bool grp: true
                width: r.width
                height: lr.open && lgrid.item ? lgrid.item.height + 24 : 0
                visible: height > 0
                clip: true
                Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                Rectangle { anchors.fill: parent; color: "#161618" }
                // The list of languages is only built once somebody opens it.
                Loader {
                    id: lgrid
                    property bool used: false
                    readonly property bool want: lr.open
                    onWantChanged: if (want) used = true
                    active: used
                    x: 12
                    y: 12
                    width: parent.width - 24
                    sourceComponent: Component { Langs { width: lgrid.width; onPicked: lr.open = false } }
                }
            }
            Pick {
                t: "Side idle circle"
                d: "When the Island is near the left or right edge, shrink the idle clock after this delay"
                key: "sideidle"
                opts: [["Off", 0], ["1 s", 1000], ["3 s", 3000], ["5 s", 5000], ["10 s", 10000]]
            }
            Opt { t: "Open on hover"; d: "Off means click or scroll down to open"; key: "hover" }
            Pick { t: "Open delay"; d: "Wait this long before hovering opens DeskHalo"; key: "delay"; opts: [["Instant", 0], ["0.1 s", 100], ["0.2 s", 200], ["0.5 s", 500], ["1 s", 1000]]; visible: cfg.hover }
            Opt { t: "Auto-close"; d: "Collapse when the pointer leaves. Off keeps it open until you scroll up on the tab row or press the shortcut"; key: "leave" }
            Pick { t: "Close delay"; d: "Wait this long before it closes after you leave"; key: "close"; opts: [["Instant", 0], ["0.5 s", 500], ["1 s", 1000], ["2 s", 2000], ["3 s", 3000], ["5 s", 5000]]; visible: cfg.leave }
            Row1 {
                t: "Custom close delay"
                d: "Exact seconds before DeskHalo closes"
                visible: cfg.leave
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Btn { n: "minus"; s: 26; i: 12; bg: Ui.hov; onTap: cfg.close = Math.max(0, cfg.close - 250) }
                    T { width: 52; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: (cfg.close / 1000).toFixed(2) + " s"; font.weight: Font.DemiBold }
                    Btn { n: "plus"; s: 26; i: 12; bg: Ui.hov; onTap: cfg.close = Math.min(15000, cfg.close + 250) }
                }
            }
            Opt { t: "Show when idle"; d: "Off tucks it away until something happens or you touch the edge"; key: "idle" }
            Opt { t: "Hide in fullscreen"; d: "Stay out of games, video and presentations"; key: "hidefs" }
            Tag { text: Ui.cap(Ui.tr("WHEN IT COVERS TABS")) }
            Pick { t: "Over browser tabs"; d: "Step aside when DeskHalo covers tabs or title bars"; key: "dodge"; opts: [["Off", 0], ["Slim line", 1], ["Corner", 2], ["Reserve space", 3], ["See-through", 4]] }
            Row1 {
                t: "See-through hold time"
                d: "Keep the pointer still over DeskHalo for this long to bring it back"
                visible: cfg.dodge === 4
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Btn { n: "minus"; s: 26; i: 12; bg: Ui.hov; onTap: cfg.ghostdelay = Math.max(0, cfg.ghostdelay - 100) }
                    T { width: 52; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: (cfg.ghostdelay / 1000).toFixed(1) + " s"; font.weight: Font.DemiBold }
                    Btn { n: "plus"; s: 26; i: 12; bg: Ui.hov; onTap: cfg.ghostdelay = Math.min(5000, cfg.ghostdelay + 100) }
                }
            }
            Row1 {
                t: ["DeskHalo stays as it is", "Shrinks to a thin line", "Slides to a corner", "Windows keep the top strip free", "Fades away as you reach for a tab"][cfg.dodge] || ""
                d: ["It can cover the middle tabs of full-size windows", "In the apps below it becomes a line at the very top edge. Touch the edge or press Ctrl + Alt + Space to bring it back. Alerts still pop out", "In the apps below, DeskHalo moves to a corner of the title bar, away from the tabs", "Full-size windows start just below DeskHalo in every app, so nothing is covered. Apps lose about 40 px of height", "In the apps below it turns nearly invisible and lets clicks through when your pointer moves onto it. Hold still on it to bring it back"][cfg.dodge] || ""
                room: 40
            }
            Pick { t: "Corner"; d: "Where DeskHalo moves when it steps aside"; key: "dodgeside"; visible: cfg.dodge === 2; opts: [["Left", 0], ["Right", 1]] }
            Opt { t: "Every app"; d: "Use it whenever any full-size window sits under DeskHalo, not only the apps below"; key: "dodgeall"; visible: [1, 2, 4].indexOf(cfg.dodge) >= 0 }
            Item {
                id: dg
                objectName: "dodgepick"
                readonly property bool grp: true
                readonly property bool first: { parent; visible; return r.edge(dg, -1) }
                readonly property bool last: { parent; visible; return r.edge(dg, 1) }
                readonly property var sel: { var v = String(cfg.dodgeapps || "").replace(/;/g, ",").split(","), o = []; for (var i = 0; i < v.length; i++) { var x = v[i].trim().toLowerCase(); if (!x) continue; if (x.indexOf(".exe") < 0) x += ".exe"; if (o.indexOf(x) < 0) o.push(x) } return o }
                property bool open: false
                property var all: []
                property string q: ""
                readonly property var shown: { var o = [], k = q.toLowerCase(); for (var i = 0; i < all.length; i++) { var a = all[i]; if (!k || a.n.toLowerCase().indexOf(k) >= 0 || a.x.indexOf(k) >= 0) o.push(a) } return o }
                function has(x) { return sel.indexOf(x) >= 0 }
                function hue(x) { var h = 7; for (var i = 0; i < x.length; i++) h = (h * 31 + x.charCodeAt(i)) % 360; return Qt.hsla(h / 360, .55, .5, 1) }
                function put(v) { cfg.dodgeapps = v.join(", ") }
                function flip(x) { var v = sel.slice(), i = v.indexOf(x); if (i >= 0) v.splice(i, 1); else v.push(x); put(v) }
                function load() { all = apps.picks() }
                visible: [1, 2, 4].indexOf(cfg.dodge) >= 0 && !cfg.dodgeall
                width: r.width
                height: dc.height + 28
                clip: true
                Connections { target: apps; enabled: dg.open; function onRevChanged() { dg.load() } }
                Rectangle {
                    anchors.fill: parent
                    color: "#161618"
                    topLeftRadius: dg.first ? 16 : 0
                    topRightRadius: dg.first ? 16 : 0
                    bottomLeftRadius: dg.last ? 16 : 0
                    bottomRightRadius: dg.last ? 16 : 0
                }
                Rectangle { x: 18; width: parent.width - 18; height: 1; color: Qt.rgba(1, 1, 1, .055); visible: !dg.first }
                Column {
                    id: dc
                    x: 18
                    y: 13
                    width: parent.width - 30
                    spacing: 12
                    Item {
                        width: parent.width
                        height: 36
                        T { text: Ui.tr("Apps"); font.pixelSize: 13; font.weight: Font.DemiBold }
                        T { y: 19; text: dg.sel.length ? dg.sel.length + (dg.sel.length === 1 ? Ui.tr(" app") : Ui.tr(" apps")) + Ui.tr(" · DeskHalo steps aside only in these") : Ui.tr("Pick the apps where DeskHalo should step aside"); color: Ui.dim; font.pixelSize: 11 }
                        Chip { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; t: dg.open ? Ui.tr("Done") : Ui.tr("+  Add apps"); bg: dg.open ? Ui.hov : "#26262a"; c: dg.open ? Ui.fg : Ui.blue; onTap: { if (!dg.open) { dg.q = ""; dg.load() } dg.open = !dg.open } }
                    }
                    Flow {
                        width: parent.width
                        spacing: 8
                        visible: dg.sel.length > 0
                        Repeater {
                            model: dg.sel
                            Rectangle {
                                id: ch
                                required property string modelData
                                readonly property var m: (apps.rev, apps.meta(modelData))
                                visible: ch.m.ok !== false
                                width: visible ? cr.width + 14 : 0
                                height: 34
                                radius: 10
                                color: chh.hovered ? "#303035" : "#26262a"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, .05)
                                HoverHandler { id: chh }
                                Row {
                                    id: cr
                                    x: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Item {
                                        width: 20
                                        height: 20
                                        anchors.verticalCenter: parent.verticalCenter
                                        Image { asynchronous: true; id: chi; anchors.fill: parent; source: ch.m.i; sourceSize.width: 64; sourceSize.height: 64; smooth: true; mipmap: true; visible: status === Image.Ready }
                                        Rectangle { anchors.fill: parent; radius: 6; visible: chi.status !== Image.Ready; color: dg.hue(ch.modelData); T { anchors.centerIn: parent; text: ch.m.n.charAt(0).toUpperCase(); font.pixelSize: 11; font.weight: Font.Bold; color: "#ffffff" } }
                                    }
                                    T { anchors.verticalCenter: parent.verticalCenter; text: ch.m.n; font.pixelSize: 12; font.weight: Font.Medium }
                                    Rectangle {
                                        width: 18
                                        height: 18
                                        radius: 9; scale: xm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: xm.containsMouse ? Qt.rgba(1, .3, .3, .25) : Qt.rgba(1, 1, 1, .07); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        T { anchors.centerIn: parent; text: "×"; font.pixelSize: 13; color: xm.containsMouse ? "#ff6b6b" : Ui.dim ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                                        MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dg.flip(ch.modelData) }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: dg.open
                        width: parent.width
                        height: 380
                        radius: 12
                        color: "#0d0d0f"
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, .06)
                        Rectangle {
                            x: 10
                            y: 10
                            width: parent.width - 20
                            height: 34
                            radius: 10
                            color: sq.activeFocus ? "#0d0d0f" : "#1e1e21"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            border.width: sq.activeFocus ? 1 : 0
                            border.color: Qt.rgba(.37, .55, 1, .7)
                            T { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; font.pixelSize: 15; color: Ui.dim }
                            TextInput {
                                id: sq
                                x: 32
                                width: parent.width - 44
                                anchors.verticalCenter: parent.verticalCenter
                                color: Ui.fg
                                font.pixelSize: 12
                                clip: true
                                selectByMouse: true
                                onTextChanged: dg.q = text
                                onActiveFocusChanged: if (activeFocus) root.kb = true
                                T { anchors.verticalCenter: parent.verticalCenter; visible: !sq.text; text: Ui.tr("Search apps on this PC"); color: Ui.dim; font.pixelSize: 12 }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; sq.forceActiveFocus(); e.accepted = false } }
                        }
                        ListView {
                            id: pl
                            x: 6
                            y: 52
                            width: parent.width - 12
                            height: parent.height - 100
                            clip: true
                            model: dg.shown
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Item {
                              id: pw
                              required property var modelData
                              required property int index
                              readonly property bool head: index === 0 || dg.shown[index - 1].run !== modelData.run
                              width: pl.width
                              height: 44 + (head ? 26 : 0)
                              T { visible: pw.head; x: 10; y: 8; text: pw.modelData.run ? Ui.cap(Ui.tr("OPEN NOW")) : Ui.cap(Ui.tr("INSTALLED")); color: Qt.rgba(1, 1, 1, .4); font.pixelSize: 11; font.weight: Font.Bold;  }
                              Rectangle {
                                id: pr2
                                readonly property var modelData: pw.modelData
                                readonly property bool on: dg.has(modelData.x)
                                y: pw.head ? 26 : 0
                                width: pl.width
                                height: 44
                                radius: 10; scale: pm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                color: pm.containsMouse ? "#1e1e21" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Item {
                                    x: 10
                                    width: 28
                                    height: 28
                                    anchors.verticalCenter: parent.verticalCenter
                                    Image { id: pri; anchors.fill: parent; source: pr2.modelData.i; sourceSize.width: 64; sourceSize.height: 64; smooth: true; mipmap: true; asynchronous: true; visible: status === Image.Ready }
                                    Rectangle { anchors.fill: parent; radius: 8; visible: pri.status !== Image.Ready; color: dg.hue(pr2.modelData.x); T { anchors.centerIn: parent; text: pr2.modelData.n.charAt(0).toUpperCase(); font.pixelSize: 13; font.weight: Font.Bold; color: "#ffffff" } }
                                }
                                T { x: 48; y: 6; width: parent.width - 100; text: pr2.modelData.n; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight }
                                T { x: 48; y: 24; width: parent.width - 100; text: pr2.modelData.x; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideRight }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: pr2.on ? Ui.blue : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    border.width: pr2.on ? 0 : 1.5
                                    border.color: Qt.rgba(1, 1, 1, .25)
                                    T { anchors.centerIn: parent; visible: pr2.on; text: "✓"; font.pixelSize: 12; font.weight: Font.Bold; color: "#ffffff" }
                                }
                                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dg.flip(pr2.modelData.x) }
                              }
                            }
                            T { anchors.centerIn: parent; visible: !dg.shown.length; text: dg.all.length ? Ui.tr("No apps match") : Ui.tr("Looking for apps…"); color: Ui.dim; font.pixelSize: 12 }
                        }
                        Rectangle { x: 0; y: parent.height - 46; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .06) }
                        Row {
                            x: 10
                            y: parent.height - 38
                            spacing: 8
                            Chip { t: "Browse for an .exe…"; bg: "#26262a"; onTap: { var v = dg.sel.slice(), n = apps.browseexe(); for (var i = 0; i < n.length; i++) if (v.indexOf(n[i]) < 0) v.push(n[i]); dg.put(v) } }
                            Chip { visible: dg.sel.length > 0; t: "Clear all"; bg: "#26262a"; c: Ui.dim; onTap: cfg.dodgeapps = "" }
                        }
                    }
                }
            }
            Tag { text: Ui.cap(Ui.tr("SYSTEM")) }
            Row1 {
                t: "Keyboard shortcuts"
                d: "Manage the global shortcuts for DeskHalo."
                cw: 120
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Open"; onTap: root.sec = "shortcuts" }
            }
            Opt { t: "Tray icon"; d: "Keep the icon beside the Windows clock"; key: "tray" }
            Opt { visible: newyear.season; t: "New Year"; d: "Counts down the last minute of the year, then wishes you a happy new one"; key: "newyear" }
            Opt { t: "Launch greeting"; d: "The Island drops open with a hello when DeskHalo starts, then tucks away"; key: "intro" }
            Opt { t: "Start with Windows"; d: "Launch quietly when you sign in"; key: "boot" }
            Opt { objectName: "linksOpt"; t: "Links from scripts"; d: "Let scripts, bots and builds show alerts with deskhalo:// links or DeskHalo --peek \"text\". Web pages can use these links too once you allow them in your browser, and their pop-ups are marked Link"; key: "links" }
            Repeater {
                model: cfg.links ? [
                    ["Show an alert", "deskhalo://peek?title=Build%20done&text=All%20tests%20passed&icon=check&color=30d158"],
                    ["Open a page", "deskhalo://open/weather"],
                    ["Start a timer", "deskhalo://timer?min=10"],
                    ["Open Settings", "deskhalo://settings/alerts"]
                ] : []
                Row1 {
                    required property var modelData
                    t: modelData[0]
                    d: modelData[1]
                    cw: 74
                    Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Copy"; onTap: hub.copytext(parent.modelData[1]) }
                }
            }
            Pick { t: "Display"; d: "Which monitor DeskHalo lives on"; key: "screen"; opts: [["Follow pointer", -1]].concat(Array.from({ length: hub.screens }, (_, i) => ["" + (i + 1), i])) }
            Row1 {
                t: "DeskHalo"
                d: mon.own
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Chip { t: "Hide"; bg: Ui.hov; height: 26; onTap: { root.shut(); root.off = true } }
                    Chip { t: "Quit"; bg: "#3a1210"; c: Ui.red; height: 26; onTap: hub.act("quit") }
                }
            }
            Tag { text: Ui.cap(Ui.tr("FOCUS TIMER")) }
            Item {
                id: fk
                objectName: "focuspick"
                readonly property bool grp: true
                readonly property bool first: { parent; visible; return r.edge(fk, -1) }
                readonly property bool last: { parent; visible; return r.edge(fk, 1) }
                readonly property var sel: { var v = String(cfg.focusblock || "").replace(/;/g, ",").split(","), o = []; for (var i = 0; i < v.length; i++) { var x = v[i].trim().toLowerCase(); if (!x) continue; if (x.indexOf(".exe") < 0) x += ".exe"; if (o.indexOf(x) < 0) o.push(x) } return o }
                property bool open: false
                property var all: []
                property string q: ""
                readonly property var shown: { var o = [], k = q.toLowerCase(); for (var i = 0; i < all.length; i++) { var a = all[i]; if (!k || a.n.toLowerCase().indexOf(k) >= 0 || a.x.indexOf(k) >= 0) o.push(a) } return o }
                function has(x) { return sel.indexOf(x) >= 0 }
                function hue(x) { var h = 7; for (var i = 0; i < x.length; i++) h = (h * 31 + x.charCodeAt(i)) % 360; return Qt.hsla(h / 360, .55, .5, 1) }
                function put(v) { cfg.focusblock = v.join(", ") }
                function flip(x) { var v = sel.slice(), i = v.indexOf(x); if (i >= 0) v.splice(i, 1); else v.push(x); put(v) }
                function load() { all = apps.picks() }
                                width: r.width
                height: fkc.height + 28
                clip: true
                Connections { target: apps; enabled: fk.open; function onRevChanged() { fk.load() } }
                Rectangle {
                    anchors.fill: parent
                    color: "#161618"
                    topLeftRadius: fk.first ? 16 : 0
                    topRightRadius: fk.first ? 16 : 0
                    bottomLeftRadius: fk.last ? 16 : 0
                    bottomRightRadius: fk.last ? 16 : 0
                }
                Rectangle { x: 18; width: parent.width - 18; height: 1; color: Qt.rgba(1, 1, 1, .055); visible: !fk.first }
                Column {
                    id: fkc
                    x: 18
                    y: 13
                    width: parent.width - 30
                    spacing: 12
                    Item {
                        width: parent.width
                        height: 36
                        T { text: Ui.tr("Close these apps while focusing"); font.pixelSize: 13; font.weight: Font.DemiBold }
                        T { y: 19; text: fk.sel.length ? fk.sel.length + (fk.sel.length === 1 ? Ui.tr(" app") : Ui.tr(" apps")) + Ui.tr(" · closed when a focus session starts") : Ui.tr("Pick apps to close while you focus"); color: Ui.dim; font.pixelSize: 11 }
                        Chip { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; t: fk.open ? Ui.tr("Done") : Ui.tr("+  Add apps"); bg: fk.open ? Ui.hov : "#26262a"; c: fk.open ? Ui.fg : Ui.blue; onTap: { if (!fk.open) { fk.q = ""; fk.load() } fk.open = !fk.open } }
                    }
                    Flow {
                        width: parent.width
                        spacing: 8
                        visible: fk.sel.length > 0
                        Repeater {
                            model: fk.sel
                            Rectangle {
                                id: fkch
                                required property string modelData
                                readonly property var m: (apps.rev, apps.meta(modelData))
                                visible: fkch.m.ok !== false
                                width: visible ? fkr.width + 14 : 0
                                height: 34
                                radius: 10
                                color: fkh.hovered ? "#303035" : "#26262a"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, .05)
                                HoverHandler { id: fkh }
                                Row {
                                    id: fkr
                                    x: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Item {
                                        width: 20
                                        height: 20
                                        anchors.verticalCenter: parent.verticalCenter
                                        Image { asynchronous: true; id: fki; anchors.fill: parent; source: fkch.m.i; sourceSize.width: 64; sourceSize.height: 64; smooth: true; mipmap: true; visible: status === Image.Ready }
                                        Rectangle { anchors.fill: parent; radius: 6; visible: fki.status !== Image.Ready; color: fk.hue(fkch.modelData); T { anchors.centerIn: parent; text: fkch.m.n.charAt(0).toUpperCase(); font.pixelSize: 11; font.weight: Font.Bold; color: "#ffffff" } }
                                    }
                                    T { anchors.verticalCenter: parent.verticalCenter; text: fkch.m.n; font.pixelSize: 12; font.weight: Font.Medium }
                                    Rectangle {
                                        width: 18
                                        height: 18
                                        radius: 9; scale: fkx.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: fkx.containsMouse ? Qt.rgba(1, .3, .3, .25) : Qt.rgba(1, 1, 1, .07); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        T { anchors.centerIn: parent; text: "×"; font.pixelSize: 13; color: fkx.containsMouse ? "#ff6b6b" : Ui.dim ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                                        MouseArea { id: fkx; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fk.flip(fkch.modelData) }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: fk.open
                        width: parent.width
                        height: 380
                        radius: 12
                        color: "#0d0d0f"
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, .06)
                        Rectangle {
                            x: 10
                            y: 10
                            width: parent.width - 20
                            height: 34
                            radius: 10
                            color: fksq.activeFocus ? "#0d0d0f" : "#1e1e21"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            border.width: fksq.activeFocus ? 1 : 0
                            border.color: Qt.rgba(.37, .55, 1, .7)
                            T { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; font.pixelSize: 15; color: Ui.dim }
                            TextInput {
                                id: fksq
                                x: 32
                                width: parent.width - 44
                                anchors.verticalCenter: parent.verticalCenter
                                color: Ui.fg
                                font.pixelSize: 12
                                clip: true
                                selectByMouse: true
                                onTextChanged: fk.q = text
                                onActiveFocusChanged: if (activeFocus) root.kb = true
                                T { anchors.verticalCenter: parent.verticalCenter; visible: !fksq.text; text: Ui.tr("Search apps on this PC"); color: Ui.dim; font.pixelSize: 12 }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; fksq.forceActiveFocus(); e.accepted = false } }
                        }
                        ListView {
                            id: fkl
                            x: 6
                            y: 52
                            width: parent.width - 12
                            height: parent.height - 100
                            clip: true
                            model: fk.shown
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Item {
                              id: fkw
                              required property var modelData
                              required property int index
                              readonly property bool head: index === 0 || fk.shown[index - 1].run !== modelData.run
                              width: fkl.width
                              height: 44 + (head ? 26 : 0)
                              T { visible: fkw.head; x: 10; y: 8; text: fkw.modelData.run ? Ui.cap(Ui.tr("OPEN NOW")) : Ui.cap(Ui.tr("INSTALLED")); color: Qt.rgba(1, 1, 1, .4); font.pixelSize: 11; font.weight: Font.Bold;  }
                              Rectangle {
                                id: fkp
                                readonly property var modelData: fkw.modelData
                                readonly property bool on: fk.has(modelData.x)
                                y: fkw.head ? 26 : 0
                                width: fkl.width
                                height: 44
                                radius: 10; scale: fkm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                color: fkm.containsMouse ? "#1e1e21" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Item {
                                    x: 10
                                    width: 28
                                    height: 28
                                    anchors.verticalCenter: parent.verticalCenter
                                    Image { id: fkpi; anchors.fill: parent; source: fkp.modelData.i; sourceSize.width: 64; sourceSize.height: 64; smooth: true; mipmap: true; asynchronous: true; visible: status === Image.Ready }
                                    Rectangle { anchors.fill: parent; radius: 8; visible: fkpi.status !== Image.Ready; color: fk.hue(fkp.modelData.x); T { anchors.centerIn: parent; text: fkp.modelData.n.charAt(0).toUpperCase(); font.pixelSize: 13; font.weight: Font.Bold; color: "#ffffff" } }
                                }
                                T { x: 48; y: 6; width: parent.width - 100; text: fkp.modelData.n; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight }
                                T { x: 48; y: 24; width: parent.width - 100; text: fkp.modelData.x; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideRight }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: fkp.on ? Ui.blue : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    border.width: fkp.on ? 0 : 1.5
                                    border.color: Qt.rgba(1, 1, 1, .25)
                                    T { anchors.centerIn: parent; visible: fkp.on; text: "✓"; font.pixelSize: 12; font.weight: Font.Bold; color: "#ffffff" }
                                }
                                MouseArea { id: fkm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fk.flip(fkp.modelData.x) }
                              }
                            }
                            T { anchors.centerIn: parent; visible: !fk.shown.length; text: fk.all.length ? Ui.tr("No apps match") : Ui.tr("Looking for apps…"); color: Ui.dim; font.pixelSize: 12 }
                        }
                        Rectangle { x: 0; y: parent.height - 46; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .06) }
                        Row {
                            x: 10
                            y: parent.height - 38
                            spacing: 8
                            Chip { t: "Browse for an .exe…"; bg: "#26262a"; onTap: { var v = fk.sel.slice(), n = apps.browseexe(); for (var i = 0; i < n.length; i++) if (v.indexOf(n[i]) < 0) v.push(n[i]); fk.put(v) } }
                            Chip { visible: fk.sel.length > 0; t: "Clear all"; bg: "#26262a"; c: Ui.dim; onTap: cfg.focusblock = "" }
                        }
                    }
                }
            }
            Tag { text: Ui.cap(Ui.tr("AUTHENTICATOR")) }
            Row1 {
                room: 90
                t: "Ask with Windows Hello"
                d: "Face, finger or PIN before the codes show. Turning it off asks one more time"
                Tog { objectName: "codeGuard"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; v: cfg.codeshello; onFlip: (v) => otp.guard(v) }
            }
            Pick { t: "Lock the codes after"; d: "They also lock half a minute after the page closes"; key: "codesmin"; opts: [["1 min", 1], ["2 min", 2], ["5 min", 5], ["15 min", 15]] }
            Opt { t: "Cover the digits"; d: "Codes show only under the pointer"; key: "codeshide" }
        } }

        Late { n: "look"; Sec {
            id: g2
            n: "look"
            IslandThemeGallery { width: r.width }
            Tag { text: Ui.cap(Ui.tr("PLACEMENT")) }
            Row1 {
                id: pz
                readonly property string m: {
                    if (!cfg.anyw) return cfg.bottom ? "bot" : "top"
                    if (cfg.fy >= .14 && cfg.fy <= .86) {
                        if (cfg.fx <= .08) return "left"
                        if (cfg.fx >= .92) return "right"
                    }
                    return "any"
                }
                function choose(position) {
                    if (position === "any") {
                        hub.act("move")
                    } else if (position === "left" || position === "right") {
                        cfg.fx = position === "left" ? 0.0 : 1.0
                        cfg.fy = 0.5
                        cfg.anyw = true
                    } else {
                        cfg.bottom = position === "bot"
                        cfg.anyw = false
                    }
                }
                t: "Position"
                d: "Choose a screen edge or drag to place the Island."
                cw: positionControls.width
                Row {
                    id: positionControls
                    x: pz.wrap ? 14 : pz.width - width - 12
                    y: pz.wrap ? pz.height - height - 12 : (pz.height - height) / 2
                    spacing: 8
                    Chip { id: movePosition; visible: cfg.anyw; height: 32; pad: 26; t: "Move"; bg: "#26262a"; c: Ui.blue; onTap: hub.act("move") }
                    Rectangle {
                        id: positionPicker
                        width: Math.min(310, pz.width - 36 - (movePosition.visible ? movePosition.width + 8 : 0))
                        height: 32
                        radius: 10
                        color: "#26262a"
                        Rectangle {
                            readonly property var it: { var c = pzr.children; for (var i = 0; i < c.length; i++) if (c[i].modelData && c[i].modelData[0] === pz.m) return c[i]; return null }
                            x: it ? it.x + 3 : 3
                            y: 3
                            width: it ? it.width : 0
                            height: 26
                            radius: 8
                            color: "#3a3a40"
                        }
                        Row {
                            id: pzr
                            x: 3
                            y: 3
                            Repeater {
                                model: [["top", "Top"], ["bot", "Bottom"], ["left", "Left"], ["right", "Right"], ["any", "Anywhere"]]
                                Item {
                                    required property var modelData
                                    width: (positionPicker.width - 6) / 5
                                    height: 26
                                    T { id: pzt; anchors.centerIn: parent; text: Ui.tr(parent.modelData[1]); font.pixelSize: 12; font.weight: pz.m === parent.modelData[0] ? Font.DemiBold : Font.Normal; color: pz.m === parent.modelData[0] ? Ui.fg : Ui.dim }
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: modelData[1]
                                    Accessible.checked: pz.m === modelData[0]
                                    Accessible.onPressAction: pz.choose(modelData[0])
                                    activeFocusOnTab: true
                                    Keys.onSpacePressed: pz.choose(modelData[0])
                                    Keys.onReturnPressed: pz.choose(modelData[0])
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pz.choose(parent.modelData[0])
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Tag { text: Ui.cap(Ui.tr("SHAPE & MATERIAL")) }
            Pick { t: "Size"; d: "Scale of the island and every page"; key: "scale"; opts: [["S", .88], ["M", 1], ["L", 1.14], ["XL", 1.28]] }
            Looks { t: "Shape"; d: "A floating pill, or a notch that grows out of the screen edge"; key: "dock"; kind: "shape"; cols: 2; opts: [["Pill", 0, "Floats just below the edge, like a phone's island"], ["Notch", 1, "Attached to the screen edge, like a laptop notch"]] }
            Looks { visible: cfg.dock; t: "Notch style"; d: "How the notch meets the edge of your screen"; key: "nstyle"; kind: "notch"; opts: [["Classic", 0, "Rounded corners, flush with the edge"], ["Flared", 1, "Melts into the edge with smooth curves"], ["Wide flare", 4, "Long, gentle curves like a pro laptop"], ["Sharp", 2, "Tight corners, compact and crisp"], ["Round", 3, "Fully rounded, soft bottom"], ["Lip", 5, "A fine light edge along the bottom"]] }
            Looks { visible: !cfg.dock; t: "Pill style"; d: "The outline and depth of the floating pill"; key: "pstyle"; kind: "pill"; opts: [["Classic", 0, "The plain black capsule"], ["Outline", 1, "A thin ring that takes the album colour"], ["Floating", 2, "Sits lower with a deep shadow"], ["Squircle", 3, "A rounded rectangle, not a capsule"], ["Halo", 4, "A soft glow in the song's colour"], ["Sheen", 5, "Polished top light and a fine edge"]] }
            Opt { t: "Outline"; d: "A hairline edge so it reads on dark windows"; key: "line" }
            Pick { t: "Visualizer and glow rate"; d: Ui.tr("Max draws every picture your screen can show. Right now that is ") + Math.round(hub.hz) + " Hz. " + Ui.tr("Lower saves power"); key: "fps"; opts: [["Max", 0], ["60 fps", 3], ["30 fps", 1], ["Frozen", 2]] }
            Opt { t: "Low power on battery"; d: "Freeze the visualizer and glow automatically when unplugged"; key: "ecob" }
            Opt { t: "Liquid animations"; d: "Springy open, close and hover motion"; key: "anim" }
            Tag { text: Ui.cap(Ui.tr("SOUNDS")) }
            Opt { t: "UI sounds"; d: "Soft sounds when the island opens, closes and shows an alert. Quiet while you game"; key: "uisnd" }
            Pick { t: "Volume"; d: "How loud the UI sounds are"; key: "uisv"; visible: cfg.uisnd; opts: [["Soft", .3], ["Normal", .5], ["Loud", .8]] }
            Tag { text: Ui.cap(Ui.tr("BACKUP & SHARE")) }
            Row1 {
                id: bk
                property string msg: ""
                room: 250
                t: "Backup"
                d: bk.msg || Ui.tr("Save every setting and desktop widget to a file, then restore it on any PC")
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Chip { height: 34; pad: 26; t: "Back up…"; bg: "#26262a"; onTap: { var f = hub.backup(); if (f) bk.msg = Ui.tr("Saved to ") + f } }
                    Chip { height: 34; pad: 26; t: "Restore…"; bg: "#26262a"; c: Ui.blue; onTap: { var n = hub.restore(); if (n >= 0) bk.msg = Ui.tr("Restored ") + n + Ui.tr(" settings"); else if (n === -1) bk.msg = Ui.tr("That file is not a DeskHalo backup") } }
                }
            }
            Row1 {
                id: sh
                property string msg: ""
                room: 200
                t: "Share your look"
                d: sh.msg || Ui.tr("Copy a code with your theme, notch, glow and widgets. Friends paste it below")
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 34; pad: 26; t: "Copy look code"; bg: "#26262a"; c: Ui.blue; onTap: { hub.sharecode(); sh.msg = Ui.tr("Copied. Paste it to a friend") } }
            }
            Field {
                id: lc
                property string msg: ""
                t: "Use a look code"
                d: lc.msg || Ui.tr("Paste a code that starts with DH1- and press Apply")
                hint: "DH1-…"
                save: "Apply"
                saved: "Applied"
                onDone: (v) => { if (!v.trim()) return; var n = hub.usecode(v); lc.msg = n >= 0 ? "Look applied ✓" : "That code doesn't look right"; lc.good = n >= 0; if (n >= 0) text = "" }
            }
            Row1 {
                t: "Defaults"
                d: "Put every setting back the way it came"
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; t: "Restore"; bg: Ui.hov; height: 26; onTap: hub.reset() }
            }
        } }

        Late { n: "voice"; Sec {
            id: voices
            n: "voice"
            Tag { text: Ui.cap(Ui.tr("VOICE TYPING")) }
            Row1 {
                t: "Speak instead of typing"
                d: asker.keyok ? Ui.tr("Press the shortcut in any app, speak, press it again. You can also hold it while you speak. The recording goes to Google Gemini with your key and is deleted right after.") : Ui.tr("Without a Gemini key this opens Windows voice typing, in the language of your keyboard. With a free key from Ask & Translate it knows the languages below.")
                cw: vk.implicitWidth + 30
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: vk.implicitWidth + 24; height: 32; radius: 10; color: "#26262a"; T { id: vk; anchors.centerIn: parent; text: { cfg.kdict; return hub.shortcutLabel("kdict") } font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone } }
            }
            LangRow { objectName: "voiceFrom"; property bool grp: true; width: r.width; key: "dfrom"; t: "You speak"; d: cfg.dfrom === "auto" ? Ui.tr("DeskHalo finds out by itself. Choose one if it gets yours wrong") : Ui.tr("Only this language is expected, so names and rare words come out better"); first: [{ c: "auto", n: "Any language", x: "" }] }
            LangRow { objectName: "voiceTo"; property bool grp: true; width: r.width; key: "dmode"; t: "It types"; d: cfg.dmode === "auto" ? Ui.tr("The language you speak, in its own script") : cfg.dmode === "roman" ? Ui.tr("Hindi and Urdu in Latin letters, the way you type in chats: kal milte hain") : Ui.tr("Speak any language, get this one"); first: [{ c: "auto", n: "As spoken", x: "" }, { c: "roman", n: "Hinglish", x: "kal milte hain" }]; skip: ["hinglish"] }
            Opt { t: "Tidy up what I say"; d: "Leaves out ums and repeated words and adds punctuation"; key: "dtidy" }
            Tag { text: Ui.cap(Ui.tr("TEXT SHORTCUTS")) }
            Opt { objectName: "snipOpt"; t: "Text shortcuts"; d: "Type a short form such as ;addr in any app and the full text takes its place. DeskHalo compares the last few keys in memory only, saves nothing and skips password boxes"; key: "snipon" }
            Row1 {
                t: "Your shortcuts"
                d: snips.items.length ? Ui.tr("Click one to change it") : Ui.tr("Nothing here yet. Add your address, email or a reply you send often")
                cw: 100
                Chip { objectName: "snipAdd"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Add"; sel: true; c: "#f2f2f4"; onTap: sl.item.edit("", "") }
            }
            Item { width: 1; height: 8 }
            Loader { id: sl; width: r.width; active: voices.visible; height: item ? item.implicitHeight : 0; sourceComponent: Component { Snippets { width: r.width } } }
        } }

        Late { n: "shortcuts"; Sec {
            id: shortcuts
            n: "shortcuts"
            Loader {
                width: r.width
                active: root.opened
                height: item ? item.implicitHeight : 0
                sourceComponent: Column {
                    spacing: 0
                    width: r.width

                    Opt { t: "Global shortcuts"; d: "Use DeskHalo shortcuts from anywhere in Windows"; key: "hotkey" }
                    Opt { t: "Move windows with the keyboard"; d: "Ctrl + Win + Alt with an arrow key puts the window in front on a part of the screen"; key: "snapkeys" }
                    Pick { t: "Space around moved windows"; key: "snapgap"; opts: [["None", 0], ["Small", 8], ["Large", 16]] }

                    Repeater {
                        model: [
                            ["kopen", "Open DeskHalo", "Go straight to the Island home page", "home"],
                            ["khide", "Hide or show", "Toggle the Island's visibility", "moon"],
                            ["kcolour", "Pick a colour", "Copy the colour under the pointer", "pen"],
                            ["kshot", "Screenshot", "Capture a region of the screen", "shot"],
                            ["kgame", "Gaming mode", "Switch to the small in-game pill", "game"],
                            ["kamb", "Ambient light", "Open full-screen lyrics and edge lighting", "spark"],
                            ["ktext", "Copy text from screen", "Select a region to extract its text", "clip"],
                            ["kask", "Ask", "Open Ask with the copied text", "ask"],
                            ["kvoice", "Voice note", "Start or stop recording a voice note", "mic"],
                            ["kdict", "Voice typing", "Tap to start and stop, or hold while you speak", "mic"],
                            ["kprompt", "Teleprompter", "Start your script, then pause and carry on", "prompt"],
                            ["kfind", "Search", "Find apps, files, emoji and more", "find"],
                            ["ktell", "Tell DeskHalo", "Say or type several things and they are done one after another", "wand"],
                            ["kcircle", "Circle and ask", "Draw around anything on the screen to find out what it is", "region"],
                            ["ksong", "Name this song", "Finds the title of the song that is playing", "song"],
                            ["kfloat", "Mini player", "Show or hide the floating player", "pip"],
                            ["kwins", "Windows", "See every open window. Press again for the next one", "wins"],
                            ["klock", "Music lock", "Cover and lyrics on the whole screen, until you lock the PC", "lock"],
                            ["ksnapl", "Window to the left", "Press again for a third, then two thirds", "left"],
                            ["ksnapr", "Window to the right", "Press again for a third, then two thirds", "right"],
                            ["ksnapu", "Window full size", "Press again for the top half, then the middle", "up"],
                            ["ksnapd", "Window back", "Puts it back where it was", "down"]
                        ]
                        ShortcutSetting {
                            required property var modelData
                            shortcutKey: modelData[0]
                            label: modelData[1]
                            description: modelData[2]
                            shortcutIcon: modelData[3]
                        }
                    }
                }
            }
        } }

        Late { n: "idleLayout"; Sec {
            id: idleLayout
            n: "idleLayout"
            property bool editingPriority: false
            readonly property var priority: IdleBarLayout.activityOrder(cfg.idlepriority)
            function moveActivity(index, step) {
                cfg.idlepriority = JSON.stringify(IslandLayout.move(priority, index, step))
                cfg.idlecustom = true
            }
            function toggleActivity(key, show) {
                let blocked = IdleBarLayout.list(cfg.idleblocked).filter(id => id !== key)
                if (!show) blocked.push(key)
                cfg.idleblocked = JSON.stringify(blocked)
                cfg.idlecustom = true
            }
            Loader {
                id: idleEditor
                width: r.width
                active: root.opened
                height: item ? item.implicitHeight : 0
                sourceComponent: IdleBarEditor {}
            }
            Tag { text: Ui.cap(Ui.tr("IDLE BAR STYLE")) }
            Opt { t: "Use custom idle bar"; d: "Switch between this layout and the classic rotating idle bar."; key: "idlecustom" }
            Pick { t: "Bar width"; d: "Width when the Island shows your custom idle layout."; key: "idlewidth"; opts: [["Compact", 252], ["Balanced", 330], ["Wide", 420]] }
            Opt { t: "Slot icons"; d: "Show a small icon next to each reading."; key: "idleicons" }
            Opt { t: "Color readings"; d: "Use each slot item's accent color for its text."; key: "idlecolor" }
            Pick { t: "Rotate info every"; d: "Applies to slots set to Rotate info."; key: "idlerotate"; opts: [["3 s", 3000], ["6 s", 6000], ["10 s", 10000], ["15 s", 15000]] }
            Row1 {
                t: "Reset idle layout"
                d: "Restore the default slot choices, timing, and classic idle bar."
                cw: 100
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Reset"; onTap: if (idleEditor.item) idleEditor.item.recover() }
            }
            Opt { t: "Second bubble"; d: "When two things are going on, the second one gets its own small bubble. Click it to swap"; key: "twin" }
            Tag { text: Ui.cap(Ui.tr("IDLE EYES")) }
            Opt { t: "Eyes that follow the pointer"; d: "Your character looks toward the cursor in the idle Island"; key: "eyes" }
            Row1 {
                t: "Character in your layout"
                d: "Pick a character below. To see it in the bar preview, place eyes in the selected slot."
                cw: 150
                Chip {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    t: "Use in selected slot"
                    onTap: if (idleEditor.item) idleEditor.item.assign("eyes")
                }
            }
            Item { width: 1; height: 9 }
            Grid {
                id: eyeGallery
                width: r.width
                columns: width >= 690 ? 5 : width >= 540 ? 4 : 3
                spacing: 9
                Repeater {
                    model: root.opened ? EyeCharacters.choices : []
                    Rectangle {
                        id: eyeTile
                        required property var modelData
                        objectName: "eyePreset_" + modelData.id
                        readonly property bool chosen: EyeCharacters.get(cfg.eyestyle).id === modelData.id
                        width: (eyeGallery.width - (eyeGallery.columns - 1) * eyeGallery.spacing) / eyeGallery.columns
                        height: 83
                        radius: 12; scale: mouse.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: mouse.containsMouse || chosen ? "#1e1e21" : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        border.width: chosen ? 2 : 1
                        border.color: chosen || activeFocus ? modelData.accent : "#303035"
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.label
                        Accessible.checked: chosen
                        Accessible.onPressAction: cfg.eyestyle = modelData.id
                        activeFocusOnTab: true
                        Keys.onSpacePressed: cfg.eyestyle = modelData.id
                        Keys.onReturnPressed: cfg.eyestyle = modelData.id

                        Rectangle {
                            x: 6; y: 6
                            width: parent.width - 12
                            height: 47
                            radius: 8
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#161618" }
                                GradientStop { position: 1; color: Qt.tint("#161618", Qt.alpha(eyeTile.modelData.accent, .23)) }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(84, parent.width - 8)
                                height: 31
                                radius: height / 2
                                color: "#0d0d0f"
                                border.color: Qt.alpha(eyeTile.modelData.accent, .35)
                                CharacterEyes {
                                    anchors.centerIn: parent
                                    character: eyeTile.modelData.id
                                    direction: mouse.containsMouse ? Qt.point(.65, -.4) : Qt.point(0, 0)
                                    animateGaze: cfg.anim
                                }
                            }
                        }
                        T {
                            x: 9; y: 59
                            width: parent.width - 29
                            text: Ui.tr(eyeTile.modelData.label)
                            font.pixelSize: 11
                            font.weight: eyeTile.chosen ? Font.Bold : Font.DemiBold
                        }
                        Ico { anchors.right: parent.right; anchors.rightMargin: 8; y: 60; n: "check"; s: 13; c: eyeTile.modelData.accent; visible: eyeTile.chosen }
                        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfg.eyestyle = eyeTile.modelData.id }
                    }
                }
            }
            Item { width: 1; height: 9 }
            Tag { text: Ui.cap(Ui.tr("WHEN ACTIVITIES TAKE OVER")) }
            Row1 {
                t: "Activity priority"
                d: "When multiple activities are active, the first enabled one in the list fills the Island."
                cw: 110
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: idleLayout.editingPriority ? Ui.tr("Done") : Ui.tr("Reorder"); onTap: idleLayout.editingPriority = !idleLayout.editingPriority }
            }
            Repeater {
                model: root.opened ? idleLayout.priority : []
                Row1 {
                    id: activityRow
                    required property string modelData
                    required property int index
                    readonly property bool allowed: !IdleBarLayout.list(cfg.idleblocked).includes(modelData)
                    t: IdleBarLayout.breaks.find(row => row[0] === modelData)[1]
                    cw: idleLayout.editingPriority ? 142 : 70
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Btn { visible: idleLayout.editingPriority; n: "up"; s: 27; dis: activityRow.index === 0; onTap: idleLayout.moveActivity(activityRow.index, -1) }
                        Btn { visible: idleLayout.editingPriority; n: "down"; s: 27; dis: activityRow.index === idleLayout.priority.length - 1; onTap: idleLayout.moveActivity(activityRow.index, 1) }
                        Tog { v: activityRow.allowed; onFlip: value => idleLayout.toggleActivity(activityRow.modelData, value) }
                    }
                }
            }
            Row1 {
                id: appAlerts
                readonly property bool allowed: !IdleBarLayout.list(cfg.idleblocked).includes("appToast")
                t: "App notification pop-ups"
                d: "Show app notifications over the idle layout."
                cw: 70
                Tog { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; v: appAlerts.allowed; onFlip: value => idleLayout.toggleActivity("appToast", value) }
            }
        } }

        Late { n: "homeLayout"; Sec {
            id: homeLayout
            n: "homeLayout"
            HomeLayoutEditor {
                width: r.width
                height: implicitHeight
            }
        } }

        Late { n: "tabOrder"; Sec {
            id: tabOrder
            n: "tabOrder"
            readonly property var ordered: IslandLayout.visibleTabs(cfg, meet.linked)

            function moveTab(index, step) {
                cfg.widgetorder = JSON.stringify(IslandLayout.reorderVisibleTabs(cfg.widgetorder, ordered, index, step))
            }

            Row1 {
                t: "Home"
                d: "Home stays first. The tabs below follow it from left to right."
                cw: 114
                Chip {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    t: "Reset order"
                    onTap: cfg.widgetorder = ""
                }
            }

            Opt { t: "All pages button"; d: "Keep a few tabs in the bar and open the rest from a grid. Off shows every tab with arrows"; key: "tabgrid" }

            Tag { text: Ui.cap(Ui.tr("TAB ORDER")) }
            Row1 {
                visible: cfg.tabgrid
                t: "Where each page sits"
                d: "Bar keeps it in the tab bar, Grid keeps it in All pages, Both shows it in both"
                cw: 100
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Reset"; onTap: cfg.tabspots = "" }
            }
            Row1 {
                visible: !tabOrder.ordered.length
                t: "No other tabs enabled"
                d: "Enable tabs in Widgets to add them to the Island."
            }
            Repeater {
                model: root.opened ? tabOrder.ordered : []
                Row1 {
                    id: tabRow
                    required property string modelData
                    required property int index
                    t: IslandLayout.title(modelData)
                    cw: cfg.tabgrid ? 290 : 90
                    Rectangle {
                        id: seat
                        readonly property string at: IslandLayout.spot(cfg.tabspots, tabRow.modelData)
                        visible: cfg.tabgrid
                        anchors.right: parent.right
                        anchors.rightMargin: 94
                        anchors.verticalCenter: parent.verticalCenter
                        width: 180
                        height: 30
                        radius: 10
                        color: "#0d0d0f"
                        Rectangle {
                            x: 3 + Math.max(0, ["bar", "grid", "both"].indexOf(seat.at)) * 58
                            y: 3
                            width: 58
                            height: 24
                            radius: 8
                            color: "#303035"
                            Behavior on x { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                        Row {
                            x: 3
                            y: 3
                            Repeater {
                                model: [["bar", "Bar"], ["grid", "Grid"], ["both", "Both"]]
                                Item {
                                    id: seatb
                                    required property var modelData
                                    width: 58
                                    height: 24
                                    T { anchors.centerIn: parent; width: 54; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8; text: Ui.tr(seatb.modelData[1]); font.pixelSize: 11; font.weight: Font.DemiBold; color: seat.at === seatb.modelData[0] ? Ui.fg : Ui.dim }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.RadioButton; Accessible.name: Ui.tr(seatb.modelData[1]); onClicked: cfg.tabspots = IslandLayout.place(cfg.tabspots, tabRow.modelData, seatb.modelData[0]) }
                                }
                            }
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Btn {
                            n: "up"; s: 32; bg: Ui.hov
                            dis: tabRow.index === 0
                            Accessible.role: Accessible.Button
                            Accessible.name: Ui.tr("Move ") + tabRow.t + Ui.tr(" left")
                            Accessible.onPressAction: if (!dis) tap()
                            onTap: tabOrder.moveTab(tabRow.index, -1)
                        }
                        Btn {
                            n: "down"; s: 32; bg: Ui.hov
                            dis: tabRow.index === tabOrder.ordered.length - 1
                            Accessible.role: Accessible.Button
                            Accessible.name: Ui.tr("Move ") + tabRow.t + Ui.tr(" right")
                            Accessible.onPressAction: if (!dis) tap()
                            onTap: tabOrder.moveTab(tabRow.index, 1)
                        }
                    }
                }
            }
        } }

        Late { n: "widgets"; Sec {
            id: g3
            n: "widgets"
            Row1 {
                t: "Tab order"
                d: "Arrange the enabled widget tabs across the Island."
                cw: 114
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Reorder"; onTap: root.sec = "tabOrder" }
            }
            Opt { t: "Now playing"; d: "Music and video from your Windows media apps"; key: "np" }
            Pick { t: "Keep paused media for"; d: "How long paused music stays in the island"; key: "linger"; opts: [["30 s", 30], ["2 min", 120], ["10 min", 600]] }
            Opt { t: "Audio visualizer"; d: "Animated bars while something plays"; key: "viz" }
            Row1 {
                id: lyw
                t: "Fullscreen lyrics"
                d: "Look of the full-screen lyrics. Press S there to try the next one"
                height: 66 + lyf.height + 12
                Flow {
                    id: lyf
                    x: 14; y: 62
                    width: parent.width - 28
                    spacing: 6
                    Repeater {
                        model: ["Flow", "Wall", "Constellation", "Punch", "Messages", "Studio", "Depth", "Lens", "Code", "Branches", "Web", "Lock screen", "Karaoke", "Typewriter", "Vinyl", "Neon", "Cinema", "Credits", "Full art"]
                        Chip { required property string modelData; required property int index; height: 28; pad: 22; t: modelData; bg: "#26262a"; c: "#f2f2f4"; sel: cfg.amb === index; onTap: cfg.amb = index }
                    }
                }
            }
            Row1 {
                room: 190
                t: "Music lock"
                d: "The cover, the clock and the lyrics fill the screen. A key press or the mouse leaving it locks Windows. Ctrl + Alt + L opens it"
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Try it"; bg: "#26262a"; onTap: hub.act("musiclock") }
            }
            Pick { t: "Open the music lock by itself"; d: "When music plays and nobody touches the PC"; key: "lockidle"; opts: [["Off", 0], ["2 min", 2], ["5 min", 5], ["10 min", 10]] }
            Opt { t: "Song on the Windows lock screen"; d: lockpic.state === "no" ? Ui.tr("Windows did not accept the picture. Your work or school may have locked this setting") : Ui.tr("The lock screen picture becomes the song that plays, and your own picture comes back after. Spotlight or a slideshow turns into a still picture"); key: "lockart" }
            Opt { t: "Mini player"; d: "A small player that floats over every window. Drag it anywhere, scroll on it for volume"; key: "floaton" }
            Pick { visible: cfg.floaton; t: "Mini player shape"; d: "The card also shows lyrics and the next songs"; key: "floatsty"; opts: [["Bar", 0], ["Cover", 1], ["Card", 2]] }
            Opt { objectName: "wallyOpt"; t: "Lyrics on the wallpaper"; d: "While a song plays, its lyrics move behind your desktop icons in the colours of the cover. Your wallpaper comes back when the music stops"; key: "wally"; visible: cfg.lyrics }
            Pick { visible: cfg.lyrics && cfg.wally; t: "Wallpaper lyrics look"; key: "wallsty"; opts: [["Flow", 0], ["Poster", 1], ["Drift", 2], ["One line", 3]] }
            Pick { visible: cfg.lyrics && cfg.wally; t: "Lyrics size"; key: "wallsize"; opts: [["Small", .8], ["Medium", 1], ["Large", 1.25]] }
            Pick { visible: cfg.lyrics && cfg.wally; t: "Darken the wallpaper"; d: "Darker makes the words easier to read"; key: "walldim"; opts: [["Off", 0], ["Soft", .2], ["Normal", .35], ["Strong", .55]] }
            Opt { visible: cfg.lyrics && cfg.wally; t: "Blur the wallpaper"; key: "wallblur" }
            Row1 {
                room: 190
                visible: cfg.lyrics
                t: "Lyric video"
                d: "Turns a few lines of the song that plays into a vertical video for stories and reels"
                Chip { objectName: "reelOpen"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Make one"; bg: "#26262a"; onTap: hub.act("reel") }
            }
            Slide { t: "Lyrics timing"; d: "Shift lyrics earlier or later if they drift"; key: "lyoff"; digits: 1; lo: -2; hi: 2; unit: " s"; visible: cfg.lyrics }
            Opt { t: "Sharp cover art"; d: "Sends title and artist to Apple and Deezer for a large cover in fullscreen"; key: "hdart" }
            Opt { t: "Fullscreen edge light"; d: "A glow around the screen that moves with the music"; key: "ambrim" }
            Pick { t: "Edge light strength"; d: "How bright the screen edge glows"; key: "ambpow"; visible: cfg.ambrim; opts: [["Soft", .6], ["Normal", 1], ["Strong", 1.5]] }
            Item { width: 1; height: 14; visible: spot.state === "off" || spot.msg !== "" }
            Rectangle {
                visible: spot.state === "off" || spot.msg !== ""
                width: r.width
                height: sm.height + 44
                radius: 12
                color: Ui.card
                border.width: 1
                border.color: spot.state === "off" ? Qt.rgba(1, .62, .04, .45) : Qt.rgba(1, 1, 1, .06)
                Ico { x: 14; y: 12; n: spot.state === "off" ? "note" : "check"; s: 15; c: spot.state === "off" ? Ui.orange : Ui.green }
                T { x: 38; y: 10; text: spot.state === "off" ? Ui.tr("Spotify media controls are off") : "Spotify"; font.weight: Font.DemiBold }
                T {
                    id: sm
                    x: 14
                    y: 32
                    width: parent.width - 28
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    color: Ui.dim
                    font.pixelSize: 11
                    text: spot.msg !== "" ? spot.msg : Ui.tr("Spotify is not sharing what is playing, so DeskHalo cannot see its tracks. In Spotify, open Settings › Display and turn on \"Show desktop overlay when using media keys\". Or let DeskHalo do it: Spotify closes, the setting is switched on, and Spotify reopens.")
                }
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; y: 6; height: 26; visible: spot.state === "off"; bg: Ui.hov; c: Ui.green; t: spot.busy ? Ui.tr("Working…") : Ui.tr("Enable & Apply"); onTap: spot.fix() }
            }
            Opt { t: "Lyrics"; d: "Sends title, artist and length to lrclib.net for synced lines"; key: "lyrics" }
            Opt { t: "Lyrics in Hinglish"; d: "Punjabi, Hindi and Haryanvi lines in English letters"; key: "lroman"; visible: cfg.lyrics }
            Pick { objectName: "pillPick"; t: "Pill shows"; d: cfg.lyrics ? Ui.tr("Lyrics fall back to the song title when a track has none") : Ui.tr("What the music pill shows while a song plays"); key: "pilltxt"; opts: [["Lyrics", 0], ["Song title", 1], ["Cover only", 2]] }
            Opt { t: "Rolling info in the idle pill"; d: "Date, day and more slide through next to the clock"; key: "tick" }
            Opt { t: "CPU and memory in the roll"; d: "Usage rotates through the idle pill"; key: "stats" }
            Opt { t: "Network Speed in Idle Pill"; d: "Live download and upload next to the clock"; key: "netpill" }
            Opt { t: "Sound and display"; d: "Volume, brightness, output and microphone switcher"; key: "wctl" }
            Opt { t: "GitHub"; d: "Contribution streaks, repositories, pull requests and workflow runs"; key: "wgithub" }
            Opt { t: "Search"; d: "One box for apps, files, notes, clipboard, settings and emoji. Ctrl + Alt + K opens it"; key: "wfind" }
            Opt { t: "Find files too"; d: "Reads file names in Desktop, Documents, Downloads, Pictures, Videos and Music while Search is open. Nothing leaves this PC"; key: "ffiles" }
            Opt { t: "App launcher"; d: "Search and pin Start menu apps"; key: "wapps" }
            Opt { t: "Reminders"; d: "Timed nudges that pop up in the island"; key: "wrem" }
            Opt { t: "Timers"; d: "Pomodoro, timer, stopwatch, reminders and water"; key: "wtimer" }
            Opt { t: "Water and breaks"; d: "Glasses, breaks for your eyes and back, and your own reminders"; key: "wwater" }
            Opt { t: "Screen time"; d: "Today's apps at a glance"; key: "wtime" }
            Opt { t: "Ask, Translate and Copy text"; d: "Gemini answers, translation and text from screen"; key: "wask" }
            Opt { t: "AI Agents"; d: "Watch Claude Code, Codex and other agents work"; key: "wagents" }
            Opt { t: "Todo list"; d: "Quick tasks with due times"; key: "wtodo" }
            Opt { t: "Pet"; d: "A cat, dog, panda or hamster that lives in its own tab and on your desktop"; key: "wpet" }
            Opt { visible: cfg.wpet; t: "Pet sounds"; d: "Its voice, eating and purring"; key: "petsnd" }
            Slide { visible: cfg.wpet && cfg.petsnd; t: "Pet volume"; key: "petvol"; lo: .1; hi: 1 }
            Pick { visible: cfg.wpet; t: "On the desktop"; d: cfg.petfloor ? Ui.tr("It drops down and walks along the bottom of the screen") : Ui.tr("It stays and walks at the height where you put it down"); key: "petfloor"; opts: [["Anywhere", false], ["On the floor", true]] }
            Pick { visible: cfg.wpet; t: "Size on the desktop"; key: "petsize"; opts: [["Small", 0.7], ["Normal", 1.0], ["Big", 1.4]] }
            Opt { t: "Screenshots"; d: "Recent captures and the editor"; key: "wshot" }
            Opt { t: "Live"; d: "Scores, markets, countdowns and nearby share"; key: "wlive" }
            Opt { t: "Image converter"; d: "Resize and convert images to JPG, PNG, WEBP, PDF or ICO on this PC"; key: "wconv" }
            Opt { t: "Phone link"; d: "Control DeskHalo and send files from your phone"; key: "wphone" }
            Opt { t: "Speed test"; d: "Measures against Cloudflare only when you press Start"; key: "wspeed" }
            Opt { t: "Clipboard"; d: "Recent text clips in memory, only pins are saved"; key: "wclip" }
            Opt { t: "File shelf"; d: "Drop files to keep them handy"; key: "wshelf" }
            Opt { t: "Notes"; d: "Quick notes that save as you type"; key: "wnotes" }
            Opt { t: "Teleprompter"; d: "Your scripts scroll right under the webcam, at a set speed or with your voice. Hidden from screen sharing"; key: "wprompt" }
            Opt { t: "System stats"; d: "CPU, GPU, memory and network"; key: "wstats" }
            Opt { t: "Calendar"; d: "Today's events and meetings"; key: "wcal" }
            Opt { t: "Windows"; d: "Live pictures of your open windows, to switch between them or put them side by side"; key: "wwins" }
            Opt { t: "Song finder"; d: "Names the song playing on this PC or in the room. Ctrl + Alt + N starts it. Up to 24 seconds of sound go to Gemini, and to AudioTag or AudD if you add their key. Nothing is kept"; key: "wsong" }
            Pick { visible: cfg.wsong; t: "Listen to"; d: "Automatic takes the sound of this PC, and the microphone when the PC is silent"; key: "hearsrc"; opts: [["Automatic", 0], ["This PC", 1], ["Microphone", 2]] }
            Field { objectName: "tagField"; visible: cfg.wsong; t: "AudioTag key"; d: "For exact matches. It compares the sound itself, so it also knows remixes in its library and music without words. Free for 3 hours of sound a month"; hint: tune.exact && tune.tagged() ? Ui.tr("Saved, paste to replace") : Ui.tr("Paste the key"); secret: true; onDone: (v) => { tune.settag(v); text = "" } }
            Row1 {
                visible: cfg.wsong
                t: "Get a free AudioTag key"
                d: "Make an account there, open API keys and copy the key. For personal use"
                room: 160
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; bg: "#26262a"; t: "Open AudioTag"; onTap: Qt.openUrlExternally("https://user.audiotag.info/") }
            }
            Field { visible: cfg.wsong; t: "AudD token"; d: "Another service for exact matches. 300 songs are free to try, then it is paid"; hint: tune.ready && tune.token() ? Ui.tr("Saved, paste to replace") : Ui.tr("Paste your token"); secret: true; onDone: (v) => { tune.settoken(v); text = "" } }
            Opt { t: "Authenticator"; d: "Two-step codes (2FA) for your accounts, encrypted by Windows on this PC"; key: "wcodes" }
            Opt { t: "Birthdays"; d: "On the Calendar page, with a wish ready to send"; key: "wbday" }
            Opt { t: "Prayer times"; d: "Worked out on this PC from the city set in Weather. Shown on the Calendar page and in the idle pill"; key: "wpray" }
            Opt { visible: cfg.wpray; t: "Tell me at prayer time"; d: "A pop-up when the time comes"; key: "praysay" }
            Row1 {
                visible: cfg.wpray
                t: "Calculation"
                d: pray.city ? Ui.tr("Times for ") + pray.city + ". " + Ui.tr("They can differ from your mosque by a few minutes") : Ui.tr("Set your city in Settings, Connect, Weather")
                height: 66 + prf.height + 12
                Flow {
                    id: prf
                    x: 14; y: 62
                    width: parent.width - 28
                    spacing: 6
                    Repeater {
                        model: [["Auto", ""], ["Karachi", "Karachi"], ["Muslim World League", "MWL"], ["Umm al-Qura", "Makkah"], ["Egypt", "Egypt"], ["ISNA", "ISNA"], ["Turkey", "Turkey"], ["Dubai", "Dubai"], ["Kuwait", "Kuwait"], ["Singapore", "Singapore"], ["France", "France"], ["Tehran", "Tehran"], ["Jafari", "Jafari"]]
                        Chip { required property var modelData; height: 28; pad: 22; t: modelData[0]; bg: "#26262a"; c: "#f2f2f4"; sel: cfg.praym === modelData[1]; onTap: cfg.praym = modelData[1] }
                    }
                }
            }
            Pick { visible: cfg.wpray; t: "Asr"; d: "Hanafi is later in the afternoon"; key: "prayh"; opts: [["Standard", false], ["Hanafi", true]] }
            Opt { t: "Public holidays"; d: "Mark holidays on the Calendar and show the next one"; key: "hol"; visible: cfg.wcal }
            Field {
                objectName: "holField"
                visible: cfg.wcal && cfg.hol
                t: "Holiday country"
                d: (cfg.holcc ? "" : Ui.tr("Auto: ") + hub.holcheck("") + ". ") + Ui.tr("Two-letter code like IN, US, GB, AE. Leave empty to follow Windows")
                hint: hub.holcheck("") || "IN"
                Component.onCompleted: text = cfg.holcc
                onDone: (v) => { const c = v.trim() ? hub.holcheck(v) : ""; if (!v.trim() || c) { cfg.holcc = c; text = c } else { good = false; text = cfg.holcc } }
            }
            Opt { t: "Notifications"; d: "Every Windows notification in one feed"; key: "wfeed" }
            Opt { t: "24-hour clock"; d: "Off shows 12-hour time with AM and PM"; key: "h24" }
        } }

        Late { n: "desk"; Sec {
            id: g18
            n: "desk"
            Opt { t: "Show desktop widgets"; d: "Turn every widget on your desktop on or off at once"; key: "dwon" }
            Opt { t: "Keep them above windows"; d: "Off keeps widgets on the desktop, behind your open windows"; key: "dtop" }
            Row1 { t: "Move, resize and restyle"; d: "Hover a widget on your desktop to drag it, change its size or style, or remove it. Drag anywhere on a widget to move it." }
            Tag { text: Ui.cap(Ui.tr("ADD A WIDGET")) }
            Item {
                id: dkg
                property string kind: "clock"
                property int col: 0
                readonly property bool every: kind === "all"
                // Each look as [widget, number, name]. "All" goes through every widget.
                readonly property var looks: (every ? DkList.kinds : [[kind]]).reduce((o, k) => o.concat(DkList.looks(k[0]).map((n, i) => [k[0], i, n])), [])
                // Cards are added at the end, so the ones already there stay as they are.
                ListModel { id: dkm }
                function more(fresh) { if (fresh) dkm.clear(); for (let i = 0; i < 30 && dkm.count < looks.length; i++) dkm.append({ q: 0 }) }
                onLooksChanged: more(true)
                Component.onCompleted: more(true)
                readonly property bool dyed: every || !DkList.plain.includes(kind)
                width: r.width
                height: dkcol.height
                Column {
                    id: dkcol
                    width: parent.width
                    spacing: 12
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: [["all", "All", "apps"]].concat(DkList.kinds)
                            Rectangle {
                                id: dkk
                                required property var modelData
                                readonly property bool on: dkg.kind === modelData[0]
                                objectName: "dk_" + modelData[0]
                                width: dkkr.implicitWidth + 24
                                height: 32
                                radius: 16
                                color: on ? "#f2f2f4" : dkkm.containsMouse ? "#26262a" : "#161618"
                                Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Row {
                                    id: dkkr
                                    anchors.centerIn: parent
                                    spacing: 7
                                    Ico { n: dkk.modelData[2]; s: 14; w: 1.9; c: dkk.on ? "#0d0d0f" : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                                    T { text: Ui.tr(dkk.modelData[1]); font.pixelSize: 12; font.weight: Font.DemiBold; color: dkk.on ? "#0d0d0f" : Ui.fg; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone }
                                }
                                MouseArea { id: dkkm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dkg.kind = dkk.modelData[0] }
                            }
                        }
                    }
                    Row {
                        visible: dkg.dyed
                        spacing: 8
                        T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Colour"); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                        Repeater {
                            model: DkList.tints
                            Rectangle {
                                id: dkt
                                required property int index
                                required property string modelData
                                width: 24
                                height: 24
                                radius: 12
                                color: "transparent"
                                border.width: dkg.col === index ? 2 : 0
                                border.color: Ui.fg
                                Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: dkt.modelData || (cfg.theme >= 6 ? IslandThemes.get(cfg.theme)[3] : "#ff7a59"); T { anchors.centerIn: parent; visible: dkt.index === 0; text: "A"; font.pixelSize: 10; font.weight: Font.Bold; color: "#0d0d0f"; elide: Text.ElideNone } }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dkg.col = dkt.index }
                            }
                        }
                    }
                    Grid {
                        id: dkgrid
                        columns: r.width < 600 ? 2 : 3
                        spacing: 10
                        readonly property real cw: (r.width - (columns - 1) * 10) / columns
                        Repeater {
                            model: g18.visible ? dkm : null
                            Rectangle {
                                id: dkc
                                required property int index
                                readonly property var lk: dkg.looks[index] || ["clock", 0, ""]
                                readonly property int n: desk.list.filter(x => x.k === lk[0] && (x.sty || 0) === lk[1]).length
                                objectName: "dkc" + index
                                width: dkgrid.cw
                                height: 168
                                radius: 16
                                color: "#161618"
                                scale: dkm.pressed ? .98 : 1
                                Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                // A stand-in for the wallpaper, so looks without a card can be judged too.
                                Rectangle {
                                    id: wall
                                    x: 6; y: 6
                                    width: parent.width - 12
                                    height: 122
                                    radius: 12
                                    clip: true
                                    gradient: Gradient { GradientStop { position: 0; color: "#35466b" } GradientStop { position: 1; color: "#6b4a63" } }
                                    Loader {
                                        id: pv
                                        anchors.centerIn: parent
                                        asynchronous: true
                                        scale: item ? Math.min(.9, (wall.width - 8) / Math.max(1, item.width), (wall.height + 2) / Math.max(1, item.height)) : 1
                                        opacity: status === Loader.Ready ? 1 : 0
                                        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 220 } }
                                        sourceComponent: Component { Desk { prev: true; d: ({ k: dkc.lk[0], sty: dkc.lk[1], col: dkg.col, id: "", sc: 1, op: 1 }) } }
                                    }
                                }
                                T { x: 14; y: 139; width: parent.width - 90; text: (dkg.every ? Ui.tr(DkList.name(dkc.lk[0])) + " · " : "") + Ui.tr(dkc.lk[2]); font.pixelSize: 12; font.weight: Font.DemiBold }
                                T { anchors.right: parent.right; anchors.rightMargin: 14; y: 140; text: dkc.n ? Ui.tr("Added") : Ui.tr("Add"); font.pixelSize: 12; font.weight: Font.DemiBold; color: dkc.n ? Ui.green : dkm.containsMouse ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                                Rectangle { anchors.fill: parent; radius: 16; color: "transparent"; border.width: 1; border.color: dkm.containsMouse ? Qt.rgba(1, 1, 1, .28) : "transparent"; Behavior on border.color { ColorAnimation { duration: 140 } } }
                                MouseArea { id: dkm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: desk.add(dkc.lk[0], dkc.lk[1], dkg.col) }
                            }
                        }
                    }
                    // A few at a time, so the page stays quick.
                    Chip { visible: dkg.looks.length > dkm.count; objectName: "dkMore"; anchors.horizontalCenter: parent.horizontalCenter; height: 34; pad: 36; bg: "#26262a"; t: Ui.tr("Show more") + "  ·  " + (dkg.looks.length - dkm.count); onTap: dkg.more(false) }
                }
            }
            Tag { text: Ui.cap(Ui.tr("PIN AN ISLAND PAGE")) }
            Item {
                width: r.width
                height: dkf.height
                Flow {
                    id: dkf
                    width: r.width
                    spacing: 8
                    Repeater {
                        model: [["wx", "Weather"], ["game", "Stats"], ["ctl", "Controls"], ["time", "Screen Time"], ["cal", "Calendar"], ["feed", "Notifications"], ["live", "Live"], ["notes", "Notes"], ["clip", "Clipboard"], ["timer", "Timers"], ["apps", "Apps"], ["speed", "Speed Test"], ["conv", "Converter"], ["stats", "System"], ["home", "Home"]]
                        Rectangle {
                            id: dkp
                            required property var modelData
                            readonly property bool has: desk.list.some(x => x.k === "p:" + modelData[0])
                            width: dkr.implicitWidth + 26
                            height: 36
                            radius: 18
                            color: has ? Qt.rgba(.19, .82, .35, .14) : dkpm.containsMouse ? "#26262a" : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            border.width: 1
                            border.color: has ? Qt.rgba(.19, .82, .35, .4) : Qt.rgba(1, 1, 1, .06)
                            scale: dkpm.pressed ? .95 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Row {
                                id: dkr
                                anchors.centerIn: parent
                                spacing: 7
                                Ico { n: dkp.has ? "check" : dkp.modelData[0]; s: 13; w: 2; c: dkp.has ? Ui.green : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                                T { text: Ui.tr(dkp.modelData[1]); font.pixelSize: 12; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: dkpm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { var e = desk.list.filter(x => x.k === "p:" + dkp.modelData[0])[0]; if (e) desk.remove(e.id); else desk.add("p:" + dkp.modelData[0]) } }
                        }
                    }
                }
            }
            Tag { text: Ui.cap(Ui.tr("ON YOUR DESKTOP")) }
            Row1 { visible: !desk.list.length; t: "Nothing here yet"; d: "Add a widget or pin a page above and it appears on your desktop" }
            Repeater {
                model: desk.list
                Row1 {
                    id: dkd
                    required property var modelData
                    readonly property bool page: modelData.k.indexOf("p:") === 0
                    readonly property var looks: page ? [""] : DkList.looks(modelData.k)
                    readonly property int look: Math.min(looks.length - 1, modelData.sty || 0)
                    readonly property var pages: ({ wx: "Weather page", game: "Stats page", ctl: "Controls page", time: "Screen Time page", cal: "Calendar page", feed: "Notifications page", live: "Live page", notes: "Notes page", clip: "Clipboard page", timer: "Timers page", apps: "Apps page", speed: "Speed Test page", conv: "Converter page", stats: "System page", home: "Home page" })
                    t: page ? pages[modelData.k.slice(2)] || modelData.k : DkList.name(modelData.k)
                    d: (looks.length > 1 ? Ui.tr(looks[look]) + "  ·  " : "") + Ui.tr("Size ") + Math.round((modelData.sc || 1) * 100) + "%"
                    cw: 300
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Chip { height: 28; visible: dkd.looks.length > 1; t: "Next look"; bg: "#26262a"; onTap: desk.set(dkd.modelData.id, "sty", (dkd.look + 1) % dkd.looks.length) }
                        Chip { height: 28; t: "−"; bg: "#26262a"; onTap: desk.set(dkd.modelData.id, "sc", Math.round(((dkd.modelData.sc || 1) - .1) * 10) / 10) }
                        Chip { height: 28; t: "+"; bg: "#26262a"; onTap: desk.set(dkd.modelData.id, "sc", Math.round(((dkd.modelData.sc || 1) + .1) * 10) / 10) }
                        Chip { height: 28; t: "Remove"; bg: "#26262a"; c: Ui.red; onTap: desk.remove(dkd.modelData.id) }
                    }
                }
            }
        } }

        Late { n: "alerts"; Sec {
            id: g4
            n: "alerts"
            Row1 {
                t: "Test pop-up"
                d: "Close Settings and preview the selected sound and duration on the Island."
                cw: 118
                Chip {
                    objectName: "testIdleNotification"
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    t: "Test pop-up"
                    c: "#fbb2c1"
                    onTap: { root.tryNotification = true; root.shut() }
                }
            }
            Pick { t: "Pop-up duration"; d: "How long standard pop-ups stay on the Island."; key: "tdur"; opts: [["1.5 s", 1500], ["2.4 s", 2400], ["3 s", 3000], ["4 s", 4000], ["5 s", 5000], ["7 s", 7000]] }
            Pick { t: "Notification sound"; d: cfg.uisnd ? Ui.tr("Choose the tone played for Island pop-ups.") : Ui.tr("Enable UI sounds to hear notification tones."); key: "notetone"; opts: [["Classic", 0], ["Soft", 1], ["Bright", 2], ["Silent", 3]] }
            Opt { t: "Birthdays"; d: "A pop-up on the day, with a wish ready"; key: "tbday" }
            Pick { visible: cfg.tbday; t: "Tell me about birthdays at"; key: "bdayat"; opts: [["Midnight", 0], ["7:00", 7], ["9:00", 9], ["12:00", 12]] }
            Pick { visible: cfg.tbday; t: "Remind me before, too"; d: "Time to find a gift"; key: "bdaybefore"; opts: [["No", 0], ["1 day", 1], ["3 days", 3], ["7 days", 7]] }
            Opt { visible: cfg.uisnd; t: "Open and close sounds"; d: "The short sound when the Island opens and closes"; key: "uiopen" }
            Row1 {
                t: "Windows banners"
                d: "Manage Windows banners and notification center behavior in Windows Settings."
                cw: 144
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Windows Settings"; onTap: hub.act("notification-settings") }
            }
            Opt { t: "Welcome back card"; d: "When you come back to the PC, one card sums up what you missed"; key: "taway" }
            Pick { visible: cfg.taway; t: "Count as away after"; d: "Films, calls and games do not count"; key: "awaymin"; opts: [["5 min", 5], ["10 min", 10], ["30 min", 30], ["1 hour", 60]] }
            Pick { objectName: "holdPick"; t: "Hold while you're focused"; d: cfg.fhold === 0 ? Ui.tr("Alerts always show right away") : cfg.fhold === 1 ? Ui.tr("During games and full-screen video, alerts wait and come back as one summary. Calls, timers and reminders still show") : Ui.tr("Also waits while music plays. Calls, timers and reminders still show"); key: "fhold"; opts: [["Off", 0], ["Games and full screen", 1], ["Also while music plays", 2]] }
            Tag { text: Ui.cap(Ui.tr("NOTIFICATION MODULES")) }
            Opt { t: "Task due"; d: "Alert when a task with a time is due"; key: "ttodo" }
            Opt { t: "Water reminders"; d: "A nudge to drink while you are under your daily goal"; key: "twater" }
            Opt { visible: cfg.wpet; t: "Your pet"; d: "When it is very hungry or lonely, at most every three hours and never at night"; key: "tpet" }
            Opt { t: "Breaks ring"; d: "A sound with the reminders for eyes, stretching and your own"; key: "wellsnd" }
            Opt { t: "Discord voice"; d: "Pop up when you join or leave a voice call"; key: "tdisc" }
            Opt { t: "App notifications"; d: "Slide in new Windows notifications"; key: "tnote" }
            Opt { t: "Sign-in codes"; d: "Show OTPs from notifications in big digits with a Copy button. They stay out of the clipboard history"; key: "totp" }
            Opt { visible: cfg.totp; t: "Copy codes for me"; d: "Put the code on the clipboard as soon as it arrives"; key: "otpcopy" }
            Opt { t: "Calls"; d: "Show the app, the time and a mute button while a call is on"; key: "tcall" }
            Opt { t: "Flights"; d: "Take-off, 30 minutes before landing, and landing"; key: "tfly" }
            Opt { t: "Copy confirmations"; d: "Flash a preview when you copy text"; key: "tcopy" }
            Opt { t: "Screenshots"; d: "Show a preview when you press PrtScn or Win + PrtScn"; key: "tshot" }
            Opt { t: "Caps Lock"; d: "Show when Caps Lock turns on or off"; key: "tcaps" }
            Opt { t: "Num Lock"; d: "Show when Num Lock turns on or off"; key: "tnum" }
            Opt { t: "Keyboard language"; d: "Show the new input language when you switch with Win + Space or Alt + Shift"; key: "tlang" }
            Opt { t: "Devices and hardware"; d: "USB, drives, displays, cameras, keyboards and mice"; key: "thw" }
            Opt { t: "Network"; d: "Internet lost and restored"; key: "tnet" }
            Opt { t: "Brightness changes"; d: "Show the level when screen brightness moves"; key: "tbri" }
            Opt { t: "Volume changes"; d: "Show the level when the output volume moves"; key: "tvol" }
            Opt { t: "Track changes"; d: "Peek the title when a new song starts"; key: "ttrack" }
            Opt { t: "Headphones and outputs"; d: "Output switched, headphones or microphones plugged in or removed"; key: "tdev" }
            Opt { t: "Battery and charging"; d: "Charger, unplugged and low battery"; key: "tbat" }
            Opt { t: "Downloads"; d: "Notice when a file lands in your Downloads folder"; key: "tdown" }
            Opt { t: "Timer sound"; d: "Play a sound when a timer finishes"; key: "tsound" }
        } }

        Late { n: "game"; Sec {
            id: g5
            n: "game"
            Row1 {
                t: game.name ? Ui.tr("Active: ") + game.name : Ui.tr("Gaming mode")
                d: "Ctrl + Alt + G switches it by hand. Ctrl + Alt + Space brings DeskHalo back when hidden"
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; height: 26; t: game.manual ? Ui.tr("Turn off") : Ui.tr("Turn on"); c: game.manual ? Ui.orange : Ui.green; bg: Ui.hov; onTap: game.flip() }
            }
            Opt { t: "Detect games automatically"; d: "Fullscreen apps from Steam, Epic, Riot and other game libraries"; key: "gauto" }
            Pick { t: "While a game runs"; d: "What DeskHalo does during full-screen games"; key: "gmode"; opts: [["Hide", 0], ["Mini pill", 1], ["Normal", 2]] }
            Pick { t: "Mini pill position"; d: "Corner for the small in-game pill"; key: "gpos"; opts: [["↖", 0], ["↑", 1], ["↗", 2], ["↙", 3], ["↓", 4], ["↘", 5]]; visible: cfg.gmode === 1 }
            Pick { t: "Collapse after"; d: "Shrink the pill after this long untouched"; key: "gidle"; opts: [["2 s", 2], ["4 s", 4], ["8 s", 8], ["15 s", 15]]; visible: cfg.gmode === 1 }
            Opt { t: "Live stats in the pill"; d: "FPS, CPU, GPU, RAM and ping while a game runs"; key: "ghud" }
            Row1 {
                t: "FPS counter"
                d: mon.perm === 1 ? Ui.tr("Built in. Counts the real frames of DirectX games, nothing is injected") : mon.perm === 2 ? Ui.tr("Allowed. Sign out of Windows and back in once to finish") : Ui.tr("Windows needs a one time permission to read frame events")
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; height: 26; visible: mon.perm === 0; t: "Allow"; c: Ui.green; bg: Ui.hov; onTap: mon.permit() }
            }
            Opt { t: "Performance monitoring"; d: "GPU temperature in the pill and heat warnings"; key: "gperf" }
            Opt { t: "Notifications while gaming"; d: "Master switch. Timers and reminders always show"; key: "gnote" }
            Opt { t: "Headphones and audio devices"; d: "When devices connect or disconnect"; key: "gndev"; visible: cfg.gnote }
            Opt { t: "USB and hardware"; d: "Drives and devices plugged in or removed"; key: "gnusb"; visible: cfg.gnote }
            Opt { t: "Charger and critical battery"; d: "Plugged in, unplugged and very low battery"; key: "gnpow"; visible: cfg.gnote }
            Opt { t: "High temperature warnings"; d: "CPU or GPU running hot"; key: "gntemp"; visible: cfg.gnote }
            Opt { t: "Download completed"; d: "When a browser download finishes"; key: "gndown"; visible: cfg.gnote }
            Opt { t: "Discord and other call apps"; d: "Discord, Teams, WhatsApp, Telegram, Skype"; key: "gnapp"; visible: cfg.gnote }
            Row1 {
                t: "Games"
                d: game.items.length ? Ui.tr("Click the chips to set a profile for each game") : Ui.tr("Detected games appear here, or add an .exe yourself")
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; height: 26; t: "Add .exe"; bg: Ui.hov; onTap: game.browse() }
            }
            Repeater {
                model: game.items
                Row1 {
                    t: modelData.n
                    Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 16; radius: 2; color: Ui.green; visible: modelData.live }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Chip { height: 26; t: modelData.m; bg: Ui.hov; c: modelData.m === "Default" ? Ui.dim : Ui.fg; onTap: game.turn(modelData.k) }
                        Chip { height: 26; t: modelData.p; bg: Ui.hov; c: modelData.p === "Default" ? Ui.dim : Ui.fg; onTap: game.move(modelData.k) }
                        Btn { n: "x"; s: 26; i: 11; c: Ui.dim; onTap: game.rm(modelData.k) }
                    }
                }
            }
        } }

        Late { n: "glow"; Sec {
            id: g6
            n: "glow"
            Pick { t: "Show glow"; d: "When the light around DeskHalo is on"; key: "led"; opts: [["Off", 0], ["With music", 1], ["Always", 2]] }
            Looks { t: "Light style"; d: "Previews follow your shape and colours"; key: "ledm"; kind: "light"; cols: width < 600 ? 2 : 3; opts: [["Comet", 6, "One light travels along the outline"], ["Twin comets", 7, "Two lights meet at the bottom, then return"], ["Breathe", 4, "The whole outline glows softly"], ["Music glow", 8, "Light spills under the island with the beat"], ["Chase", 0, "Bright waves race around the edge"], ["Flow", 1, "Colours slide along the edge"], ["Rainbow", 2, "Every colour, always moving"], ["Cycle", 3, "The whole edge shifts colour together"], ["Steady", 5, "A still, even line"], ["Sparkle", 9, "Tiny stars twinkle along the edge"], ["Heartbeat", 10, "A soft double pulse, like a heart"], ["Scanner", 11, "A bright bar sweeps side to side"], ["Ember", 12, "Flickers warm and alive, like a flame"], ["Neon", 13, "A thick neon tube that buzzes now and then"], ["Duo", 14, "Two colours turn slowly around"]] }
            Opt { t: "Pulse with the music"; d: "Every style brightens on the beat while something plays"; key: "ledbeat" }
            Opt { t: "Light below only"; d: "Keep the glow under the island, like a shelf light"; key: "ledlow" }
            Pick { t: "Colours"; d: "Album takes the colours of the cover art"; key: "ledc"; opts: [["Album", 0], ["Neon", 1], ["Fire", 2], ["Ocean", 3], ["Aurora", 4], ["White", 5], ["Custom", 6]]; visible: cfg.ledm !== 2 }
            Slide { t: "Custom colour 1"; d: "Hue of the first colour"; key: "led1"; lo: 0; hi: .999; digits: 2; tone: Qt.hsva(cfg.led1, .85, 1, 1); visible: cfg.ledc === 6 && cfg.ledm !== 2 }
            Slide { t: "Custom colour 2"; d: "Hue of the second colour"; key: "led2"; lo: 0; hi: .999; digits: 2; tone: Qt.hsva(cfg.led2, .85, 1, 1); visible: cfg.ledc === 6 && cfg.ledm !== 2 }
            Slide { t: "Custom colour 3"; d: "Hue of the third colour"; key: "led3"; lo: 0; hi: .999; digits: 2; tone: Qt.hsva(cfg.led3, .85, 1, 1); visible: cfg.ledc === 6 && cfg.ledm !== 2 }
            Slide { t: "Speed"; d: "How fast the light moves"; key: "leds"; lo: .2; hi: 4; unit: "×"; visible: cfg.ledm !== 5 }
            Pick { t: "Wave segments"; d: "How many bright waves run around the edge"; key: "ledn"; opts: [["1", 1], ["2", 2], ["3", 3], ["4", 4], ["6", 6], ["8", 8]]; visible: cfg.ledm < 2 }
            Slide { t: "Brightness"; d: "Overall strength of the light"; key: "ledb"; lo: .2; hi: 1; digits: 2 }
            Slide { t: "Line thickness"; d: "Width of the edge line"; key: "ledw"; lo: 1; hi: 5; unit: " px" }
            Slide { t: "Glow size"; d: "How far the soft glow spreads"; key: "ledg"; lo: 0; hi: 34; unit: " px"; digits: 0 }
        } }

        Late { n: "link"; Sec {
            id: g7
            n: "link"
            Tag { text: Ui.cap(Ui.tr("GITHUB")) }
            Field {
                t: "GitHub token"
                d: github.connected ? Ui.tr("Token saved on this Windows account. Paste a replacement to update it.")
                                    : "Connect a personal access token to view contributions, private repositories and your inbox."
                hint: github.connected ? Ui.tr("Paste a replacement token") : Ui.tr("Paste a GitHub token")
                secret: true
                onDone: (value) => { if (value.trim()) github.setToken(value); text = "" }
            }
            Row1 {
                t: "GitHub access"
                d: github.connected ? Ui.tr("Disconnect to clear the saved token and account data from the dashboard.")
                                    : "Public repository views work without connecting a token."
                cw: 230
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Chip { t: "Create token"; onTap: github.open("https://github.com/settings/tokens") }
                    Chip { t: "Disconnect"; visible: github.connected; onTap: github.setToken("") }
                }
            }

            Tag { text: Ui.cap(Ui.tr("WEATHER")) }
            Opt { t: "Weather"; d: wx.ok ? wx.city : (wx.msg || Ui.tr("No city yet")); key: "wwx" }
            Field { id: wc; t: "City"; d: "Weather for this place"; hint: "Type a city"; save: "Find"; saved: "Searching"; onDone: (v) => { if (v) wx.find(v) } }
            Row1 {
                t: wx.busy ? Ui.tr("Looking up…") : Ui.tr("Location")
                d: wx.city || Ui.tr("Search a city above, or use where you are")
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Chip { t: "Detect automatically"; height: 26; bg: Ui.hov; onTap: wx.auto() }
                    Chip { t: "Refresh"; height: 26; bg: Ui.hov; c: Ui.dim; onTap: wx.refresh() }
                }
            }
            Pick { t: "Units"; d: "Celsius or Fahrenheit"; key: "wxf"; opts: [["°C", 0], ["°F", 1]] }
            Pick { t: "Update every"; d: "How often the weather refreshes"; key: "wxint"; opts: [["15 min", 15], ["30 min", 30], ["1 hour", 60], ["3 hours", 180]] }
            Opt { t: "Show in the idle pill"; d: "Temperature and condition in the rolling info"; key: "wxpill" }
            Opt { t: "Weather alerts"; d: "Rain soon, heavy rain, storms and extreme temperatures"; key: "twx" }

            Tag { text: Ui.cap(Ui.tr("SPOTIFY")) }
            Row1 {
                room: 150
                t: "Spotify"
                d: upnext.linked ? Ui.tr("Connected. The next songs show in full-screen music and in the mini player") : upnext.msg || Ui.tr("Shows the songs that come next. Needs Spotify Premium and your own free client ID, because Spotify allows only 5 people per app")
                Chip { objectName: "spotGo"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; bg: "#26262a"; t: upnext.linked ? "Disconnect" : upnext.busy ? "Cancel" : "Connect"; c: upnext.linked ? Ui.red : upnext.have ? Ui.green : Ui.dim; onTap: upnext.linked ? upnext.cut() : upnext.signin() }
            }
            Row1 {
                visible: !upnext.linked
                t: "1. Make an app at Spotify"
                d: "Press Create app, tick Web API and save. An app you already have works too"
                Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; bg: "#26262a"; t: "Dashboard"; onTap: Qt.openUrlExternally("https://developer.spotify.com/dashboard") }
            }
            Field { visible: !upnext.linked; t: "2. Client ID"; d: "Copy it from the app's page. The client secret is not needed"; hint: "32 letters and digits"; text: upnext.appid(); onDone: (v) => upnext.creds(v) }
            Row1 {
                visible: !upnext.linked
                t: "3. Allow this address in your Spotify app"
                d: Ui.tr("App settings, Edit, Redirect URIs: paste it, press Add, then Save at the very bottom. It has to be there letter by letter:") + "\n" + upnext.uri
                room: 262
                Rectangle { z: -1; anchors.fill: parent; anchors.margins: 1; radius: 14; color: "transparent"; border.width: upnext.stuck ? 1.5 : 0; border.color: Ui.orange }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Chip { id: spc; property bool did: false; height: 28; bg: "#26262a"; t: did ? "Copied" : "Copy address"; c: did ? Ui.green : Ui.fg; onTap: { clipb.copy(upnext.uri); did = true; spt.restart() } Timer { id: spt; interval: 1600; onTriggered: spc.did = false } }
                    Chip { objectName: "spotDash"; height: 28; bg: upnext.stuck ? Ui.orange : "#26262a"; c: upnext.stuck ? "#000000" : Ui.fg; t: "App settings"; onTap: { clipb.copy(upnext.uri); upnext.dash() } }
                }
            }
            Field { objectName: "spotBack"; visible: !upnext.linked && (upnext.stuck || upnext.uri !== "http://127.0.0.1:8898/callback"); t: "Or use the address your app has"; d: "If another one is already saved there, paste it here and DeskHalo uses that"; hint: "http://127.0.0.1:8898/callback"; text: upnext.uri; onDone: (v) => upnext.setback(v) }
            Field { visible: !upnext.linked && upnext.busy && !/^http:\/\/(127\.0\.0\.1|localhost)[:\/]/.test(upnext.uri); t: "The page Spotify ended on"; d: "Copy its whole address from the browser and paste it here"; hint: "https://…?code=…"; save: "Finish"; onDone: (v) => upnext.paste(v) }
            Tag { text: Ui.cap(Ui.tr("MEETINGS")) }
            Opt { t: "Meeting Quick Join"; d: meet.google ? Ui.tr("Google Calendar connected") : (meet.msg || Ui.tr("Not connected")); key: "wmeet" }
            Field { id: m1; t: "Google client ID"; d: "From your Google Cloud desktop OAuth app"; hint: "Desktop OAuth client ID"; onDone: (v) => meet.creds(v, m2.text); Component.onCompleted: text = meet.appid() }
            Field { id: m2; t: "Google client secret"; d: "Stored encrypted on this PC"; hint: meet.have ? Ui.tr("Saved, type to replace") : Ui.tr("Desktop OAuth client secret"); secret: true; onDone: (v) => { if (v) meet.creds(m1.text, v) } }
            Row1 {
                t: "Google Calendar"
                d: "Read-only access to your events"
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; height: 26; bg: Ui.hov; t: meet.google ? Ui.tr("Disconnect") : meet.busy ? Ui.tr("Waiting…") : Ui.tr("Connect"); c: meet.google ? Ui.red : meet.have ? Ui.green : Ui.dim; onTap: meet.google ? meet.cut() : meet.signin() }
            }
            Pick { t: "Remind me before"; d: "Heads-up before a meeting starts"; key: "mlead"; opts: [["1 min", 1], ["5 min", 5], ["10 min", 10], ["15 min", 15]] }
            Opt { t: "Meeting pop-ups"; d: "Show a Join button when a meeting is about to start"; key: "tmeet" }
            Tag { text: Ui.tr("Calendars by link") }
            Row1 {
                id: ia
                t: "Add a calendar"
                d: meet.adding ? Ui.tr("Reading the calendar…") : meet.addmsg ? Ui.tr(meet.addmsg) : Ui.tr("Paste an .ics or webcal link from Google, Outlook, Apple or your school. No sign-in, read only")
                height: 122
                Rectangle {
                    x: 14; y: 76
                    width: parent.width - 28 - ig.width - 8
                    height: 34
                    radius: 10
                    color: ii.activeFocus ? "#0d0d0f" : "#26262a"
                    TextInput { id: ii; objectName: "icsInput"; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Ui.fg; font.pixelSize: 12; clip: true; selectByMouse: true; selectionColor: Ui.blue; onActiveFocusChanged: if (activeFocus) root.kb = true; onAccepted: ig.tap()
                        T { visible: !ii.text; anchors.verticalCenter: parent.verticalCenter; text: "https://…/basic.ics"; color: Ui.faint; font.pixelSize: 12 } }
                }
                Chip { id: ig; objectName: "icsAdd"; anchors.right: parent.right; anchors.rightMargin: 14; y: 76; height: 34; pad: 34; sel: true; c: "#f2f2f4"; t: meet.adding ? "…" : Ui.tr("Add"); onTap: if (ii.text.trim() && !meet.adding) meet.addics(ii.text) }
                Connections { target: meet; property int had: meet.feeds.length; function onChg() { if (meet.feeds.length > had) ii.text = ""; had = meet.feeds.length } }
            }
            Repeater {
                model: meet.feeds
                Row1 {
                    required property var modelData
                    room: 130
                    t: modelData.n
                    d: modelData.err || modelData.c + Ui.tr(" events around now")
                    Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Remove"; bg: "#26262a"; c: "#ff6961"; onTap: meet.cutics(parent.modelData.u) }
                }
            }
            Tag { text: Ui.tr("Meeting apps") }
            Opt { t: "Google Meet"; d: "Spot Meet links and join in one click"; key: "mgmeet" }
            Opt { t: "Zoom"; d: "Spot Zoom links and join in one click"; key: "mzoom" }
            Opt { t: "Microsoft Teams"; d: "Spot Teams links and join in one click"; key: "mteams" }
        } }
            Late { n: "updates"; Sec {
            id: g8
            n: "updates"
            Row1 {
                room: 210
                t: Ui.tr("DeskHalo ") + upd.cur
                d: upd.chan === "store" ? Ui.tr("Installed from the Microsoft Store") : upd.chan === "winget" ? Ui.tr("Installed with WinGet") : upd.chan === "msix" ? Ui.tr("Installed with App Installer") : upd.chan === "portable" ? Ui.tr("Portable copy") : upd.chan === "dev" ? Ui.tr("Running from source") : Ui.tr("Installed with the DeskHalo installer")
                Chip {
                    id: uc
                    objectName: "checkUpdates"
                    enabled: !["checking", "downloading", "ready", "installing"].includes(upd.state)
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    height: 34
                    width: 180
                    bg: "#26262a"
                    t: upd.state === "checking" ? Ui.tr("Checking…") : upd.state === "uptodate" ? Ui.tr("Up to date  ✓") : upd.state === "available" ? Ui.tr("Update found") : Ui.tr("Check for updates")
                    c: upd.state === "uptodate" ? Ui.green : upd.state === "available" ? Ui.blue : Ui.fg
                    onTap: upd.look()
                }
            }
            Row1 {
                t: upd.state === "available" ? Ui.tr("Update available") : upd.state === "uptodate" ? Ui.tr("Up to date") : upd.state === "downloading" ? Ui.tr("Downloading") : upd.state === "ready" || upd.state === "installing" ? Ui.tr("Installing") : upd.state === "error" ? Ui.tr("Could not update") : Ui.tr("Status")
                d: upd.msg || (Ui.tr("Latest version: ") + (upd.latest || Ui.tr("not checked yet")))
                T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: upd.latest ? Ui.tr("Latest ") + upd.latest : ""; color: upd.state === "available" ? Ui.blue : Ui.dim; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
            Bar { width: r.width; height: 6; visible: upd.state === "downloading"; c: Ui.blue; v: upd.pct }
            Row1 {
                visible: upd.state === "available" && upd.chan !== "dev" && upd.chan !== "msix"
                t: upd.chan === "exe" ? Ui.tr("Install DeskHalo ") + upd.latest : upd.chan === "winget" ? Ui.tr("Update with WinGet") : upd.chan === "store" ? Ui.tr("Update in the Microsoft Store") : Ui.tr("Download DeskHalo ") + upd.latest
                d: upd.chan === "exe" ? Ui.tr("Verified download, then DeskHalo restarts") : upd.chan === "winget" ? upd.cmd : upd.chan === "store" ? Ui.tr("Opens Downloads and updates in the Store") : Ui.tr("Opens the release page on GitHub")
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Chip { height: 26; bg: Ui.hov; c: Ui.green; visible: upd.chan === "winget"; t: "Run"; onTap: upd.wingetRun() }
                    Chip { height: 26; bg: Ui.hov; c: Ui.green; t: upd.chan === "exe" ? Ui.tr("Download and install") : upd.chan === "winget" ? Ui.tr("Copy") : upd.chan === "store" ? Ui.tr("Open Store") : Ui.tr("Download"); onTap: upd.act() }
                }
            }
            Row1 {
                visible: upd.state === "available"
                t: "Not now"
                d: "Hide this update for a day"
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Chip { height: 26; bg: Ui.hov; c: Ui.dim; t: "Release notes"; onTap: upd.notesPage() }
                    Chip { height: 26; bg: Ui.hov; c: Ui.dim; t: "Remind me later"; onTap: upd.later() }
                }
            }
            Tag { text: "WHAT'S NEW"; visible: upd.notes.length > 0 }
            Repeater {
                model: upd.notes
                Row1 { t: "•  " + modelData }
            }
            Opt { t: "Check automatically"; d: Ui.tr("Looks for a new version at start-up and every 8 hours. Last checked: ") + (upd ? upd.seen : ""); key: "upauto"; visible: upd.chan !== "store" && upd.chan !== "msix" }
        } }
        Late { n: "give"; Sec { n: "give"; Give { room: r.width } } }
    }
}
