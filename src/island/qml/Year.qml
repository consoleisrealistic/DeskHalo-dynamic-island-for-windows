import QtQuick
import "."

// The last minute of the year in the pill, and the wishes that wait until somebody closes them.
Item {
    id: r
    anchors.fill: parent
    property bool act: false
    readonly property bool card: newyear.st === "card"
    readonly property bool near: newyear.st === "count" && newyear.left <= 10
    readonly property real ww: card ? 456 : near ? 224 : 232
    readonly property real hh: card ? 138 : near ? 104 : 34
    readonly property color gold: "#ffce73"
    property real go: 1
    property bool played: false
    readonly property bool on: act && card
    onOnChanged: if (on && !played) { played = true; if (cfg.anim) { come.restart(); fire.active = true } else go = 1 }
    NumberAnimation { id: come; target: r; property: "go"; from: 0; to: 1; duration: 2400 }
    function soft(a, b) { const t = Math.max(0, Math.min(1, (go - a) / (b - a))); return 1 - Math.pow(1 - t, 3) }

    // The long part of the minute: a line of text. The last ten seconds: one big number.
    Item {
        anchors.fill: parent
        visible: newyear.st === "count"
        T { x: 15; anchors.verticalCenter: parent.verticalCenter; visible: !r.near; width: parent.width - 78; text: Ui.tr("New year in"); font.pixelSize: 12; font.weight: Font.DemiBold }
        T { anchors.right: parent.right; anchors.rightMargin: 15; anchors.verticalCenter: parent.verticalCenter; visible: !r.near; text: "0:" + String(newyear.left).padStart(2, "0"); font.pixelSize: 13; font.weight: Font.Bold; font.features: { "tnum": 1 }; color: r.gold; elide: Text.ElideNone }
        T {
            id: big
            objectName: "yearCount"
            anchors.centerIn: parent
            visible: r.near
            text: newyear.left
            font.pixelSize: 68
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
            color: r.gold
            elide: Text.ElideNone
            onTextChanged: if (visible && cfg.anim) beat.restart()
            ParallelAnimation {
                id: beat
                NumberAnimation { target: big; property: "scale"; from: 1.35; to: 1; duration: 420; easing.type: Easing.OutCubic }
                NumberAnimation { target: big; property: "opacity"; from: .1; to: 1; duration: 260 }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: r.card
        MouseArea { anchors.fill: parent; onClicked: {} }
        Loader {
            id: fire
            anchors.fill: parent
            anchors.margins: 2
            active: false
            sourceComponent: ShaderEffect {
                id: fx
                property vector2d size: Qt.vector2d(width, height)
                property real t: 0
                opacity: .8
                fragmentShader: Qt.resolvedUrl("fx/spark.frag.qsb")
                UniformAnimator { target: fx; uniform: "t"; from: 0; to: 9; duration: 9000; running: true }
                Timer { interval: 9100; running: true; onTriggered: fire.active = false }
            }
        }
        // The old year rolls over to the new one.
        Row {
            id: yr
            x: 22
            y: (parent.height - 60) / 2
            spacing: 1
            Repeater {
                model: 4
                Item {
                    id: dg
                    required property int index
                    readonly property int was: Number(String(newyear.year - 1).charAt(index))
                    readonly property int now: Number(String(newyear.year).charAt(index))
                    readonly property int steps: 10 + (now - was + 10) % 10
                    readonly property real at: r.soft(.05 + index * .05, .62 + index * .08) * steps
                    width: 35
                    height: 60
                    clip: true
                    Repeater {
                        model: 2
                        T {
                            required property int index
                            readonly property int k: Math.floor(dg.at) + index
                            width: dg.width
                            y: (k - dg.at) * 60 + (60 - height) / 2
                            horizontalAlignment: Text.AlignHCenter
                            text: (dg.was + k) % 10
                            font.pixelSize: 54
                            font.weight: Font.Bold
                            font.features: { "tnum": 1 }
                            color: r.gold
                            elide: Text.ElideNone
                        }
                    }
                }
            }
        }
        Column {
            x: 184
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 20
            spacing: 4
            T { width: parent.width - 26; text: Ui.tr("Happy New Year"); font.pixelSize: 17; font.weight: Font.Bold; opacity: r.soft(.3, .7); transform: Translate { y: (1 - r.soft(.3, .75)) * 10 } }
            T { width: parent.width; text: Ui.tr("Thanks for having DeskHalo on your desktop. Have a great {year}!").replace("{year}", newyear.year); font.pixelSize: 12; color: "#c4c4ca"; wrapMode: Text.Wrap; maximumLineCount: 3; opacity: r.soft(.4, .8); transform: Translate { y: (1 - r.soft(.4, .85)) * 10 } }
            Item { width: 1; height: 4 }
            Chip { objectName: "yearClose"; t: "Same to you"; sel: true; c: "#f2f2f4"; opacity: r.soft(.55, .9); onTap: newyear.close() }
        }
        Btn { anchors.right: parent.right; anchors.rightMargin: 10; y: 10; n: "x"; s: 26; i: 10; c: Ui.dim; objectName: "yearX"; onTap: newyear.close() }
    }
}
