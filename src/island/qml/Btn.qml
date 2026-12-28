import QtQuick
import QtQuick.Window
import "."

Item {
    id: r
    property string n
    property real s: 34
    property real i: 16
    property color c: Ui.fg
    property color bg: "transparent"
    property color hi: Ui.fg
    property bool sel: false
    property bool dis: false
    signal tap()
    width: s
    height: s
    opacity: dis ? .3 : 1
    scale: ma.pressed ? .86 : 1
    Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); SpringAnimation { spring: 6; damping: .35; epsilon: .001 } }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: r.sel ? r.hi : ma.containsMouse ? Ui.hov : r.bg
        Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 140 } }
    }
    Ico { anchors.centerIn: parent; n: r.n; s: r.i; c: r.sel ? "#000000" : r.c }
    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: !r.dis
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: r.tap()
    }
}
