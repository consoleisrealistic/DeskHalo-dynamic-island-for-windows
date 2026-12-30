import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    property double now: Date.now()
    readonly property var linked: crew.agents.filter(a => a.linked)
    readonly property var shown: crew.rows.concat(crew.past.slice(0, Math.max(0, 3 - crew.rows.length)))
    Timer { interval: 1000; repeat: true; running: r.visible && (crew.rows.length > 0 || crew.limits.length > 0); onTriggered: r.now = Date.now() }
    function span(a) { var d = Math.max(0, Math.floor((r.now / 1000) - a)); return d < 60 ? d + "s" : d < 3600 ? Math.floor(d / 60) + "m " + String(d % 60).padStart(2, "0") + "s" : Math.floor(d / 3600) + "h " + String(Math.floor(d % 3600 / 60)).padStart(2, "0") + "m" }

    Row {
        id: head
        x: 2
        y: 0
        spacing: 8
        T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("AI Agents"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: crew.live > 0
            width: lc.implicitWidth + 14
            height: 20
            radius: 10
            color: Qt.rgba(.19, .82, .35, .18)
            Row { id: lc; anchors.centerIn: parent; spacing: 5; Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: Ui.green; SequentialAnimation on opacity { loops: Animation.Infinite; running: crew.live > 0; NumberAnimation { to: .2; duration: 700 } NumberAnimation { to: 1; duration: 700 } } } T { text: crew.live + Ui.tr(" working"); color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone } }
        }
        T { anchors.verticalCenter: parent.verticalCenter; visible: !cfg.agon; text: Ui.tr("Monitoring is off"); color: Ui.orange; font.pixelSize: 11 }
    }
    Row {
        id: lims
        anchors.right: tools.left
        anchors.rightMargin: 6
        y: -1
        spacing: 6
        visible: cfg.aglimits
        Repeater {
            model: crew.limits
            Rectangle {
                id: lm
                required property var modelData
                readonly property var l: modelData
                function hue(p) { return p >= 90 ? Ui.red : p >= 75 ? Ui.orange : Ui.green }
                function remain(t) { var d = Math.max(0, Math.floor(t - r.now / 1000)); return d <= 0 ? "" : d < 3600 ? Math.max(1, Math.floor(d / 60)) + "m" : d < 86400 ? Math.floor(d / 3600) + "h " + Math.floor(d % 3600 / 60) + "m" : Math.floor(d / 86400) + "d " + Math.floor(d % 86400 / 3600) + "h" }
                height: 24
                width: lr.implicitWidth + 16
                radius: 12
                color: lma.containsMouse ? "#1e1e21" : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                border.width: 1
                border.color: "#26262a"
                Row {
                    id: lr
                    anchors.centerIn: parent
                    spacing: 7
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: lm.l.tint }
                    Repeater {
                        model: [["5h", lm.l.five], ["7d", lm.l.week]].filter(w => !!w[1])
                        Row {
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(parent.modelData[0]); color: Ui.faint; font.pixelSize: 11; font.weight: Font.Bold }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30; height: 4; radius: 2; color: "#26262a"
                                Rectangle { width: parent.width * Math.min(1, parent.parent.modelData[1].p / 100); height: parent.height; radius: 2; color: lm.hue(parent.parent.modelData[1].p); Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } }
                            }
                            T { anchors.verticalCenter: parent.verticalCenter; text: Math.round(parent.modelData[1].p) + "%"; color: lm.hue(parent.modelData[1].p); font.pixelSize: 11; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                        }
                    }
                }
                MouseArea { id: lma; anchors.fill: parent; hoverEnabled: true }
                Rectangle {
                    visible: lma.containsMouse
                    z: 10
                    y: parent.height + 6
                    anchors.right: parent.right
                    width: tip.implicitWidth + 18
                    height: tip.implicitHeight + 12
                    radius: 8
                    color: "#1e1e21"
                    border.width: 1
                    border.color: "#303035"
                    T { id: tip; anchors.centerIn: parent; font.pixelSize: 11; lineHeight: 1.25; text: lm.l.name + (lm.l.five ? "\n5-hour: " + Math.round(lm.l.five.p) + "% used" + (lm.remain(lm.l.five.r) ? Ui.tr(", resets in ") + lm.remain(lm.l.five.r) : "") : "") + (lm.l.week ? "\nWeekly: " + Math.round(lm.l.week.p) + "% used" + (lm.remain(lm.l.week.r) ? Ui.tr(", resets in ") + lm.remain(lm.l.week.r) : "") : "") }
                }
            }
        }
    }
    Row {
        id: tools
        anchors.right: parent.right
        y: -4
        Btn { n: "expand"; s: 30; i: 15; c: Ui.dim; onTap: crew.focus("", "") }
        Btn { n: "set"; s: 30; i: 15; c: Ui.dim; onTap: hub.act("prefs:agents") }
    }

    Rectangle {
        id: pb
        y: 30
        width: parent.width
        height: visible ? 56 : 0
        visible: crew.perms.length > 0
        radius: 12
        color: Qt.rgba(1, .84, .04, .12)
        border.width: 1
        border.color: Qt.rgba(1, .84, .04, .35)
        readonly property var p: crew.ask
        Bot { x: 10; anchors.verticalCenter: parent.verticalCenter; ini: pb.p.ini || "?"; tint: pb.p.tint || "#888"; d: 30; live: true; hue: "#ffd60a" }
        Column {
            x: 50
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 50 - pbb.width - 14
            T { width: parent.width; text: (pb.p.name || "") + Ui.tr(" needs permission") + (crew.perms.length > 1 ? "  ·  " + crew.perms.length + Ui.tr(" waiting") : ""); font.pixelSize: 12; font.weight: Font.Bold; color: "#ffd60a" }
            T { width: parent.width; text: (pb.p.op || "") + (pb.p.det ? ": " + pb.p.det.split("\n")[0] : ""); font.pixelSize: 11; color: Qt.rgba(1, 1, 1, .85); font.family: "Consolas" }
        }
        Row {
            id: pbb
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Chip { t: "Deny"; height: 28; pad: 18; c: Ui.red; bg: Ui.hov; onTap: crew.answer(pb.p.id, "deny") }
            Chip { t: "Allow"; height: 28; pad: 20; sel: true; c: Ui.green; onTap: crew.answer(pb.p.id, "allow") }
            Btn { n: "more"; s: 28; i: 14; c: Ui.dim; onTap: crew.focus(pb.p.key, "") }
        }
    }

    Flickable {
        id: fl
        y: pb.visible ? 94 : 32
        width: parent.width
        height: parent.height - y - (tk.visible ? 44 : 0)
        contentHeight: col.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width
            spacing: 6
            Repeater {
                model: r.shown
                Rectangle {
                    id: card
                    required property var modelData
                    readonly property var d: modelData
                    width: col.width
                    height: 64
                    radius: 12; scale: cm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    color: cm.containsMouse ? Ui.hov : Ui.card
                    opacity: d.live ? 1 : .62
                    Behavior on color { ColorAnimation { duration: 120 } }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: crew.focus(card.d.key, "") }
                    Bot { x: 12; anchors.verticalCenter: parent.verticalCenter; ini: card.d.ini; tint: card.d.tint; d: 34; live: card.d.busy; hue: card.d.hue }
                    Column {
                        x: 58
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 58 - 96
                        spacing: 2
                        Row {
                            spacing: 6
                            width: parent.width
                            T { id: nm; text: card.d.project; font.pixelSize: 13; font.weight: Font.Bold; width: Math.min(implicitWidth, parent.width - st.width - 12) }
                            Rectangle {
                                id: st
                                anchors.verticalCenter: parent.verticalCenter
                                width: sl.implicitWidth + 16
                                height: 17
                                radius: 8.5
                                color: Qt.rgba(Qt.color(card.d.hue).r, Qt.color(card.d.hue).g, Qt.color(card.d.hue).b, .18)
                                Row {
                                    id: sl
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: card.d.hue; SequentialAnimation on scale { running: card.d.busy; loops: Animation.Infinite; NumberAnimation { to: 1.7; duration: 500 } NumberAnimation { to: 1; duration: 500 } } }
                                    T { text: card.d.label; color: card.d.hue; font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone }
                                }
                            }
                        }
                        T { width: parent.width; text: card.d.name + "  ·  " + card.d.act; color: Qt.rgba(1, 1, 1, .82); font.pixelSize: 11 }
                        T { width: parent.width; visible: text !== ""; text: card.d.task || card.d.summary || ""; color: Ui.dim; font.pixelSize: 11 }
                    }
                    Column {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        T { anchors.right: parent.right; text: card.d.live ? r.span(card.d.start) : card.d.last; color: card.d.busy ? Ui.fg : Ui.dim; font.pixelSize: 11; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                        T { anchors.right: parent.right; visible: card.d.nfiles > 0; text: card.d.nfiles + (card.d.nfiles === 1 ? Ui.tr(" file") : Ui.tr(" files")); color: Ui.dim; font.pixelSize: 11 }
                        Row { anchors.right: parent.right; spacing: 4; visible: card.d.nfiles > 0; T { text: "+" + card.d.add; color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold } T { text: "−" + card.d.rem; color: Ui.red; font.pixelSize: 11; font.weight: Font.Bold } }
                    }
                }
            }
        }
    }

    Column {
        anchors.centerIn: fl
        width: 360
        spacing: 9
        visible: r.shown.length === 0
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 54
            height: 54
            radius: 16
            color: "#26262a"
            Ico { anchors.centerIn: parent; n: "bot"; s: 28; c: "#ffffff" }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: r.linked.length ? Ui.tr("No agents running") : Ui.tr("Watch your coding agents here"); font.pixelSize: 15; font.weight: Font.Bold }
        T {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: r.linked.length ? Ui.tr("Start ") + r.linked.map(a => a.name).slice(0, 3).join(", ") + Ui.tr(" and its work shows up here, with permission requests you can answer from DeskHalo.") : Ui.tr("Connect Claude Code, Codex, Cursor, Gemini CLI and more. DeskHalo never sees your keys and never approves anything on its own.")
            color: Ui.dim
            font.pixelSize: 12
        }
        Chip { anchors.horizontalCenter: parent.horizontalCenter; visible: !r.linked.length || !cfg.agon; t: cfg.agon ? Ui.tr("Connect agents") : Ui.tr("Turn monitoring on"); height: 32; sel: true; c: "#f2f2f4"; onTap: cfg.agon ? hub.act("prefs:agents") : cfg.agon = true }
    }

    Item {
        id: tk
        anchors.bottom: parent.bottom
        width: parent.width
        height: 34
        visible: crew.files.length > 0
        Ico { anchors.verticalCenter: parent.verticalCenter; n: "code"; s: 14; c: Ui.dim }
        ListView {
            x: 22
            width: parent.width - 22
            height: parent.height
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            model: crew.files
            boundsBehavior: Flickable.StopAtBounds
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 300 } NumberAnimation { property: "scale"; from: .7; to: 1; duration: 400; easing.type: Easing.OutBack } }
            delegate: Rectangle {
                required property var modelData
                width: fr.implicitWidth + 20
                height: 28
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                radius: 14; scale: fm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: fm.containsMouse ? Ui.hov : Ui.card; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Row {
                    id: fr
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: parent.parent.modelData.kind === "created" ? Ui.green : parent.parent.modelData.kind === "deleted" ? Ui.red : Ui.orange }
                    T { text: parent.parent.modelData.rel.split("/").pop(); font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
                    T { visible: parent.parent.modelData.add !== null && parent.parent.modelData.add !== undefined; text: "+" + parent.parent.modelData.add; color: Ui.green; font.pixelSize: 11; font.weight: Font.Bold }
                    T { visible: parent.parent.modelData.rem !== null && parent.parent.modelData.rem !== undefined; text: "−" + parent.parent.modelData.rem; color: Ui.red; font.pixelSize: 11; font.weight: Font.Bold }
                }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: crew.focus(parent.modelData.key, parent.modelData.k) }
            }
        }
    }
}
