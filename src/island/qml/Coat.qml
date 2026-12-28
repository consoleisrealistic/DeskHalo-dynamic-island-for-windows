import QtQuick
import "."
import "pets.js" as Pets

// One colour of the coat, as a small two-tone ball.
Item {
    id: c
    property int kind: 0
    property int at: 0
    property bool on: false
    signal tap()
    readonly property var co: Pets.coat(kind, at)
    width: 34
    height: 34
    Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 2; border.color: "#ffffff"; opacity: c.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
    Rectangle {
        anchors.centerIn: parent
        width: 26; height: 26; radius: 13
        rotation: 35
        scale: cm.pressed ? .9 : cm.containsMouse && !c.on ? 1.08 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        gradient: Gradient {
            GradientStop { position: 0; color: c.co[1] }
            GradientStop { position: .56; color: c.co[1] }
            GradientStop { position: .60; color: c.co[2] }
            GradientStop { position: 1; color: c.co[2] }
        }
    }
    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.tap() }
}
