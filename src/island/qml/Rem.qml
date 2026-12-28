import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    property int mode: 2
    property int day: 0
    property int hh: 9
    property int mm: 0
    property string rep: ""
    property real now: Date.now() / 1000
    Timer { interval: 30000; repeat: true; running: r.visible; onTriggered: r.now = Date.now() / 1000 }
    readonly property color acc: "#f2f2f4"
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    readonly property var whens: [["10 min", 600], ["30 min", 1800], ["1 hour", 3600], ["3 hours", 10800], ["Tonight", -1], ["Tomorrow", -2], ["Pick…", -3]]
    readonly property var open: rem.items.filter(x => !x.done)
    readonly property var gone: rem.items.filter(x => x.done)

    function at() {
        const n = new Date(), w = whens[mode][1]
        if (w > 0) return n.getTime() / 1000 + w
        if (w === -1) { const d = new Date(n.getFullYear(), n.getMonth(), n.getDate(), 20, 0, 0); if (d <= n) d.setDate(d.getDate() + 1); return d.getTime() / 1000 }
        if (w === -2) return new Date(n.getFullYear(), n.getMonth(), n.getDate() + 1, 9, 0, 0).getTime() / 1000
        return new Date(n.getFullYear(), n.getMonth(), n.getDate() + day, hh, mm, 0).getTime() / 1000
    }
    function nice(t) {
        const d = new Date(t * 1000), n = new Date()
        const dd = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(n.getFullYear(), n.getMonth(), n.getDate())) / 864e5)
        return (dd === 0 ? Ui.tr("Today") : dd === 1 ? Ui.tr("Tomorrow") : d.toLocaleDateString(Ui.loc, "ddd d MMM")) + " " + Qt.formatTime(d, cfg.h24 ? "HH:mm" : "h:mm AP")
    }
    function rel(w) { return w }
    function add() { if (q.text.trim()) { rem.add(q.text, at(), rep); q.text = ""; pop.restart() } }

    component Pill: Rectangle {
        id: pl
        property string t
        property bool on: false
        property color tint: r.acc
        signal tap()
        width: plt.implicitWidth + 20
        height: 26
        radius: 13; scale: pm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: on ? "#f2f2f4" : pm.containsMouse ? "#1e1e21" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        border.width: 1
        border.color: on ? "#f2f2f4" : r.line
        T { id: plt; anchors.centerIn: parent; text: Ui.tr(pl.t); font.pixelSize: 11; font.weight: Font.Bold; color: pl.on ? "#0d0d0f" : Ui.dim ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.tap() }
    }
    component Num: Rectangle {
        property int v: 0
        property int cap: 23
        property int jump: 1
        signal put(int v)
        width: 38
        height: 26
        radius: 8
        color: "#161618"
        T { anchors.centerIn: parent; text: Ui.two(parent.v); font.pixelSize: 12; font.weight: Font.Bold; font.features: { "tnum": 1 } }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.put((parent.v + parent.jump) % (parent.cap + 1))
            onWheel: (e) => parent.put((parent.v + (e.angleDelta.y > 0 ? parent.jump : -parent.jump) + parent.cap + 1) % (parent.cap + 1))
        }
    }

    Rectangle {
        id: comp
        width: parent.width
        height: r.mode === 6 ? 132 : 100
        radius: 16
        color: r.surf
        border.width: 1
        border.color: q.activeFocus ? Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .4) : r.line
        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        clip: true
        Rectangle {
            x: 8
            y: 8
            width: 28
            height: 28
            radius: 8
            color: Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .14)
            Ico { anchors.centerIn: parent; n: "bell"; s: 14; w: 2; c: r.acc }
            SequentialAnimation on rotation { id: pop; running: false; NumberAnimation { to: -16; duration: 70 } NumberAnimation { to: 14; duration: 90 } NumberAnimation { to: -8; duration: 80 } NumberAnimation { to: 0; duration: 90 } }
        }
        TextInput {
            id: q
            x: 46
            y: 14
            width: parent.width - 46 - 70
            color: Ui.fg
            font.pixelSize: 13
            clip: true
            selectByMouse: true
            selectionColor: Ui.blue
            maximumLength: 200
            onActiveFocusChanged: if (activeFocus) root.kb = true
            onAccepted: r.add()
            T { visible: !q.text; text: Ui.tr("Remind me to…"); color: Ui.faint; font.pixelSize: 13 }
        }
        MouseArea { x: 46; width: q.width; height: 40; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; q.forceActiveFocus(); e.accepted = false } }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 8
            width: 56
            height: 28
            radius: 8; scale: am.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            opacity: q.text.trim() ? 1 : .4
            color: am.containsMouse ? "#ffffff" : r.acc
            Behavior on color { ColorAnimation { duration: 140 } }
            T { anchors.centerIn: parent; text: Ui.tr("Add"); font.pixelSize: 12; font.weight: Font.Bold; color: "#000000" }
            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.add() }
        }
        Flickable {
            x: 8
            y: 44
            width: parent.width - 16
            height: 26
            contentWidth: wr.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: wr
                spacing: 4
                Repeater {
                    model: r.whens
                    Pill { required property var modelData; required property int index; t: modelData[0]; on: r.mode === index; onTap: r.mode = index }
                }
            }
        }
        Row {
            x: 8
            y: 74
            spacing: 4
            Repeater {
                model: [["Once", ""], ["Daily", "day"], ["Weekly", "week"]]
                Pill { required property var modelData; t: modelData[0]; height: 24; on: r.rep === modelData[1]; onTap: r.rep = modelData[1] }
            }
        }
        T { anchors.right: parent.right; anchors.rightMargin: 12; y: 78; text: "→ " + r.nice(r.at()); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim }
        Row {
            x: 8
            y: 102
            spacing: 6
            visible: r.mode === 6
            Pill { t: r.day === 0 ? Ui.tr("Today") : r.day === 1 ? Ui.tr("Tomorrow") : new Date(Date.now() + r.day * 864e5).toLocaleDateString(Ui.loc, "ddd d MMM"); on: true; tint: Ui.dim; onTap: r.day = (r.day + 1) % 15 }
            Num { v: r.hh; onPut: (v) => r.hh = v }
            T { text: ":"; anchors.verticalCenter: parent.verticalCenter; color: Ui.dim }
            Num { v: r.mm; cap: 59; jump: 5; onPut: (v) => r.mm = v }
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("click or scroll"); font.pixelSize: 11; color: Ui.faint }
        }
    }

    ListView {
        id: lv
        y: comp.height + 10
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 4
        model: r.open.concat(r.gone)
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool first: index === r.open.length && r.gone.length > 0
            width: lv.width
            height: row.height + (first ? 26 : 0)
            Item {
                visible: cell.first
                width: parent.width
                height: 26
                T { y: 8; text: Ui.cap(Ui.tr("DONE")); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint }
                T { anchors.right: parent.right; y: 6; text: Ui.tr("Clear"); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.dim; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: rem.sweep() } }
            }
            Rectangle {
                id: row
                y: cell.first ? 26 : 0
                readonly property var m: cell.modelData
                width: parent.width
                height: 46
                radius: 12
                color: rm.containsMouse ? "#161618" : r.surf
                Behavior on color { ColorAnimation { duration: 140 } }
                border.width: 1
                border.color: r.line
                opacity: row.m.done ? .55 : 1
                Rectangle {
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    radius: 14
                    color: row.m.done ? Ui.green : row.m.late ? Qt.rgba(1, .27, .23, .16) : "#26262a"
                    Ico { anchors.centerIn: parent; n: row.m.done ? "check" : "bell"; s: 12; w: 2.2; c: row.m.done ? "#000000" : row.m.late ? "#ff453a" : r.acc }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rem.done(row.m.id) }
                }
                Column {
                    x: 46
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 46 - (rm.containsMouse ? 96 : 12); Behavior on width { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    spacing: 2
                    T { width: parent.width; text: row.m.t; font.pixelSize: 13; font.weight: Font.DemiBold; font.strikeout: row.m.done; elide: Text.ElideRight }
                    Row {
                        spacing: 6
                        T { text: (row.m.late ? Ui.tr("Missed · ") : "") + row.m.w; font.pixelSize: 11; font.weight: Font.DemiBold; color: row.m.late ? "#ff453a" : Ui.dim }
                        Rectangle { visible: !!row.m.rep; width: rt.implicitWidth + 12; height: 15; radius: 7.5; color: "#26262a"; anchors.verticalCenter: parent.verticalCenter; T { id: rt; anchors.centerIn: parent; text: row.m.rep === "day" ? Ui.tr("Daily") : Ui.tr("Weekly"); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.blue } }
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    visible: rm.containsMouse
                    Btn { visible: !row.m.done; n: "timer"; s: 28; i: 12; c: Ui.dim; onTap: rem.snooze(row.m.id, 10) }
                    Btn { n: "check"; s: 28; i: 12; c: Ui.green; onTap: rem.done(row.m.id) }
                    Btn { n: "x"; s: 28; i: 11; c: Ui.dim; onTap: rem.rm(row.m.id) }
                }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton; z: -1 }
            }
        }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .96; to: 1; duration: 220; easing.type: Easing.OutCubic } }
        displaced: Transition { NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic } }
    }
    Column {
        anchors.horizontalCenter: lv.horizontalCenter
        y: lv.y + 34
        visible: rem.items.length === 0
        spacing: 6
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 44; height: 44; radius: 12; color: Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .1); Ico { anchors.centerIn: parent; n: "bell"; s: 19; w: 1.8; c: r.acc } }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Nothing to remember yet"); font.pixelSize: 13; font.weight: Font.Bold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Type above, pick when, and DeskHalo will tap you on the shoulder"); font.pixelSize: 11; color: Ui.faint }
    }
}
