import QtQuick
import QtQuick.Effects
import "."

// One picture of the lyric video. Everything follows from `t`, so a picture always looks the same however long it takes to draw.
Item {
    id: a
    width: 1080
    height: 1920
    clip: true
    property real t: 0
    property real dur: 10
    // Lines of the clip: { ws: [{ w, s, e }], s, e } in seconds from its start.
    property var lines: []
    property string pic
    property string title
    property string artist
    property int sty: 0
    property bool mark: true
    property var pal: ["#3d4466", "#5b4a78", "#2f5568"]
    property color hot: "#ffffff"
    readonly property int at: { let k = 0; for (let i = 0; i < lines.length; i++) if (t >= lines[i].s - .12) k = i; return k }
    readonly property bool ready: pic === "" || art.status === Image.Ready || art.status === Image.Error

    function cl(x) { return Math.max(0, Math.min(1, x)) }
    function out(x) { x = cl(x); return 1 - Math.pow(1 - x, 4) }
    function back(x) { x = cl(x); return 1 + 2.2 * Math.pow(x - 1, 3) + 1.2 * Math.pow(x - 1, 2) }
    function pr(o) { return cl((t - o.s) / Math.max(.05, o.e - o.s)) }
    function rnd(q) { const x = Math.sin(q * 12.9898 + 78.233) * 43758.5453; return x - Math.floor(x) }
    // The first and the last half second fade from and to black.
    readonly property real edge: Math.min(cl(t / .45), cl((dur - t) / .5))

    Rectangle { anchors.fill: parent; color: "#000000" }
    Image { id: art; visible: false; width: 1080; height: 1080; source: a.pic; sourceSize: Qt.size(1080, 1080); fillMode: Image.PreserveAspectCrop; mipmap: true; asynchronous: true }

    // The cover as a soft moving ground
    Item {
        anchors.fill: parent
        visible: a.sty !== 1
        Item {
            id: sm
            width: 270; height: 480
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: a.pal[0] } GradientStop { position: 1; color: a.pal[1] } } }
            Image { anchors.centerIn: parent; width: 600; height: 600; source: a.pic; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; rotation: Math.sin(a.t * .22) * 9 + 8; scale: 1.05 + .06 * Math.sin(a.t * .35) }
        }
        MultiEffect { anchors.fill: parent; source: sm; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.4; saturation: .35; brightness: -.1; autoPaddingEnabled: false }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: a.sty === 3 ? .1 : .34 }
    }
    Rectangle {
        anchors.fill: parent
        visible: a.sty === 1
        color: Qt.darker(a.pal[a.at % 3], 1.25)
    }

    component Cover: Item {
        property real r: 40
        RectangularShadow { anchors.fill: parent; radius: parent.r; blur: 110; offset.y: 34; color: Qt.rgba(0, 0, 0, .55) }
        Rectangle { id: cm; anchors.fill: parent; radius: parent.r; visible: false; layer.enabled: true; layer.smooth: true }
        Rectangle { anchors.fill: parent; radius: parent.r; color: "#26262a"; visible: art.status !== Image.Ready; Ico { anchors.centerIn: parent; n: "note"; s: parent.width * .3; c: Ui.dim } }
        MultiEffect { anchors.fill: parent; source: art; visible: art.status === Image.Ready; maskEnabled: true; maskSource: cm; maskThresholdMin: .5; maskSpreadAtMin: 1; autoPaddingEnabled: false }
    }
    component Word: Item {
        id: w
        property var o
        property real px: 100
        property bool on: true
        readonly property real p: on ? a.pr(o) : 1
        width: wt.implicitWidth; height: wt.implicitHeight
        transform: Translate { y: w.on ? -w.px * .05 * a.out((a.t - w.o.s) / .6) : 0 }
        Text { id: wt; text: w.o.w; color: "#ffffff"; opacity: w.on ? .32 : 1; textFormat: Text.PlainText; font.family: Ui.font; font.pixelSize: w.px; font.weight: Font.Bold; font.letterSpacing: -w.px * .015 }
        Item {
            visible: w.on && w.p > 0
            width: wt.width; height: wt.height
            layer.enabled: visible
            layer.effect: ShaderEffect { property real at: w.p; property real soft: Math.min(.5, 40 / Math.max(1, wt.width)); fragmentShader: Qt.resolvedUrl("fx/sweep.frag.qsb") }
            Text { text: w.o.w; color: "#ffffff"; textFormat: Text.PlainText; font: wt.font }
        }
    }
    // The lines one under another. `at` slides up with an ease that only depends on the time.
    component Stack: Item {
        id: st
        property real px: 96
        property real head: 0
        property bool mid: false
        readonly property real slide: a.lines[a.at] ? a.out((a.t - a.lines[a.at].s + .12) / .7) : 1
        clip: false
        Column {
            id: col
            width: parent.width
            spacing: st.px * .42
            y: {
                let y1 = 0, y0 = 0
                for (let i = 0; i < a.at; i++) { const h = rp.itemAt(i) ? rp.itemAt(i).height + spacing : 0; y1 += h; if (i < a.at - 1) y0 += h }
                return st.head - (y0 + (y1 - y0) * st.slide)
            }
            Repeater {
                id: rp
                model: a.lines
                Item {
                    id: rw
                    required property var modelData
                    required property int index
                    readonly property int off: index - a.at
                    width: st.width
                    height: fl.height
                    // The line that comes in brightens while the one before it lets go.
                    opacity: off === 0 ? .3 + .7 * st.slide : off === -1 ? .7 * (1 - st.slide) : off === 1 ? .3 : 0
                    Flow {
                        id: fl
                        width: parent.width
                        spacing: st.px * .24
                        Repeater { model: rw.modelData.ws; Word { required property var modelData; o: modelData; px: st.px; on: rw.off >= 0 } }
                    }
                }
            }
        }
    }
    component Names: Column {
        property real f: 1
        property int al: Text.AlignLeft
        spacing: 6
        Text { width: parent.width; horizontalAlignment: parent.al; text: a.title; color: "#ffffff"; font.family: Ui.font; font.pixelSize: 46 * parent.f; font.weight: Font.Bold; elide: Text.ElideRight; textFormat: Text.PlainText }
        Text { width: parent.width; horizontalAlignment: parent.al; text: a.artist; color: Qt.rgba(1, 1, 1, .72); font.family: Ui.font; font.pixelSize: 36 * parent.f; elide: Text.ElideRight; textFormat: Text.PlainText }
    }

    // 0 Glow: the cover on top, the lines under it
    Item {
        anchors.fill: parent
        visible: a.sty === 0
        Cover { x: 90; y: 250; width: 300; height: 300; scale: .9 + .1 * a.out(a.t / .8); transformOrigin: Item.BottomLeft }
        Names { x: 430; y: 470 - height + 80; width: 560; opacity: a.out((a.t - .15) / .7) }
        Stack { x: 90; y: 700; width: 900; height: 900; px: a.lines.length && Math.max(...a.lines.map(l => l.ws.length)) > 11 ? 82 : 100 }
    }
    // 1 Poster: words that fill the frame
    Item {
        anchors.fill: parent
        visible: a.sty === 1
        Repeater {
            model: a.sty === 1 ? a.lines : []
            Item {
                id: pl
                required property var modelData
                required property int index
                readonly property int len: modelData.ws.reduce((n, o) => Math.max(n, o.w.length), 3)
                readonly property int all: modelData.ws.reduce((n, o) => n + o.w.length + 1, 0)
                readonly property real px: Math.max(96, Math.min(300, 1500 / len, 1180 / Math.sqrt(all)))
                readonly property real gone: a.out((a.t - (index + 1 < a.lines.length ? a.lines[index + 1].s : 1e6) + .16) / .35)
                anchors.fill: parent
                visible: a.t >= modelData.s - .15 && gone < 1
                transform: Translate { y: -1300 * pl.gone }
                Flow {
                    x: 80; width: 920
                    y: 1010 - height * scale / 2
                    transformOrigin: Item.TopLeft
                    // Long words and long lines are made to fit.
                    scale: Math.min(1, 920 / Math.max(1, childrenRect.width), 1280 / Math.max(1, height))
                    spacing: pl.px * .16
                    Repeater {
                        model: pl.modelData.ws
                        Text {
                            required property var modelData
                            required property int index
                            readonly property real q: (a.t - modelData.s + .06) / .3
                            text: modelData.w.toUpperCase()
                            color: index % 3 === 1 ? Qt.tint(a.hot, Qt.rgba(1, 1, 1, .5)) : "#ffffff"
                            font.family: Ui.font; font.pixelSize: pl.px; font.weight: Font.Black; font.letterSpacing: -pl.px * .04
                            lineHeight: .84
                            textFormat: Text.PlainText
                            opacity: a.cl(q * 2.4)
                            scale: 1.7 - .7 * a.back(q)
                            rotation: (1 - a.out(q)) * (index % 2 ? 7 : -7)
                        }
                    }
                }
            }
        }
        Names { x: 80; y: 150; width: 920; f: .9; opacity: .92 }
    }
    // 2 Vinyl: the record turns, the line is under it
    Item {
        anchors.fill: parent
        visible: a.sty === 2
        Item {
            x: 540 - 380; y: 280; width: 760; height: 760
            RectangularShadow { anchors.fill: parent; radius: 380; blur: 130; offset.y: 40; color: Qt.rgba(0, 0, 0, .6) }
            Rectangle {
                anchors.fill: parent; radius: 380; color: "#0c0c0e"
                Repeater { model: 13; Rectangle { required property int index; anchors.centerIn: parent; width: 736 - index * 26; height: width; radius: width / 2; color: "transparent"; border.width: 1.5; border.color: Qt.rgba(1, 1, 1, index % 4 ? .045 : .09) } }
                // Light that stays where it is while the record turns
                Repeater { model: 2; Item { required property int index; anchors.fill: parent; rotation: index * 180 + 32 + 4 * Math.sin(a.t * .9)
                    Rectangle { x: 372; y: 14; width: 16; height: 180; radius: 8; color: "#ffffff"; opacity: .1 } Rectangle { x: 350; y: 20; width: 8; height: 165; radius: 4; color: "#ffffff"; opacity: .06; rotation: -6 } } }
                Cover { anchors.centerIn: parent; width: 370; height: 370; r: 185; rotation: a.t * 42 }
                Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: "#0c0c0e" }
            }
        }
        Names { x: 90; y: 1090; width: 900; al: Text.AlignHCenter; f: .92 }
        Repeater {
            model: a.sty === 2 ? a.lines : []
            Item {
                id: vl
                required property var modelData
                required property int index
                readonly property real inn: a.out((a.t - modelData.s + .12) / .6)
                readonly property real gone: a.out((a.t - (index + 1 < a.lines.length ? a.lines[index + 1].s : 1e6) + .12) / .4)
                readonly property int n: modelData.ws.length
                visible: inn > 0 && gone < 1
                opacity: inn * (1 - gone)
                x: 90; y: 1300 + 60 * (1 - inn) - 60 * gone
                width: 900; height: 420
                // Rows of a few words, each one centred
                Column {
                    width: parent.width
                    spacing: 12
                    Repeater {
                        model: { const rows = []; let r = [], c = 0; for (const o of vl.modelData.ws) { if (c + o.w.length > 17 && r.length) { rows.push(r); r = []; c = 0 } r.push(o); c += o.w.length + 1 } if (r.length) rows.push(r); return rows }
                        Row { id: vr; required property var modelData; anchors.horizontalCenter: parent.horizontalCenter; spacing: 22; scale: Math.min(1, 900 / Math.max(1, implicitWidth)); Repeater { model: vr.modelData; Word { required property var modelData; o: modelData; px: vl.n > 9 ? 78 : 92 } } }
                    }
                }
            }
        }
    }
    // 3 Cover: the art fills the frame
    Item {
        anchors.fill: parent
        visible: a.sty === 3
        Item {
            id: big
            width: 1080; height: 1240
            clip: true
            Item { width: 1240; height: 1240; anchors.centerIn: parent; scale: 1.02 + .1 * a.t / Math.max(1, a.dur); ShaderEffectSource { anchors.fill: parent; sourceItem: art; visible: art.status === Image.Ready } }
            layer.enabled: true
            layer.effect: ShaderEffect { property real fade: .22; fragmentShader: Qt.resolvedUrl("fx/fade.frag.qsb") }
        }
        Rectangle { y: 700; width: 1080; height: 1220; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: .42; color: Qt.rgba(0, 0, 0, .5) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .72) } } }
        Names { x: 80; y: 1050; width: 920 }
        Stack { x: 80; y: 1230; width: 920; height: 520; px: 88 }
    }
    // 4 Chat: every line is a message
    Item {
        anchors.fill: parent
        visible: a.sty === 4
        Row { x: 80; y: 190; spacing: 28; Cover { width: 120; height: 120; r: 60 } Names { width: 760; f: .92; anchors.verticalCenter: parent.verticalCenter } }
        Column {
            id: ch
            x: 70; width: 940
            spacing: 26
            // New messages push the others up.
            y: Math.min(400, 1640 - tall)
            property real tall: { let n = 0; for (let i = 0; i < cr.count; i++) { const it = cr.itemAt(i); if (it) n += (it.height + spacing) * it.inn } return n }
            Repeater {
                id: cr
                model: a.sty === 4 ? a.lines : []
                Item {
                    id: cb
                    required property var modelData
                    required property int index
                    readonly property bool me: index % 2 === 1
                    readonly property real inn: a.out((a.t - modelData.s + .1) / .45)
                    width: ch.width; height: bb.height
                    visible: inn > 0
                    Rectangle {
                        id: bb
                        width: ct.width + 84; height: ct.height + 56
                        x: cb.me ? parent.width - width : 0
                        radius: 52
                        color: cb.me ? Qt.tint(a.hot, Qt.rgba(0, 0, 0, .18)) : Qt.rgba(.09, .09, .11, .82)
                        transformOrigin: cb.me ? Item.BottomRight : Item.BottomLeft
                        scale: .4 + .6 * a.back((a.t - cb.modelData.s + .1) / .4)
                        opacity: a.cl(cb.inn * 1.6)
                        Flow {
                            id: ct
                            x: 42; y: 28
                            width: Math.min(700, cw.implicitWidth + 2)
                            spacing: 14
                            Row { id: cw; visible: false; spacing: 14; Repeater { model: cb.modelData.ws; Text { required property var modelData; text: modelData.w; font.family: Ui.font; font.pixelSize: 62; font.weight: Font.DemiBold } } }
                            Repeater { model: cb.modelData.ws; Text { required property var modelData; text: modelData.w; color: "#ffffff"; opacity: .35 + .65 * a.cl((a.t - modelData.s) / .18); textFormat: Text.PlainText; font.family: Ui.font; font.pixelSize: 62; font.weight: Font.DemiBold } }
                        }
                    }
                }
            }
        }
    }

    Row {
        visible: a.mark
        anchors.horizontalCenter: parent.horizontalCenter
        y: 1920 - 150
        spacing: 14
        opacity: .62
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 46; height: 18; radius: 9; color: "#ffffff" }
        Text { text: "DeskHalo"; color: "#ffffff"; font.family: Ui.font; font.pixelSize: 32; font.weight: Font.DemiBold }
    }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 1 - a.edge }
}
