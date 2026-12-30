import QtQuick
import QtQuick.Effects
import "."

Item {
    id: root
    signal quit()
    focus: true
    property real k: 0
    property bool closing: false
    property string box: "active"
    property string who: ""
    property double now: Date.now()
    property string toastMsg: ""
    property int hk: 0
    readonly property real fw: Math.min(width - 56, 1560)
    readonly property real fh: height - 84
    readonly property var c: crew.cur
    readonly property var dv: crew.dv
    readonly property var all: crew.rows.concat(crew.past)
    readonly property var list: all.filter(x => (who === "" || x.agent === who) && (box === "active" ? x.live : box === "recent" ? (r0(x)) : box === "done" ? (!x.live && x.status !== "failed") : box === "failed" ? x.status === "failed" : true))
    readonly property var whos: { var o = {}, out = []; for (var i = 0; i < all.length; i++) if (!o[all[i].agent]) { o[all[i].agent] = 1; out.push(all[i]) } return out }
    function r0(x) { return x.live || (now / 1000 - x.lastt) < 86400 }
    function span(a, b) { var d = Math.max(0, Math.floor(b - a)); return d < 60 ? d + "s" : d < 3600 ? Math.floor(d / 60) + "m " + String(d % 60).padStart(2, "0") + "s" : Math.floor(d / 3600) + "h " + String(Math.floor(d % 3600 / 60)).padStart(2, "0") + "m" }
    function when(t) { var d = new Date(t * 1000); return Qt.formatTime(d, "HH:mm:ss") }
    function shut() { if (closing) return; closing = true; shrink.start() }
    function say(m) { toastMsg = m; tst.restart() }
    function go(key, f) {
        if (key) {
            var x = all.filter(y => y.key === key)[0]
            if (x) box = x.live ? "active" : r0(x) ? "recent" : "all"
            crew.pick(key)
        } else if (!c.key && list.length) crew.pick(list[0].key)
        if (f) crew.diff(f)
    }
    function hunk(d) {
        if (!dv.hunks || !dv.hunks.length) return
        var i = Math.max(0, Math.min(dv.hunks.length - 1, hk + d))
        hk = i
        dl.positionViewAtIndex(dv.hunks[i], ListView.Beginning)
    }
    function sib(d) {
        var fs = c.files || [], i = fs.findIndex(f => f.k === dv.k)
        for (var j = i + d; j >= 0 && j < fs.length; j += d) if (fs[j].has) { crew.diff(fs[j].k); return }
    }
    function line() { if (!dv.rows || !dv.hunks || !dv.hunks.length) return 0; var rr = dv.rows; for (var i = dv.hunks[hk] + 1; i < rr.length; i++) if (rr[i].b) return rr[i].b; return 0 }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.now = Date.now() }
    Component.onCompleted: { grow.start(); forceActiveFocus(); if (typeof want !== "undefined" && want) go(want.key, want.file); else go("", "") }
    Keys.onEscapePressed: { if (dv.k) crew.undiff(); else shut() }
    Keys.onPressed: (e) => { if (!dv.k) return; if (e.key === Qt.Key_N || e.key === Qt.Key_J) { hunk(1); e.accepted = true } else if (e.key === Qt.Key_P || e.key === Qt.Key_K) { hunk(-1); e.accepted = true } }
    Connections { target: crew; function onChg() { if (root.dv.k && root.dv.rows && root.dv.rows.length && root.hk >= (root.dv.hunks || []).length) root.hk = 0 } }

    NumberAnimation { id: grow; target: root; property: "k"; from: 0; to: 1; duration: 620; easing.type: Easing.OutBack; easing.overshoot: .7 }
    SequentialAnimation { id: shrink; NumberAnimation { target: root; property: "k"; to: 0; duration: 320; easing.type: Easing.InCubic } ScriptAction { script: root.quit() } }

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: .55 * Math.min(1, root.k) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: (m) => { if (m.y < shell.y || m.y > shell.y + shell.height || m.x < shell.x || m.x > shell.x + shell.width) root.shut() } }

    component Lab: T { color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold;  }
    component Pill: Rectangle {
        property string t
        property color hue
        property bool pulse: false
        width: pl.implicitWidth + 18
        height: 20
        radius: 10
        color: Qt.rgba(hue.r, hue.g, hue.b, .18)
        Row {
            id: pl
            anchors.centerIn: parent
            spacing: 5
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: hue; SequentialAnimation on scale { running: pulse; loops: Animation.Infinite; NumberAnimation { to: 1.7; duration: 500 } NumberAnimation { to: 1; duration: 500 } } }
            T { text: Ui.tr(t); color: hue; font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone }
        }
    }
    component Act: Rectangle {
        id: ac
        property string n
        property string t
        property color c: Ui.fg
        signal tap()
        width: ar.implicitWidth + 24
        height: 32
        radius: 10
        color: am.containsMouse ? Ui.hov : "#1e1e21"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        scale: am.pressed ? .95 : 1
        Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
        Row { id: ar; anchors.centerIn: parent; spacing: 7; Ico { anchors.verticalCenter: parent.verticalCenter; n: ac.n; s: 14; c: ac.c } T { text: Ui.tr(ac.t); font.pixelSize: 12; font.weight: Font.DemiBold; color: ac.c; elide: Text.ElideNone } }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ac.tap() }
    }

    Item {
        id: shell
        readonly property real kk: Math.max(0, root.k)
        width: 210 + (root.fw - 210) * kk
        height: 36 + (root.fh - 36) * kk
        x: (root.width - width) / 2
        y: 8 + (56 - 8) * Math.min(1, kk)
        RectangularShadow { anchors.fill: parent; radius: mk.radius; blur: 80; spread: 4; color: "#000000"; opacity: .75 * Math.min(1, root.k) }
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: mk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
            Rectangle { anchors.fill: parent; color: "#161618" }
            Item {
                width: root.fw
                height: root.fh
                x: (shell.width - width) / 2
                opacity: Math.max(0, Math.min(1, (root.k - .35) / .5))

                Rectangle {
                    id: side
                    width: 226
                    height: parent.height
                    color: "#161618"
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, .06) }
                    Btn { x: 12; y: 10; n: "x"; s: 28; i: 11; bg: Qt.rgba(1, 1, 1, .06); c: Ui.dim; onTap: root.shut() }
                    Row {
                        x: 16
                        y: 46
                        spacing: 10
                        Rectangle { width: 34; height: 34; radius: 10; color: "#26262a"; Ico { anchors.centerIn: parent; n: "bot"; s: 19; c: "#ffffff" } }
                        Column { anchors.verticalCenter: parent.verticalCenter; T { text: Ui.tr("AI Agents"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone } T { text: crew.live + Ui.tr(" working · ") + crew.rows.length + Ui.tr(" open"); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone } }
                    }
                    Column {
                        x: 8
                        y: 100
                        width: parent.width - 16
                        spacing: 2
                        component Si: Rectangle {
                            id: si
                            property string t
                            property string ic
                            property int cnt: 0
                            property bool on: false
                            property var bot: null
                            signal tap()
                            width: parent ? parent.width : 0
                            height: 34
                            radius: 8; scale: sm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            color: on ? Qt.rgba(1, 1, 1, .09) : sm.containsMouse ? Qt.rgba(1, 1, 1, .04) : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; visible: !si.bot; n: si.ic; s: 15; c: si.on ? "#bf5af2" : Ui.dim }
                            Bot { x: 8; anchors.verticalCenter: parent.verticalCenter; visible: !!si.bot; d: 20; ini: si.bot ? si.bot.ini : ""; tint: si.bot ? si.bot.tint : "#888" }
                            T { x: 36; width: parent.width - 36 - 34; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(si.t); font.pixelSize: 13; font.weight: si.on ? Font.DemiBold : Font.Normal; color: si.on ? Ui.fg : Qt.rgba(1, 1, 1, .82) ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                            T { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; visible: si.cnt > 0; text: si.cnt; color: Ui.dim; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: si.tap() }
                        }
                        Lab { text: Ui.cap(Ui.tr("SESSIONS")); leftPadding: 10; bottomPadding: 4 }
                        Si { t: "Active"; ic: "bolt"; cnt: crew.rows.length; on: root.box === "active"; onTap: root.box = "active" }
                        Si { t: "Recent"; ic: "timer"; cnt: root.all.filter(x => root.r0(x)).length; on: root.box === "recent"; onTap: root.box = "recent" }
                        Si { t: "Completed"; ic: "check"; on: root.box === "done"; onTap: root.box = "done" }
                        Si { t: "Failed"; ic: "x"; cnt: crew.past.filter(x => x.status === "failed").length; on: root.box === "failed"; onTap: root.box = "failed" }
                        Si { t: "History"; ic: "lines"; cnt: crew.past.length; on: root.box === "all"; onTap: root.box = "all" }
                        Item { width: 1; height: 10 }
                        Lab { text: Ui.cap(Ui.tr("AGENTS")); leftPadding: 10; bottomPadding: 4; visible: root.whos.length > 0 }
                        Si { visible: root.whos.length > 1; t: "All agents"; ic: "apps"; on: root.who === ""; onTap: root.who = "" }
                        Repeater { model: root.whos; Si { required property var modelData; t: modelData.name; bot: modelData; on: root.who === modelData.agent; onTap: root.who = root.who === modelData.agent ? "" : modelData.agent } }
                        Item { width: 1; height: 10 }
                        Si { t: "Agent settings"; ic: "set"; onTap: { hub.act("prefs:agents"); root.shut() } }
                    }
                }

                Item {
                    id: mid
                    x: side.width
                    width: 380
                    height: parent.height
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, .06) }
                    T { x: 20; y: 20; text: ({ active: Ui.tr("Active"), recent: Ui.tr("Recent"), done: Ui.tr("Completed"), failed: Ui.tr("Failed"), all: Ui.tr("History") })[root.box]; font.pixelSize: 22; font.weight: Font.Bold }
                    T { x: 20; y: 50; text: root.list.length + (root.list.length === 1 ? Ui.tr(" session") : Ui.tr(" sessions")); color: Ui.dim; font.pixelSize: 11 }
                    Chip { anchors.right: parent.right; anchors.rightMargin: 14; y: 22; visible: root.box !== "active" && crew.past.length > 0; t: "Clear history"; height: 26; pad: 16; fs: 11; c: Ui.dim; bg: Ui.hov; onTap: crew.wipe() }
                    Flickable {
                        x: 8
                        y: 76
                        width: parent.width - 16
                        height: parent.height - y - 8
                        contentHeight: lc.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: lc
                            width: parent.width
                            spacing: 3
                            Repeater {
                                model: root.list
                                Rectangle {
                                    id: rw
                                    required property var modelData
                                    readonly property var d: modelData
                                    readonly property bool on: root.c.key === d.key
                                    width: lc.width
                                    height: 78
                                    radius: 12; scale: rm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                    color: on ? Qt.rgba(1, 1, 1, .09) : rm.containsMouse ? Qt.rgba(1, 1, 1, .04) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { crew.undiff(); crew.pick(rw.d.key) } }
                                    Bot { x: 12; y: 12; d: 34; ini: rw.d.ini; tint: rw.d.tint; live: rw.d.busy; hue: rw.d.hue }
                                    T { x: 58; y: 11; width: parent.width - 58 - 80; text: rw.d.project; font.pixelSize: 13; font.weight: Font.Bold }
                                    T { anchors.right: parent.right; anchors.rightMargin: 12; y: 12; text: rw.d.live ? root.span(rw.d.start, root.now / 1000) : rw.d.last; color: rw.d.busy ? Ui.fg : Ui.dim; font.pixelSize: 11; font.features: { "tnum": 1 } }
                                    Row { x: 58; y: 31; spacing: 6; Pill { t: rw.d.label; hue: rw.d.hue; pulse: rw.d.busy } T { anchors.verticalCenter: parent.verticalCenter; text: rw.d.name; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone } }
                                    T { x: 58; y: 55; width: parent.width - 70; text: rw.d.task || rw.d.act; color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 11 }
                                }
                            }
                        }
                    }
                    Column {
                        anchors.centerIn: parent
                        width: 280
                        spacing: 8
                        visible: root.list.length === 0
                        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "bot"; s: 34; c: Ui.faint }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: root.box === "active" ? Ui.tr("No agents running") : Ui.tr("Nothing here yet"); font.weight: Font.DemiBold }
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: crew.agents.some(a => a.linked) ? Ui.tr("Sessions from your connected agents show up here as soon as they start.") : Ui.tr("Connect an agent in Settings to start."); color: Ui.dim; font.pixelSize: 11 }
                    }
                }

                Item {
                    id: pane
                    x: side.width + mid.width
                    width: parent.width - x
                    height: parent.height
                    readonly property bool has: !!root.c.key

                    Column {
                        anchors.centerIn: parent
                        spacing: 8
                        visible: !pane.has && !root.dv.k
                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 66; height: 66; radius: 20; gradient: Gradient { GradientStop { position: 0; color: "#26262a" } GradientStop { position: 1; color: "#161618" } } Ico { anchors.centerIn: parent; n: "bot"; s: 30; c: Ui.dim } }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Pick a session"); font.weight: Font.DemiBold }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Its activity, files and permission requests show here"); color: Ui.dim; font.pixelSize: 12 }
                    }

                    Flickable {
                        id: df
                        anchors.fill: parent
                        anchors.margins: 24
                        visible: pane.has && !root.dv.k
                        contentHeight: dc.height + 20
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: dc
                            width: parent.width
                            spacing: 16
                            Item {
                                width: parent.width
                                height: 56
                                Bot { d: 52; ini: root.c.ini || "?"; tint: root.c.tint || "#888"; live: !!root.c.busy; hue: root.c.hue || Ui.blue }
                                Column {
                                    x: 68
                                    width: parent.width - 68 - 150
                                    spacing: 3
                                    Row { spacing: 8; T { text: root.c.project || ""; font.pixelSize: 21; font.weight: Font.Bold; elide: Text.ElideNone } Pill { anchors.verticalCenter: parent.verticalCenter; t: root.c.label || ""; hue: root.c.hue || Ui.dim; pulse: !!root.c.busy } }
                                    T { width: parent.width; text: (root.c.name || "") + (root.c.model ? "  ·  " + root.c.model : "") + "  ·  " + (root.c.cwd || ""); color: Ui.dim; font.pixelSize: 12; elide: Text.ElideMiddle }
                                }
                                Column {
                                    anchors.right: parent.right
                                    spacing: 3
                                    T { anchors.right: parent.right; text: root.c.live ? root.span(root.c.start, root.now / 1000) : (root.c.dur || ""); font.pixelSize: 20; font.weight: Font.Bold; font.features: { "tnum": 1 }; elide: Text.ElideNone }
                                    T { anchors.right: parent.right; text: Ui.tr("last activity ") + (root.c.live ? (root.now / 1000 - root.c.lastt < 45 ? Ui.tr("just now") : Math.floor((root.now / 1000 - root.c.lastt) / 60) + Ui.tr(" min ago")) : root.c.last); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
                                }
                            }
                            Flow {
                                width: parent.width
                                spacing: 6
                                Act { visible: !!root.c.live; n: "term"; t: "Open terminal"; onTap: { var m = crew.term(root.c.key); if (m) root.say(m) } }
                                Act { n: "folder"; t: "Open folder"; onTap: crew.folder(root.c.key) }
                                Act { n: "code"; t: "Open in VS Code"; onTap: { if (!crew.code(root.c.cwd, 0)) root.say("VS Code was not found") } }
                                Act { n: "copy"; t: "Copy details"; onTap: { crew.copy(root.c.key); root.say("Session details copied") } }
                                Act { visible: !!root.c.live && !root.c.busy; n: "check"; t: "Mark as ended"; c: Ui.dim; onTap: crew.dismiss(root.c.key) }
                                Act { visible: !root.c.live; n: "trash"; t: "Remove from history"; c: Ui.red; onTap: crew.forget(root.c.key) }
                            }
                            Repeater {
                                model: root.c.perms || []
                                Rectangle {
                                    id: pk
                                    required property var modelData
                                    readonly property var p: modelData
                                    width: dc.width
                                    height: pcc.height + 28
                                    radius: 16
                                    color: Qt.rgba(1, .84, .04, .08)
                                    border.width: 1
                                    border.color: p.danger ? Qt.rgba(1, .27, .23, .6) : Qt.rgba(1, .84, .04, .4)
                                    Column {
                                        id: pcc
                                        x: 16
                                        y: 14
                                        width: parent.width - 32
                                        spacing: 10
                                        Row { spacing: 8; Ico { n: "shield"; s: 18; c: pk.p.danger ? Ui.red : "#ffd60a" } T { text: pk.p.name + Ui.tr(" wants to ") + pk.p.op.charAt(0).toLowerCase() + pk.p.op.slice(1); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone } }
                                        Rectangle {
                                            width: parent.width
                                            height: Math.min(220, pt.implicitHeight + 20)
                                            radius: 10
                                            color: "#0d0d0f"
                                            Flickable { anchors.fill: parent; anchors.margins: 10; contentHeight: pt.implicitHeight; clip: true; TextEdit { id: pt; width: parent.width; readOnly: true; selectByMouse: true; text: pk.p.det || pk.p.tool; color: "#e6e6e6"; font.family: "Consolas"; font.pixelSize: 12; wrapMode: TextEdit.WrapAnywhere; selectionColor: "#0a84ff" } }
                                        }
                                        T { width: parent.width; text: Ui.tr("Folder: ") + pk.p.cwd; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideMiddle }
                                        T { width: parent.width; visible: pk.p.files.length > 0; text: Ui.tr("Files: ") + pk.p.files.map(f => f.p).join(", "); color: Ui.dim; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 3 }
                                        T { width: parent.width; visible: !!pk.p.ctx; text: Ui.tr("Tool: ") + pk.p.tool + Ui.tr("  ·  Always allow adds: ") + pk.p.ctx; color: Ui.dim; font.pixelSize: 11; wrapMode: Text.Wrap }
                                        Row {
                                            spacing: 6
                                            Chip { t: "Deny"; height: 32; pad: 28; bg: "#3a1210"; c: "#ff6961"; onTap: crew.answer(pk.p.id, "deny") }
                                            Chip { visible: pk.p.always; t: "Always allow"; height: 32; pad: 24; bg: Ui.hov; onTap: crew.answer(pk.p.id, "always") }
                                            Chip { t: "Allow"; height: 32; pad: 34; sel: true; c: Ui.green; onTap: crew.answer(pk.p.id, "allow") }
                                            Chip { t: "Answer in terminal"; height: 32; pad: 22; bg: Ui.hov; c: Ui.dim; onTap: { crew.answer(pk.p.id, "ask"); var m = crew.term(root.c.key); if (m) root.say(m) } }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                visible: !!root.c.manual && root.c.status === "perm"
                                width: parent.width
                                height: 44
                                radius: 12
                                color: Qt.rgba(1, .84, .04, .08)
                                Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8; Ico { n: "shield"; s: 16; c: "#ffd60a" } T { text: (root.c.manual || "") + Ui.tr(". DeskHalo can show it but cannot answer for this agent."); font.pixelSize: 12; elide: Text.ElideNone } }
                            }
                            Rectangle {
                                width: parent.width
                                height: tc.height + 26
                                radius: 12
                                color: Ui.card
                                visible: !!(root.c.task || root.c.summary || root.c.err || root.c.act)
                                Column {
                                    id: tc
                                    x: 16
                                    y: 13
                                    width: parent.width - 32
                                    spacing: 6
                                    Lab { text: "NOW" }
                                    T { width: parent.width; text: root.c.act || ""; font.pixelSize: 13; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2 }
                                    Lab { text: Ui.cap(Ui.tr("TASK")); visible: !!root.c.task; topPadding: 4 }
                                    T { width: parent.width; visible: !!root.c.task; text: root.c.task || ""; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 4 }
                                    Lab { text: Ui.cap(Ui.tr("RESULT")); visible: !!root.c.summary; topPadding: 4 }
                                    T { width: parent.width; visible: !!root.c.summary; text: root.c.summary || ""; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, .85); wrapMode: Text.Wrap; maximumLineCount: 6 }
                                    Lab { text: Ui.cap(Ui.tr("ERROR")); visible: !!root.c.err; topPadding: 4; color: Ui.red }
                                    T { width: parent.width; visible: !!root.c.err; text: Ui.tr(root.c.err || ""); font.pixelSize: 13; color: "#ff6961"; wrapMode: Text.Wrap; maximumLineCount: 4 }
                                }
                            }
                            Row {
                                width: parent.width
                                spacing: 16
                                Column {
                                    width: (parent.width - 16) * .5
                                    spacing: 6
                                    Row { spacing: 8; Lab { text: Ui.cap(Ui.tr("FILES CHANGED")) } T { visible: (root.c.files || []).length > 0; text: "+" + (root.c.add || 0); color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold } T { visible: (root.c.files || []).length > 0; text: "−" + (root.c.rem || 0); color: Ui.red; font.pixelSize: 11; font.weight: Font.Bold } }
                                    T { visible: !(root.c.files || []).length; text: cfg.agfiles ? Ui.tr("No file changes yet") : Ui.tr("File monitoring is off in Settings"); color: Ui.dim; font.pixelSize: 12 }
                                    Repeater {
                                        model: root.c.files || []
                                        Rectangle {
                                            required property var modelData
                                            readonly property var f: modelData
                                            width: parent.width
                                            height: 42
                                            radius: 10; scale: fm2.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                            color: fm2.containsMouse && f.has ? Ui.hov : Ui.card
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 6; color: parent.f.kind === "created" ? Qt.rgba(.19, .82, .35, .2) : parent.f.kind === "deleted" ? Qt.rgba(1, .27, .23, .2) : Qt.rgba(1, .62, .04, .2); T { anchors.centerIn: parent; text: parent.parent.f.kind === "created" ? "A" : parent.parent.f.kind === "deleted" ? "D" : "M"; font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.parent.f.kind === "created" ? Ui.green : parent.parent.f.kind === "deleted" ? Ui.red : Ui.orange; elide: Text.ElideNone } }
                                            Column { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40 - 84; T { width: parent.width; text: parent.parent.f.rel.split("/").pop(); font.pixelSize: 12; font.weight: Font.DemiBold } T { width: parent.width; text: parent.parent.f.rel; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideMiddle } }
                                            Row { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 5; visible: parent.f.add !== null && parent.f.add !== undefined; T { text: "+" + parent.parent.f.add; color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold } T { text: "−" + parent.parent.f.rem; color: Ui.red; font.pixelSize: 11; font.weight: Font.Bold } }
                                            MouseArea { id: fm2; anchors.fill: parent; hoverEnabled: true; cursorShape: parent.f.has ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: { if (parent.f.has) { root.hk = 0; crew.diff(parent.f.k) } else root.say(parent.f.note || "No diff kept for this file") } }
                                        }
                                    }
                                }
                                Column {
                                    width: (parent.width - 16) * .5
                                    spacing: 0
                                    Lab { text: Ui.cap(Ui.tr("ACTIVITY")); bottomPadding: 6 }
                                    Repeater {
                                        model: (root.c.log || []).slice(0, 80)
                                        Item {
                                            required property var modelData
                                            required property int index
                                            width: parent.width
                                            height: Math.max(26, lt.implicitHeight + 8)
                                            Rectangle { x: 5; y: 0; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, .08); visible: index < (root.c.log || []).length - 1 }
                                            Rectangle { x: 1; y: 6; width: 9; height: 9; radius: 4.5; color: ({ error: Ui.red, failed: Ui.red, file: Ui.green, perm: "#ffd60a", input: Ui.orange, done: Ui.green, running: Ui.orange, editing: Ui.green, reading: "#64d2ff", thinking: "#bf5af2" })[parent.modelData.k] || Ui.dim }
                                            T { id: lt; x: 20; y: 3; width: parent.width - 20 - 64; text: Ui.tr(parent.modelData.t); font.pixelSize: 12; color: Qt.rgba(1, 1, 1, .85); wrapMode: Text.Wrap; maximumLineCount: 2 }
                                            T { anchors.right: parent.right; y: 4; text: root.when(parent.modelData.at); color: Ui.faint; font.pixelSize: 11; font.features: { "tnum": 1 }; elide: Text.ElideNone }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        anchors.fill: parent
                        visible: !!root.dv.k
                        Row {
                            x: 16
                            y: 14
                            spacing: 6
                            Btn { n: "back"; s: 32; i: 16; onTap: crew.undiff() }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Row { spacing: 8; T { text: (root.dv.rel || "").split("/").pop(); font.pixelSize: 16; font.weight: Font.Bold; elide: Text.ElideNone } Pill { anchors.verticalCenter: parent.verticalCenter; t: root.dv.kind === "created" ? Ui.tr("Created") : root.dv.kind === "deleted" ? Ui.tr("Deleted") : Ui.tr("Modified"); hue: root.dv.kind === "created" ? Ui.green : root.dv.kind === "deleted" ? Ui.red : Ui.orange } T { anchors.verticalCenter: parent.verticalCenter; visible: root.dv.add !== null && root.dv.add !== undefined; text: "+" + root.dv.add; color: Ui.green; font.weight: Font.Bold; font.pixelSize: 12 } T { anchors.verticalCenter: parent.verticalCenter; visible: root.dv.rem !== null && root.dv.rem !== undefined; text: "−" + root.dv.rem; color: Ui.red; font.weight: Font.Bold; font.pixelSize: 12 } }
                                T { text: (root.dv.name || "") + "  ·  " + (root.dv.path || ""); color: Ui.dim; font.pixelSize: 11; width: Math.min(implicitWidth, pane.width - 680); elide: Text.ElideMiddle }
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 16
                            y: 16
                            spacing: 6
                            T { anchors.verticalCenter: parent.verticalCenter; visible: (root.dv.hunks || []).length > 0; text: Ui.tr("Change ") + (root.hk + 1) + Ui.tr(" of ") + (root.dv.hunks || []).length; color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
                            Btn { n: "up"; s: 30; i: 14; dis: root.hk <= 0; onTap: root.hunk(-1) }
                            Btn { n: "down"; s: 30; i: 14; dis: root.hk >= (root.dv.hunks || []).length - 1; onTap: root.hunk(1) }
                            Rectangle { width: 1; height: 20; color: Qt.rgba(1, 1, 1, .1); anchors.verticalCenter: parent.verticalCenter }
                            Btn { n: "left"; s: 30; i: 14; onTap: root.sib(1) }
                            Btn { n: "right"; s: 30; i: 14; onTap: root.sib(-1) }
                            Act { n: "copy"; t: "Copy changes"; onTap: root.say(crew.copydiff(root.dv.k) ? "Changes copied as a unified diff" : "No diff to copy") }
                            Act { n: "code"; t: "Open in VS Code"; onTap: { if (!crew.code(root.dv.path, root.line())) root.say("VS Code was not found") } }
                        }
                        Rectangle {
                            x: 16
                            y: 62
                            width: parent.width - 32
                            height: parent.height - y - 16
                            radius: 12
                            color: "#0d0d0f"
                            clip: true
                            T { anchors.centerIn: parent; visible: !!root.dv.busy || !(root.dv.rows || []).length; text: root.dv.busy ? Ui.tr("Building the diff…") : (root.dv.note || Ui.tr("No line changes")); color: Ui.dim }
                            ListView {
                                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                                id: dl
                                anchors.fill: parent
                                anchors.margins: 6
                                model: root.dv.rows || []
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                reuseItems: true
                                cacheBuffer: 2000
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: dl.width
                                    height: modelData.t === "@" ? 26 : 19
                                    color: modelData.t === "+" ? Qt.rgba(.19, .82, .35, .13) : modelData.t === "-" ? Qt.rgba(1, .27, .23, .13) : modelData.t === "@" ? Qt.rgba(.04, .52, 1, .1) : "transparent"
                                    T { x: 4; width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; visible: modelData.t !== "@"; text: modelData.a || ""; color: Ui.faint; font.family: "Consolas"; font.pixelSize: 11; elide: Text.ElideNone }
                                    T { x: 48; width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; visible: modelData.t !== "@"; text: modelData.b || ""; color: Ui.faint; font.family: "Consolas"; font.pixelSize: 11; elide: Text.ElideNone }
                                    T { x: 96; anchors.verticalCenter: parent.verticalCenter; visible: modelData.t !== "@"; text: modelData.t === " " ? "" : modelData.t === "-" ? "−" : "+"; color: modelData.t === "+" ? Ui.green : Ui.red; font.family: "Consolas"; font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone }
                                    Text { x: modelData.t === "@" ? 12 : 112; width: parent.width - x - 8; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.StyledText; text: modelData.h; color: modelData.t === "@" ? "#64a8ff" : "#e6e6e6"; font.family: "Consolas"; font.pixelSize: 12; elide: Text.ElideRight }
                                }
                            }
                        }
                    }
                }
            }
        }
        Rectangle { id: mk; anchors.fill: parent; radius: 18 + 18 * (1 - Math.min(1, root.k)); visible: false; layer.enabled: true; layer.smooth: true }
        Rectangle { anchors.fill: parent; radius: mk.radius; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .09) }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22
            width: Math.min(560, trow.implicitWidth + 32)
            height: 40
            radius: 20
            color: "#26262a"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .12)
            opacity: 0
            visible: opacity > 0
            Row { id: trow; anchors.centerIn: parent; spacing: 8; Ico { anchors.verticalCenter: parent.verticalCenter; n: "check"; s: 15; w: 2.2; c: Ui.green } T { text: Ui.tr(root.toastMsg); width: Math.min(implicitWidth, 480); font.weight: Font.DemiBold } }
            SequentialAnimation on opacity { id: tst; running: false; NumberAnimation { to: 1; duration: 150 } PauseAnimation { duration: 2600 } NumberAnimation { to: 0; duration: 400 } }
        }
    }
}
