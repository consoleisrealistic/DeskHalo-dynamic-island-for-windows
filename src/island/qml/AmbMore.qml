import QtQuick
import QtQuick.Effects
import "."

// Six more ways to show lyrics full screen. Words, timing and colours come from the page around it.
Item {
    id: m
    property int mode: 12
    anchors.fill: parent
    readonly property real u: a.u
    readonly property real n: Math.max(0, media.at)
    component Wd: Item {
        id: w
        property string txt
        property real p: 0
        property real px: 40
        property real dim: .9
        property color lit: a.lit
        width: base.implicitWidth
        height: base.implicitHeight
        Text { id: base; text: w.txt; color: a.base; opacity: w.dim; textFormat: Text.PlainText; font.family: a.ff; font.pixelSize: w.px * a.ks; font.weight: Font.Black; style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, .5) }
        Item { clip: true; width: base.width * w.p + (w.p >= 1 ? 6 : 0); height: base.height; Text { text: w.txt; color: w.lit; textFormat: Text.PlainText; font: base.font; style: Text.Outline; styleColor: "#ffffff" } }
    }
    component Ln: Text { textFormat: Text.PlainText; color: a.base; font.family: a.ff; font.weight: Font.Bold; wrapMode: Text.Wrap }

    // 12 Karaoke: two lines take turns, the one being sung fills with colour.
    Item {
        anchors.fill: parent
        visible: m.mode === 12
        Repeater {
            model: m.mode === 12 ? 2 : 0
            Item {
                id: kl
                required property int index
                readonly property int li: m.n % 2 === index ? m.n : m.n + 1
                readonly property bool on: li === media.at
                readonly property var ws: on ? a.cur : a.split(li)
                width: a.width * .84
                height: kf.height
                x: a.width * .08
                y: a.height * (index ? .7 : .5) - height / 2
                opacity: on ? 1 : .55
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Flow {
                    id: kf
                    x: kl.index ? parent.width * .08 : 0
                    width: parent.width - x
                    spacing: 20 * m.u
                    Repeater { model: kl.ws; Wd { required property var modelData; txt: modelData.w; px: 84 * m.u; lit: a.hot; p: kl.on ? a.pr(modelData) : 0 } }
                }
            }
        }
        // Counts in when a long pause ends.
        Row {
            readonly property real rest: media.at + 1 < media.stamps.length ? media.stamps[media.at + 1] - a.now : 99
            readonly property bool gap: a.cur.length === 0 && rest < 3.2 && rest > 0
            x: a.width * .08; y: a.height * .36; spacing: 14 * m.u
            opacity: gap ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Repeater { model: 3; Rectangle { required property int index; width: 22 * m.u; height: width; radius: width / 2; color: a.hot; opacity: parent.rest > index ? 1 : .2 } }
        }
    }

    // 13 Typewriter: letters appear one by one on a sheet of paper.
    Item {
        anchors.fill: parent
        visible: m.mode === 13
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(a.width * .66, 1180 * m.u); height: a.height * .74
            color: "#f3ecdc"
            rotation: -1.2
            Rectangle { anchors.fill: parent; anchors.margins: 14 * m.u; color: "transparent"; border.width: 1; border.color: "#d9ccb0" }
            Column {
                x: 80 * m.u
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 150 * m.u
                width: parent.width - 160 * m.u
                spacing: 20 * m.u
                Repeater {
                    model: m.mode === 13 ? 5 : 0
                    Text {
                        id: tl
                        required property int index
                        readonly property bool on: index === 4
                        // The share of the line that has been sung, counted in letters.
                        readonly property string full: on ? a.cur.map(w => w.w).join(" ") : a.line(media.at - 4 + index)
                        readonly property int shown: { if (!on) return full.length; let c = 0; for (let i = 0; i < a.cur.length; i++) { const p = a.pr(a.cur[i]); c += p >= 1 ? a.cur[i].w.length + 1 : Math.floor(p * a.cur[i].w.length); if (p < 1) break } return c }
                        width: parent.width
                        text: full.slice(0, shown) + (on && Math.floor(a.t * 2) % 2 ? "▌" : "")
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: on ? "#1d1a16" : Qt.rgba(.11, .1, .09, .22 + index * .1)
                        font.family: "Courier New"
                        font.pixelSize: (on ? 50 : 34) * m.u * a.ks
                        font.weight: Font.Bold
                    }
                }
            }
            T { x: 80 * m.u; y: 56 * m.u; text: media.title + "  ·  " + media.artist; font.family: "Courier New"; font.pixelSize: 22 * m.u; color: "#8a7a5c"; width: parent.width - 160 * m.u }
        }
    }

    // 14 Vinyl: the record turns and the line runs around it.
    Item {
        id: vy
        anchors.fill: parent
        visible: m.mode === 14
        readonly property real rr: Math.min(a.width, a.height) * .3
        Item {
            anchors.centerIn: parent
            width: vy.rr * 2; height: width
            scale: 1 + a.beat * .015
            Rectangle { anchors.fill: parent; radius: width / 2; color: "#0b0b0d"; border.width: 2 * m.u; border.color: Qt.rgba(1, 1, 1, .1) }
            Repeater { model: 9; Rectangle { required property int index; anchors.centerIn: parent; width: vy.rr * (1.9 - index * .1); height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, index % 3 ? .05 : .1) } }
            Item { anchors.centerIn: parent; width: vy.rr * .82; height: width; rotation: m.mode === 14 ? a.t * 24 % 360 : 0; DkClip { anchors.fill: parent; radius: width / 2; Image { anchors.fill: parent; source: a.pic; sourceSize.width: 600; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true } } Rectangle { anchors.centerIn: parent; width: 22 * m.u; height: width; radius: width / 2; color: "#0b0b0d" } }
        }
        Repeater {
            id: ring
            model: m.mode === 14 ? a.cur : []
            Text {
                id: vw
                required property var modelData
                required property int index
                // Every word sits on the circle, spaced by the length of what comes before it.
                readonly property int total: Math.max(1, a.cur.reduce((s, w) => s + w.w.length + 2, 0))
                readonly property real before: { let s = 0; for (let i = 0; i < index; i++) s += a.cur[i].w.length + 2; return s + modelData.w.length / 2 }
                readonly property real arc: Math.min(330, total * 9.2 * a.ks)
                readonly property real deg: -arc / 2 + arc * before / total
                readonly property bool lit: a.wi >= index
                text: modelData.w
                textFormat: Text.PlainText
                color: lit ? a.lit : a.base
                opacity: a.wi === index ? 1 : lit ? .75 : .35
                Behavior on opacity { NumberAnimation { duration: 160 } }
                font.family: a.ff
                font.pixelSize: 58 * m.u * a.ks
                font.weight: Font.Black
                x: a.width / 2 - width / 2 + Math.sin(deg * Math.PI / 180) * (vy.rr + 74 * m.u)
                y: a.height / 2 - height / 2 - Math.cos(deg * Math.PI / 180) * (vy.rr + 74 * m.u)
                rotation: deg
                scale: a.wi === index ? 1.12 : 1
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
            }
        }
    }

    // 15 Neon: a sign on a dark wall that lights word by word.
    Item {
        anchors.fill: parent
        visible: m.mode === 15
        Rectangle { anchors.fill: parent; color: "#07060b"; opacity: .82 }
        Flow {
            id: nf
            anchors.centerIn: parent
            width: Math.min(a.width * .76, implicitWidth > 0 ? implicitWidth : a.width)
            spacing: 26 * m.u
            readonly property real flick: a.wi >= 0 && m.mode === 15 ? 1 - .12 * Math.max(0, Math.sin(a.t * 31)) * (a.rnd(Math.floor(a.t * 3)) > .72 ? 1 : 0) : 1
            Repeater {
                model: m.mode === 15 ? a.cur : []
                Item {
                    id: nw
                    required property var modelData
                    required property int index
                    readonly property bool on: a.wi >= index
                    readonly property color c: index % 5 === 3 ? "#7df9ff" : Qt.tint(a.hot, Qt.rgba(1, 1, 1, .12))
                    width: nt.implicitWidth; height: nt.implicitHeight
                    Text { id: nt; text: nw.modelData.w; textFormat: Text.PlainText; font.family: a.ff; font.pixelSize: 112 * m.u * a.ks; font.weight: Font.DemiBold; color: "transparent"; style: Text.Outline; styleColor: nw.on ? nw.c : Qt.rgba(1, 1, 1, .34); opacity: nw.on ? nf.flick : 1 }
                    Text { visible: nw.on; text: nw.modelData.w; textFormat: Text.PlainText; font: nt.font; color: "#ffffff"; opacity: .92 * nf.flick }
                    layer.enabled: nw.on && m.mode === 15
                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: nw.c; shadowBlur: 1; blurMax: 56; shadowHorizontalOffset: 0; shadowVerticalOffset: 0; shadowOpacity: .95; autoPaddingEnabled: true }
                }
            }
        }
    }

    // 16 Cinema: the cover fills a wide screen, the words are its subtitles.
    Item {
        anchors.fill: parent
        visible: m.mode === 16
        Item { anchors.fill: parent; clip: true; Image { anchors.centerIn: parent; width: a.width * 1.12; height: width; source: m.mode === 16 ? a.pic : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1600; asynchronous: true; anchors.horizontalCenterOffset: Math.sin(a.t * .07) * 60 * m.u; anchors.verticalCenterOffset: Math.cos(a.t * .05) * 90 * m.u; scale: 1.04 + .03 * Math.sin(a.t * .06) } }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: .38 }
        Rectangle { width: parent.width; height: a.height * .115; color: "#000000" }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: a.height * .115; color: "#000000" }
        Ln { anchors.horizontalCenter: parent.horizontalCenter; y: a.height * .8 - height; width: a.width * .7; horizontalAlignment: Text.AlignHCenter; text: a.line(media.at) || "♪"; color: a.lit; font.pixelSize: 54 * m.u * a.ks; font.weight: Font.DemiBold; style: Text.Outline; styleColor: "#000000" }
    }

    // 17 Credits: the song rolls away into the distance.
    Item {
        anchors.fill: parent
        visible: m.mode === 17
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: .72 }
        Item {
            id: cr
            width: a.width * .62; height: a.height
            anchors.horizontalCenter: parent.horizontalCenter
            y: -a.height * .13
            transform: Rotation { origin.x: cr.width / 2; origin.y: cr.height; axis { x: 1; y: 0; z: 0 } angle: 34 }
            ListView {
                anchors.fill: parent
                interactive: false
                model: m.mode === 17 ? media.lines : []
                currentIndex: Math.max(0, media.at)
                preferredHighlightBegin: height * .5; preferredHighlightEnd: height * .5
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: 1300
                spacing: 26 * m.u
                delegate: Ln {
                    required property string modelData
                    required property int index
                    width: ListView.view.width
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData || "♪"
                    color: index === media.at ? a.lit : a.hot
                    opacity: index === media.at ? 1 : index < media.at ? Math.max(.12, .8 - (media.at - index) * .11) : .25
                    Behavior on opacity { NumberAnimation { duration: 600 } }
                    font.pixelSize: 76 * m.u * a.ks
                    font.weight: Font.Black
                }
            }
        }
        Rectangle { width: parent.width; height: a.height * .3; gradient: Gradient { GradientStop { position: 0; color: "#000000" } GradientStop { position: 1; color: "#00000000" } } }
    }
}
