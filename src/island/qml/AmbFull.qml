import QtQuick
import QtQuick.Effects
import "."

// The whole screen is the cover. From a small card it opens to full art, with the lyrics or the next songs beside it.
Item {
    id: m
    anchors.fill: parent
    readonly property real u: a.u
    property string view: ["card", "art", "lyrics", "queue"].includes(cfg.ambfull) ? cfg.ambfull : "lyrics"
    readonly property bool card: view === "card"
    readonly property bool side: view === "lyrics" || view === "queue"
    function go(v) { view = v; cfg.ambfull = v; a.wake() }
    // 0 is the small card, 1 is the full picture.
    property real k: card ? 0 : 1
    Behavior on k { enabled: cfg.anim; NumberAnimation { duration: 820; easing.type: Easing.InOutQuint } }
    property real sd: side ? 1 : 0
    Behavior on sd { enabled: cfg.anim; NumberAnimation { duration: 760; easing.type: Easing.InOutQuint } }
    property date clk: new Date()
    Timer { interval: 1000; repeat: true; running: true; onTriggered: m.clk = new Date() }
    function mix(x, y, q) { return x + (y - x) * q }
    // The controls rest when nobody is there.
    property real calm: a.ui ? 1 : 0
    Behavior on calm { NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }

    Wave {
        id: wv
        anchors.fill: parent
        src: a.pic
        cx: m.mix(m.width / 2, m.width * .27, m.sd)
        side: Math.max(m.height * 1.02, m.width * .5)
        t: a.t
        beat: a.beat
        px: a.mx
        py: a.my
        hq: 2048
    }
    // As a card the picture steps back and becomes a soft wallpaper.
    MultiEffect { anchors.fill: parent; source: wv; visible: m.k < .995; opacity: 1 - m.k; blurEnabled: true; blur: 1; blurMax: 64; saturation: .2; brightness: -.12 }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0, 0, 0, .34) } GradientStop { position: .22; color: Qt.rgba(0, 0, 0, .02) } GradientStop { position: .5; color: Qt.rgba(0, 0, 0, .06) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .72) } } }
    Rectangle { anchors.fill: parent; opacity: m.sd; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: .4; color: "#00000000" } GradientStop { position: .72; color: Qt.rgba(0, 0, 0, .34) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .44) } } }

    // Clock: large over the card, one line at the top over the art.
    Column {
        id: bigc
        anchors.horizontalCenter: parent.horizontalCenter
        y: m.height * .085 - m.k * 60 * m.u
        opacity: Math.max(0, 1 - m.k * 1.8)
        visible: opacity > 0
        scale: 1 - m.k * .3
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(m.clk, "dddd, d MMMM"); font.pixelSize: 28 * m.u; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .9); elide: Text.ElideNone }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: cfg.h24 ? Qt.formatTime(m.clk, "HH:mm") : Qt.formatTime(m.clk, "h:mm AP").split(" ")[0]; font.pixelSize: 168 * m.u; font.weight: Font.Bold; font.letterSpacing: -5 * m.u; color: Qt.rgba(1, 1, 1, .94); elide: Text.ElideNone }
    }
    Row {
        id: smallc
        x: m.mix((m.width - width) / 2, m.width - width - 60 * m.u, m.sd)
        y: 44 * m.u
        spacing: 12 * m.u
        opacity: Math.max(0, m.k * 2 - 1)
        T { text: cfg.h24 ? Qt.formatTime(m.clk, "HH:mm") : Qt.formatTime(m.clk, "h:mm AP").split(" ")[0]; font.pixelSize: 21 * m.u; font.weight: Font.Bold; color: "#ffffff"; elide: Text.ElideNone }
        T { text: Ui.fd(m.clk, "ddd, d MMM"); font.pixelSize: 21 * m.u; font.weight: Font.Medium; color: Qt.rgba(1, 1, 1, .78); elide: Text.ElideNone }
    }

    // The player: a dark card that loses its card as the art opens.
    Item {
        id: pl
        readonly property real cw: 430 * m.u
        readonly property real aw: Math.min(m.width * .4, 700 * m.u)
        width: m.mix(cw, aw, m.k)
        height: m.mix(208 * m.u, 268 * m.u, m.k)
        x: m.mix(m.width / 2, wv.cx, m.k) - width / 2
        y: m.mix(m.height * .62, m.height - height - 62 * m.u, m.k)
        RectangularShadow { anchors.fill: parent; radius: 34 * m.u; blur: 60 * m.u; offset.y: 18 * m.u; color: Qt.rgba(0, 0, 0, .5); opacity: Math.max(0, 1 - m.k * 1.6) }
        Rectangle { anchors.fill: parent; radius: 34 * m.u; color: Qt.rgba(.03, .03, .04, .78); border.width: 1; border.color: Qt.rgba(1, 1, 1, .13); opacity: Math.max(0, 1 - m.k * 1.6) }
        MouseArea { anchors.fill: parent; enabled: m.card; cursorShape: Qt.PointingHandCursor; onClicked: m.go("art") }
        Item {
            id: thumb
            readonly property real q: Math.max(0, 1 - m.k * 1.5)
            x: 20 * m.u; y: 20 * m.u
            width: 66 * m.u; height: width
            opacity: q
            visible: q > 0
            scale: 1 + m.k * .8
            Rectangle { anchors.fill: parent; radius: 14 * m.u; color: "#26262a"; Ico { anchors.centerIn: parent; n: "note"; s: 26 * m.u; c: Ui.dim } }
            DkClip { anchors.fill: parent; radius: 14 * m.u; visible: ti.status === Image.Ready; Image { id: ti; anchors.fill: parent; source: a.pic; sourceSize.width: 240; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true } }
        }
        readonly property real pad: m.mix(20 * m.u, 0, m.k)
        Item {
            id: names
            x: m.mix(102 * m.u, 0, m.k)
            y: m.mix(28 * m.u, 0, m.k)
            width: parent.width - x - (m.card ? 24 * m.u : 96 * m.u)
            height: 60 * m.u
            // New names rise in while the old ones leave.
            Item {
                id: nw
                property string a0
                property string b0
                property string a1: media.has ? media.title : Ui.tr("Nothing playing")
                property string b1: media.has ? media.artist : Ui.tr("Play something and it appears here")
                property real q: 1
                width: parent.width
                Connections { target: media; function onChg() { const t = media.has ? media.title : Ui.tr("Nothing playing"); if (t !== nw.a1) { nw.a0 = nw.a1; nw.b0 = nw.b1; nw.a1 = t; if (cfg.anim) nq.restart() } nw.b1 = media.has ? media.artist : Ui.tr("Play something and it appears here") } }
                NumberAnimation { id: nq; target: nw; property: "q"; from: 0; to: 1; duration: 900; easing.type: Easing.OutQuint }
                Repeater {
                    model: 2
                    Item {
                        required property int index
                        readonly property bool old: index === 0
                        width: nw.width
                        y: (old ? -nw.q : 1 - nw.q) * 16 * m.u
                        opacity: old ? 1 - Math.min(1, nw.q * 1.6) : nw.q
                        visible: opacity > 0
                        T { width: parent.width; text: parent.old ? nw.a0 : nw.a1; font.pixelSize: m.mix(19, 30, m.k) * m.u; font.weight: Font.Bold; color: "#ffffff" }
                        T { y: m.mix(25, 38, m.k) * m.u; width: parent.width; text: parent.old ? nw.b0 : nw.b1; font.pixelSize: m.mix(15, 21, m.k) * m.u; color: Qt.rgba(1, 1, 1, .72) }
                    }
                }
            }
        }
        Eq { visible: !m.card; anchors.right: parent.right; y: 16 * m.u; h: 26 * m.u; w: 4 * m.u; c: "#ffffff"; run: media.play; t: a.rt; opacity: m.k * .9 }
        Item {
            id: prog
            x: pl.pad; width: parent.width - 2 * pl.pad
            y: m.mix(98 * m.u, 92 * m.u, m.k)
            height: 34 * m.u
            Bar { id: pb; width: parent.width; h: 5 * m.u; c: "#ffffff"; live: media.has && media.dur > 0; v: media.dur > 0 ? media.pos / media.dur : 0; glide: 1000; onDone: (v) => media.seek(v); onMoved: a.wake() }
            T { y: 20 * m.u; text: Ui.clock(media.pos); color: Qt.rgba(1, 1, 1, .62); font.pixelSize: 13 * m.u; elide: Text.ElideNone }
            T { y: 20 * m.u; anchors.right: parent.right; text: "-" + Ui.clock(Math.max(0, media.dur - media.pos)); color: Qt.rgba(1, 1, 1, .62); font.pixelSize: 13 * m.u; elide: Text.ElideNone }
        }
        Item {
            x: pl.pad; width: parent.width - 2 * pl.pad
            y: m.mix(138 * m.u, 146 * m.u, m.k)
            height: 60 * m.u
            readonly property real big: m.u * m.mix(.8, 1.15, m.k)
            Gl { anchors.verticalCenter: parent.verticalCenter; u: m.u; s: 42; i: 21; n: "shuffle"; on: media.shuf; visible: media.modes; onTap: media.shuffle() }
            Row {
                anchors.centerIn: parent
                spacing: m.mix(14, 26, m.k) * m.u
                Gl { anchors.verticalCenter: parent.verticalCenter; u: parent.parent.big; s: 54; i: 36; n: "prev"; dis: !media.has; onTap: media.prev() }
                Gl { anchors.verticalCenter: parent.verticalCenter; u: parent.parent.big; s: 62; i: 46; n: media.play ? "pause" : "play"; dis: !media.has; onTap: media.tog() }
                Gl { anchors.verticalCenter: parent.verticalCenter; u: parent.parent.big; s: 54; i: 36; n: "next"; dis: !media.has; onTap: media.next() }
            }
            Gl { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; u: m.u; s: 42; i: 21; n: "repeat"; on: media.rep > 0; dot: media.rep === 1 ? "1" : ""; visible: media.modes; onTap: media.loopy() }
        }
        Row {
            y: 228 * m.u
            width: parent.width
            spacing: 14 * m.u
            opacity: Math.max(0, m.k * 2 - 1)
            visible: opacity > 0
            Ico { anchors.verticalCenter: parent.verticalCenter; n: vol.mute || vol.v <= 0 ? "mute" : "vol"; s: 17 * m.u; c: Qt.rgba(1, 1, 1, .7) }
            Bar { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34 * m.u; h: 5 * m.u; c: Qt.rgba(1, 1, 1, .85); v: vol.mute ? 0 : vol.v; onMoved: (v) => { vol.set(v); a.wake() } }
        }
    }
    T {
        visible: a.guard
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26 * m.u
        text: Ui.tr("Press any key to unlock")
        font.pixelSize: 15 * m.u
        color: Qt.rgba(1, 1, 1, .6)
        opacity: m.card ? 1 : m.sd > 0 ? 0 : m.calm
    }

    // Beside the art: the lyrics, or what plays next.
    Item {
        id: pane
        x: m.width * .55 + (1 - m.sd) * 90 * m.u
        width: m.width - x - 60 * m.u
        y: 100 * m.u
        height: m.height - y - 130 * m.u
        opacity: Math.max(0, m.sd * 1.6 - .6)
        visible: opacity > 0
        ListView {
            id: ly
            anchors.fill: parent
            opacity: m.view === "lyrics" ? 1 : 0
            visible: opacity > 0 && a.words
            Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutSine } }
            interactive: false
            model: a.words ? media.lines : []
            currentIndex: Math.max(0, media.at)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: height * .34
            preferredHighlightEnd: height * .34
            highlightMoveDuration: 900
            onCountChanged: if (count > 0) a.snap(ly)
            spacing: 24 * m.u
            delegate: Item {
                id: row
                required property string modelData
                required property int index
                readonly property int off: index - media.at
                readonly property bool on: off === 0
                readonly property var ws: on ? a.cur : a.split(index)
                width: ly.width
                height: Math.max(fl.height, 44 * m.u)
                // Lines further away are fainter, a touch smaller and arrive a little later, so the list moves like a wave.
                opacity: on ? 1 : Math.max(.1, .5 - Math.abs(off) * .085)
                scale: on ? 1 : .955
                transformOrigin: Item.Left
                transform: Translate { y: row.lag }
                property real lag: 0
                Behavior on opacity { NumberAnimation { duration: 560; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
                Connections { target: media; function onLined() { if (cfg.anim && row.off > 0 && row.off < 7) { lagger.stop(); lagger.start() } } }
                SequentialAnimation {
                    id: lagger
                    NumberAnimation { target: row; property: "lag"; to: Math.min(46, row.off * 9) * m.u; duration: 200; easing.type: Easing.OutSine }
                    NumberAnimation { target: row; property: "lag"; to: 0; duration: 620 + row.off * 60; easing.type: Easing.OutQuint }
                }
                Flow {
                    id: fl
                    width: parent.width
                    spacing: 11 * m.u
                    Repeater { model: row.ws; Wo { required property var modelData; txt: modelData.w; on: row.on; p: row.on ? a.pr(modelData) : row.off < 0 ? 1 : 0; long: modelData.e - modelData.s > .7 } }
                    Row { visible: row.ws.length === 0; spacing: 10 * m.u; Repeater { model: 3; Rectangle { required property int index; width: 13 * m.u; height: width; radius: width / 2; color: "#ffffff"; opacity: row.on ? .3 + .7 * Math.max(0, Math.sin(a.t * 2.4 - index * .7)) : .4 } } }
                }
            }
            layer.enabled: true
            layer.effect: ShaderEffect { property real fade: .16; fragmentShader: Qt.resolvedUrl("fx/fade.frag.qsb") }
        }
        Column {
            visible: m.view === "lyrics" && !a.words && media.has
            anchors.centerIn: parent
            spacing: 10 * m.u
            Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "quote"; s: 38 * m.u; w: 1.4; c: Qt.rgba(1, 1, 1, .7) }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: a.lyr ? Ui.tr("No lyrics for this song") : Ui.tr("Lyrics are off"); font.pixelSize: 22 * m.u; font.weight: Font.Bold; color: "#ffffff" }
        }
        Loader { anchors.fill: parent; active: m.view === "queue" || opacity > 0; opacity: m.view === "queue" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutSine } } sourceComponent: UpNext { u: m.u * 1.12; who: "full" } }
    }
    component Wo: Item {
        id: wo
        property string txt
        property bool on
        property bool long: false
        property real p: 0
        readonly property real px: 47 * m.u * a.ks
        width: wb.implicitWidth
        height: wb.implicitHeight
        // Each word lifts softly as it is sung; one that is held glows.
        transform: Translate { y: wo.on ? -wo.px * .055 * wo.up : 0 }
        property real up: on && p > 0 ? 1 : 0
        Behavior on up { NumberAnimation { duration: 620; easing.type: Easing.OutCubic } }
        Text { id: wb; text: wo.txt; color: a.base; opacity: wo.on ? .36 : 1; textFormat: Text.PlainText; font.family: a.ff; font.pixelSize: wo.px; font.weight: Font.Bold; font.letterSpacing: -.5; Behavior on opacity { NumberAnimation { duration: 300 } } }
        Item {
            visible: wo.on && wo.p > 0
            width: wb.width; height: wb.height
            layer.enabled: visible
            layer.effect: ShaderEffect { property real at: wo.p; property real soft: Math.min(.5, 26 * m.u / Math.max(1, wb.width)); fragmentShader: Qt.resolvedUrl("fx/sweep.frag.qsb") }
            Text { text: wo.txt; color: a.lit; textFormat: Text.PlainText; font: wb.font; style: Text.Normal }
        }
        MultiEffect { visible: wo.on && wo.long && wo.p > 0; source: wb; anchors.fill: wb; opacity: Math.sin(Math.min(1, wo.p) * Math.PI) * .9; shadowEnabled: true; shadowColor: "#ffffff"; shadowBlur: 1; blurMax: 34; shadowHorizontalOffset: 0; shadowVerticalOffset: 0; autoPaddingEnabled: true }
    }

    // Bottom right: lyrics, next songs, and small or full.
    Rectangle {
        id: seg
        readonly property var items: [["lyrics", "quote", "Lyrics"], ["queue", "queue", "Playing next"], ["art", "image", "Only the cover"], ["card", "shrink", "Small card"]]
        anchors.right: parent.right; anchors.rightMargin: 56 * m.u
        anchors.bottom: parent.bottom; anchors.bottomMargin: 48 * m.u
        width: sr.width + 12 * m.u; height: 54 * m.u
        radius: height / 2
        color: Qt.rgba(.1, .1, .12, .42)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, .14)
        opacity: m.card ? 0 : .35 + .65 * m.calm
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        Rectangle {
            readonly property int at: seg.items.findIndex(x => x[0] === m.view)
            x: 6 * m.u + Math.max(0, at) * 46 * m.u; y: 6 * m.u; width: 42 * m.u; height: width; radius: width / 2
            color: "#ffffff"
            Behavior on x { enabled: cfg.anim; SpringAnimation { spring: 3.4; damping: .36; epsilon: .1 } }
        }
        Row {
            id: sr
            x: 6 * m.u; y: 6 * m.u
            spacing: 4 * m.u
            Repeater { model: seg.items; Gl { required property var modelData; objectName: "full_" + modelData[0]; u: m.u; s: 42; i: 19; n: modelData[1]; tip: modelData[2]; c: m.view === modelData[0] ? "#0b0b0d" : "#ffffff"; onTap: m.go(modelData[0]) } }
        }
    }
    Row {
        x: 48 * m.u
        y: 34 * m.u
        spacing: 8 * m.u
        opacity: m.calm
        visible: opacity > 0
        Gl { visible: !a.guard; u: m.u; s: 44; i: 18; box: true; n: "x"; tip: "Exit"; onTap: a.leave() }
        Gl { visible: !a.guard; u: m.u; s: 44; i: 19; box: true; n: "apps"; tip: "Next style"; onTap: a.style(1) }
        Gl { visible: !a.guard && a.words; u: m.u; s: 44; i: 19; box: true; n: "cam"; tip: "Lyric video"; onTap: hub.act("reel") }
        Gl { visible: !a.guard; u: m.u; s: 44; i: 19; box: true; n: "set"; tip: "Settings"; onTap: panel.open = !panel.open }
        Gl { objectName: "fullLock"; u: m.u; s: 44; i: 19; box: true; n: "lock"; tip: "Lock the PC"; onTap: hub.act(a.guard ? "locknow" : "lock") }
    }
}
