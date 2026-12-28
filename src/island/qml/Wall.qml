import QtQuick
import QtQuick.Effects
import "."
import "words.js" as Words

// The wallpaper with the song in it. It starts as an exact copy of the wallpaper, so it can fade in and out unseen.
Item {
    id: a
    readonly property real u: Math.max(.55, Math.min(width / 1920, height / 1080)) * cfg.wallsize
    readonly property color hot: media.accent
    readonly property var pal: media.pal.length >= 3 ? media.pal : ["#3d4466", "#5b4a78", "#2f5568"]
    readonly property bool run: wall.on && !wall.still
    property real now: 0
    property real t: 0
    property real beat: 0
    property var cur: []
    property int at: -1
    property real k: wall.on ? 1 : 0
    Behavior on k { NumberAnimation { duration: 1000; easing.type: Easing.InOutSine } }
    function split(i) { return Words.split(media.lines, media.stamps, media.cues, i) }
    function pr(o) { return Math.max(0, Math.min(1, (now - o.s) / Math.max(.05, o.e - o.s))) }
    function rnd(q) { const x = Math.sin(q * 12.9898 + 78.233) * 43758.5453; return x - Math.floor(x) }
    function sync() { at = media.at; cur = split(media.at) }
    Component.onCompleted: sync()
    Connections { target: media; function onLined() { a.sync() } function onTexted() { a.sync() } }
    // Thirty times a second is plenty here and keeps the PC cool.
    Timer {
        interval: 33; repeat: true; running: a.run
        onTriggered: { a.now = media.now() - cfg.lyoff; a.t += .033; a.beat = media.play ? vol.hit() : a.beat * .9 }
    }

    Item {
        id: paper
        anchors.fill: parent
        visible: !wall.glass
        Rectangle { anchors.fill: parent; color: wall.col }
        Image {
            id: pic
            anchors.fill: wall.fit === 0 || wall.fit === 1 ? undefined : parent
            anchors.centerIn: wall.fit === 0 ? parent : undefined
            width: wall.fit === 1 ? parent.width : implicitWidth
            height: wall.fit === 1 ? parent.height : implicitHeight
            source: wall.pic
            asynchronous: true
            cache: false
            smooth: true
            // Large photos are only read as big as the screen shows them.
            sourceSize: wall.fit === 0 || wall.fit === 1 ? undefined : Qt.size(Math.ceil(a.width * Screen.devicePixelRatio), Math.ceil(a.height * Screen.devicePixelRatio))
            fillMode: wall.fit === 1 ? Image.Tile : wall.fit === 2 ? Image.Stretch : wall.fit === 3 ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            horizontalAlignment: wall.fit === 1 ? Image.AlignLeft : Image.AlignHCenter
            verticalAlignment: wall.fit === 1 ? Image.AlignTop : Image.AlignVCenter
        }
        MultiEffect { anchors.fill: parent; source: pic; visible: cfg.wallblur && a.k > 0 && pic.status === Image.Ready && wall.fit > 1; opacity: a.k; blurEnabled: true; blur: 1; blurMax: 48; autoPaddingEnabled: false }
        // The colours of the cover lie over the picture and breathe with the song.
        Item {
            anchors.fill: parent
            opacity: a.k
            Rectangle { anchors.fill: parent; color: "#000000"; opacity: cfg.walldim }
            Item {
                width: Math.ceil(a.width / 6); height: Math.ceil(a.height / 6)
                scale: 6
                transformOrigin: Item.TopLeft
                opacity: .3
                layer.enabled: true
                layer.smooth: true
                ShaderEffect {
                    anchors.fill: parent
                    property vector2d size: Qt.vector2d(width, height)
                    property real t: a.t
                    property real level: .4
                    property real beat: a.beat
                    property real deep: .2
                    property real cloud: 0
                    property color c1: a.pal[0]
                    property color c2: a.pal[1]
                    property color c3: a.pal[2]
                    property color c4: a.hot
                    fragmentShader: Qt.resolvedUrl("fx/aura.frag.qsb")
                    Behavior on c1 { ColorAnimation { duration: 1600 } }
                    Behavior on c2 { ColorAnimation { duration: 1600 } }
                    Behavior on c3 { ColorAnimation { duration: 1600 } }
                    Behavior on c4 { ColorAnimation { duration: 1600 } }
                }
            }
            Rectangle { anchors.fill: parent; opacity: .75; gradient: Gradient { GradientStop { position: .45; color: "#00000000" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .7) } } visible: cfg.wallsty === 0 || cfg.wallsty === 3 }
        }
    }

    // One word that fills with light as it is sung.
    component Word: Item {
        id: w
        property string txt
        property real px: 60
        property real p: 0
        property bool on: false
        property color lit: "#ffffff"
        property real rest: .34
        width: wt.implicitWidth
        height: wt.implicitHeight
        property real up: on && p > 0 ? 1 : 0
        Behavior on up { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        transform: Translate { y: -w.px * .05 * w.up }
        Text { id: wt; text: w.txt; color: "#ffffff"; opacity: w.on ? w.rest : 1; textFormat: Text.PlainText; font.family: Ui.font; font.pixelSize: w.px; font.weight: Font.Bold; font.letterSpacing: -w.px * .012; style: wall.glass ? Text.Outline : Text.Normal; styleColor: Qt.rgba(0, 0, 0, .35); Behavior on opacity { NumberAnimation { duration: 420 } } }
        Item {
            visible: w.on && w.p > 0
            width: wt.width; height: wt.height
            layer.enabled: visible
            layer.effect: ShaderEffect { property real at: w.p; property real soft: Math.min(.5, 24 * a.u / Math.max(1, wt.width)); fragmentShader: Qt.resolvedUrl("fx/sweep.frag.qsb") }
            Text { text: w.txt; color: w.lit; textFormat: Text.PlainText; font: wt.font }
        }
    }

    Item {
        id: show
        anchors.fill: parent
        opacity: a.k

        // Flow: a few lines at the lower left that move up as the song goes on.
        ListView {
            id: ly
            visible: cfg.wallsty === 0
            x: a.width * .07
            width: a.width * .62
            height: a.height * .5
            y: a.height * .92 - height
            interactive: false
            model: media.lines
            currentIndex: Math.max(0, media.at)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: height * .4
            preferredHighlightEnd: height * .4
            highlightMoveDuration: 850
            // A new list of lines resets its place, so it is tied to the song again and jumps there.
            onCountChanged: if (count > 0) { highlightMoveDuration = 0; currentIndex = Qt.binding(() => Math.max(0, media.at)); positionViewAtIndex(currentIndex, ListView.Center); relax.restart() }
            Timer { id: relax; interval: 120; onTriggered: ly.highlightMoveDuration = 850 }
            spacing: 18 * a.u
            delegate: Item {
                id: row
                required property string modelData
                required property int index
                readonly property int off: index - media.at
                readonly property bool on: off === 0
                readonly property var ws: on ? a.cur : a.split(index)
                width: ly.width
                height: Math.max(fl.height, 40 * a.u)
                opacity: on ? 1 : off === -1 ? .22 : off === 1 ? .42 : off === 2 ? .2 : 0
                scale: on ? 1 : .8
                transformOrigin: Item.Left
                Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 760; easing.type: Easing.OutQuint } }
                Flow {
                    id: fl
                    width: parent.width
                    spacing: 15 * a.u
                    Repeater { model: row.ws; Word { required property var modelData; txt: modelData.w; px: 64 * a.u; on: row.on; p: row.on ? a.pr(modelData) : 1 } }
                }
            }
            layer.enabled: true
            layer.effect: ShaderEffect { property real fade: .12; fragmentShader: Qt.resolvedUrl("fx/fade.frag.qsb") }
        }

        // Poster: the line fills the screen, a word at a time.
        Item {
            id: po
            anchors.fill: parent
            visible: cfg.wallsty === 1
            readonly property int len: a.cur.reduce((n, o) => n + o.w.length + 1, 0)
            readonly property real px: Math.max(84, Math.min(300, 300 * Math.sqrt(15 / Math.max(8, len)))) * a.u
            Flow {
                id: pf
                width: a.width * .84
                x: a.width * .08
                y: (a.height - height) / 2
                spacing: po.px * .2
                Repeater {
                    model: po.visible ? a.cur : []
                    Text {
                        id: pw
                        required property var modelData
                        required property int index
                        readonly property bool hit: a.now >= modelData.s - .04
                        text: modelData.w.toUpperCase()
                        color: index % 4 === 2 ? Qt.tint(a.hot, Qt.rgba(1, 1, 1, .35)) : "#ffffff"
                        font.family: Ui.font
                        font.pixelSize: po.px
                        font.weight: Font.Black
                        font.letterSpacing: -po.px * .035
                        lineHeight: .86
                        textFormat: Text.PlainText
                        opacity: hit ? .96 : 0
                        scale: hit ? 1 : 1.5
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                        Behavior on scale { NumberAnimation { duration: 460; easing.type: Easing.OutExpo } }
                    }
                }
            }
        }

        // Drift: words hang in the air at their own distance, and the last line slowly leaves.
        Item {
            id: dr
            anchors.fill: parent
            visible: cfg.wallsty === 2
            property var rows: []
            function add() {
                if (!visible) return
                const l = a.cur.map((o, i) => Object.assign({ n: a.at, c: a.cur.length }, o))
                rows = rows.filter(r => r.n === a.at - 1).concat(l)
            }
            onVisibleChanged: add()
            Connections { target: a; function onCurChanged() { dr.add() } }
            Repeater {
                model: dr.rows
                Text {
                    id: dw
                    required property var modelData
                    required property int index
                    readonly property real z0: a.rnd(modelData.n * 7.3 + modelData.i * 3.1)
                    readonly property bool now: modelData.n === a.at
                    readonly property int cols: Math.min(5, Math.max(2, Math.ceil(Math.sqrt(modelData.c * 1.7))))
                    readonly property int line: Math.floor(modelData.i / cols)
                    readonly property int lines: Math.ceil(modelData.c / cols)
                    readonly property real px: (64 + 92 * z0) * a.u
                    readonly property bool hit: a.now >= modelData.s - .05
                    text: modelData.w
                    x: a.width * (.08 + .84 * ((modelData.i % cols) + .5) / cols) - width / 2 + (z0 - .5) * 70 * a.u + Math.sin(a.t * .32 + z0 * 9) * (6 + 16 * z0) * a.u
                    y: a.height * (.16 + .66 * (line + .5) / lines) - height / 2 + (a.rnd(modelData.i * 5.7 + modelData.n) - .5) * 90 * a.u + Math.cos(a.t * .27 + z0 * 7) * (5 + 14 * z0) * a.u
                    font.family: Ui.font
                    font.pixelSize: px
                    font.weight: z0 > .5 ? Font.Bold : Font.DemiBold
                    font.letterSpacing: -px * .02
                    color: z0 > .72 ? Qt.tint(a.hot, Qt.rgba(1, 1, 1, .45)) : "#ffffff"
                    textFormat: Text.PlainText
                    opacity: !now ? 0 : hit ? .55 + .42 * z0 : 0
                    scale: !now ? 1.25 : hit ? 1 : .6
                    Behavior on opacity { NumberAnimation { duration: 620; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.OutQuint } }
                }
            }
        }

        // Line: one line just over the taskbar.
        Item {
            id: li
            anchors.fill: parent
            visible: cfg.wallsty === 3
            Flow {
                id: lf
                width: Math.min(a.width * .8, lw.implicitWidth + 2)
                anchors.horizontalCenter: parent.horizontalCenter
                y: a.height - height - 110 * a.u
                spacing: 12 * a.u
                Row { id: lw; visible: false; spacing: 12 * a.u; Repeater { model: li.visible ? a.cur : []; Text { required property var modelData; text: modelData.w; font.family: Ui.font; font.pixelSize: 46 * a.u; font.weight: Font.Bold } } }
                Repeater { model: li.visible ? a.cur : []; Word { required property var modelData; txt: modelData.w; px: 46 * a.u; on: true; rest: .45; p: a.pr(modelData) } }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: a.height - 88 * a.u; text: media.title + "  ·  " + media.artist; color: "#ffffff"; opacity: .55; font.family: Ui.font; font.pixelSize: 19 * a.u; font.weight: Font.DemiBold; textFormat: Text.PlainText }
        }
    }
}
