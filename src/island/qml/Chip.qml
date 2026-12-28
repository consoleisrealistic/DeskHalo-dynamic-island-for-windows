import QtQuick
import QtQuick.Window
import "."

Item {
    id: r
    property string t
    property color c: Ui.fg
    property color bg: Ui.card
    property bool sel: false
    property real pad: 24
    property real fs: 12
    signal tap()
    width: lb.implicitWidth + pad
    height: 30
    Item {
        anchors.fill: parent
        scale: ma.pressed ? .96 : 1
        Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: r.sel ? r.c : ma.containsMouse ? Ui.hov : r.bg
            Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 140 } }
        }
        T { id: lb; anchors.centerIn: parent; text: Ui.tr(r.t); color: r.sel ? "#000000" : r.c; font.pixelSize: r.fs; font.weight: Font.DemiBold }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.tap() }
}
