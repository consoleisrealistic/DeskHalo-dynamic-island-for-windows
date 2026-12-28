import QtQuick
import "."

// The card that greets you after some time away.
Item {
    id: r
    anchors.fill: parent
    property bool act: false
    readonly property var rows: back.rows
    readonly property real hh: 62 + Math.max(1, rows.length) * 40 + 8
    property real go: 1
    onActChanged: if (act) { if (cfg.anim) come.restart(); else go = 1; gone.restart() }
    NumberAnimation { id: come; target: r; property: "go"; from: 0; to: 1; duration: 900 }
    function soft(a) { const t = Math.max(0, Math.min(1, (go - a) / .45)); return 1 - Math.pow(1 - t, 3) }
    // It leaves by itself, but not from under the pointer.
    Timer { id: gone; interval: 14000; running: r.act && !root.hov; onTriggered: back.close() }
    MouseArea { anchors.fill: parent; onClicked: {} }
    Rectangle {
        x: 16; y: 14; width: 36; height: 36; radius: 12
        color: "#2a2a2e"
        scale: .7 + .3 * r.soft(0)
        T { anchors.centerIn: parent; text: "👋"; font.pixelSize: 19; font.family: "Segoe UI Emoji"; elide: Text.ElideNone; rotation: 0
            SequentialAnimation on rotation { running: r.act && cfg.anim; loops: 2; PauseAnimation { duration: 260 } NumberAnimation { to: 18; duration: 130 } NumberAnimation { to: -12; duration: 200 } NumberAnimation { to: 12; duration: 180 } NumberAnimation { to: 0; duration: 140 } } }
    }
    T { x: 64; y: 14; width: parent.width - 110; text: Ui.tr("Welcome back"); font.pixelSize: 15; font.weight: Font.Bold; opacity: r.soft(.05) }
    T { x: 64; y: 33; width: parent.width - 110; text: Ui.tr("You were away for ") + (back.mins >= 60 ? Math.floor(back.mins / 60) + Ui.tr(" h ") + (back.mins % 60 ? back.mins % 60 + Ui.tr(" min") : "") : back.mins + Ui.tr(" min")); font.pixelSize: 12; color: Ui.dim; opacity: r.soft(.1) }
    Btn { anchors.right: parent.right; anchors.rightMargin: 12; y: 16; n: "x"; s: 28; i: 11; c: Ui.dim; objectName: "backClose"; onTap: back.close() }
    Column {
        x: 8; y: 60
        width: parent.width - 16
        Repeater {
            model: r.rows
            Rectangle {
                id: bw
                required property var modelData
                required property int index
                width: parent.width
                height: 40
                radius: 12
                color: bm.containsMouse ? Ui.hov : "transparent"
                Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 120 } }
                opacity: r.soft(.16 + index * .09)
                transform: Translate { y: (1 - bw.opacity) * 10 }
                Rectangle { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 9; color: Qt.alpha(bw.modelData.c, .18); Ico { anchors.centerIn: parent; n: bw.modelData.ic; s: 14; w: 2; c: bw.modelData.c } }
                T { id: bt; x: 48; anchors.verticalCenter: parent.verticalCenter; text: (bw.modelData.n ? bw.modelData.n + " " : "") + Ui.tr(bw.modelData.t); font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideNone }
                T { x: bt.x + bt.width + 12; width: parent.width - x - 14; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: bw.modelData.d; font.pixelSize: 12; color: Ui.dim }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { back.close(); root.open(bw.modelData.go) } }
            }
        }
    }
}
