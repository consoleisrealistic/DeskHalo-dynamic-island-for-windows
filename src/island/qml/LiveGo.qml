import QtQuick
import "."

// Part of the Live page: colours come from the page itself (id li).
Rectangle {
    id: gb
    property string t
    property bool solid: true
    signal tap()
    width: Math.max(64, gt.implicitWidth + 30)
    height: 36
    radius: height / 2
    scale: gm.pressed ? .95 : 1
    color: solid ? (gm.containsMouse ? Qt.lighter(li.tint, 1.12) : li.tint) : gm.containsMouse ? li.high : li.surf
    Behavior on scale { enabled: li.motion; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on color { enabled: li.motion; ColorAnimation { duration: 160 } }
    T { id: gt; anchors.centerIn: parent; text: Ui.tr(gb.t); font.pixelSize: 13; font.weight: Font.DemiBold; color: gb.solid ? li.ink : Ui.fg; elide: Text.ElideNone }
    MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gb.tap() }
}
