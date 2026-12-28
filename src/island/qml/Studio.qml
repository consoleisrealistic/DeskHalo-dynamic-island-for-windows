import QtQuick
import QtQuick.Effects
import "."

Item {
    id: w
    signal quit()
    property real k: 0
    property bool closing: false
    readonly property real fw: Math.min(width - 64, 1600)
    readonly property real fh: height - 96
    readonly property real top0: 8 * cfg.scale
    Component.onCompleted: grow.start()
    function close() { if (closing) return; closing = true; shrink.start() }

    NumberAnimation { id: grow; target: w; property: "k"; from: 0; to: 1; duration: 620; easing.type: Easing.OutBack; easing.overshoot: .7 }
    SequentialAnimation {
        id: shrink
        NumberAnimation { target: w; property: "k"; to: 0; duration: 340; easing.type: Easing.InCubic }
        ScriptAction { script: w.quit() }
    }

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: .58 * Math.min(1, w.k) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: (m) => { if (m.y < shell.y || m.y > shell.y + shell.height || m.x < shell.x || m.x > shell.x + shell.width) w.close() } }

    Item {
        id: shell
        readonly property real kk: Math.max(0, w.k)
        width: 210 + (w.fw - 210) * kk
        height: 36 + (w.fh - 36) * kk
        x: (w.width - width) / 2
        y: w.top0 + (64 - w.top0) * Math.min(1, kk)
        RectangularShadow { anchors.fill: parent; radius: mk.radius; blur: 70; spread: 4; color: "#000000"; opacity: .7 * Math.min(1, w.k) }
        RectangularShadow { anchors.fill: parent; radius: mk.radius; blur: 50; color: media.accent; opacity: .16 * Math.min(1, w.k) }
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: mk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
            Rectangle { anchors.fill: parent; color: "#0d0d0f" }
            Edit {
                id: ed
                objectName: "ed"
                width: w.fw
                height: w.fh
                x: (shell.width - width) / 2
                opacity: Math.max(0, Math.min(1, (w.k - .35) / .5))
                onQuit: w.close()
            }
        }
        Rectangle { id: mk; anchors.fill: parent; radius: 18 + 18 * (1 - Math.min(1, w.k)); visible: false; layer.enabled: true; layer.smooth: true }
        Rectangle { anchors.fill: parent; radius: mk.radius; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .09) }
    }
}
