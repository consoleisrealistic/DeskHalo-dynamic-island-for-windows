import QtQuick
import "."

// A quiet glyph button for the music screens: it grows a little under the pointer and dips when pressed.
Item {
    id: gl
    property string n
    property string tip
    property string dot
    property real u: 1
    property real s: 36
    property real i: 18
    property real w: 2
    property bool on: false
    property bool box: false
    property bool dis: false
    property color c: "#ffffff"
    signal tap()
    width: s * u
    height: width
    opacity: dis ? .35 : 1
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: gl.on ? "#ffffff" : Qt.rgba(1, 1, 1, gm.containsMouse ? .18 : gl.box ? .1 : 0)
        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
    Item {
        anchors.fill: parent
        scale: gm.pressed ? .8 : gm.containsMouse ? 1.08 : 1
        Behavior on scale { enabled: cfg.anim; SpringAnimation { spring: 5; damping: .32; epsilon: .002 } }
        Ico { anchors.centerIn: parent; n: gl.n; s: gl.i * gl.u; w: gl.w; c: gl.on ? "#0b0b0d" : gl.c }
        T { visible: gl.dot !== ""; anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: .5; anchors.verticalCenter: parent.verticalCenter; text: gl.dot; font.pixelSize: 8 * gl.u; font.weight: Font.Black; color: gl.on ? "#0b0b0d" : gl.c; elide: Text.ElideNone }
    }
    MouseArea { id: gm; anchors.fill: parent; enabled: !gl.dis; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gl.tap() }
}
