import QtQuick
import QtQuick.Window
import "."

Item {
    id: r
    property bool v: false
    // What the switch shows. It flips the moment you click; the real setting follows once the slide is done,
    // so saving and re-layout never land in the middle of the animation.
    property bool shown: v
    readonly property bool motion: typeof cfg === "undefined" || cfg.anim !== false
    signal flip(bool v)
    width: 46
    height: 26
    activeFocusOnTab: true
    Keys.onSpacePressed: r.toggle()
    onVChanged: { commit.stop(); r.shown = r.v }

    function toggle() {
        r.shown = !r.shown
        if (r.motion)
            commit.restart()
        else
            r.send()
    }
    function send() {
        if (r.shown !== r.v)
            r.flip(r.shown)
        Qt.callLater(() => { if (!commit.running) r.shown = r.v })
    }
    Timer { id: commit; interval: 380; onTriggered: r.send() }

    // One value runs the whole switch. The front of the knob leaves first and the back catches up,
    // so it stretches like a drop on the way, and presses softly against the wall when it lands.
    property real p: shown ? 1 : 0
    Behavior on p { enabled: r.motion; NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
    readonly property real run: width - 26
    readonly property real a: Math.max(0, p > 0 ? p * p : 0)
    readonly property real b: Math.min(1, 1 - (1 - p) * Math.abs(1 - p))
    readonly property real lean: Math.max(0, b - a)
    readonly property real c: Math.max(0, Math.min(1, p))

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: ma.containsMouse ? "#45454c" : "#38383e"
        Behavior on color { enabled: r.motion; ColorAnimation { duration: 160 } }
    }
    // The green is pulled across by the knob instead of fading in everywhere.
    Rectangle {
        width: Math.min(r.width, knob.x + knob.width + 3)
        height: r.height
        radius: height / 2
        opacity: Math.min(1, r.c * 2.6)
        gradient: Gradient {
            GradientStop { position: 0; color: "#3be066" }
            GradientStop { position: 1; color: "#27b84c" }
        }
    }
    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: height / 2; color: "transparent"; border.width: 2; border.color: Qt.rgba(1, 1, 1, .55); visible: r.activeFocus }
    Rectangle {
        id: knob
        property real grow: ma.pressed ? 4 : 0
        Behavior on grow { enabled: r.motion; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        readonly property real l: 3 + r.run * Math.min(1.12, r.a) - grow * r.c
        readonly property real e: 23 + r.run * Math.max(-.12, r.b) + grow * (1 - r.c)
        x: l
        width: Math.max(14, e - l)
        height: 20 - 4 * r.lean
        y: (r.height - height) / 2
        radius: height / 2
        color: "#ffffff"
        antialiasing: true
        Ico {
            anchors.centerIn: parent
            n: "check"
            s: 11
            w: 3
            c: "#1fa845"
            opacity: Math.max(0, r.c * 2.5 - 1.5)
            scale: .4 + .6 * opacity
            visible: opacity > 0
        }
    }
    MouseArea { id: ma; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.toggle() }
}
