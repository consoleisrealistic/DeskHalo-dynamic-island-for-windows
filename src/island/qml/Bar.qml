import QtQuick
import QtQuick.Window
import "."

Item {
    id: r
    property real v: 0
    property real pv: 0
    property color c: Ui.fg
    property real h: 5
    property int glide: 260
    property bool live: true
    readonly property bool held: ma.pressed
    readonly property real sv: held ? pv : v
    signal moved(real v)
    signal done(real v)
    height: 18

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: r.live && (ma.containsMouse || ma.pressed) ? r.h + 3 : r.h
        radius: height / 2
        color: Qt.rgba(1, 1, 1, .16)
        Behavior on height { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Rectangle {
            width: r.sv <= 0 ? 0 : Math.max(height, parent.width * Math.min(1, r.sv))
            height: parent.height
            radius: height / 2
            color: r.c
            Behavior on width { enabled: r.visible && r.glide > 0 && !r.held && (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: r.glide } }
            Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 400 } }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: r.live
        hoverEnabled: true
        preventStealing: true
        function f(x) { return Math.max(0, Math.min(1, x / width)) }
        onPressed: (e) => { r.pv = f(e.x); r.moved(r.pv) }
        onPositionChanged: (e) => { if (pressed) { r.pv = f(e.x); r.moved(r.pv) } }
        onReleased: r.done(r.pv)
        onWheel: (e) => { var n = Math.max(0, Math.min(1, r.v + (e.angleDelta.y > 0 ? .04 : -.04))); r.moved(n); r.done(n) }
    }
}
