import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: face
    implicitWidth: 36
    implicitHeight: 26
    width: implicitWidth
    height: implicitHeight

    property string character: "classic"
    property point direction: Qt.point(0, 0)
    property real lid: 1
    property bool animateGaze: false
    readonly property var style: EyeCharacters.get(character)
    readonly property string kind: style.id
    readonly property bool ears: kind === "cat" || kind === "bunny" || kind === "fox"
    readonly property bool cheeks: kind === "mochi" || kind === "bunny" || kind === "frog" || kind === "fox"
    readonly property real eyeHeight: kind === "sleepy" ? 7 : kind === "classic" ? 16 : kind === "bunny" ? 12 : 11

    Rectangle {
        visible: face.kind === "ghost" || face.kind === "robot"
        x: 2; y: 7
        width: 32; height: 14
        radius: face.kind === "robot" ? 5 : 7
        color: Qt.alpha(face.style.accent, face.kind === "robot" ? .13 : .22)
        border.color: Qt.alpha(face.style.accent, .55)
    }

    Shape {
        visible: face.ears
        ShapePath {
            fillColor: face.style.accent
            strokeColor: "transparent"
            PathSvg {
                path: face.kind === "bunny"
                      ? "M 5 9 C 3 5 3 1 6 1 C 9 1 10 5 10 8 Z M 26 8 C 26 5 27 1 30 1 C 33 1 33 5 31 9 Z"
                      : face.kind === "fox"
                        ? "M 2 10 L 2 2 L 13 7 Z M 23 7 L 34 2 L 34 10 Z"
                        : "M 4 10 L 4 2 L 13 8 Z M 23 8 L 32 2 L 32 10 Z"
            }
        }
    }

    Repeater {
        model: 2
        Rectangle {
            id: eye
            required property int index
            width: face.kind === "classic" ? 13 : face.kind === "robot" ? 9 : 11
            height: face.eyeHeight
            x: index === 0 ? 9 - width / 2 : 26 - width / 2
            y: (26 - height) / 2 + (face.kind === "bunny" || face.ears ? 2 : 0)
            radius: face.kind === "robot" ? 2 : Math.min(width, height) / 2
            rotation: face.kind === "fox" ? (index === 0 ? 16 : -16)
                      : face.kind === "cat" ? (index === 0 ? -13 : 13) : 0
            color: face.style.fill
            transform: Scale { origin.y: eye.height / 2; yScale: face.lid }

            Rectangle {
                id: pupil
                readonly property real gain: face.kind === "classic" ? 2.8 : 2.0
                width: face.kind === "cat" || face.kind === "fox" ? 3
                       : face.kind === "robot" ? 4 : face.kind === "classic" ? 6.5 : 5
                height: face.kind === "cat" || face.kind === "fox" ? 7 : face.kind === "sleepy" ? 3 : width
                radius: face.kind === "robot" ? 1 : width / 2
                x: (parent.width - width) / 2 + face.direction.x * gain
                y: (parent.height - height) / 2 + face.direction.y * gain
                color: face.style.pupil
                Behavior on x { enabled: face.animateGaze; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: face.animateGaze; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Rectangle {
                    visible: face.kind === "mochi" || face.kind === "frog" || face.kind === "bunny"
                    x: width * .45; y: 1
                    width: 1.5; height: width; radius: width / 2
                    color: "#ffffff"
                }
            }
        }
    }

    Rectangle {
        visible: face.kind === "robot"
        x: 17; y: 3
        width: 2; height: 5; radius: 1
        color: face.style.accent
        Rectangle { x: -1; y: -1; width: 4; height: 3; radius: 1.5; color: "#c9fbff" }
    }

    Shape {
        visible: face.kind === "star" || face.kind === "sleepy" || face.kind === "ghost"
        ShapePath {
            fillColor: face.style.accent
            strokeColor: "transparent"
            PathSvg {
                path: face.kind === "star"
                      ? "M 17 1 L 18.2 4 L 21 5 L 18.2 6 L 17 9 L 15.8 6 L 13 5 L 15.8 4 Z M 32 19 L 33 21 L 35 22 L 33 23 L 32 25 L 31 23 L 29 22 L 31 21 Z"
                      : face.kind === "sleepy"
                        ? "M 17 1 C 14 3 16 7 20 6 C 18 10 13 8 13 5 C 13 3 15 1 17 1 Z"
                        : "M 3 18 C 7 22 7 18 11 21 C 14 24 17 21 19 21 C 22 21 25 24 28 21 C 31 18 32 22 34 18 C 34 23 31 25 28 24 C 24 23 21 26 18 24 C 15 23 12 26 9 24 C 5 23 3 24 3 18 Z"
            }
        }
    }

    Repeater {
        model: face.cheeks ? 2 : 0
        Rectangle {
            required property int index
            x: index ? 31 : 0; y: 19
            width: 4; height: 2.5; radius: 1.25
            color: face.kind === "frog" ? "#ffa996" : face.style.accent
        }
    }

    Shape {
        visible: face.kind === "mochi" || face.kind === "bunny" || face.kind === "frog" || face.kind === "fox"
        ShapePath {
            fillColor: "transparent"
            strokeColor: face.style.accent
            strokeWidth: 1.15
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M 14 19 Q 16 22 18 19 Q 20 22 22 19" }
        }
    }
}
