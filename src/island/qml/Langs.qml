import QtQuick
import "."

Flow {
    id: g
    signal picked(string code)
    readonly property int cols: Math.max(2, Math.floor(width / 170))
    spacing: 6
    Repeater {
        model: [["", Ui.tr("Same as Windows"), ""]].concat(hub.langs)
        Rectangle {
            id: c
            required property var modelData
            readonly property bool on: modelData[0] === "" ? cfg.lang === "" : cfg.lang === modelData[0]
            objectName: "lang_" + modelData[0]
            width: (g.width - (g.cols - 1) * g.spacing) / g.cols
            height: 40
            radius: 10
            color: on ? "#f2f2f4" : m.containsMouse ? Ui.hov : "#1e1e21"
            Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 150 } }
            scale: m.pressed ? .97 : 1
            Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Column {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 24
                T { width: parent.width; horizontalAlignment: Text.AlignLeft; text: c.modelData[1]; font.pixelSize: 12; font.weight: Font.DemiBold; color: c.on ? "#0d0d0f" : Ui.fg }
                T { width: parent.width; horizontalAlignment: Text.AlignLeft; visible: text !== "" && text !== c.modelData[1]; text: c.modelData[2]; font.pixelSize: 11; color: c.on ? Ui.faint : Ui.dim }
            }
            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { const grid = g, k = c.modelData[0]; cfg.lang = k; grid.picked(k) } }
        }
    }
}
