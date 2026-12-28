import QtQuick
import "."

// A scoreboard for one match, and the other matches beside it.
Item {
    id: r
    property string sf: "all"
    property string selid: ""
    readonly property var all: live.scores
    readonly property var shown: all.filter(x => sf === "all" || (sf === "live" ? x.st === "in" : x.sp === sf))
    readonly property var hero: live.pinned && live.pinned.id ? live.pinned : (all.find(x => x.st === "in") || null)
    readonly property var cur: shown.find(x => x.id === selid) || (hero && shown.find(x => x.id === hero.id)) || shown[0] || null
    function when(m) {
        if (m.st !== "pre" || !m.t) return m.d || m.lg || ""
        const d = new Date(m.t), n = new Date()
        const t = d.toLocaleTimeString(Ui.loc, cfg.h24 ? "HH:mm" : "h:mm ap")
        return d.toDateString() === n.toDateString() ? Ui.tr("Today ") + t : new Date(n.getTime() + 864e5).toDateString() === d.toDateString() ? Ui.tr("Tomorrow ") + t : d.toLocaleString(Ui.loc, "ddd d MMM, ") + t
    }
    function stage(m) { return m.st === "in" ? Ui.tr("Live") : m.st === "post" ? Ui.tr("Final") : Ui.tr("Upcoming") }

    component Pulse: Item {
        width: 8; height: 8
        Rectangle { id: pu; anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Ui.red; opacity: 0; ParallelAnimation { running: li.motion && pu.visible; loops: Animation.Infinite; NumberAnimation { target: pu; property: "scale"; from: 1; to: 2.6; duration: 1500; easing.type: Easing.OutCubic } NumberAnimation { target: pu; property: "opacity"; from: .6; to: 0; duration: 1500 } } }
        Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: Ui.red }
    }
    component Num: T {
        id: nu
        font.weight: Font.Bold
        property string held
        onTextChanged: () => { if (held !== "" && held !== nu.text && li.motion) bump.restart(); held = nu.text }
        SequentialAnimation { id: bump; NumberAnimation { target: nu; property: "scale"; to: 1.28; duration: 140; easing.type: Easing.OutCubic } NumberAnimation { target: nu; property: "scale"; to: 1; duration: 420; easing.type: Easing.OutBack } }
    }

    Rectangle {
        id: board
        visible: !!r.cur
        width: 400
        height: parent.height
        radius: 20
        color: li.surf
        property var m: ({})
        readonly property bool foot: m.sp === "soccer"
        readonly property bool on: m.st !== "pre"
        readonly property var next: r.cur
        // Another match slides in; a new score in the same match only bumps the number.
        onNextChanged: {
            if (!next) return
            if (m.id && next.id !== m.id && li.motion) swap.restart()
            else m = next
        }
        Component.onCompleted: if (next) m = next
        SequentialAnimation {
            id: swap
            ParallelAnimation { NumberAnimation { target: face; property: "opacity"; to: 0; duration: 110 } NumberAnimation { target: face; property: "scale"; to: .97; duration: 110 } }
            ScriptAction { script: board.m = board.next || ({}) }
            ParallelAnimation { NumberAnimation { target: face; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic } NumberAnimation { target: face; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutQuint } }
        }
        Item {
            id: face
            anchors.fill: parent
            Row {
                x: 20; y: 18
                spacing: 8
                Pulse { visible: board.m.st === "in"; anchors.verticalCenter: parent.verticalCenter }
                T { anchors.verticalCenter: parent.verticalCenter; text: r.stage(board.m); font.pixelSize: 12; font.weight: Font.DemiBold; color: board.m.st === "in" ? Ui.red : Ui.dim; elide: Text.ElideNone }
                T { anchors.verticalCenter: parent.verticalCenter; text: board.m.lg || ""; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
            }
            Repeater {
                model: ["a", "b"]
                Column {
                    required property string modelData
                    required property int index
                    x: index ? board.width - width - 20 : 20
                    y: 52
                    width: 116
                    spacing: 8
                    Badge { anchors.horizontalCenter: parent.horizontalCenter; d: 68; u: board.m["l" + parent.modelData] || ""; bg: board.m["g" + parent.modelData] || ""; t: board.m[parent.modelData] || ""; c: li.hue(t) }
                    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: board.m[parent.modelData + "n"] || board.m[parent.modelData] || ""; font.pixelSize: 13; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2 }
                }
            }
            Num { visible: board.foot && board.on; anchors.horizontalCenter: parent.horizontalCenter; y: 58; text: (board.m.sa || "0") + " – " + (board.m.sb || "0"); font.pixelSize: 44; elide: Text.ElideNone }
            Column {
                visible: !board.foot && board.on
                anchors.horizontalCenter: parent.horizontalCenter
                y: 54
                Num { anchors.horizontalCenter: parent.horizontalCenter; text: board.m.sa || Ui.tr("Yet to bat"); font.pixelSize: board.m.sa ? 27 : 13; elide: Text.ElideNone }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: "vs"; font.pixelSize: 11; color: Ui.dim; elide: Text.ElideNone }
                Num { anchors.horizontalCenter: parent.horizontalCenter; text: board.m.sb || Ui.tr("Yet to bat"); font.pixelSize: board.m.sb ? 27 : 13; elide: Text.ElideNone }
            }
            T { visible: !board.on; anchors.horizontalCenter: parent.horizontalCenter; y: 74; text: "vs"; font.pixelSize: 20; font.weight: Font.DemiBold; color: Ui.dim; elide: Text.ElideNone }
            // How far a football match has come
            Rectangle {
                readonly property int min: board.foot && board.m.st === "in" ? parseInt(board.m.d) || 0 : 0
                visible: min > 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: 122
                width: 96; height: 4; radius: 2
                color: li.high
                Rectangle { width: Math.min(1, parent.min / 90) * parent.width; height: 4; radius: 2; color: li.tint; Behavior on width { enabled: li.motion; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } } }
            }
            T { x: 20; y: board.height - 88; width: board.width - 40; horizontalAlignment: Text.AlignHCenter; text: r.when(board.m); font.pixelSize: 14; font.weight: Font.DemiBold; color: board.m.st === "in" ? li.tint : Ui.dim }
            LiveGo {
                anchors.horizontalCenter: parent.horizontalCenter
                y: board.height - 54
                solid: live.pin !== board.m.id
                t: live.pin === board.m.id ? "Pinned to island" : "Pin to island"
                onTap: live.pinscore(board.m.id)
            }
        }
    }

    Item {
        visible: r.all.length > 0
        x: board.width + 16
        width: parent.width - x
        height: parent.height
        Row {
            spacing: 4
            Repeater {
                model: [["all", "All"], ["live", "Live"], ["cricket", "Cricket"], ["soccer", "Football"]]
                Rectangle {
                    id: fc
                    required property var modelData
                    readonly property bool sel: r.sf === modelData[0]
                    width: fct.implicitWidth + 20
                    height: 28
                    radius: 14
                    color: sel ? li.high : fcm.containsMouse ? li.surf : "transparent"
                    Behavior on color { enabled: li.motion; ColorAnimation { duration: 140 } }
                    T { id: fct; anchors.centerIn: parent; text: Ui.tr(fc.modelData[1]); font.pixelSize: 12; font.weight: Font.DemiBold; color: fc.sel ? li.tint : Ui.dim; elide: Text.ElideNone }
                    MouseArea { id: fcm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.sf = fc.modelData[0] }
                }
            }
        }
        ListView {
            id: ml
            y: 38
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: r.shown
            delegate: Rectangle {
                id: sc
                required property var modelData
                required property int index
                readonly property var m: modelData
                readonly property bool on: !!r.cur && r.cur.id === m.id
                width: ml.width
                height: 62
                radius: 14
                color: on ? li.high : cm.containsMouse ? Qt.rgba(1, 1, 1, .08) : li.surf
                scale: cm.pressed ? .98 : 1
                Behavior on color { enabled: li.motion; ColorAnimation { duration: 160 } }
                Behavior on scale { enabled: li.motion; NumberAnimation { duration: 120 } }
                Rectangle { x: 0; anchors.verticalCenter: parent.verticalCenter; width: 3; radius: 1.5; height: sc.on ? 30 : 0; color: li.tint; Behavior on height { enabled: li.motion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
                Column {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: ["a", "b"]
                        Item {
                            required property string modelData
                            width: sc.width - 100
                            height: 22
                            Badge { y: 0; d: 22; u: sc.m["l" + parent.modelData] || ""; bg: sc.m["g" + parent.modelData] || ""; t: sc.m[parent.modelData] || ""; c: li.hue(t) }
                            T { x: 28; width: parent.width - 28 - sco.width - 6; anchors.verticalCenter: parent.verticalCenter; text: sc.m[parent.modelData] || ""; font.pixelSize: 13; font.weight: Font.DemiBold }
                            T { id: sco; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: sc.m["s" + parent.modelData] || (sc.m.st === "pre" ? "" : "–"); font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone }
                        }
                    }
                }
                Column {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 62
                    spacing: 3
                    T { width: parent.width; horizontalAlignment: Text.AlignRight; text: r.stage(sc.m); font.pixelSize: 11; font.weight: Font.DemiBold; color: sc.m.st === "in" ? Ui.red : Ui.dim }
                    T { width: parent.width; horizontalAlignment: Text.AlignRight; text: sc.m.lg || ""; font.pixelSize: 11; color: Ui.dim }
                }
                Ico { visible: live.pin === sc.m.id; anchors.right: parent.right; anchors.rightMargin: 4; y: 4; n: "pin"; s: 10; w: 2; c: li.tint }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.selid = sc.m.id }
            }
        }
        T { visible: !r.shown.length; y: 84; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Nothing here right now"); font.pixelSize: 13; color: Ui.dim }
    }
    LiveEmpty { visible: !r.all.length; anchors.centerIn: parent; anchors.verticalCenterOffset: -14; n: "ball"; t: cfg.lscore ? "No matches right now" : "Scores are off"; d: cfg.lscore ? "Live cricket and football show up here. Pin one to keep it in the island." : "Turn them on in Settings › Live" }
}
