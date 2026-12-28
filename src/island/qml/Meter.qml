import QtQuick

// A thin filled line.
Rectangle {
    id: m
    property real v: 0
    property color a: "#ffffff"
    property color b: a
    height: 6
    radius: 3
    color: "#232327"
    Rectangle {
        width: Math.max(m.v > 0 ? 6 : 0, m.width * Math.min(1, m.v))
        height: parent.height
        radius: 3
        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: m.a } GradientStop { position: 1; color: m.b } }
        Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    }
}
