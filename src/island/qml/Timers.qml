import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    property string mode: ""
    Component.onCompleted: { mode = root.tpane || (live.focus.on ? "pomo" : tmr.mode === "up" ? "watch" : cfg.tlast || "timer"); root.tpane = "" }
    onModeChanged: if (mode) cfg.tlast = mode
    Connections { target: root; function onTpaneChanged() { if (root.tpane) { r.mode = root.tpane; root.tpane = "" } } }
    property int pick: 10
    readonly property var f: live.focus
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    readonly property color pc: f.ph === "focus" || !f.on ? Ui.orange : Ui.green
    readonly property var steps: [["pfocus", "Focus", 5, 90, 5, 25], ["pbreak", "Break", 1, 30, 1, 5], ["plong", "Long", 5, 60, 5, 15], ["pcycles", "Cycles", 1, 8, 1, 4]]

    property real now: Date.now() / 1000
    Timer { interval: 1000; repeat: true; running: true; onTriggered: r.now = Date.now() / 1000 }
    readonly property var cds: live.cds.filter(x => x.t > r.now - 86400)
    readonly property var tints: ["#0a84ff", "#bf5af2", "#30d158", "#ff9f0a", "#ff375f", "#64d2ff"]
    function till(c) { const l = c.t - r.now; return l <= 0 ? "today" : l >= 86400 ? Math.floor(l / 86400) + "d" : l >= 3600 ? Math.floor(l / 3600) + "h" : Math.ceil(l / 60) + "m" }
    function when(s) {
        s = String(s).trim()
        const n = new Date()
        let d = null, m
        const lo = s.toLowerCase()
        if (lo === "tomorrow") { d = new Date(n.getFullYear(), n.getMonth(), n.getDate() + 1, 9) }
        else if ((m = lo.match(/^(?:in\s+)?(\d+)\s*(d|day|days|w|week|weeks|m|month|months)$/))) {
            const k = +m[1], u = m[2][0]
            d = new Date(n.getFullYear(), n.getMonth() + (u === "m" ? k : 0), n.getDate() + (u === "d" ? k : u === "w" ? 7 * k : 0), 9)
        }
        else if ((m = s.match(/^(\d{1,2})[\/\-.](\d{1,2})(?:[\/\-.](\d{2,4}))?(?:\s+(\d{1,2}):(\d{2}))?$/))) {
            const y = m[3] ? (m[3].length === 2 ? 2000 + +m[3] : +m[3]) : n.getFullYear()
            d = new Date(y, +m[2] - 1, +m[1], m[4] ? +m[4] : 0, m[5] ? +m[5] : 0)
            if (!m[3] && d < n) d.setFullYear(y + 1)
        } else if (s) d = new Date(s.replace(" ", "T"))
        return d && !isNaN(d) ? d : null
    }
    function cv(k, d) { const v = cfg[k]; return v === undefined || v === null ? d : v }
    function mm(s) { s = Math.max(0, Math.round(s)); return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") }
    function sw(s) { const cs = Math.floor((s % 1) * 100), t = Math.floor(s); return (t >= 3600 ? Math.floor(t / 3600) + ":" : "") + String(Math.floor(t % 3600 / 60)).padStart(2, "0") + ":" + String(t % 60).padStart(2, "0") + "." + String(cs).padStart(2, "0") }

    component Side: Rectangle {
        id: sd
        property string k
        property string n
        property string t
        property string d
        property bool hot: false
        readonly property bool on: r.mode === k
        width: parent.width
        height: 43
        radius: 12; scale: sm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: on ? "#1e1e21" : sm.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: sd.n; s: 18; w: 1.8; c: sd.on ? Ui.fg : Ui.dim }
        Column {
            x: 42
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 50
            spacing: 2
            T { text: Ui.tr(sd.t); font.pixelSize: 12; font.weight: Font.DemiBold; color: sd.on ? Ui.fg : Ui.dim ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
            Row {
                spacing: 5
                Rectangle { visible: sd.hot; width: 5; height: 5; radius: 2.5; color: Ui.green; anchors.verticalCenter: parent.verticalCenter }
                T { width: Math.min(implicitWidth, sd.width - 50 - (sd.hot ? 10 : 0)); text: Ui.tr(sd.d); font.pixelSize: 11; color: sd.hot ? Ui.dim : Ui.faint; font.features: { "tnum": 1 } }
            }
        }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.mode = sd.k }
    }

    component Step: Rectangle {
        id: st
        property var m
        width: (pane.width - pring.width - 30) / 2
        height: 30
        radius: 10
        color: r.surf
        border.width: 1
        border.color: r.line
        readonly property int v: r.cv(m[0], m[5])
        Btn { x: 2; anchors.verticalCenter: parent.verticalCenter; n: "minus"; s: 26; i: 11; c: Ui.dim; onTap: cfg[st.m[0]] = Math.max(st.m[2], st.v - st.m[4]) }
        T { anchors.centerIn: parent; text: st.m[1] + "  " + st.v + (st.m[0] === "pcycles" ? "" : "m"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim; font.features: { "tnum": 1 } }
        Btn { anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter; n: "plus"; s: 26; i: 11; c: Ui.dim; onTap: cfg[st.m[0]] = Math.min(st.m[3], st.v + st.m[4]) }
    }

    Column {
        id: side
        width: 196
        spacing: 2
        Side { k: "todo"; n: "todo"; t: "Tasks"; hot: (todo.counts.over || 0) > 0; d: { const c = todo.counts; return c.over ? c.over + Ui.tr(" overdue") : c.today ? c.today + Ui.tr(" due today") : c.all ? c.all + Ui.tr(" open") : Ui.tr("All clear") } }
        Side { k: "pomo"; n: "timer"; t: "Pomodoro"; hot: r.f.on && !r.f.paused; d: r.f.on ? r.mm(r.f.left) + "  " + (r.f.ph === "focus" ? Ui.tr("Focus · ") + r.f.cycle + Ui.tr(" of ") + r.f.n : r.f.ph === "long" ? Ui.tr("Long break") : Ui.tr("Break")) : r.cv("pfocus", 25) + Ui.tr(" min focus") }
        Side { k: "timer"; n: "hourglass"; t: "Timer"; hot: tmr.mode === "down" && tmr.run; d: tmr.mode === "down" ? Ui.clock(tmr.val) + (tmr.run ? "" : Ui.tr("  paused")) : Ui.tr("Pick a time") }
        Side { k: "watch"; n: "stopwatch"; t: "Stopwatch"; hot: tmr.mode === "up" && tmr.run; d: tmr.mode === "up" ? r.sw(tmr.val).slice(0, -3) : "00:00" }
        Side { k: "count"; n: "cal"; t: "Countdowns"; hot: r.cds.length > 0; d: r.cds.length ? r.cds[0].n + " · " + r.till(r.cds[0]) : Ui.tr("Trips, exams, birthdays") }
        Side { k: "rem"; n: "bell"; t: "Reminders"; d: { const n = rem.items.filter(x => !x.done).length; return n ? n + Ui.tr(" upcoming") : Ui.tr("Nothing set") } }
        Side { k: "water"; n: "glass"; t: "Water & breaks"; d: water.ml + " / " + Math.max(100, cfg.wgoal) + Ui.tr(" ml") }
    }

    Rectangle { x: side.width + 12; width: 1; height: parent.height; color: r.line }

    Item {
        id: pane
        x: side.width + 25
        width: parent.width - x
        height: parent.height

        Item {
            anchors.fill: parent
            visible: r.mode === "pomo"
            Ring {
                id: pring
                width: 168
                height: 168
                anchors.verticalCenter: parent.verticalCenter
                w: 5
                c: r.pc
                bg: Qt.rgba(1, 1, 1, .08)
                v: r.f.on ? r.f.left / Math.max(1, r.f.total) : 1
                Behavior on v { NumberAnimation { duration: 900 } }
                T { anchors.centerIn: parent; anchors.verticalCenterOffset: -6; text: r.mm(r.f.on ? r.f.left : r.cv("pfocus", 25) * 60); font.pixelSize: 38; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: 104; text: !r.f.on ? Ui.tr("Ready") : r.f.paused ? Ui.tr("Paused") : r.f.ph === "focus" ? Ui.tr("Focus") : r.f.ph === "long" ? Ui.tr("Long break") : Ui.tr("Break"); font.pixelSize: 11; color: Ui.dim }
            }
            Column {
                x: pring.width + 22
                width: parent.width - x
                spacing: 9
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 5
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: r.f.on && r.f.ph === "focus" && cfg.ftask ? cfg.ftask : r.f.ph === "focus" || !r.f.on ? Ui.tr("Focus ") + (r.f.on ? r.f.cycle : 1) + Ui.tr(" of ") + r.cv("pcycles", 4) : r.f.ph === "long" ? Ui.tr("Long break") : Ui.tr("Break"); font.pixelSize: 14; font.weight: Font.Bold; width: Math.min(implicitWidth, pane.width - pring.width - 30); elide: Text.ElideRight }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6
                        Repeater {
                            model: r.cv("pcycles", 4)
                            Rectangle { required property int index; width: 6; height: 6; radius: 3; color: index < (r.f.on ? r.f.cycle - (r.f.ph === "focus" ? 1 : 0) : 0) ? Ui.fg : index === (r.f.on ? r.f.cycle - 1 : 0) && r.f.ph === "focus" ? Ui.dim : "#303035" ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                        }
                    }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: r.f.ph === "focus" || !r.f.on ? ((r.f.on ? r.f.cycle : 1) >= r.cv("pcycles", 4) ? Ui.tr("Long break ") + r.mm(r.cv("plong", 15) * 60) + Ui.tr(" next") : Ui.tr("Break ") + r.mm(r.cv("pbreak", 5) * 60) + Ui.tr(" next")) : Ui.tr("Focus next"); font.pixelSize: 11; color: Ui.faint }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    Btn { anchors.verticalCenter: parent.verticalCenter; n: "redo"; s: 36; i: 15; bg: "#161618"; c: Ui.dim; onTap: r.f.on ? live.pomoreset() : null }
                    Rectangle {
                        width: 52
                        height: 52
                        radius: 26
                        color: pm.containsMouse ? "#ffffff" : "#f2f2f4"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        scale: pm.pressed ? .94 : 1
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        Ico { anchors.centerIn: parent; anchors.horizontalCenterOffset: r.f.on && !r.f.paused ? 0 : 2; n: r.f.on && !r.f.paused ? "pause" : "play"; s: 22; c: "#0d0d0f" }
                        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: live.pomotog() }
                    }
                    Btn { anchors.verticalCenter: parent.verticalCenter; n: r.f.on ? "next" : "x"; s: 36; i: 15; bg: "#161618"; c: Ui.dim; onTap: r.f.on ? live.pomoskip() : null; opacity: r.f.on ? 1 : .4 }
                }
                Grid {
                    columns: 2
                    spacing: 6
                    Repeater { model: r.steps; Step { required property var modelData; m: modelData } }
                }
                Row {
                    spacing: 8
                    T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Sound"); font.pixelSize: 11; color: Ui.faint }
                    Repeater {
                        model: [["", "Off"], ["rain", "Rain"], ["brown", "Brown"], ["white", "White"]]
                        Rectangle {
                            required property var modelData
                            readonly property bool sel: (r.f.sound || "") === modelData[0]
                            width: sx.implicitWidth + 14
                            height: 22
                            radius: 6; scale: sxm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            color: sel ? "#f2f2f4" : sxm.containsMouse ? "#161618" : "transparent"
                            Behavior on color { ColorAnimation { duration: 140 } }
                            T { id: sx; anchors.centerIn: parent; text: Ui.tr(modelData[1]); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.sel ? "#0d0d0f" : Ui.dim ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                            MouseArea { id: sxm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: live.focussound(parent.modelData[0]) }
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 24
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Tog { v: r.cv("pauto", true); onFlip: (v) => cfg.pauto = v; scale: .8; anchors.verticalCenter: parent.verticalCenter }
                        T { text: Ui.tr("Auto‑start next"); font.pixelSize: 11; color: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                    }
                    T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: r.f.today + Ui.tr(" done today"); font.pixelSize: 11; color: Ui.faint }
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: r.mode === "timer"
            readonly property bool act: tmr.mode === "down"
            Ring {
                id: tring
                width: 168
                height: 168
                anchors.verticalCenter: parent.verticalCenter
                w: 5
                c: Ui.orange
                bg: Qt.rgba(1, 1, 1, .08)
                v: parent.act ? tmr.val / Math.max(1, tmr.total) : 1
                T { anchors.centerIn: parent; anchors.verticalCenterOffset: -6; text: parent.parent.act ? Ui.clock(tmr.val) : Ui.clock(r.pick * 60); font.pixelSize: 38; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; color: parent.parent.act ? Ui.fg : Ui.dim }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: 104; text: parent.parent.act ? (tmr.run ? Ui.tr("Running") : Ui.tr("Paused")) : Ui.tr("Scroll to set"); font.pixelSize: 11; color: Ui.dim }
                MouseArea {
                    anchors.fill: parent
                    enabled: !parent.parent.act
                    cursorShape: Qt.PointingHandCursor
                    onWheel: (e) => { const st = r.pick >= 60 ? 5 : 1; r.pick = Math.max(1, Math.min(240, r.pick + (e.angleDelta.y > 0 ? st : -st))) }
                    onClicked: tmr.go(r.pick * 60)
                }
            }
            Column {
                x: tring.width + 22
                width: parent.width - x
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                Flow {
                    width: parent.width
                    spacing: 6
                    visible: !parent.parent.act
                    Repeater {
                        model: [1, 3, 5, 10, 15, 20, 30, 45, 60, 90]
                        Rectangle {
                            required property var modelData
                            width: 52
                            height: 32
                            radius: 10; scale: qm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            color: r.pick === modelData ? "#f2f2f4" : qm.containsMouse ? "#161618" : r.surf
                            Behavior on color { ColorAnimation { duration: 140 } }
                            border.width: 1
                            border.color: r.line
                            T { anchors.centerIn: parent; text: parent.modelData < 60 ? parent.modelData + "m" : parent.modelData / 60 + (parent.modelData % 60 ? ".5" : "") + "h"; font.pixelSize: 12; font.weight: Font.DemiBold; color: r.pick === parent.modelData ? "#0d0d0f" : Ui.fg ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                            MouseArea { id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.pick = parent.modelData; onDoubleClicked: tmr.go(parent.modelData * 60) }
                        }
                    }
                }
                Row {
                    spacing: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    Btn { anchors.verticalCenter: parent.verticalCenter; visible: tmr.mode === "down"; n: "x"; s: 36; i: 15; bg: "#161618"; c: Ui.dim; onTap: tmr.stop() }
                    Rectangle {
                        width: tl.implicitWidth + 44
                        height: 46
                        radius: 23; scale: tbm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: tbm.containsMouse ? "#ffffff" : "#f2f2f4"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Row {
                            id: tl
                            anchors.centerIn: parent
                            spacing: 8
                            Ico { n: tmr.mode === "down" && tmr.run ? "pause" : "play"; s: 16; c: "#0d0d0f"; anchors.verticalCenter: parent.verticalCenter }
                            T { text: tmr.mode === "down" ? (tmr.run ? Ui.tr("Pause") : Ui.tr("Resume")) : Ui.tr("Start ") + r.pick + Ui.tr(" min"); font.pixelSize: 13; font.weight: Font.Bold; color: "#0d0d0f"; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tmr.mode === "down" ? tmr.tog() : tmr.go(r.pick * 60) }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    visible: tmr.mode === "down"
                    Chip { t: "−1 min"; onTap: tmr.add(-60) }
                    Chip { t: "+1 min"; onTap: tmr.add(60) }
                    Chip { t: "+5 min"; onTap: tmr.add(300) }
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: r.mode === "watch"
            readonly property bool on: tmr.mode === "up"
            Column {
                width: 220
                anchors.verticalCenter: parent.verticalCenter
                spacing: 18
                T { anchors.horizontalCenter: parent.horizontalCenter; text: r.sw(parent.parent.on ? tmr.val : 0); font.pixelSize: 40; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    Btn { anchors.verticalCenter: parent.verticalCenter; n: "redo"; s: 40; i: 16; bg: "#161618"; c: Ui.dim; onTap: tmr.mode === "up" ? tmr.stop() : null }
                    Rectangle {
                        width: 56
                        height: 56
                        radius: 28; scale: wm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: wm.containsMouse ? "#ffffff" : "#f2f2f4"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Ico { anchors.centerIn: parent; anchors.horizontalCenterOffset: tmr.mode === "up" && tmr.run ? 0 : 2; n: tmr.mode === "up" && tmr.run ? "pause" : "play"; s: 22; c: "#0d0d0f" }
                        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tmr.mode === "up" ? tmr.tog() : tmr.up() }
                    }
                    Btn { anchors.verticalCenter: parent.verticalCenter; n: "flag"; s: 40; i: 16; bg: "#161618"; c: tmr.mode === "up" && tmr.run ? Ui.fg : Ui.faint; onTap: tmr.lap() }
                }
            }
            ListView {
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                id: laps
                x: 240
                width: parent.width - 240
                height: parent.height
                clip: true
                model: tmr.laps
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: laps.width
                    height: 30
                    T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Lap ") + modelData.n; font.pixelSize: 12; color: Ui.dim }
                    T { anchors.right: parent.right; anchors.rightMargin: 90; anchors.verticalCenter: parent.verticalCenter; text: "+" + r.sw(modelData.d); font.pixelSize: 11; color: Ui.faint; font.features: { "tnum": 1 } }
                    T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: r.sw(modelData.at); font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: r.line }
                }
            }
            T { x: 240; anchors.verticalCenter: parent.verticalCenter; visible: laps.count === 0; text: Ui.tr("Laps show up here"); font.pixelSize: 11; color: Ui.faint }
        }

        Item {
            id: cdp
            anchors.fill: parent
            visible: r.mode === "count"
            readonly property var nx: r.cds.length ? r.cds[0] : null
            readonly property real l: nx ? Math.max(0, nx.t - r.now) : 0
            Rectangle {
                id: hero
                width: parent.width
                height: 118
                radius: 16
                visible: !!cdp.nx
                color: "#161618"
                border.width: 1
                border.color: "#26262a"
                Column {
                    x: 18
                    y: 16
                    spacing: 3
                    T { text: Ui.cap(Ui.tr("NEXT UP")); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.orange }
                    T { text: cdp.nx ? cdp.nx.n : ""; font.pixelSize: 17; font.weight: Font.DemiBold; width: 190; elide: Text.ElideRight }
                    T { text: cdp.nx ? new Date(cdp.nx.t * 1000).toLocaleString(Ui.loc, "dddd, d MMMM") : ""; font.pixelSize: 11; color: Ui.dim }
                }
                Btn { anchors.left: parent.left; anchors.leftMargin: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; n: "trash"; s: 26; i: 12; c: Ui.faint; visible: !!cdp.nx; onTap: live.delcd(cdp.nx.n) }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: [[Math.floor(cdp.l / 86400), "DAYS"], [Math.floor(cdp.l % 86400 / 3600), "HRS"], [Math.floor(cdp.l % 3600 / 60), "MIN"], [Math.floor(cdp.l % 60), "SEC"]]
                        Rectangle {
                            required property var modelData
                            width: 52
                            height: 64
                            radius: 12
                            color: Qt.rgba(0, 0, 0, .45)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, .07)
                            T { anchors.horizontalCenter: parent.horizontalCenter; y: 10; text: String(parent.modelData[0]).padStart(2, "0"); font.pixelSize: 24; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                            T { anchors.horizontalCenter: parent.horizontalCenter; y: 42; text: Ui.cap(Ui.tr(parent.modelData[1])); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint }
                        }
                    }
                }
            }
            ListView {
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                id: cdl
                y: hero.visible ? hero.height + 8 : 0
                width: parent.width
                height: parent.height - y - 46
                clip: true
                spacing: 4
                model: r.cds.slice(1)
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    id: cr
                    required property var modelData
                    required property int index
                    readonly property real l: modelData.t - r.now
                    width: cdl.width
                    height: 38
                    radius: 10
                    color: crm.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: r.tints[(cr.index + 1) % r.tints.length] }
                    T { x: 28; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 170; text: cr.modelData.n; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    T { anchors.right: cnt.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: new Date(cr.modelData.t * 1000).toLocaleString(Ui.loc, "d MMM"); font.pixelSize: 11; color: Ui.faint }
                    T { id: cnt; anchors.right: parent.right; anchors.rightMargin: crm.containsMouse ? 36 : 10; anchors.verticalCenter: parent.verticalCenter; text: cr.l <= 0 ? Ui.tr("Today") : cr.l >= 86400 ? Math.floor(cr.l / 86400) + Ui.tr(" days") : Math.floor(cr.l / 3600) + "h " + Math.floor(cr.l % 3600 / 60) + "m"; font.pixelSize: 12; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                    MouseArea { id: crm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                    Btn { visible: crm.containsMouse; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 26; i: 10; c: Ui.dim; onTap: live.delcd(cr.modelData.n) }
                }
            }
            Column {
                visible: !cdp.nx
                anchors.horizontalCenter: parent.horizontalCenter
                y: 50
                spacing: 6
                Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "cal"; s: 26; w: 1.6; c: Ui.dim }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Count down to something"); font.pixelSize: 14; font.weight: Font.Bold }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Trips, exams, birthdays. The next one also rolls in the idle island."); font.pixelSize: 11; color: Ui.faint }
            }
            Rectangle {
                id: addbar
                anchors.bottom: parent.bottom
                width: parent.width
                height: 38
                radius: 12
                color: r.surf
                border.width: 1
                border.color: cn.activeFocus || cdt.activeFocus ? "#3a3a40" : r.line
                readonly property var d: r.when(cdt.text)
                function add() { if (cn.text.trim() && d) { live.addcd(cn.text.trim(), d.getTime() / 1000); cn.text = ""; cdt.text = "" } }
                Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: "plus"; s: 13; w: 2; c: Ui.faint }
                TextInput {
                    id: cn
                    x: 32
                    width: parent.width * .42 - 32
                    anchors.verticalCenter: parent.verticalCenter
                    color: Ui.fg
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    onAccepted: cdt.forceActiveFocus()
                    T { visible: !cn.text; text: Ui.tr("What's coming?"); color: Ui.faint; font.pixelSize: 12 }
                }
                Rectangle { x: parent.width * .42; width: 1; height: 18; anchors.verticalCenter: parent.verticalCenter; color: r.line }
                TextInput {
                    id: cdt
                    x: parent.width * .42 + 12
                    width: parent.width - x - 84
                    anchors.verticalCenter: parent.verticalCenter
                    color: Ui.fg
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    onAccepted: addbar.add()
                    T { visible: !cdt.text; text: Ui.tr("25/12 or in 10 days"); color: Ui.faint; font.pixelSize: 12 }
                    T { visible: !!cdt.text; anchors.right: parent.right; text: addbar.d ? addbar.d.toLocaleString(Ui.loc, "d MMM yyyy") : "?"; color: addbar.d ? Ui.dim : "#ff9f0a"; font.pixelSize: 11 }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 64
                    height: 30
                    radius: 8; scale: am.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    opacity: cn.text.trim() && addbar.d ? 1 : .4
                    color: am.containsMouse ? "#ffffff" : "#f2f2f4"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    T { anchors.centerIn: parent; text: Ui.tr("Add"); font.pixelSize: 12; font.weight: Font.Bold; color: "#0d0d0f" }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: addbar.add() }
                }
                MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; (e.x < parent.width * .42 ? cn : cdt).forceActiveFocus() } }
            }
        }
        Loader { anchors.fill: parent; active: r.mode === "todo"; visible: active; sourceComponent: Component { Tasks { onFocusOn: r.mode = "pomo" } } }
        Loader { anchors.fill: parent; active: r.mode === "rem"; visible: active; sourceComponent: Component { Rem {} } }
        Loader { anchors.fill: parent; active: r.mode === "water"; visible: active; sourceComponent: Component { Water {} } }
    }
}
