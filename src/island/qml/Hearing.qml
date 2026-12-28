import QtQuick
import "."

// The round button of the song finder. It has a face for every state: calm and dark while it rests, coral for the sound of this PC,
// blue for the microphone, violet while it looks for the name, and the cover once the song is found.
Item {
    id: r
    property bool act: true
    readonly property bool on: tune.st === "pc" || tune.st === "mic"
    readonly property bool think: tune.st === "think"
    readonly property bool done: tune.st === "ok"
    readonly property bool miss: tune.st === "no"
    readonly property bool big: width > 60
    readonly property bool moves: act && cfg.anim && root.pace !== 2
    readonly property var looks: on ? (tune.mic ? ["#3aa8ff", "#5ee7ff"] : ["#ff5c7c", "#ffb057"]) : think ? ["#8b6cff", "#ff7bd5"] : done ? ["#2fd06a", "#8df0b0"] : miss ? ["#ff9f0a", "#ffd479"] : ["#6e6e78", "#a9a9b4"]
    property color c1: looks[0]
    property color c2: looks[1]
    Behavior on c1 { enabled: cfg.anim; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on c2 { enabled: cfg.anim; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    property real lv: tune.lv
    Behavior on lv { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

    ShaderEffect {
        id: skin
        anchors.centerIn: parent
        width: r.width * (r.big ? 1.9 : 1.72)
        height: width
        blending: true
        property real side: width
        property real core: r.width / 2
        property real phase: 0
        property real lvl: r.on ? r.lv : r.think ? .12 : 0
        property real live: r.on || r.think ? 1 : 0
        property real spin: r.think ? 1 : 0
        property real part: tune.part
        property color c1: r.c1
        property color c2: r.c2
        Behavior on live { enabled: cfg.anim; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on spin { enabled: cfg.anim; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        Behavior on part { NumberAnimation { duration: 260 } }
        fragmentShader: Qt.resolvedUrl("fx/ear.frag.qsb")
        UniformAnimator { target: skin; uniform: "phase"; from: 0; to: 1; duration: 24000; loops: Animation.Infinite; running: r.moves && r.visible }
    }
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        antialiasing: true
        gradient: Gradient {
            GradientStop { position: 0; color: r.on || r.think ? Qt.lighter(r.c1, 1.12) : "#2c2c32" }
            GradientStop { position: 1; color: r.on || r.think ? Qt.darker(r.c1, 1.28) : "#19191d" }
        }
        border.width: r.on || r.think ? 0 : 1
        border.color: r.miss ? Qt.rgba(1, .62, .04, .55) : r.done ? Qt.rgba(.18, .82, .42, .7) : Qt.rgba(1, 1, 1, .12)
        Pic { visible: r.done && r.big; anchors.fill: parent; anchors.margins: 5; rad: width / 2; src: r.done && r.big ? tune.song.p || "" : "" }
        Row {
            anchors.centerIn: parent
            visible: !(r.done && r.big && tune.song.p) && !(r.miss && r.big)
            spacing: Math.max(2, r.width * .045)
            Repeater {
                model: 5
                Rectangle {
                    id: bar
                    required property int index
                    readonly property real shape: [.45, .8, 1, .7, .5][index]
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(2, r.width * .055)
                    height: Math.max(width, r.width * .46 * shape * (r.on ? .28 + .72 * r.lv * [.8, 1, .9, 1.1, .75][index] : r.think ? .3 : .62))
                    radius: width / 2
                    color: r.on || r.think ? "#ffffff" : "#d6d6dc"
                    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                    SequentialAnimation on opacity {
                        running: r.think && r.moves
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) bar.opacity = 1
                        PauseAnimation { duration: bar.index * 110 }
                        NumberAnimation { to: .3; duration: 380; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 380; easing.type: Easing.InOutSine }
                        PauseAnimation { duration: (4 - bar.index) * 110 }
                    }
                }
            }
        }
        Ico { visible: r.miss && r.big; anchors.centerIn: parent; n: "redo"; s: r.width * .3; w: 1.9; c: r.c2 }
    }
    Rectangle {
        visible: r.done && r.big && !!tune.song.sure
        x: r.width * .72
        y: r.height * .72
        width: 34
        height: 34
        radius: 17
        color: "#2fd06a"
        border.width: 4
        border.color: "#141416"
        scale: visible ? 1 : 0
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
        Ico { anchors.centerIn: parent; n: "check"; s: 14; w: 3; c: "#06240f" }
    }
}
