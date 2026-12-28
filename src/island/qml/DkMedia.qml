import QtQuick
import QtQuick.Effects
import "."

// More looks for the music widget.
Item {
    id: mk
    property int sty: 0
    readonly property bool on: media.has
    readonly property color tint: media.has ? media.accent : root.tint
    readonly property string ttl: media.has ? media.title : Ui.tr("Nothing playing")
    readonly property string art2: media.has ? media.artist : Ui.tr("Play something to see it here")
    readonly property string pic: media.has ? (media.hd || media.art) : ""
    readonly property real prog: media.dur > 0 ? Math.min(1, media.pos / media.dur) : 0
    property real t: 0
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    Timer { interval: 60; repeat: true; running: media.play && root.lively && mk.sty === 3; onTriggered: mk.t += .06 }
    Loader { id: ld; sourceComponent: [poster, tape, lyr, bars, pola][mk.sty] || poster }
    component Ctrls: Row {
        property color c: "#ffffff"
        spacing: 6
        Btn { n: "prev"; s: 34; i: 15; c: parent.c; onTap: media.prev() }
        Btn { n: media.play ? "pause" : "play"; s: 38; i: 19; c: parent.c; onTap: media.tog() }
        Btn { n: "next"; s: 34; i: 15; c: parent.c; onTap: media.next() }
    }
    component Pic: Item {
        Rectangle { anchors.fill: parent; color: "#1e1e21" }
        Image { anchors.fill: parent; source: mk.pic; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 300 } } }
        Ico { anchors.centerIn: parent; visible: mk.pic === ""; n: "disc"; s: 40; w: 1.2; c: Ui.faint }
    }

    Component {
        id: poster
        Item {
            width: 270
            height: 330
            DkClip {
                anchors.fill: parent
                radius: 28
                Pic { anchors.fill: parent }
                Rectangle { y: parent.height - 190; width: parent.width; height: 190; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#e6000000" } } }
                T { x: 22; y: 232; width: parent.width - 44; text: mk.ttl; font.pixelSize: 20; font.weight: Font.Bold }
                T { x: 22; y: 258; width: parent.width - 44; text: mk.art2; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, .8) }
                Rectangle { y: parent.height - 4; width: parent.width; height: 4; color: Qt.rgba(1, 1, 1, .2); Rectangle { height: 4; width: parent.width * mk.prog; color: mk.tint; Behavior on width { NumberAnimation { duration: 900 } } } }
            }
            Ctrls { x: 14; y: 282 }
        }
    }
    Component {
        id: tape
        Rectangle {
            id: cas
            width: 330
            height: 206
            radius: 18
            color: Qt.darker(mk.tint, 2.6)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .16)
            Behavior on color { ColorAnimation { duration: 600 } }
            Repeater { model: [[12, 12], [310, 12], [12, 186], [310, 186]]; Rectangle { required property var modelData; x: modelData[0] - 2; y: modelData[1] - 2; width: 9; height: 9; radius: 4.5; color: Qt.rgba(0, 0, 0, .45) } }
            Rectangle {
                x: 28; y: 18; width: 274; height: 126; radius: 10
                color: "#f1ece0"
                T { x: 14; y: 10; width: 246; text: mk.ttl; font.pixelSize: 15; font.weight: Font.Bold; color: "#1b1b1b" }
                T { x: 14; y: 30; width: 246; text: mk.art2; font.pixelSize: 12; color: "#5b564c" }
                Rectangle { x: 0; y: 52; width: parent.width; height: 4; color: mk.tint }
                Rectangle { x: 0; y: 58; width: parent.width; height: 2; color: mk.tint; opacity: .5 }
                Rectangle {
                    x: 47; y: 68; width: 180; height: 48; radius: 24; color: "#17171a"
                    component Reel: Item {
                        id: re
                        property real fill
                        width: 44; height: 44; y: 2
                        Rectangle { anchors.centerIn: parent; width: 26 + 17 * re.fill; height: width; radius: width / 2; color: "#3b2a22" }
                        Item {
                            anchors.centerIn: parent; width: 24; height: 24
                            Rectangle { anchors.fill: parent; radius: 12; color: "#f1ece0" }
                            Repeater { model: 6; Rectangle { required property int index; x: 11; y: 1; width: 2.5; height: 6; color: "#17171a"; transform: Rotation { origin.x: 1.2; origin.y: 11; angle: index * 60 } } }
                            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#17171a" }
                            RotationAnimation on rotation { running: media.play && root.lively; loops: Animation.Infinite; from: 0; to: 360; duration: 3600 }
                        }
                    }
                    Reel { x: 4; fill: 1 - mk.prog }
                    Reel { x: 132; fill: mk.prog }
                }
            }
            Ctrls { anchors.horizontalCenter: parent.horizontalCenter; y: 154 }
        }
    }
    Component {
        id: lyr
        Item {
            width: 460
            height: lc.height + 12
            layer.enabled: true
            layer.effect: DkShade {}
            readonly property int at: media.at
            Column {
                id: lc
                width: parent.width
                spacing: 6
                T { width: parent.width; text: mk.ttl + (media.has ? "  ·  " + media.artist : ""); font.pixelSize: 14; font.weight: Font.DemiBold; color: Qt.lighter(mk.tint, 1.3) }
                T {
                    id: big
                    property string want: media.line || (media.has ? "♪" : Ui.tr("Lyrics show here while a song plays"))
                    width: parent.width
                    text: want
                    font.pixelSize: 36
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    lineHeight: .98
                    onWantChanged: if (cfg.anim) pop.restart()
                    NumberAnimation { id: pop; target: big; property: "opacity"; from: .15; to: 1; duration: 420; easing.type: Easing.OutCubic }
                }
                T { width: parent.width; readonly property var nx: media.lines[media.at + 1]; text: media.has && nx ? String(nx) : ""; visible: text !== "" && media.line !== ""; font.pixelSize: 19; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .5) }
            }
        }
    }
    Component {
        id: bars
        Item {
            width: 430
            height: 150
            Row {
                spacing: 4
                Repeater {
                    model: 54
                    Item {
                        required property int index
                        width: 4
                        height: 92
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: 4
                            radius: 2
                            readonly property real k: Math.exp(-Math.pow((index - 26.5) / 20, 2))
                            height: media.play ? 5 + 86 * k * (.25 + .75 * Math.abs(Math.sin(mk.t * (2.1 + index % 5 * .55) + index * .8) * Math.cos(mk.t * 1.1 + index * .23))) : 4
                            color: Qt.tint(mk.tint, Qt.rgba(1, 1, 1, .5 * k))
                            Behavior on height { NumberAnimation { duration: 110 } }
                        }
                    }
                }
            }
            Item { y: 102; width: parent.width; height: 48; layer.enabled: true; layer.effect: DkShade {}
                T { width: parent.width - 120; text: mk.ttl; font.pixelSize: 19; font.weight: Font.Bold }
                T { y: 25; width: parent.width - 120; text: mk.art2; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, .75) } }
            Ctrls { anchors.right: parent.right; y: 104 }
        }
    }
    Component {
        id: pola
        Item {
            width: 250
            height: 300
            Rectangle {
                x: 12; y: 10; width: 222; height: 272; rotation: -3; radius: 4; color: "#f7f5f0"
                antialiasing: true
                layer.enabled: true
                layer.smooth: true
                layer.effect: DkShade {}
                Pic { x: 14; y: 14; width: 194; height: 194 }
                T { x: 16; y: 218; width: 190; text: mk.ttl; font.pixelSize: 16; font.weight: Font.Bold; color: "#1c1c1e" }
                T { x: 16; y: 240; width: 190; text: mk.art2; font.pixelSize: 12; color: "#6a6860" }
            }
            MouseArea { x: 26; y: 24; width: 194; height: 194; cursorShape: Qt.PointingHandCursor; onClicked: media.tog() }
        }
    }
}
