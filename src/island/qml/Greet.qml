import QtQuick
import QtQuick.Shapes
import "."

// Parts hide with opacity: inside DkClip a later change of visible does not reach the picture.
// The greeting's picture: a small sky that matches the hour. The sun comes up, stands, or goes down; at night a moon and stars.
Item {
    id: h
    property string say
    property real go: 1
    property bool play: false
    readonly property int part: say === "Good morning" ? 0 : say === "Good afternoon" ? 1 : say === "Good evening" ? 2 : 3
    readonly property bool night: part === 3
    readonly property color warm: ["#ffc46b", "#ffd84d", "#ff9d5c", "#b9c4ff"][part]
    readonly property var sky: [["#6fa8dc", "#ffd3a1"], ["#3f8fe0", "#a9d8f7"], ["#4b2a6b", "#ff8e5e"], ["#0f1538", "#3a3f7d"]][part]
    readonly property real k: 1 - Math.pow(1 - Math.min(1, go), 3)

    DkClip {
        anchors.fill: parent
        radius: h.width * .32
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: h.sky[0] } GradientStop { position: 1; color: h.sky[1] } } }
        // Sun, with a wide soft ring around it.
        Rectangle { opacity: h.night ? 0 : 1; anchors.centerIn: sun; width: sun.width * 1.85; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, .2); scale: .5 + .5 * h.k }
        Rectangle {
            id: sun
            opacity: h.night ? 0 : 1
            readonly property real rest: h.height * [.38, .2, .4][Math.min(2, h.part)]
            width: h.width * .4; height: width; radius: width / 2
            x: (h.width - width) / 2 - (1 - h.k) * h.width * .28
            y: h.part === 2 ? rest - (1 - h.k) * h.height * .45 : rest + (1 - h.k) * h.height * .6
            color: h.part === 2 ? "#ffd9a0" : "#fff3c4"
        }
        // Afternoon cloud
        Item {
            opacity: h.part === 1 ? 1 : 0
            x: h.width * .38 + (1 - h.k) * h.width * .6; y: h.height * .5
            Rectangle { x: 0; y: h.height * .1; width: h.width * .5; height: h.height * .17; radius: height / 2; color: "#ffffff" }
            Rectangle { x: h.width * .13; y: 0; width: h.width * .24; height: width; radius: width / 2; color: "#ffffff" }
        }
        // Hills in front, so the sun has something to rise from.
        Rectangle { opacity: h.part !== 1 ? 1 : 0; x: -h.width * .35; y: h.height * .7; width: h.width * 1.15; height: width; radius: width / 2; color: ["#4f7f6b", "", "#3a1f52", "#161a40"][h.part] || "#000000" }
        Rectangle { opacity: h.part !== 1 ? 1 : 0; x: h.width * .3; y: h.height * .77; width: h.width * 1.1; height: width; radius: width / 2; color: ["#3c6656", "", "#2a1540", "#0d1030"][h.part] || "#000000" }
        // Moon
        Shape {
            opacity: h.night ? 1 : 0
            x: h.width * .3; y: h.height * .14 + (1 - h.k) * h.height * .5
            width: 24; height: 24
            scale: h.width / 44; transformOrigin: Item.TopLeft
            rotation: -30 * (1 - h.k)
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: "#fdf6dc"; PathSvg { path: "M13 1.5A9.5 9.5 0 1 0 20 15.5A8 8 0 0 1 13 1.5Z" } }
        }
        Repeater {
            model: [[.16, .2, 2.4], [.8, .16, 2], [.84, .48, 2.6], [.2, .52, 1.8], [.56, .1, 1.6]]
            Rectangle {
                id: st
                required property var modelData
                required property int index
                readonly property bool on: h.night || (h.part === 2 && index < 2)
                x: h.width * modelData[0]; y: h.height * modelData[1]
                width: modelData[2]; height: width; radius: width / 2
                color: "#ffffff"
                opacity: !on ? 0 : Math.max(0, h.k * 1.6 - .5 - index * .08)
                SequentialAnimation on scale {
                    running: h.play && st.on
                    loops: Animation.Infinite
                    PauseAnimation { duration: 260 * (st.index + 1) }
                    NumberAnimation { to: .35; duration: 420; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.25; duration: 420; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 200 }
                }
            }
        }
    }
}
