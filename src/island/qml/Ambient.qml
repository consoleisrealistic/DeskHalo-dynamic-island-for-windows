import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."
import "words.js" as Words

Rectangle {
    id: a
    color: "#000000"
    focus: true
    readonly property real u: Math.max(.6, Math.min(width / 1920, height / 1080))
    readonly property var pal: media.pal.length >= 3 ? media.pal : ["#3d4466", "#5b4a78", "#2f5568"]
    readonly property color hot: media.accent
    readonly property bool words: lyr && media.lines.length > 0
    // The music lock: one look, and the first key press locks the PC.
    property bool guard: false
    property bool qopen: false
    readonly property int mode: guard || cfg.amb === 18 ? 18 : cfg.amb === 5 ? 5 : words ? Math.max(0, Math.min(17, cfg.amb)) : -1
    readonly property var names: ["Flow", "Wall", "Constellation", "Punch", "Messages", "Studio", "Depth", "Lens", "Code", "Branches", "Web", "Lock screen", "Karaoke", "Typewriter", "Vinyl", "Neon", "Cinema", "Credits", "Full art"]
    readonly property var fonts: [[Ui.font, "Modern"], ["Bahnschrift", "Condensed"], ["Georgia", "Serif"], ["Cascadia Code", "Mono"], ["Impact", "Poster"], ["Segoe Print", "Hand"], ["Gabriola", "Elegant"]]
    readonly property string ff: fonts[Math.max(0, Math.min(fonts.length - 1, cfg.lyfont))][0]
    readonly property real ks: Math.max(.6, Math.min(1.6, cfg.lysize))
    readonly property color lit: cfg.lycol === 1 ? Qt.tint(hot, Qt.rgba(1, 1, 1, .4)) : cfg.lycol === 2 ? cfg.lyc2 : "#ffffff"
    readonly property color base: cfg.lycol === 2 ? cfg.lyc1 : "#ffffff"
    readonly property var pats: ["Auto", "Line", "Arc", "Wave", "Spiral", "Orbit", "Zigzag", "Cascade", "Scatter", "Valley"]
    readonly property var swatch: ["#ff375f", "#ff9f0a", "#ffd60a", "#30d158", "#40c8e0", "#0a84ff", "#5e5ce6", "#bf5af2", "#ff6482", "#ffffff", "#a2845e", "#64d2ff"]
    readonly property color bub: cfg.ambbub === 1 ? Qt.tint(a.hot, Qt.rgba(0, 0, 0, .15)) : cfg.ambbub === 2 ? "#30d158" : "#0a84ff"
    property real tx: 0
    property real ty: 0
    property real mx: 0
    property real rt: 0
    readonly property real hb: { var x = Math.max(0, Math.sin(rt * 2.4)); var y = Math.max(0, Math.sin(rt * 2.4 - .55)); return Math.pow(x, 14) + .65 * Math.pow(y, 14) }
    property real my: 0
    property bool lyr: cfg.lyrics
    property bool keys: false
    property bool ui: true
    property real t: 0
    property real now: 0
    property real lv: 0
    property real beat: 0
    property var cur: []
    property int wi: -1
    property bool leaving: false
    opacity: 0
    readonly property string pic: media.hd !== "" ? media.hd : media.art
    Component.onCompleted: { enter.start(); media.look(true); media.tight(true); vol.tap(true); a.sync(); forceActiveFocus() }
    Component.onDestruction: { if (vol) vol.tap(false); if (media) media.tight(false) }
    function leave() { if (leaving) return; leaving = true; exit.start() }
    function wake() { ui = true; idle.restart() }
    function rnd(k) { var x = Math.sin(k * 12.9898 + 78.233) * 43758.5453; return x - Math.floor(x) }
    function pr(o) { return Math.max(0, Math.min(1, (a.now - o.s) / (o.e - o.s))) }
    function split(i) { return Words.split(media.lines, media.stamps, media.cues, i) }
    function sync() { a.wi = -1; a.cur = a.split(media.at) }
    function word(i) { var c = a.cur; return i >= 0 && i < c.length ? c[i].w : "" }
    function nudge(d) { cfg.lyoff = d === 0 ? 0 : Math.max(-3, Math.min(3, Math.round((cfg.lyoff + d) * 10) / 10)); tag.show(cfg.lyoff === 0 ? "Lyrics timing reset" : "Lyrics " + (cfg.lyoff > 0 ? "+" : "") + cfg.lyoff.toFixed(1) + " s") }
    function style(d) { cfg.amb = (Math.max(0, cfg.amb) + d + 19) % 19; tag.show(a.words || cfg.amb === 5 || cfg.amb === 18 ? a.names[cfg.amb] : a.names[cfg.amb] + (a.lyr ? " · needs lyrics, none found for this song" : " · lyrics are off, press L")) }
    function line(i) { return i >= 0 && i < media.lines.length && media.lines[i] ? media.lines[i] : "" }
    function snap(v) { v.highlightMoveDuration = 0; v.currentIndex = Qt.binding(() => Math.max(0, media.at)); v.positionViewAtIndex(v.currentIndex, ListView.Center); relax.target = v; relax.restart() }
    Timer { id: relax; property var target; interval: 120; onTriggered: if (target) target.highlightMoveDuration = target === ml ? 650 : 700 }
    function seek(d) { if (media.dur > 0) media.seek(Math.max(0, Math.min(1, (media.pos + d) / media.dur))) }

    Connections {
        target: media
        function onLined() { a.sync() }
        function onTexted() { a.sync() }
    }
    NumberAnimation { id: enter; target: a; property: "opacity"; to: 1; duration: 520; easing.type: Easing.OutCubic }
    SequentialAnimation {
        id: exit
        NumberAnimation { target: a; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InCubic }
        ScriptAction { script: hub.act("ambient") }
    }
    Timer { id: idle; interval: 3000; running: true; onTriggered: if (!vb.held && !sb.held && !panel.open) a.ui = false }
    FrameAnimation {
        running: a.visible
        onTriggered: {
            var dt = Math.min(.1, frameTime)
            a.t += dt * (media.play ? 1 : .15)
            a.rt += dt * [.25, .5, 1, 2, 4][Math.max(0, Math.min(4, cfg.rimspd))] * (cfg.rimanim === 3 ? 0 : cfg.rimanim === 2 ? .35 : cfg.rimanim === 4 ? 2.5 : 1) * (media.play || cfg.rimanim > 0 ? 1 : .15)
            media.sing()
            a.now = media.now() - cfg.lyoff
            a.lv += ((media.play ? vol.lvl() : 0) - a.lv) * Math.min(1, dt * 14)
            a.beat = media.play ? vol.hit() : a.beat * .9
            var q = Math.min(1, dt * 5)
            a.mx += ((cfg.ambtilt ? a.tx : 0) - a.mx) * q
            a.my += ((cfg.ambtilt ? a.ty : 0) - a.my) * q
            var c = a.cur, k = -1
            for (var i = 0; i < c.length; i++) { if (a.now >= c[i].s) k = i; else break }
            if (k !== a.wi && c === a.cur) a.wi = k
        }
    }

    Keys.onPressed: (e) => {
        if (a.guard) { hub.act("locknow"); e.accepted = true; return }
        a.wake()
        if (e.key === Qt.Key_Escape || e.key === Qt.Key_F11) { a.leave(); e.accepted = true }
        else if (e.key === Qt.Key_Space) { media.tog(); e.accepted = true }
        else if (e.key === Qt.Key_Right) { media.next(); e.accepted = true }
        else if (e.key === Qt.Key_Left) { media.prev(); e.accepted = true }
        else if (e.key === Qt.Key_Q) { if (a.mode === 18) full.item.go(full.item.view === "queue" ? "lyrics" : "queue"); else a.qopen = !a.qopen; e.accepted = true }
        else if (e.key === Qt.Key_L) { a.lyr = !a.lyr; e.accepted = true }
        else if (e.key === Qt.Key_Question || e.key === Qt.Key_Slash || e.key === Qt.Key_H) { a.keys = !a.keys; e.accepted = true }
        else if (e.key === Qt.Key_S) { a.style(e.modifiers & Qt.ShiftModifier ? -1 : 1); e.accepted = true }
        else if (e.key === Qt.Key_Comma) { panel.open = !panel.open; e.accepted = true }
        else if (e.key === Qt.Key_G) { cfg.ambrim = !cfg.ambrim; tag.show(cfg.ambrim ? "Edge light on" : "Edge light off"); e.accepted = true }
        else if (e.key === Qt.Key_BracketRight) { a.nudge(.1); e.accepted = true }
        else if (e.key === Qt.Key_BracketLeft) { a.nudge(-.1); e.accepted = true }
        else if (e.key === Qt.Key_Backslash) { a.nudge(0); e.accepted = true }
        else if (e.key === Qt.Key_Up) { vol.set(Math.min(1, vol.v + .05)); e.accepted = true }
        else if (e.key === Qt.Key_Down) { vol.set(Math.max(0, vol.v - .05)); e.accepted = true }
    }

    component Wd: Item {
        id: w
        property string txt
        property real p: 0
        property real px: 40
        property real dim: .32
        property color lit: a.lit
        property color ink: a.base
        property int wt: Font.Bold
        property real ls: 0
        readonly property bool go: p > 0
        width: base.implicitWidth
        height: base.implicitHeight
        transform: Translate { y: w.lift }
        property real lift: go ? 0 : px * .07
        Behavior on lift { SpringAnimation { spring: 5; damping: .3; epsilon: .01 } }
        Text { id: base; text: w.txt; color: w.ink; opacity: w.dim; textFormat: Text.PlainText; font.family: a.ff; font.pixelSize: w.px * a.ks; font.weight: w.wt; font.letterSpacing: w.ls }
        // The colour runs through a word with a soft edge.
        Item {
            visible: w.p > 0
            width: base.width
            height: base.height
            layer.enabled: w.p > 0 && w.p < 1
            layer.effect: ShaderEffect { property real at: w.p; property real soft: Math.min(.45, w.px * .5 / Math.max(1, base.width)); fragmentShader: Qt.resolvedUrl("fx/sweep.frag.qsb") }
            Text { text: w.txt; color: w.lit; textFormat: Text.PlainText; font.family: a.ff; font.pixelSize: w.px * a.ks; font.weight: w.wt; font.letterSpacing: w.ls }
        }
    }
    component Star: Item {
        id: sr
        property color c: "#ffffff"
        property real s: 10
        x: -width / 2
        y: -height / 2
        width: s * 2.4
        height: width
        Shape {
            x: parent.width / 2
            y: parent.height / 2
            scale: sr.s / 10
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: "transparent"; fillColor: sr.c; PathSvg { path: "M0 -10Q1.5 -1.5 10 0Q1.5 1.5 0 10Q-1.5 1.5 -10 0Q-1.5 -1.5 0 -10Z" } }
        }
    }
    component Glow: MultiEffect {
        property real k: 1
        shadowEnabled: true
        shadowColor: a.hot
        shadowBlur: 1
        blurMax: 48
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
        shadowOpacity: Math.min(1, (.5 + a.beat * .35 + a.lv * .15) * k)
        autoPaddingEnabled: true
    }

    Item {
        id: back
        anchors.fill: parent
        Item {
            readonly property int q: cfg.ambhq ? 2 : 4
            width: Math.ceil(a.width / q)
            height: Math.ceil(a.height / q)
            scale: q
            transformOrigin: Item.TopLeft
            layer.enabled: true
            layer.smooth: true
            ShaderEffect {
                anchors.fill: parent
                property vector2d size: Qt.vector2d(width, height)
                property real t: a.t
                property real level: a.lv
                property real beat: a.beat
                property real deep: a.mode === 2 ? 1 : a.mode === 1 ? .5 : a.mode === 3 ? .05 : a.mode === 5 ? .7 : .32
                property real cloud: a.mode === 3 ? 1 : 0
                property color c1: a.pal[0]
                property color c2: a.pal[1]
                property color c3: a.pal[2]
                property color c4: a.hot
                fragmentShader: Qt.resolvedUrl("fx/aura.frag.qsb")
                Behavior on deep { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
                Behavior on cloud { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
                Behavior on c1 { ColorAnimation { duration: 1600 } }
                Behavior on c2 { ColorAnimation { duration: 1600 } }
                Behavior on c3 { ColorAnimation { duration: 1600 } }
                Behavior on c4 { ColorAnimation { duration: 1600 } }
            }
        }
        Item {
            id: sky0
            anchors.fill: parent
            opacity: a.mode === 2 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 700 } }
            Repeater {
                model: 54
                Rectangle {
                    required property int index
                    readonly property real k: a.rnd(index * 3.1 + 2)
                    x: a.rnd(index * 1.7 + 9) * a.width
                    y: a.rnd(index * 2.3 + 4) * a.height
                    width: (1.2 + k * 2.2) * a.u
                    height: width
                    radius: width / 2
                    color: index % 4 === 0 ? a.hot : "#ffffff"
                    opacity: sky0.visible ? .1 + .34 * (.5 + .5 * Math.sin(a.t * (.5 + k * 1.6) + index)) + a.beat * .12 * k : 0
                }
            }
        }
        Item {
            id: wall
            anchors.centerIn: parent
            width: a.width * 1.3
            height: a.height * 1.3
            rotation: -7
            opacity: a.mode === 1 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 700 } }
            readonly property real rh: height / 8
            Repeater {
                model: 8
                Text {
                    id: wr
                    required property int index
                    readonly property int li: media.at - 3 + index
                    readonly property string s: li >= 0 && li < media.lines.length && media.lines[li] ? media.lines[li] : media.title
                    readonly property real seg: implicitWidth / 4
                    readonly property real run: wall.visible ? (a.t * (22 + (index * 7 % 5) * 9) * a.u) % Math.max(1, seg) : 0
                    text: (s.toUpperCase() + "   ").repeat(4)
                    textFormat: Text.PlainText
                    y: index * wall.rh + (wall.rh - height) / 2
                    x: index % 2 ? run - seg : -run
                    color: a.hot
                    opacity: index === 3 ? .42 + a.beat * .14 : .1 + .05 * (index % 3)
                    font.family: Ui.font
                    font.pixelSize: wall.rh * .92
                    font.weight: Font.Black
                    font.letterSpacing: -wall.rh * .03
                    Behavior on opacity { NumberAnimation { duration: 500 } }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, .3) }
                GradientStop { position: .5; color: Qt.rgba(0, 0, 0, .04) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .5) }
            }
        }
    }

    ShaderEffect {
        id: rim
        z: 15
        anchors.fill: parent
        blending: true
        visible: opacity > 0
        opacity: cfg.ambrim ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 600 } }
        property vector2d size: Qt.vector2d(width, height)
        property real t: a.rt
        property real level: cfg.rimanim === 0 || cfg.rimanim === 6 ? a.lv : cfg.rimanim === 1 ? .32 + .26 * Math.sin(a.rt * 1.4) : cfg.rimanim === 4 ? .25 + a.lv * 1.1 : cfg.rimanim === 5 ? .18 + a.hb * .85 : .3
        property real beat: cfg.rimanim === 0 || cfg.rimanim === 6 ? a.beat : cfg.rimanim === 4 ? Math.min(1.4, a.beat * 1.6) : cfg.rimanim === 5 ? a.hb * .8 : 0
        property real flash: cfg.rimanim === 4 ? Math.pow(a.beat, 3) * 1.3 : 0
        property real spin: cfg.rimanim === 4 ? a.rt * .5 : cfg.rimanim === 6 ? a.rt * .06 : 0
        property real shape: cfg.rimshape
        property real thick: 26 * a.u * cfg.rimth
        property real power: cfg.ambpow * (media.play || cfg.rimanim > 0 ? 1 : .45) * (a.mode === 2 ? 1.5 : 1)
        property real rad: cfg.rimrad * 120 * a.u
        property color c1: cfg.rimcol ? cfg.rimc1 : a.pal[0]
        property color c2: cfg.rimcol ? cfg.rimc2 : a.pal[1]
        property color c3: cfg.rimcol ? Qt.tint(cfg.rimc1, Qt.rgba(1, 1, 1, .25)) : a.pal[2]
        property color c4: cfg.rimcol ? Qt.tint(cfg.rimc2, Qt.rgba(1, 1, 1, .2)) : a.hot
        fragmentShader: Qt.resolvedUrl("fx/rim.frag.qsb")
        Behavior on power { NumberAnimation { duration: 900 } }
        Behavior on c1 { ColorAnimation { duration: 1600 } }
        Behavior on c2 { ColorAnimation { duration: 1600 } }
        Behavior on c3 { ColorAnimation { duration: 1600 } }
        Behavior on c4 { ColorAnimation { duration: 1600 } }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: a.ui ? Qt.ArrowCursor : Qt.BlankCursor
        property point last: Qt.point(-1, -1)
        onPositionChanged: (e) => { a.tx = (e.x / width - .5) * 2; a.ty = (e.y / height - .5) * 2; if (Math.abs(e.x - last.x) + Math.abs(e.y - last.y) > 2) { last = Qt.point(e.x, e.y); a.wake() } }
        onExited: { a.tx = 0; a.ty = 0 }
        onPressed: a.wake()
        onDoubleClicked: a.leave()
        onWheel: (e) => { a.wake(); vol.set(Math.max(0, Math.min(1, vol.v + (e.angleDelta.y > 0 ? .04 : -.04)))) }
    }

    component Cover: Item {
        id: cv
        property string src
        property real rr: 34 * a.u
        property int px: 1400
        // A new picture fades in over the last one.
        property bool melt: true
        property string was
        property string cur
        onSrcChanged: { if (melt && cur !== "" && src !== "" && src !== cur) { was = cur; ce.opacity = 0 } cur = src }
        Component.onCompleted: cur = src
        anchors.fill: parent
        Loader { anchors.fill: parent; active: cv.was !== ""; sourceComponent: DkClip { radius: cv.rr; Image { asynchronous: true; anchors.fill: parent; source: cv.was; fillMode: Image.PreserveAspectCrop; mipmap: true; sourceSize.width: cv.px } } }
        Image { id: ci; onStatusChanged: if (status === Image.Ready && ce.opacity < 1) cin.restart(); anchors.fill: parent; source: cv.src; visible: false; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; smooth: true; sourceSize.width: cv.px; sourceSize.height: cv.px }
        Rectangle { id: cm; anchors.fill: parent; radius: cv.rr; visible: false; layer.enabled: true; layer.smooth: true }
        NumberAnimation { id: cin; target: ce; property: "opacity"; to: 1; duration: cfg.anim ? 900 : 0; easing.type: Easing.InOutSine; onFinished: cv.was = "" }
        MultiEffect { id: ce; anchors.fill: parent; source: ci; visible: ci.status === Image.Ready; maskEnabled: true; maskSource: cm; maskThresholdMin: .5; maskSpreadAtMin: 1 }
    }

    Item {
        id: stage
        readonly property bool on: a.mode <= 0
        readonly property real side: Math.min(a.height * .44, a.width * .28, 540)
        readonly property real colw: a.words ? Math.min(a.width * .36, 700) : Math.min(a.width * .5, 900)
        readonly property real gapw: a.words ? a.width * .06 : 0
        readonly property real lyricw: Math.min(a.width * .46, 880)
        width: a.words ? colw + gapw + lyricw : colw
        height: parent.height
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: on ? 1 : 0
        visible: opacity > 0
        scale: on ? 1 : .96
        Behavior on opacity { NumberAnimation { duration: 500 } }
        Behavior on scale { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

        Item {
            id: left
            width: stage.colw
            height: col.height
            y: (a.height - height) / 2 - 24 * a.u
            Column {
                id: col
                width: parent.width
                spacing: 0
                Item {
                    id: hero
                    width: stage.side
                    height: stage.side
                    x: a.words ? 0 : (parent.width - width) / 2
                    Behavior on x { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                    scale: (media.play ? 1 : .93) + a.beat * .012
                    Behavior on scale { enabled: a.beat < .02; SpringAnimation { spring: 3; damping: .32; epsilon: .001 } }
                    transform: [
                        Translate { y: Math.sin(a.t * .8) * 6 * a.u },
                        Rotation { origin.x: hero.width / 2; origin.y: hero.height / 2; axis { x: 0; y: 1; z: 0 } angle: a.mx * 11 },
                        Rotation { origin.x: hero.width / 2; origin.y: hero.height / 2; axis { x: 1; y: 0; z: 0 } angle: -a.my * 9 }
                    ]
                    RectangularShadow {
                        x: 18; y: 34
                        width: parent.width - 36
                        height: parent.height - 36
                        radius: 40 * a.u
                        blur: 90 * a.u
                        color: Qt.rgba(0, 0, 0, .7)
                    }
                    RectangularShadow {
                        anchors.fill: parent
                        radius: 36 * a.u
                        blur: (110 + a.beat * 50) * a.u
                        spread: 6 + a.lv * 10
                        color: a.hot
                        opacity: media.play ? .3 + a.lv * .22 + a.beat * .2 : .12
                        Behavior on color { ColorAnimation { duration: 900 } }
                    }
                    Rectangle { anchors.fill: parent; radius: 34 * a.u; color: "#16161a"; Ico { anchors.centerIn: parent; n: "note"; s: parent.width * .26; c: Ui.faint } }
                    Cover { id: back0; src: ""; melt: false }
                    Cover { id: front; src: a.pic; px: 2048; melt: false }
                    Rectangle {
                        anchors.fill: parent
                        radius: 34 * a.u
                        opacity: .14 + Math.abs(a.mx) * .1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, a.mx < 0 ? .5 : 0) }
                            GradientStop { position: .5 + a.mx * .3; color: "transparent" }
                            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, a.mx > 0 ? .5 : 0) }
                        }
                    }
                    Connections {
                        target: a
                        function onPicChanged() { if (front.src === a.pic) return; back0.src = front.src; front.opacity = 0; front.scale = 1.06; front.src = a.pic; flipin.restart() }
                    }
                    ParallelAnimation {
                        id: flipin
                        NumberAnimation { target: front; property: "opacity"; to: 1; duration: 700; easing.type: Easing.OutCubic }
                        NumberAnimation { target: front; property: "scale"; to: 1; duration: 900; easing.type: Easing.OutCubic }
                    }
                    Rectangle { anchors.fill: parent; radius: 34 * a.u; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .16) }
                }
                Item { width: 1; height: 40 * a.u }
                T {
                    id: ti
                    width: parent.width
                    horizontalAlignment: a.words ? Text.AlignLeft : Text.AlignHCenter
                    text: media.has ? media.title : Ui.tr("Nothing playing")
                    font.family: Ui.font
                    font.pixelSize: 54 * a.u
                    font.weight: Font.Black
                    font.letterSpacing: -1.2
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                    lineHeight: .98
                    onTextChanged: tin.restart()
                    NumberAnimation { id: tin; target: ti; property: "opacity"; from: 0; to: 1; duration: 600 }
                }
                Item { width: 1; height: 10 * a.u }
                T { width: parent.width; horizontalAlignment: ti.horizontalAlignment; text: media.has ? media.artist : Ui.tr("Play something and it appears here"); font.pixelSize: 27 * a.u; font.weight: Font.Medium; color: Qt.rgba(1, 1, 1, .78) }
                Item { width: 1; height: 4 * a.u }
                T { width: parent.width; horizontalAlignment: ti.horizontalAlignment; visible: text !== ""; text: media.album; font.pixelSize: 19 * a.u; color: Qt.rgba(1, 1, 1, .5) }
                Item { width: 1; height: 28 * a.u }
                Item {
                    width: a.words ? parent.width : Math.min(parent.width, 720 * a.u)
                    x: (parent.width - width) / 2
                    height: 44 * a.u
                    Bar { id: sb; width: parent.width; h: 6; c: "#ffffff"; live: media.has && media.dur > 0; v: media.dur > 0 ? media.pos / media.dur : 0; glide: 1000; onDone: (v) => media.seek(v); onMoved: a.wake() }
                    T { y: 24; text: Ui.clock(media.pos); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 15 * a.u; opacity: media.dur > 0 ? 1 : 0 }
                    T { y: 24; anchors.right: parent.right; text: "-" + Ui.clock(Math.max(0, media.dur - media.pos)); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 15 * a.u; opacity: media.dur > 0 ? 1 : 0 }
                }
                Item { width: 1; height: 18 * a.u; visible: cfg.viz }
                Row {
                    id: eq
                    visible: cfg.viz
                    x: a.words ? 0 : (parent.width - width) / 2
                    Behavior on x { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                    height: 46 * a.u
                    spacing: 5 * a.u
                    opacity: media.play ? .95 : .3
                    Behavior on opacity { NumberAnimation { duration: 600 } }
                    Repeater {
                        model: 36
                        Item {
                            required property int index
                            width: 5 * a.u
                            height: eq.height
                            readonly property real e: !stage.visible ? 0 : Math.max(.06, (.25 + .75 * a.lv) * Math.abs(Math.sin(a.t * (2.3 + (index * 37 % 11) * .47) + index * 1.31) * Math.cos(a.t * (1.1 + (index * 13 % 7) * .23) + index * .7)) + a.beat * .3 * a.rnd(index))
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(width, parent.height * Math.min(1, parent.e))
                                radius: width / 2
                                color: Qt.tint(a.pal[index % 3], Qt.rgba(1, 1, 1, .35))
                                Behavior on color { ColorAnimation { duration: 900 } }
                            }
                        }
                    }
                }
            }
        }

        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: lv
            x: stage.colw + stage.gapw
            width: stage.lyricw
            height: a.height * .7
            y: (a.height - height) / 2 - 10 * a.u
            visible: opacity > 0
            opacity: a.mode === 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
            interactive: false
            model: a.mode === 0 ? media.lines : []
            currentIndex: Math.max(0, media.at)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: height * .36
            preferredHighlightEnd: height * .36
            highlightMoveDuration: 700
            onCountChanged: if (count > 0) a.snap(lv)
            spacing: 26 * a.u
            delegate: Item {
                id: row
                required property string modelData
                required property int index
                readonly property bool on: index === media.at
                readonly property var ws: on ? a.cur : a.split(index)
                width: lv.width
                height: Math.max(fl.height, 50 * a.u)
                opacity: on ? 1 : index < media.at ? .16 : Math.max(.12, .46 - (index - media.at - 1) * .1)
                scale: (on ? 1 : .8) + (on ? a.beat * .012 : 0)
                transformOrigin: Item.Left
                Behavior on opacity { NumberAnimation { duration: 500 } }
                Behavior on scale { enabled: !row.on || a.beat < .02; NumberAnimation { duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                Flow {
                    id: fl
                    width: parent.width
                    spacing: 13 * a.u
                    Repeater {
                        model: row.ws
                        Wd { required property var modelData; txt: modelData.w; px: 56 * a.u; wt: Font.Black; ls: -.8; dim: row.on ? .3 : 1; p: row.on ? a.pr(modelData) : 0 }
                    }
                    Text { visible: row.ws.length === 0; text: "♪"; color: "#ffffff"; font.pixelSize: 56 * a.u; font.weight: Font.Bold; opacity: row.on ? .5 + .5 * Math.sin(a.t * 3) : 1 }
                }
                layer.enabled: on
                layer.effect: Glow {}
            }
            layer.enabled: true
            layer.effect: ShaderEffect {
                property real fade: .2
                fragmentShader: "fx/fade.frag.qsb"
            }
        }
    }

    Item {
        id: glass
        readonly property bool on: a.mode === 1
        anchors.centerIn: parent
        width: Math.min(a.width * .56, 1040 * a.u)
        height: cc.height + 76 * a.u
        opacity: on ? 1 : 0
        visible: opacity > 0
        scale: (on ? 1 : .94) + a.beat * .006
        Behavior on opacity { NumberAnimation { duration: 500 } }
        Behavior on height { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        RectangularShadow { anchors.fill: parent; radius: 44 * a.u; blur: 110 * a.u; spread: 2; color: Qt.rgba(0, 0, 0, .7) }
        RectangularShadow { anchors.fill: parent; radius: 44 * a.u; blur: (70 + a.beat * 40) * a.u; color: a.hot; opacity: .16 + a.lv * .16 + a.beat * .12 }
        ShaderEffectSource { id: gs; anchors.fill: parent; sourceItem: back; sourceRect: Qt.rect(glass.x, glass.y, glass.width, glass.height); live: glass.visible; visible: false; textureSize: Qt.size(Math.ceil(glass.width / 2), Math.ceil(glass.height / 2)) }
        Rectangle { id: gm; anchors.fill: parent; radius: 44 * a.u; visible: false; layer.enabled: true; layer.smooth: true }
        MultiEffect { anchors.fill: parent; source: gs; blurEnabled: true; blur: 1; blurMax: 64; saturation: .35; brightness: -.06; maskEnabled: true; maskSource: gm; maskThresholdMin: .5; maskSpreadAtMin: 1 }
        Rectangle {
            anchors.fill: parent
            radius: 44 * a.u
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(a.hot.r * .5, a.hot.g * .5, a.hot.b * .5, .5) }
                GradientStop { position: 1; color: Qt.rgba(a.hot.r * .18, a.hot.g * .18, a.hot.b * .18, .62) }
            }
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .2)
        }
        Column {
            id: cc
            x: 44 * a.u
            y: 38 * a.u
            width: parent.width - 88 * a.u
            spacing: 26 * a.u
            Row {
                spacing: 18 * a.u
                Item {
                    width: 78 * a.u
                    height: width
                    Rectangle { anchors.fill: parent; radius: 16 * a.u; color: "#16161a" }
                    Cover { src: a.pic; rr: 16 * a.u; px: 256 }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: cc.width - 96 * a.u
                    spacing: 2 * a.u
                    T { width: parent.width; text: media.title; font.family: Ui.font; font.pixelSize: 30 * a.u; font.weight: Font.Bold }
                    T { width: parent.width; text: media.album ? media.artist + "  ·  " + media.album : media.artist; font.pixelSize: 21 * a.u; color: Qt.rgba(1, 1, 1, .66) }
                }
            }
            Item {
                width: parent.width
                height: Math.max(gf.height, 70 * a.u)
                Flow {
                    id: gf
                    width: parent.width
                    spacing: 13 * a.u
                    Repeater {
                        model: a.mode === 1 ? a.cur : []
                        Wd { required property var modelData; txt: modelData.w; px: 60 * a.u; wt: Font.Black; ls: -.8; dim: .36; p: a.pr(modelData) }
                    }
                    Text { visible: a.cur.length === 0; text: "♪"; color: "#ffffff"; font.pixelSize: 60 * a.u; font.weight: Font.Bold; opacity: .5 + .5 * Math.sin(a.t * 3) }
                }
                layer.enabled: glass.on
                layer.effect: Glow { shadowColor: "#ffffff"; k: .7 }
            }
            Text {
                width: parent.width
                readonly property int ni: media.at + 1
                text: ni < media.lines.length ? media.lines[ni] : ""
                visible: text !== ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: a.hot
                opacity: .62
                font.family: Ui.font
                font.pixelSize: 38 * a.u
                font.weight: Font.Bold
                font.letterSpacing: -.5
            }
        }
    }

    Item {
        id: sky
        readonly property bool on: a.mode === 2
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        property var pts: []
        readonly property var nil: ({ x: 0, y: 0, s: 0, e: 0, r: -1 })
        property var src: a.cur
        onSrcChanged: if (on) hop.restart(); else lay()
        Connections { target: cfg; function onValueChanged(k, v) { if (k === "ambpat" && sky.on) hop.restart() } }
        onOnChanged: lay()
        property int pat: 1
        function shape(k, j, n, seed) {
            var W = a.width, H = a.height, u = a.u, f = n > 1 ? j / (n - 1) : .5, x, y, r, ang
            if (k === 2) {
                ang = Math.PI * (1.12 - f * 1.24)
                r = Math.min(W * .34, H * .42)
                x = W / 2 + Math.cos(ang) * r * 1.25; y = H * .7 - Math.sin(ang) * r
            } else if (k === 3) {
                x = W * (.16 + f * .68); y = H * .5 + Math.sin(f * Math.PI * 2.2 + seed) * H * .17
            } else if (k === 4) {
                ang = f * Math.PI * 3.1 + seed; r = (60 + f * Math.min(W, H) * .34) * (u > 0 ? 1 : 1)
                x = W / 2 + Math.cos(ang) * r * 1.35; y = H / 2 + Math.sin(ang) * r
            } else if (k === 5) {
                ang = -Math.PI / 2 + f * Math.PI * 2 * (n > 1 ? (n - 1) / n : 1) + seed * .3; r = Math.min(W * .3, H * .32)
                x = W / 2 + Math.cos(ang) * r * 1.3; y = H / 2 + Math.sin(ang) * r
            } else if (k === 6) {
                x = W * (.14 + f * .72); y = H * .5 + (j % 2 ? 1 : -1) * H * (.1 + a.rnd(seed + j) * .06)
            } else if (k === 7) {
                var cols = Math.max(3, Math.ceil(n / 2))
                x = W * (.16 + f * .68); y = H * (.24 + f * .52) + (j % 2 ? -1 : 1) * 30 * u
            } else if (k === 8) {
                x = W * (.16 + a.rnd(seed + j * 2.1) * .68); y = H * (.24 + a.rnd(seed + j * 5.3) * .5)
                for (var q = 0; q < j; q++) { var o = sky.tmp[q]; if (o && Math.hypot(o.x - x, o.y - y) < 150 * u) { x = W * (.16 + a.rnd(seed + j * 9.1 + q) * .68); y = H * (.24 + a.rnd(seed + j * 3.9 + q) * .5) } }
            } else if (k === 9) {
                x = W * (.16 + f * .68); y = H * (.3 + (1 - Math.abs(f - .5) * 2) * .38)
            } else {
                return null
            }
            return { x: x, y: y, up: (k === 2 || k === 5) ? y < H / 2 : j % 2 === 0 }
        }
        property var tmp: []
        function lay() {
            var c = on ? a.cur : [], n = c.length, out = []
            var seed = media.at * 7.3 + 1
            var k = cfg.ambpat > 0 ? cfg.ambpat : 1 + Math.abs(media.at * 7 + 3) % 9
            pat = k
            tmp = []
            if (k === 1) {
                var rows = n > 8 ? 2 : 1, per = Math.ceil(n / rows)
                for (var j = 0; j < n; j++) {
                    var r = Math.floor(j / per), q = j - r * per, cnt = r === rows - 1 ? n - r * per : per
                    var span = a.width * (cnt > 5 ? .66 : cnt > 2 ? .5 : .3), x0 = (a.width - span) / 2
                    var yc = a.height * (rows === 2 ? (r ? .64 : .36) : .5)
                    var x = x0 + (cnt > 1 ? q / (cnt - 1) : .5) * span + (a.rnd(seed + j) - .5) * span / Math.max(2, cnt) * .3
                    var y = yc + ((q + r) % 2 ? 1 : -1) * (28 + a.rnd(seed + j * 3.7) * 62) * a.u
                    out.push({ x: x, y: y, w: c[j].w, s: c[j].s, e: c[j].e, i: j, r: r, up: (q + r) % 2 === 0 })
                }
            } else {
                for (var i = 0; i < n; i++) {
                    var p = shape(k, i, n, seed)
                    tmp.push(p)
                    out.push({ x: p.x, y: p.y, w: c[i].w, s: c[i].s, e: c[i].e, i: i, r: 0, up: p.up })
                }
            }
            pts = out
        }
        SequentialAnimation {
            id: hop
            NumberAnimation { target: field; property: "opacity"; to: 0; duration: 150 }
            ScriptAction { script: sky.lay() }
            ParallelAnimation {
                NumberAnimation { target: field; property: "opacity"; to: 1; duration: 380; easing.type: Easing.OutCubic }
                NumberAnimation { target: field; property: "scale"; from: .965; to: 1; duration: 700; easing.type: Easing.OutCubic }
            }
        }
        Item {
            id: field
            anchors.fill: parent
            Repeater {
                model: Math.max(0, sky.pts.length - 1)
                Rectangle {
                    required property int index
                    readonly property var p0: sky.pts[index] || sky.nil
                    readonly property var p1: sky.pts[index + 1] || sky.nil
                    readonly property real len: Math.hypot(p1.x - p0.x, p1.y - p0.y)
                    readonly property real g: Math.max(0, Math.min(1, (a.now - (p1.s - .32)) / .32))
                    x: p0.x
                    y: p0.y - height / 2
                    width: len
                    height: Math.max(1, 1.6 * a.u)
                    transformOrigin: Item.Left
                    visible: p0.r === p1.r
                    rotation: Math.atan2(p1.y - p0.y, p1.x - p0.x) * 180 / Math.PI
                    color: Qt.rgba(a.hot.r, a.hot.g, a.hot.b, .16)
                    Rectangle { width: parent.width * parent.g; height: parent.height; color: a.hot; opacity: .85 }
                }
            }
            Repeater {
                model: sky.pts
                Item {
                    id: nd
                    required property var modelData
                    readonly property int st: a.wi === modelData.i ? 1 : a.now >= modelData.s ? 2 : 0
                    x: modelData.x
                    y: modelData.y
                    z: st === 1 ? 2 : 0
                    RectangularShadow {
                        anchors.centerIn: parent
                        width: (nd.st === 1 ? 60 + a.beat * 40 : 16) * a.u
                        height: width
                        radius: width / 2
                        blur: (nd.st === 1 ? 110 : 30) * a.u
                        color: a.hot
                        opacity: nd.st === 1 ? .55 + a.beat * .25 : nd.st === 2 ? .35 : 0
                        Behavior on opacity { NumberAnimation { duration: 260 } }
                    }
                    Star {
                        c: nd.st ? Qt.tint(a.hot, Qt.rgba(1, 1, 1, nd.st === 1 ? .5 : 0)) : Qt.rgba(a.hot.r, a.hot.g, a.hot.b, .5)
                        s: (nd.st === 1 ? 17 + a.beat * 7 : nd.st === 2 ? 10 : 7) * a.u
                        rotation: nd.st === 1 ? 45 : 0
                        Behavior on s { enabled: a.beat < .02; SpringAnimation { spring: 5; damping: .3; epsilon: .01 } }
                        Behavior on rotation { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }
                        layer.enabled: nd.st === 1
                        layer.effect: Glow { k: 1.6; blurMax: 32 }
                    }
                    Text {
                        id: lab
                        text: nd.modelData.w
                        textFormat: Text.PlainText
                        x: -width / 2
                        y: nd.modelData.up ? -height - (nd.st === 1 ? 22 : 10) * a.u : (nd.st === 1 ? 16 : 6) * a.u
                        transformOrigin: nd.modelData.up ? Item.Bottom : Item.Top
                        scale: nd.st === 1 ? 1 : nd.st === 2 ? .46 : .36
                        color: nd.st ? Qt.tint(a.hot, Qt.rgba(1, 1, 1, nd.st === 1 ? .28 : 0)) : a.hot
                        opacity: nd.st === 1 ? 1 : nd.st === 2 ? .82 : .42
                        font.family: Ui.font
                        font.pixelSize: 70 * a.u
                        font.weight: Font.Black
                        font.letterSpacing: -1
                        Behavior on scale { SpringAnimation { spring: 4.2; damping: .26; epsilon: .001 } }
                        Behavior on opacity { NumberAnimation { duration: 260 } }
                        layer.enabled: nd.st === 1
                        layer.effect: Glow { k: 1.3 }
                    }
                }
            }
            Text { anchors.centerIn: parent; visible: a.cur.length === 0; text: "✦"; color: a.hot; font.pixelSize: 70 * a.u; opacity: .4 + .5 * Math.sin(a.t * 2.4) * Math.sin(a.t * 2.4); scale: 1 + a.beat * .2 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: a.height * .83
            width: a.width * .6
            horizontalAlignment: Text.AlignHCenter
            readonly property int ni: media.at + 1
            text: ni < media.lines.length ? media.lines[ni] : ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: a.hot
            opacity: .34
            font.family: Ui.font
            font.pixelSize: 22 * a.u
            font.weight: Font.Medium
            font.letterSpacing: 1.2
        }
    }

    Item {
        id: punch
        readonly property bool on: a.mode === 3
        readonly property var c: a.cur
        readonly property int k: Math.max(0, a.wi)
        readonly property string w: c.length ? c[Math.min(k, c.length - 1)].w : "♪"
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        onWChanged: if (on) { big.r0 = (a.rnd(a.wi * 3.3 + media.at) - .5) * 7; big.r1 = (a.rnd(a.wi * 1.7 + media.at + 5) - .5) * 2.4; slam.restart() }
        ParallelAnimation {
            id: slam
            NumberAnimation { target: big; property: "k"; from: 1.42; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
            NumberAnimation { target: big; property: "opacity"; from: .3; to: 1; duration: 110 }
            NumberAnimation { target: big; property: "rotation"; from: big.r0; to: big.r1; duration: 600; easing.type: Easing.OutCubic }
            NumberAnimation { target: big; property: "dy"; from: 34 * a.u; to: 0; duration: 480; easing.type: Easing.OutCubic }
        }
        RectangularShadow { anchors.centerIn: parent; width: a.width * .5; height: a.height * .3; radius: height / 2; blur: 260 * a.u; color: Qt.rgba(0, 0, 0, .55) }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: big.y - height - 4 * a.u
            text: a.word(a.wi - 1)
            textFormat: Text.PlainText
            color: "#ffffff"
            opacity: .3
            font.family: Ui.font
            font.pixelSize: 44 * a.u
            font.weight: Font.Bold
        }
        Text {
            id: big
            property real k: 1
            property real dy: 0
            property real r0: 0
            property real r1: 0
            x: (a.width - width) / 2
            y: a.height * .46 - height / 2 + dy
            width: a.width * .86
            height: 330 * a.u
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: punch.w
            textFormat: Text.PlainText
            fontSizeMode: Text.Fit
            minimumPixelSize: 60
            color: Qt.tint(a.hot, Qt.rgba(1, 1, 1, .55))
            scale: k + a.beat * .035
            opacity: a.wi < 0 && punch.c.length ? .35 : 1
            font.family: Ui.font
            font.pixelSize: 290 * a.u
            font.weight: Font.Black
            font.letterSpacing: -6 * a.u
            layer.enabled: punch.on
            layer.effect: Glow { k: 1.25; blurMax: 64 }
        }
        Text {
            id: nxt
            anchors.horizontalCenter: parent.horizontalCenter
            y: big.y - big.dy + big.height - 6 * a.u
            text: a.word(a.wi + 1)
            textFormat: Text.PlainText
            color: "#ffffff"
            opacity: .62
            font.family: Ui.font
            font.pixelSize: 78 * a.u
            font.weight: Font.Black
            font.letterSpacing: -1.5
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: nxt.y + 110 * a.u
            spacing: 14 * a.u
            Repeater {
                model: a.mode === 3 ? a.cur : []
                Text {
                    required property var modelData
                    text: modelData.w.toUpperCase()
                    textFormat: Text.PlainText
                    color: a.wi >= modelData.i ? "#ffffff" : a.hot
                    opacity: a.wi === modelData.i ? 1 : a.wi > modelData.i ? .7 : .34
                    font.family: Ui.font
                    font.pixelSize: 17 * a.u
                    font.weight: Font.DemiBold
                    font.letterSpacing: 4 * a.u
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
            }
        }
    }


    Item {
        id: depth
        readonly property bool on: a.mode === 6
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        Item {
            id: plane
            anchors.centerIn: parent
            width: a.width * .74
            height: a.height * .7
            transform: [
                Rotation { origin.x: plane.width / 2; origin.y: plane.height / 2; axis { x: 0; y: 1; z: 0 } angle: -22 + Math.sin(a.t * .18) * 7 + a.mx * 8 },
                Rotation { origin.x: plane.width / 2; origin.y: plane.height / 2; axis { x: 1; y: 0; z: 0 } angle: 9 + Math.cos(a.t * .15) * 4 - a.my * 6 },
                Rotation { origin.x: plane.width / 2; origin.y: plane.height / 2; axis { x: 0; y: 0; z: 1 } angle: -3 + Math.sin(a.t * .11) * 1.5 }
            ]
            Rectangle {
                anchors.fill: parent
                anchors.margins: -60 * a.u
                radius: 40 * a.u
                color: Qt.rgba(1, 1, 1, .025)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, .07)
                Repeater {
                    model: 9
                    Rectangle { required property int index; x: 0; y: parent.height * (index + 1) / 10; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .035) }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 18 * a.u
                Repeater {
                    model: 2
                    Text {
                        required property int index
                        width: plane.width
                        text: a.line(media.at - 2 + index)
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: a.base
                        opacity: .12 + index * .12
                        font.family: a.ff
                        font.pixelSize: 44 * a.u * a.ks
                        font.weight: Font.Black
                        font.letterSpacing: -1
                    }
                }
                Flow {
                    width: plane.width
                    spacing: 18 * a.u
                    Repeater {
                        model: depth.on ? a.cur : []
                        Item {
                            id: dw
                            required property var modelData
                            required property int index
                            readonly property bool in_: a.now >= modelData.s
                            readonly property bool hot: a.wi === index
                            width: dt.implicitWidth
                            height: dt.implicitHeight
                            opacity: in_ ? 1 : 0
                            scale: in_ ? (hot ? 1.06 : 1) : 2.2
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            Text {
                                id: dt
                                text: dw.modelData.w
                                textFormat: Text.PlainText
                                color: dw.hot ? a.lit : a.base
                                font.family: a.ff
                                font.pixelSize: 96 * a.u * a.ks
                                font.weight: Font.Black
                                font.letterSpacing: -2.5 * a.u
                            }
                            layer.enabled: dw.hot
                            layer.effect: Glow { k: 1.1 }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: more
        readonly property bool on: a.mode >= 12 && a.mode < 18
        anchors.fill: parent
        active: on || opacity > 0
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        // The last style stays while it fades away.
        property int last: 12
        Connections { target: a; function onModeChanged() { if (more.on) more.last = a.mode } }
        Component.onCompleted: if (on) last = a.mode
        sourceComponent: AmbMore { mode: more.on ? a.mode : more.last }
    }
    Loader {
        id: full
        readonly property bool on: a.mode === 18
        anchors.fill: parent
        active: on || opacity > 0
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }
        sourceComponent: AmbFull {}
    }

    Item {
        id: lens
        readonly property bool on: a.mode === 7
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        property real shift: 0
        readonly property int k: a.wi
        onKChanged: if (on) { shift = 1; lsh.restart() }
        NumberAnimation { id: lsh; target: lens; property: "shift"; to: 0; duration: 380; easing.type: Easing.OutCubic }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(a.width * .62, 1150 * a.u)
            height: 250 * a.u
            radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .1) }
                GradientStop { position: .5; color: Qt.rgba(1, 1, 1, .02) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, .07) }
            }
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .16)
            RectangularShadow { anchors.fill: parent; radius: parent.radius; blur: 90 * a.u; color: a.hot; opacity: .18 + a.beat * .2; z: -1 }
        }
        Repeater {
            model: 9
            Text {
                id: lt
                required property int index
                readonly property real x0: index - 4 + lens.shift
                readonly property real d: Math.abs(x0)
                readonly property real sc: 1.35 / (1 + .75 * Math.pow(d, 1.35))
                text: a.word(lens.k + index - 4) || (index === 4 && a.cur.length === 0 ? "♪" : "")
                textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                y: a.height / 2 - height / 2 + (x0 < 0 ? -1 : 1) * Math.pow(d, .78) * 132 * a.u
                scale: sc
                opacity: Math.max(0, 1 - d * .3)
                color: index === 4 ? a.lit : a.base
                font.family: a.ff
                font.pixelSize: 118 * a.u * a.ks
                font.weight: Font.Black
                font.letterSpacing: -3 * a.u
                transform: Scale { origin.x: lt.width / 2; origin.y: lt.height / 2; xScale: 1 + (1 - Math.min(1, lt.d)) * .12; yScale: 1 - Math.min(.5, lt.d * .14) }
                layer.enabled: index === 4 && lens.on
                layer.effect: Glow { k: 1.2 }
            }
        }
    }

    Item {
        id: code
        readonly property bool on: a.mode === 8
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        readonly property string full: a.line(media.at)
        readonly property int typed: { var c = a.cur, n = 0; for (var i = 0; i < c.length; i++) { if (a.now >= c[i].e) n += c[i].w.length + 1; else if (a.now >= c[i].s) { n += Math.round(c[i].w.length * a.pr(c[i])); break } else break } return Math.min(full.length, n) }
        Rectangle {
            id: ed
            anchors.centerIn: parent
            width: Math.min(a.width * .72, 1300 * a.u)
            height: Math.min(a.height * .62, 640 * a.u)
            radius: 22 * a.u
            color: Qt.rgba(.05, .05, .07, .92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .1)
            RectangularShadow { anchors.fill: parent; radius: parent.radius; blur: 100 * a.u; color: Qt.rgba(0, 0, 0, .7); z: -1 }
            Rectangle {
                width: parent.width
                height: 48 * a.u
                radius: parent.radius
                color: Qt.rgba(1, 1, 1, .045)
                Row { anchors.right: parent.right; anchors.rightMargin: 13 * a.u; anchors.verticalCenter: parent.verticalCenter; spacing: 13 * a.u*2; Rectangle { width: 13 * a.u; height: Math.max(1, 13 * a.u / 10); color: Qt.rgba(1, 1, 1, .6); anchors.verticalCenter: parent.verticalCenter } Rectangle { width: 13 * a.u; height: width; color: "transparent"; border.width: Math.max(1, 13 * a.u / 10); border.color: Qt.rgba(1, 1, 1, .6); anchors.verticalCenter: parent.verticalCenter } Ico { n: "x"; s: 13 * a.u; c: Qt.rgba(1, 1, 1, .6); anchors.verticalCenter: parent.verticalCenter } }
                T { anchors.centerIn: parent; text: (media.title || "track").toLowerCase().replace(/[^a-z0-9]+/g, "_") + ".js"; color: Qt.rgba(1, 1, 1, .55); font.family: "Cascadia Code"; font.pixelSize: 15 * a.u }
            }
            Column {
                x: 30 * a.u
                y: 70 * a.u
                width: parent.width - 60 * a.u
                spacing: 14 * a.u
                Text { text: "// " + media.title + (media.artist ? "  —  " + media.artist : ""); color: "#6a9955"; font.family: "Cascadia Code"; font.pixelSize: 28 * a.u * a.ks; textFormat: Text.PlainText }
                Repeater {
                    model: 6
                    Row {
                        id: cr
                        required property int index
                        readonly property int li: media.at - 5 + index
                        readonly property bool cur: index === 5
                        readonly property string s: cur ? code.full.substring(0, code.typed) : a.line(li)
                        visible: li >= 0 && (cur || s !== "")
                        spacing: 0
                        Text { width: 76 * a.u; text: String(cr.li + 1).padStart(3, " "); color: cr.cur ? Qt.rgba(1, 1, 1, .6) : Qt.rgba(1, 1, 1, .22); font.family: "Cascadia Code"; font.pixelSize: 34 * a.u * a.ks }
                        Text { text: Ui.tr("sing"); color: "#dcdcaa"; font.family: "Cascadia Code"; font.pixelSize: 34 * a.u * a.ks; opacity: cr.cur ? 1 : .45 }
                        Text { text: "(\""; color: "#d4d4d4"; font.family: "Cascadia Code"; font.pixelSize: 34 * a.u * a.ks; opacity: cr.cur ? 1 : .45 }
                        Text { text: cr.s; textFormat: Text.PlainText; color: cr.cur ? "#ffa66b" : "#ce9178"; font.family: "Cascadia Code"; font.pixelSize: 34 * a.u * a.ks; opacity: cr.cur ? 1 : .45 }
                        Text { visible: !cr.cur || code.typed >= code.full.length; text: "\");"; color: "#d4d4d4"; font.family: "Cascadia Code"; font.pixelSize: 34 * a.u * a.ks; opacity: cr.cur ? 1 : .45 }
                        Rectangle { visible: cr.cur; width: 17 * a.u * a.ks; height: 40 * a.u * a.ks; color: "#ff3b30"; anchors.verticalCenter: parent.verticalCenter; opacity: Math.sin(a.t * 7) > 0 ? 1 : .15 }
                    }
                }
            }
        }
    }

    Item {
        id: branch
        readonly property bool on: a.mode === 9
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        readonly property real x0: a.width * .1
        readonly property real x1: a.width * .9
        readonly property real yc: a.height * .52
        readonly property int n: a.cur.length
        function px(i) { return n > 1 ? x0 + (x1 - x0) * i / (n - 1) : a.width / 2 }
        readonly property real head: { var c = a.cur; if (!c.length) return x0; var k = Math.max(0, a.wi); if (a.wi < 0) return x0 + (px(0) - x0) * Math.max(0, Math.min(1, (a.now - (c[0].s - .6)) / .6)); var nx = k + 1 < c.length ? px(k + 1) : x1; return px(k) + (nx - px(k)) * Math.max(0, Math.min(1, (a.now - c[k].e) / Math.max(.15, (k + 1 < c.length ? c[k + 1].s : c[k].e + .4) - c[k].e))) }
        Rectangle { x: branch.x0; y: branch.yc - 1; width: branch.x1 - branch.x0; height: 2; color: Qt.rgba(1, 1, 1, .08) }
        Rectangle { x: branch.x0; y: branch.yc - 2; width: Math.max(0, branch.head - branch.x0); height: 4; radius: 2; color: a.hot; Behavior on width { NumberAnimation { duration: 120 } } }
        Rectangle { x: branch.head - 7; y: branch.yc - 7; width: 14; height: 14; radius: 7; color: "#ffffff"; RectangularShadow { anchors.fill: parent; radius: 7; blur: 30; spread: 4; color: a.hot; z: -1 } }
        Repeater {
            model: branch.on ? a.cur : []
            Item {
                id: bn
                required property var modelData
                required property int index
                readonly property bool lit: a.now >= modelData.s
                readonly property bool up: index % 2 === 0
                readonly property real len: (70 + a.rnd(index * 3.1 + media.at) * 90) * a.u
                x: branch.px(index)
                y: branch.yc
                Rectangle { x: -1; y: bn.up ? -height : 0; width: 2; height: bn.lit ? bn.len : 0; color: a.hot; opacity: .8; Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
                Rectangle { x: -8; y: -8; width: 16; height: 16; radius: 8; color: bn.lit ? a.hot : "transparent"; border.width: 2; border.color: bn.lit ? "#ffffff" : Qt.rgba(1, 1, 1, .3); scale: a.wi === bn.index ? 1.4 + a.beat * .3 : 1; Behavior on scale { SpringAnimation { spring: 5; damping: .3 } } }
                Text {
                    text: bn.modelData.w
                    textFormat: Text.PlainText
                    x: -width / 2
                    y: bn.up ? -bn.len - height - 6 * a.u : bn.len + 6 * a.u
                    opacity: bn.lit ? 1 : .18
                    scale: a.wi === bn.index ? 1.12 : bn.lit ? .9 : .8
                    color: a.wi === bn.index ? a.lit : a.base
                    font.family: a.ff
                    font.pixelSize: 46 * a.u * a.ks
                    font.weight: Font.Black
                    Behavior on scale { SpringAnimation { spring: 4; damping: .3 } }
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    layer.enabled: a.wi === bn.index
                    layer.effect: Glow {}
                }
            }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: a.height * .86; width: a.width * .7; horizontalAlignment: Text.AlignHCenter; text: a.line(media.at + 1); textFormat: Text.PlainText; elide: Text.ElideRight; color: a.base; opacity: .3; font.family: a.ff; font.pixelSize: 22 * a.u }
    }

    Item {
        id: web
        readonly property bool on: a.mode === 10
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        readonly property int n: Math.max(3, a.cur.length)
        readonly property real cx: a.width / 2
        readonly property real cy: a.height / 2
        readonly property real rr: Math.min(a.width, a.height) * .36
        readonly property real got: { var c = a.cur, k = 0; for (var i = 0; i < c.length; i++) if (a.now >= c[i].s) k = i + a.pr(c[i]); return c.length ? k / c.length : 0 }
        function ang(i) { return -Math.PI / 2 + Math.PI * 2 * i / n + media.at * .37 }
        function ring(k) { var out = [], r = rr * (k + 1) / 4.6; for (var i = 0; i <= n; i++) { var g = ang(i % n), sag = 1 - .06 * Math.sin(i * 1.7 + k); out.push(Qt.point(cx + Math.cos(g) * r * sag, cy + Math.sin(g) * r * sag)) } return out }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.rgba(a.hot.r, a.hot.g, a.hot.b, web.got > 1 / 5 ? .55 : .1)
                strokeWidth: 1.6
                fillColor: "transparent"
                PathPolyline { path: web.ring(0) }
            }
            ShapePath {
                strokeColor: Qt.rgba(a.hot.r, a.hot.g, a.hot.b, web.got > 2 / 5 ? .55 : .1)
                strokeWidth: 1.6
                fillColor: "transparent"
                PathPolyline { path: web.ring(1) }
            }
            ShapePath {
                strokeColor: Qt.rgba(a.hot.r, a.hot.g, a.hot.b, web.got > 3 / 5 ? .55 : .1)
                strokeWidth: 1.6
                fillColor: "transparent"
                PathPolyline { path: web.ring(2) }
            }
            ShapePath {
                strokeColor: Qt.rgba(a.hot.r, a.hot.g, a.hot.b, web.got > 4 / 5 ? .55 : .1)
                strokeWidth: 1.6
                fillColor: "transparent"
                PathPolyline { path: web.ring(3) }
            }
        }
        Repeater {
            model: web.on ? a.cur : []
            Item {
                id: sp
                required property var modelData
                required property int index
                readonly property bool lit: a.now >= modelData.s
                readonly property real g: web.ang(index)
                Rectangle {
                    x: web.cx
                    y: web.cy - 1
                    width: sp.lit ? web.rr : web.rr * .25
                    height: 2
                    transformOrigin: Item.Left
                    rotation: sp.g * 180 / Math.PI
                    color: sp.lit ? a.hot : Qt.rgba(1, 1, 1, .12)
                    Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                }
                Text {
                    text: sp.modelData.w
                    textFormat: Text.PlainText
                    x: web.cx + Math.cos(sp.g) * (web.rr + 30 * a.u) - width / 2 + Math.cos(sp.g) * width * .3
                    y: web.cy + Math.sin(sp.g) * (web.rr + 30 * a.u) - height / 2
                    opacity: sp.lit ? 1 : .2
                    scale: a.wi === sp.index ? 1.15 : .9
                    color: a.wi === sp.index ? a.lit : a.base
                    font.family: a.ff
                    font.pixelSize: 42 * a.u * a.ks
                    font.weight: Font.Black
                    Behavior on scale { SpringAnimation { spring: 4; damping: .3 } }
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    layer.enabled: a.wi === sp.index
                    layer.effect: Glow {}
                }
            }
        }
        Rectangle { x: web.cx - 9; y: web.cy - 9; width: 18; height: 18; radius: 9; color: a.hot; scale: 1 + a.beat * .5; RectangularShadow { anchors.fill: parent; radius: 9; blur: 40; spread: 6; color: a.hot; z: -1 } }
    }

    Item {
        id: lock
        readonly property bool on: a.mode === 11
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        property date clk: new Date()
        Timer { interval: 1000; repeat: true; running: lock.visible; onTriggered: lock.clk = new Date() }
        Image { id: lbg; anchors.fill: parent; source: lock.visible ? a.pic : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(512, 512); visible: false; asynchronous: true }
        MultiEffect { anchors.fill: parent; source: lbg; visible: lbg.status === Image.Ready; blurEnabled: true; blur: 1; blurMax: 64; brightness: -.25; saturation: .4; scale: 1.15 }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: a.height * .07
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(lock.clk, "dddd, d MMMM"); font.pixelSize: 26 * a.u; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .85) }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: cfg.h24 ? Qt.formatTime(lock.clk, "HH:mm") : Qt.formatTime(lock.clk, "h:mm AP").split(" ")[0]; font.pixelSize: 150 * a.u; font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, .92); font.letterSpacing: -4 * a.u }
        }
        ListView {
            id: nl
            anchors.horizontalCenter: parent.horizontalCenter
            y: a.height * .42
            width: Math.min(a.width * .44, 760 * a.u)
            height: a.height * .52
            interactive: false
            spacing: 12 * a.u
            verticalLayoutDirection: ListView.TopToBottom
            model: lock.on ? Math.max(0, media.at + 1) : 0
            delegate: Item {
                id: nr
                required property int index
                readonly property int li: media.at - index
                readonly property bool cur: index === 0
                readonly property bool stack: index >= 3
                width: nl.width
                height: index > 4 ? 0 : stack ? 14 * a.u : nb.height
                visible: index <= 4
                z: 10 - index
                Behavior on height { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                Rectangle {
                    id: nb
                    width: parent.width * (nr.stack ? .94 - (nr.index - 3) * .04 : 1)
                    x: (parent.width - width) / 2
                    height: nc.height + 34 * a.u
                    radius: 26 * a.u
                    color: Qt.rgba(.12, .12, .14, nr.stack ? .5 : .72)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, .1)
                    opacity: nr.stack ? .7 : 1
                    Row {
                        id: nc
                        x: 18 * a.u
                        y: 17 * a.u
                        spacing: 14 * a.u
                        visible: !nr.stack
                        Item { width: 44 * a.u; height: width; Rectangle { anchors.fill: parent; radius: 11 * a.u; color: "#16161a" } Cover { src: lock.on ? a.pic : ""; rr: 11 * a.u; px: 128 } }
                        Column {
                            width: nl.width - 44 * a.u - 50 * a.u
                            spacing: 3 * a.u
                            Row {
                                width: parent.width
                                T { width: parent.width - 60 * a.u; text: media.artist || "DeskHalo"; font.pixelSize: 17 * a.u; font.weight: Font.Bold }
                                T { width: 60 * a.u; horizontalAlignment: Text.AlignRight; text: nr.cur ? "now" : (nr.index * 0 + Math.max(1, Math.round((a.now - (media.stamps[nr.li] || 0)) / 60))) + "m ago"; color: Qt.rgba(1, 1, 1, .5); font.pixelSize: 14 * a.u }
                            }
                            Flow {
                                visible: nr.cur
                                width: parent.width
                                spacing: 7 * a.u
                                Repeater { model: nr.cur ? a.cur : []; Wd { required property var modelData; txt: modelData.w; px: 22 * a.u; wt: Font.DemiBold; dim: .5; p: a.pr(modelData) } }
                            }
                            Text { visible: !nr.cur; width: parent.width; text: a.line(nr.li); wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; color: a.base; opacity: .85; font.family: a.ff; font.pixelSize: 20 * a.u * a.ks }
                        }
                    }
                }
            }
            add: Transition { NumberAnimation { property: "y"; from: -80; duration: 420; easing.type: Easing.OutBack } NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 300 } }
            displaced: Transition { NumberAnimation { properties: "y"; duration: 360; easing.type: Easing.OutCubic } }
        }
    }

    component Db: Item {
        id: db
        property string n
        property string tip
        property real s: 46
        property real ic: 20
        property bool on: false
        property bool big: false
        property bool dis: false
        signal tap()
        width: s
        height: s
        opacity: dis ? .3 : 1
        scale: dm.pressed && !dis ? .88 : dm.containsMouse && !dis ? 1.12 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: .3; epsilon: .001 } }
        RectangularShadow { anchors.fill: parent; radius: width / 2; blur: 26; spread: 2; color: db.big ? "#ffffff" : a.hot; opacity: dm.containsMouse && !db.dis ? .55 : db.on ? .3 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: db.big || db.on ? "#ffffff" : dm.containsMouse ? Qt.rgba(1, 1, 1, .2) : Qt.rgba(1, 1, 1, .09)
            border.width: db.big || db.on ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, dm.containsMouse ? .3 : .1)
            Behavior on color { ColorAnimation { duration: 160 } }
        }
        Ico { anchors.centerIn: parent; n: db.n; s: db.ic; c: db.big || db.on ? "#000000" : "#ffffff"; rotation: dm.containsMouse && (db.n === "undo" || db.n === "redo") ? (db.n === "undo" ? -20 : 20) : 0; Behavior on rotation { SpringAnimation { spring: 5; damping: .3 } } }
        Rectangle {
            visible: db.tip !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height - 10
            width: dtt.implicitWidth + 18
            height: 26
            radius: 9
            color: Qt.rgba(.06, .06, .08, .92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .12)
            opacity: dm.containsMouse ? 1 : 0
            scale: dm.containsMouse ? 1 : .8
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            T { id: dtt; anchors.centerIn: parent; text: Ui.tr(db.tip); font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: db.dis ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: if (!db.dis) { db.tap(); a.wake() } }
    }

    Item {
        id: msgs
        readonly property bool on: a.mode === 4
        readonly property bool low: mbg.status === Image.Ready && Math.max(mbg.implicitWidth, mbg.implicitHeight) < 1200
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 600 } }
        Item {
            anchors.fill: parent
            Image {
                id: mbg
                anchors.fill: parent
                source: msgs.visible ? a.pic : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 2048
                sourceSize.height: 2048
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: mbg
                visible: mbg.status === Image.Ready
                scale: 1.08 + .04 * Math.sin(a.t * .12) + a.beat * .006
                saturation: msgs.low ? -.25 : -.5
                brightness: msgs.low ? -.32 : -.2
                contrast: .1
                blurEnabled: true
                blur: msgs.low ? 1 : .1
                blurMax: msgs.low ? 64 : 24
                blurMultiplier: msgs.low ? .6 : 0
            }
            Item {
                id: mcard
                visible: msgs.low && mbg.status === Image.Ready
                readonly property real side: Math.min(a.height * .46, a.width * .26)
                width: side
                height: side
                x: a.width * .7 - side / 2
                y: a.height * .46 - side / 2
                scale: (media.play ? 1 : .95) + a.beat * .012
                transform: [
                    Translate { y: Math.sin(a.t * .7) * 8 * a.u },
                    Rotation { origin.x: mcard.width / 2; origin.y: mcard.height / 2; axis { x: 0; y: 1; z: 0 } angle: -14 + a.mx * 10 },
                    Rotation { origin.x: mcard.width / 2; origin.y: mcard.height / 2; axis { x: 1; y: 0; z: 0 } angle: 4 - a.my * 8 }
                ]
                RectangularShadow { anchors.fill: parent; radius: 30 * a.u; blur: (110 + a.beat * 50) * a.u; spread: 8 + a.lv * 10; color: a.hot; opacity: .45 + a.lv * .2 }
                RectangularShadow { x: 20; y: 36; width: parent.width - 40; height: parent.height - 30; radius: 30 * a.u; blur: 80 * a.u; color: Qt.rgba(0, 0, 0, .75) }
                Cover { src: msgs.visible ? a.pic : ""; rr: 28 * a.u; px: 2048 }
                Rectangle { anchors.fill: parent; radius: 28 * a.u; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .2) }
            }
            Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(0, 0, 0, .62) } GradientStop { position: .6; color: Qt.rgba(0, 0, 0, .12) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .3) } } }
        }
        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: ml
            x: a.width * .07
            width: msgs.low ? a.width * .46 : Math.min(a.width * .58, 1100 * a.u)
            height: a.height
            interactive: false
            model: msgs.on ? media.lines : []
            currentIndex: Math.max(0, media.at)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: a.height * .5
            preferredHighlightEnd: a.height * .5
            highlightMoveDuration: 650
            onCountChanged: if (count > 0) a.snap(ml)
            delegate: Item {
                id: mr
                required property string modelData
                required property int index
                readonly property bool cur: index === media.at
                readonly property bool shown: index <= media.at && index >= media.at - 6
                readonly property bool typing: index === media.at + 1 && (media.at < 0 || (a.cur.length > 0 && a.now > a.cur[a.cur.length - 1].e + .4))
                readonly property var ws: cur ? a.cur : []
                width: ml.width
                height: shown ? bb.height + 18 * a.u + (cur ? 30 * a.u : 0) : typing ? 74 * a.u : 0
                Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                opacity: shown ? (cur ? 1 : Math.max(.35, 1 - (media.at - index) * .14)) : typing ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 420 } }
                Item {
                    id: bb
                    visible: mr.shown
                    width: Math.min(ml.width, (mr.cur ? mf.implicitW : mt.implicitWidth) + 52 * a.u)
                    height: (mr.cur ? mf.height : mt.height) + 30 * a.u
                    scale: mr.shown ? 1 : .6
                    transformOrigin: Item.BottomLeft
                    Behavior on scale { SpringAnimation { spring: 4; damping: .32; epsilon: .002 } }
                    Shape {
                        x: -7 * a.u
                        y: bb.height - 26 * a.u
                        width: 30 * a.u
                        height: 26 * a.u
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: mr.cur ? a.bub : Qt.rgba(.14, .14, .16, .88)
                            PathSvg { path: "M " + (16 * a.u) + " 0 L " + (16 * a.u) + " " + (14 * a.u) + " Q " + (14 * a.u) + " " + (24 * a.u) + " 0 " + (26 * a.u) + " Q " + (20 * a.u) + " " + (26 * a.u) + " " + (30 * a.u) + " " + (16 * a.u) + " L " + (30 * a.u) + " 0 Z" }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: Math.min(height / 2, 30 * a.u)
                        color: mr.cur ? a.bub : Qt.rgba(.14, .14, .16, .88)
                        Behavior on color { ColorAnimation { duration: 400 } }
                    }
                    T {
                        id: mt
                        visible: !mr.cur
                        x: 26 * a.u
                        y: 15 * a.u
                        width: Math.min(implicitWidth, ml.width - 52 * a.u)
                        text: mr.modelData || "♪"
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        font.family: Ui.font
                        font.pixelSize: 34 * a.u
                        font.weight: Font.DemiBold
                        color: Qt.rgba(1, 1, 1, .92)
                    }
                    Flow {
                        id: mf
                        readonly property real implicitW: { var w = 0; for (var i = 0; i < children.length; i++) w += children[i].width + spacing; return Math.min(ml.width - 52 * a.u, Math.max(40 * a.u, w)) }
                        visible: mr.cur
                        x: 26 * a.u
                        y: 15 * a.u
                        width: Math.min(ml.width - 52 * a.u, implicitW + 2)
                        spacing: 10 * a.u
                        Repeater {
                            model: mr.ws
                            Wd { required property var modelData; txt: modelData.w; px: 34 * a.u; wt: Font.Bold; dim: .55; p: a.pr(modelData) }
                        }
                        Text { visible: mr.ws.length === 0; text: "♪"; color: "#ffffff"; font.pixelSize: 34 * a.u }
                    }
                }
                Row {
                    visible: mr.cur
                    x: 14 * a.u
                    y: bb.height + 10 * a.u
                    spacing: 7 * a.u
                    Ico { n: "note"; s: 15 * a.u; c: Qt.rgba(1, 1, 1, .7); anchors.verticalCenter: parent.verticalCenter }
                    T { text: media.title + (media.artist ? " · " + media.artist : ""); color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 15 * a.u; anchors.verticalCenter: parent.verticalCenter }
                }
                Rectangle {
                    visible: mr.typing && !mr.shown
                    width: 96 * a.u
                    height: 56 * a.u
                    radius: height / 2
                    color: Qt.rgba(.14, .14, .16, .88)
                    Row {
                        anchors.centerIn: parent
                        spacing: 9 * a.u
                        Repeater {
                            model: 3
                            Rectangle { required property int index; width: 12 * a.u; height: width; radius: width / 2; color: "#ffffff"; opacity: .35 + .65 * Math.max(0, Math.sin(a.t * 6 - index * .9)) }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: studio
        readonly property bool on: a.mode === 5
        anchors.fill: parent
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 600 } }
        Image { id: sbg; anchors.fill: parent; source: studio.visible ? a.pic : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(512, 512); visible: false }
        MultiEffect { anchors.fill: parent; source: sbg; visible: sbg.status === Image.Ready; blurEnabled: true; blur: 1; blurMax: 64; brightness: -.42; saturation: .25; scale: 1.15 }
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0, 0, 0, .25) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, .55) } } }
        Item {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -28 * a.u
            width: Math.min(a.width * .6, 1180 * a.u)
            height: Math.min(a.height * .8, 900 * a.u)
            scale: (studio.on ? 1 : .95)
            Behavior on scale { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            RectangularShadow { anchors.fill: parent; radius: 44 * a.u; blur: 120 * a.u; spread: 4; color: Qt.rgba(0, 0, 0, .65) }
            Rectangle { anchors.fill: parent; radius: 44 * a.u; color: Qt.rgba(.07, .07, .08, .62); border.width: 1; border.color: Qt.rgba(1, 1, 1, .1) }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 40 * a.u
                spacing: 0
                Item {
                    id: sart
                    readonly property real side: Math.min(card.height * .32, card.width * .42)
                    width: side
                    height: side
                    anchors.horizontalCenter: parent.horizontalCenter
                    scale: (media.play ? 1 : .94) + a.beat * .015
                    Behavior on scale { enabled: a.beat < .02; SpringAnimation { spring: 3; damping: .32; epsilon: .001 } }
                    transform: [
                        Translate { y: Math.sin(a.t * .8) * 5 * a.u },
                        Rotation { origin.x: sart.width / 2; origin.y: sart.height / 2; axis { x: 0; y: 1; z: 0 } angle: a.mx * 12 },
                        Rotation { origin.x: sart.width / 2; origin.y: sart.height / 2; axis { x: 1; y: 0; z: 0 } angle: -a.my * 10 }
                    ]
                    RectangularShadow { anchors.fill: parent; radius: 30 * a.u; blur: (120 + a.beat * 60) * a.u; spread: 10 + a.lv * 14; color: a.hot; opacity: media.play ? .5 + a.lv * .25 + a.beat * .2 : .2; Behavior on color { ColorAnimation { duration: 900 } } }
                    RectangularShadow { x: 16; y: 30; width: parent.width - 32; height: parent.height - 30; radius: 30 * a.u; blur: 70 * a.u; color: Qt.rgba(0, 0, 0, .7) }
                    Rectangle { anchors.fill: parent; radius: 28 * a.u; color: "#16161a"; Ico { anchors.centerIn: parent; n: "note"; s: parent.width * .26; c: Ui.faint } }
                    Cover { src: studio.visible ? a.pic : ""; rr: 28 * a.u; px: 2048 }
                    Rectangle { anchors.fill: parent; radius: 28 * a.u; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .18) }
                    Rectangle {
                        anchors.fill: parent
                        radius: 28 * a.u
                        opacity: .12 + Math.abs(a.mx) * .12
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(1, 1, 1, a.mx < 0 ? .5 : 0) } GradientStop { position: .5 + a.mx * .3; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, a.mx > 0 ? .5 : 0) } }
                    }
                }
                Item { width: 1; height: 24 * a.u }
                T { anchors.horizontalCenter: parent.horizontalCenter; width: card.width * .8; horizontalAlignment: Text.AlignHCenter; text: media.has ? media.title : Ui.tr("Nothing playing"); font.family: Ui.font; font.pixelSize: 40 * a.u; font.weight: Font.Bold }
                T { anchors.horizontalCenter: parent.horizontalCenter; width: card.width * .8; horizontalAlignment: Text.AlignHCenter; text: media.artist; color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 22 * a.u }
                Item { width: 1; height: 24 * a.u }
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: card.width * .56
                    height: 44 * a.u
                    Bar { width: parent.width; h: 5; c: "#ffffff"; live: media.has && media.dur > 0; v: media.dur > 0 ? media.pos / media.dur : 0; glide: 1000; onDone: (v) => media.seek(v); onMoved: a.wake() }
                    T { y: 24 * a.u; text: Ui.clock(media.pos); color: Qt.rgba(1, 1, 1, .5); font.pixelSize: 13 * a.u; opacity: media.dur > 0 ? 1 : 0 }
                    T { y: 24 * a.u; anchors.right: parent.right; text: "-" + Ui.clock(Math.max(0, media.dur - media.pos)); color: Qt.rgba(1, 1, 1, .5); font.pixelSize: 13 * a.u; opacity: media.dur > 0 ? 1 : 0 }
                }
                Item { width: 1; height: 30 * a.u }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 16 * a.u
                    Db { n: "undo"; tip: "Back 15 s"; s: 48 * a.u; ic: 20 * a.u; dis: !media.has || media.dur <= 0; onTap: a.seek(-15); anchors.verticalCenter: parent.verticalCenter }
                    Db { n: "prev"; tip: "Previous"; s: 56 * a.u; ic: 24 * a.u; dis: !media.has; onTap: media.prev(); anchors.verticalCenter: parent.verticalCenter }
                    Db { n: media.play ? "pause" : "play"; tip: media.play ? Ui.tr("Pause") : Ui.tr("Play"); big: true; s: 76 * a.u; ic: 32 * a.u; dis: !media.has; onTap: media.tog(); anchors.verticalCenter: parent.verticalCenter }
                    Db { n: "next"; tip: "Next"; s: 56 * a.u; ic: 24 * a.u; dis: !media.has; onTap: media.next(); anchors.verticalCenter: parent.verticalCenter }
                    Db { n: "redo"; tip: "Forward 15 s"; s: 48 * a.u; ic: 20 * a.u; dis: !media.has || media.dur <= 0; onTap: a.seek(15); anchors.verticalCenter: parent.verticalCenter }
                }
                Item { width: 1; height: 22 * a.u }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: lyr0.implicitWidth + 34 * a.u
                    height: 40 * a.u
                    radius: height / 2
                    color: a.lyr ? "#ffffff" : lpm.containsMouse ? Qt.rgba(1, 1, 1, .18) : Qt.rgba(1, 1, 1, .08)
                    scale: lpm.pressed ? .92 : lpm.containsMouse ? 1.06 : 1
                    Behavior on scale { SpringAnimation { spring: 5; damping: .3 } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Row { id: lyr0; anchors.centerIn: parent; spacing: 8 * a.u; Ico { n: "lines"; s: 16 * a.u; c: a.lyr ? "#000000" : "#ffffff"; anchors.verticalCenter: parent.verticalCenter } T { text: Ui.tr("Lyrics"); color: a.lyr ? "#000000" : "#ffffff"; font.pixelSize: 15 * a.u; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
                    MouseArea { id: lpm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { a.lyr = !a.lyr; a.wake() } }
                }
                Item { width: 1; height: 18 * a.u }
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: card.width * .8
                    height: 50 * a.u
                    opacity: a.lyr && a.words ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 400 } }
                    Flow {
                        id: sfl
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, implicitW)
                        readonly property real implicitW: { var w = 0; for (var i = 0; i < children.length; i++) w += children[i].width + spacing; return Math.max(10, w) }
                        spacing: 10 * a.u
                        Repeater { model: studio.on ? a.cur : []; Wd { required property var modelData; txt: modelData.w; px: 30 * a.u; wt: Font.Bold; dim: .35; p: a.pr(modelData) } }
                    }
                    layer.enabled: studio.on && a.lyr
                    layer.effect: Glow { shadowColor: "#ffffff"; k: .6 }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28 * a.u
                spacing: 12 * a.u
                Db { n: "apps"; tip: "Next style"; s: 46 * a.u; ic: 19 * a.u; onTap: a.style(1) }
                Db { n: "speed"; tip: "Visualizer bars"; s: 46 * a.u; ic: 19 * a.u; on: cfg.viz; onTap: cfg.viz = !cfg.viz }
                Db { n: "sun"; tip: "Edge light"; s: 46 * a.u; ic: 19 * a.u; on: cfg.ambrim; onTap: cfg.ambrim = !cfg.ambrim }
                Rectangle {
                    width: stx.implicitWidth + 40 * a.u
                    height: 46 * a.u
                    radius: height / 2
                    color: panel.open ? "#ffffff" : spm.containsMouse ? Qt.rgba(1, 1, 1, .2) : Qt.rgba(1, 1, 1, .09)
                    Behavior on color { ColorAnimation { duration: 140 } }
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, .12)
                    scale: spm.pressed ? .92 : spm.containsMouse ? 1.06 : 1
                    Behavior on scale { SpringAnimation { spring: 5; damping: .3 } }
                    T { id: stx; anchors.centerIn: parent; text: Ui.tr("Settings"); color: panel.open ? "#000000" : "#ffffff"; font.pixelSize: 16 * a.u; font.weight: Font.DemiBold }
                    MouseArea { id: spm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { panel.open = !panel.open; a.wake() } }
                }
                Db { n: "spark"; tip: "3D tilt"; s: 46 * a.u; ic: 19 * a.u; on: cfg.ambtilt; onTap: cfg.ambtilt = !cfg.ambtilt }
                Db { n: "screen"; tip: cfg.ambhq ? Ui.tr("High quality") : Ui.tr("Balanced"); s: 46 * a.u; ic: 19 * a.u; on: cfg.ambhq; onTap: cfg.ambhq = !cfg.ambhq }
                Db { n: "shrink"; tip: "Exit"; s: 46 * a.u; ic: 19 * a.u; onTap: a.leave() }
            }
        }
        Row {
            id: seq
            visible: cfg.viz
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: card.bottom
            anchors.topMargin: 26 * a.u
            height: 40 * a.u
            spacing: 5 * a.u
            opacity: media.play ? .9 : .25
            Repeater {
                model: 48
                Rectangle {
                    required property int index
                    anchors.bottom: parent.bottom
                    width: 5 * a.u
                    radius: width / 2
                    height: Math.max(width, seq.height * Math.min(1, !studio.visible ? 0 : Math.max(.08, (.25 + .75 * a.lv) * Math.abs(Math.sin(a.t * (2.1 + (index * 37 % 11) * .43) + index * 1.2)) + a.beat * .35 * a.rnd(index))))
                    color: Qt.tint(a.pal[index % 3], Qt.rgba(1, 1, 1, .35))
                }
            }
        }
    }

    // Playing next, over any style. Q opens and closes it.
    Rectangle {
        id: qp
        z: 18
        property real k: a.qopen && a.mode !== 18 ? 1 : 0
        Behavior on k { enabled: cfg.anim; NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
        visible: k > 0
        width: Math.min(460 * a.u + 40, a.width * .4)
        height: a.height - 220 * a.u
        x: a.width - (width + 40 * a.u) * k + 20 * (1 - k)
        y: 90 * a.u
        opacity: k
        radius: 34 * a.u
        color: Qt.rgba(.05, .05, .07, .94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .14)
        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: a.wake(); onWheel: (e) => e.accepted = true }
        Loader { anchors.fill: parent; anchors.margins: 28 * a.u; active: qp.k > 0; sourceComponent: UpNext { u: a.u; who: "side" } }
    }

    Rectangle {
        id: panel
        objectName: "panel"
        property bool open: false
        z: 20
        width: 380
        height: Math.min(a.height - 80, pc.height + 40)
        x: open ? a.width - width - 32 : a.width + 20
        y: 40
        radius: 24
        color: Qt.rgba(.07, .07, .09, .9)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .12)
        opacity: open ? 1 : 0
        visible: opacity > 0
        Behavior on x { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 300 } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: a.wake(); onWheel: (w) => { pfl.contentY = Math.max(0, Math.min(pfl.contentHeight - pfl.height, pfl.contentY - w.angleDelta.y)) } }
        component PL: T { color: Qt.rgba(1, 1, 1, .5); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.3 }
        component PC: Rectangle {
            id: pcx
            property string t
            property bool on
            signal tap()
            width: pct.implicitWidth + 24
            height: 32
            radius: 11
            color: on ? "#ffffff" : pcm.containsMouse ? Qt.rgba(1, 1, 1, .16) : Qt.rgba(1, 1, 1, .07)
            scale: pcm.pressed ? .94 : 1
            Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
            Behavior on color { ColorAnimation { duration: 140 } }
            T { id: pct; anchors.centerIn: parent; text: Ui.tr(pcx.t); color: pcx.on ? "#000000" : "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
            MouseArea { id: pcm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { pcx.tap(); a.wake() } }
        }
        component Sw: Rectangle {
            id: swx
            property color col
            property bool on
            signal tap()
            width: 26
            height: 26
            radius: 13
            color: col
            border.width: on ? 3 : 0
            border.color: "#ffffff"
            scale: swm.containsMouse ? 1.18 : 1
            Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
            MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { swx.tap(); a.wake() } }
        }
        Flickable {
            id: pfl
            anchors.fill: parent
            anchors.margins: 20
            contentHeight: pc.height
            clip: true
            interactive: false
            Column {
                id: pc
                width: parent.width
                spacing: 12
                Row {
                    width: parent.width
                    T { width: parent.width - 30; text: Ui.tr("Visualizer"); font.pixelSize: 18; font.weight: Font.Bold }
                    Btn { n: "x"; s: 28; i: 13; onTap: panel.open = false }
                }
                PL { text: Ui.tr("STYLE") }
                Grid {
                    columns: 3
                    spacing: 8
                    Repeater {
                        model: a.names
                        Rectangle {
                            id: stl
                            required property string modelData
                            required property int index
                            readonly property bool on: cfg.amb === index
                            width: (pc.width - 16) / 3
                            height: 64
                            radius: 14
                            color: on ? Qt.rgba(1, 1, 1, .16) : stm.containsMouse ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(1, 1, 1, .05)
                            Behavior on color { ColorAnimation { duration: 140 } }
                            border.width: on ? 2 : 0
                            border.color: a.hot
                            scale: stm.containsMouse ? 1.04 : 1
                            Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
                            Ico { anchors.horizontalCenter: parent.horizontalCenter; y: 12; n: ["lines", "apps", "star", "bolt", "mail", "note", "screen", "search", "code", "flag", "spot", "lock", "mic", "pen", "disc2", "bolt", "tv", "up", "image"][stl.index]; s: 18; c: stl.on ? a.hot : "#ffffff" }
                            T { anchors.horizontalCenter: parent.horizontalCenter; y: 38; text: Ui.tr(stl.modelData); font.pixelSize: 12; font.weight: Font.DemiBold }
                            MouseArea { id: stm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { cfg.amb = stl.index; tag.show(stl.modelData); a.wake() } }
                        }
                    }
                }
                T { visible: !a.words && cfg.amb !== 5; width: parent.width; wrapMode: Text.Wrap; text: Ui.tr("This song has no synced lyrics, so styles that need them show the cover instead"); color: Qt.rgba(1, 1, 1, .5); font.pixelSize: 11 }
                PL { visible: cfg.amb === 2; text: Ui.tr("STAR PATTERN") }
                Flow {
                    visible: cfg.amb === 2
                    width: parent.width
                    spacing: 6
                    Repeater { model: a.pats; PC { required property string modelData; required property int index; t: modelData; on: cfg.ambpat === index; onTap: cfg.ambpat = index } }
                }
                PL { visible: cfg.amb === 4; text: Ui.tr("BUBBLE COLOUR") }
                Row {
                    visible: cfg.amb === 4
                    spacing: 6
                    PC { t: "Blue"; on: cfg.ambbub === 0; onTap: cfg.ambbub = 0 }
                    PC { t: "Album"; on: cfg.ambbub === 1; onTap: cfg.ambbub = 1 }
                    PC { t: "Green"; on: cfg.ambbub === 2; onTap: cfg.ambbub = 2 }
                }
                Item { width: 1; height: 2 }
                Row {
                    width: parent.width
                    PL { width: parent.width - 52; text: Ui.tr("EDGE LIGHT"); anchors.verticalCenter: parent.verticalCenter }
                    Tog { v: cfg.ambrim; onFlip: (x) => cfg.ambrim = x }
                }
                Column {
                    width: parent.width
                    spacing: 12
                    opacity: cfg.ambrim ? 1 : .35
                    enabled: cfg.ambrim
                    T { text: Ui.tr("Animation"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                    Flow { width: parent.width; spacing: 6; Repeater { model: ["Music sync", "Breathe", "Drift", "Still", "DJ", "Heartbeat", "Rainbow"]; PC { required property string modelData; required property int index; t: modelData; on: cfg.rimanim === index; onTap: cfg.rimanim = index } } }
                    T { text: Ui.tr("Speed"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                    Flow { width: parent.width; spacing: 6; Repeater { model: ["Very slow", "Slow", "Normal", "Fast", "Super fast"]; PC { required property string modelData; required property int index; t: modelData; on: cfg.rimspd === index; onTap: cfg.rimspd = index } } }
                    T { text: Ui.tr("Shape"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                    Flow { width: parent.width; spacing: 6; Repeater { model: ["Full edge", "Notch", "Corners", "Top and bottom", "Sides", "Bottom"]; PC { required property string modelData; required property int index; t: modelData; on: cfg.rimshape === index; onTap: cfg.rimshape = index } } }
                    Row {
                        width: parent.width
                        T { width: 86; text: Ui.tr("Curved edges"); color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                        Bar { width: parent.width - 86; v: cfg.rimrad; onMoved: (v) => cfg.rimrad = v; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        width: parent.width
                        T { width: 86; text: Ui.tr("Thickness"); color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                        Bar { width: parent.width - 86; v: (cfg.rimth - .4) / 2.1; onMoved: (v) => cfg.rimth = .4 + v * 2.1; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        width: parent.width
                        T { width: 86; text: Ui.tr("Glow"); color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                        Bar { width: parent.width - 86; v: cfg.ambpow / 2; onMoved: (v) => cfg.ambpow = v * 2; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row { spacing: 6; PC { t: "Album colours"; on: !cfg.rimcol; onTap: cfg.rimcol = 0 } PC { t: "Pick my own"; on: !!cfg.rimcol; onTap: cfg.rimcol = 1 } }
                    Column {
                        visible: !!cfg.rimcol
                        spacing: 8
                        T { text: Ui.tr("Primary"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                        Flow { width: pc.width; spacing: 6; Repeater { model: a.swatch; Sw { required property string modelData; col: modelData; on: String(cfg.rimc1).toLowerCase() === modelData; onTap: cfg.rimc1 = modelData } } }
                        T { text: Ui.tr("Secondary"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                        Flow { width: pc.width; spacing: 6; Repeater { model: a.swatch; Sw { required property string modelData; col: modelData; on: String(cfg.rimc2).toLowerCase() === modelData; onTap: cfg.rimc2 = modelData } } }
                    }
                }
                Item { width: 1; height: 2 }
                PL { text: Ui.tr("LYRICS") }
                Row { spacing: 6; PC { t: "White"; on: cfg.lycol === 0; onTap: cfg.lycol = 0 } PC { t: "Match album"; on: cfg.lycol === 1; onTap: cfg.lycol = 1 } PC { t: "Custom"; on: cfg.lycol === 2; onTap: cfg.lycol = 2 } }
                Column {
                    visible: cfg.lycol === 2
                    spacing: 8
                    T { text: Ui.tr("Text"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                    Flow { width: pc.width; spacing: 6; Repeater { model: a.swatch; Sw { required property string modelData; col: modelData; on: String(cfg.lyc1).toLowerCase() === modelData; onTap: cfg.lyc1 = modelData } } }
                    T { text: Ui.tr("Highlight"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                    Flow { width: pc.width; spacing: 6; Repeater { model: a.swatch; Sw { required property string modelData; col: modelData; on: String(cfg.lyc2).toLowerCase() === modelData; onTap: cfg.lyc2 = modelData } } }
                }
                T { text: Ui.tr("Font"); color: Qt.rgba(1, 1, 1, .6); font.pixelSize: 11 }
                Flow { width: parent.width; spacing: 6; Repeater { model: a.fonts; PC { required property var modelData; required property int index; t: modelData[1]; on: cfg.lyfont === index; onTap: cfg.lyfont = index } } }
                Row {
                    width: parent.width
                    T { width: 86; text: Ui.tr("Size"); color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                    Bar { width: parent.width - 86 - 44; v: (cfg.lysize - .6) / 1; onMoved: (v) => cfg.lysize = Math.round((.6 + v) * 20) / 20; anchors.verticalCenter: parent.verticalCenter }
                    T { width: 44; horizontalAlignment: Text.AlignRight; text: Math.round(a.ks * 100) + "%"; color: Qt.rgba(1, 1, 1, .7); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.lysize = 1 } }
                }
                Item { width: 1; height: 2 }
                PL { text: Ui.tr("LOOK") }
                Row { spacing: 6; PC { t: "3D tilt"; on: cfg.ambtilt; onTap: cfg.ambtilt = !cfg.ambtilt } PC { t: "High quality"; on: cfg.ambhq; onTap: cfg.ambhq = !cfg.ambhq } PC { t: "Bars"; on: cfg.viz; onTap: cfg.viz = !cfg.viz } }
            }
        }
    }

    Row {
        id: chip
        readonly property bool on: (a.mode >= 2 && a.mode <= 3) || (a.mode >= 6 && a.mode <= 10)
        x: 56 * a.u
        y: a.height - height - 52 * a.u
        spacing: 16 * a.u
        opacity: on ? .92 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        Item {
            width: 64 * a.u
            height: width
            scale: 1 + a.beat * .04
            Rectangle { anchors.fill: parent; radius: 14 * a.u; color: "#16161a" }
            Cover { src: chip.on ? a.pic : ""; rr: 14 * a.u; px: 256 }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: 300 * a.u
            spacing: 3 * a.u
            T { width: parent.width; text: media.title; font.family: Ui.font; font.pixelSize: 20 * a.u; font.weight: Font.Bold }
            T { width: parent.width; text: media.artist; font.pixelSize: 15 * a.u; color: Qt.rgba(1, 1, 1, .6) }
            Item { width: 1; height: 3 * a.u }
            Rectangle {
                width: 220 * a.u
                height: Math.max(2, 3 * a.u)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, .16)
                Rectangle { width: parent.width * (media.dur > 0 ? Math.min(1, a.now / media.dur) : 0); height: parent.height; radius: height / 2; color: a.hot }
            }
        }
    }

    Rectangle {
        id: tag
        function show(s) { tt.text = s; pop.restart() }
        anchors.horizontalCenter: parent.horizontalCenter
        y: 70 * a.u
        width: tt.implicitWidth + 44
        height: 44
        radius: 22
        opacity: 0
        visible: opacity > 0
        color: Qt.rgba(.05, .05, .07, .7)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .14)
        T { id: tt; anchors.centerIn: parent; font.pixelSize: 16; font.weight: Font.DemiBold; color: "#ffffff" }
        SequentialAnimation {
            id: pop
            NumberAnimation { target: tag; property: "opacity"; to: 1; duration: 160 }
            PauseAnimation { duration: 1100 }
            NumberAnimation { target: tag; property: "opacity"; to: 0; duration: 420 }
        }
    }

    Rectangle {
        id: dock
        z: 16
        anchors.horizontalCenter: parent.horizontalCenter
        y: a.ui ? a.height - height - 46 * a.u : a.height - height - 20 * a.u
        opacity: a.ui && a.mode !== 5 && a.mode !== 18 ? 1 : 0
        visible: opacity > 0
        width: ctl.width + 44
        height: 68
        radius: 34
        color: Qt.rgba(.05, .05, .07, .66)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .12)
        Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: a.wake(); onPressed: a.wake() }
        Row {
            id: ctl
            anchors.centerIn: parent
            spacing: 10
            Db { anchors.verticalCenter: parent.verticalCenter; n: "prev"; tip: "Previous"; s: 44; ic: 20; dis: !media.has; onTap: media.prev() }
            Db { anchors.verticalCenter: parent.verticalCenter; n: media.play ? "pause" : "play"; tip: media.play ? Ui.tr("Pause") : Ui.tr("Play"); big: true; s: 52; ic: 24; dis: !media.has; onTap: media.tog() }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "next"; tip: "Next"; s: 44; ic: 20; dis: !media.has; onTap: media.next() }
            Item { width: 10; height: 1 }
            Db { anchors.verticalCenter: parent.verticalCenter; n: vol.mute || vol.v <= 0 ? "mute" : "vol"; tip: vol.mute ? Ui.tr("Unmute") : Ui.tr("Mute"); s: 40; ic: 18; onTap: vol.tog() }
            Bar { id: vb; anchors.verticalCenter: parent.verticalCenter; width: 150; h: 5; v: vol.mute ? 0 : vol.v; onMoved: (v) => { vol.set(v); a.wake() } }
            Item { width: 10; height: 1 }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "lines"; tip: "Lyrics"; s: 40; ic: 18; on: a.lyr; dis: !cfg.lyrics; onTap: a.lyr = !a.lyr }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "queue"; tip: "Playing next"; s: 40; ic: 18; on: a.qopen; onTap: a.qopen = !a.qopen }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "apps"; tip: Ui.tr("Style: ") + a.names[Math.max(0, cfg.amb)]; s: 40; ic: 18; onTap: a.style(1) }
            Db { objectName: "ambReel"; anchors.verticalCenter: parent.verticalCenter; n: "cam"; tip: "Lyric video"; s: 40; ic: 18; dis: !a.words; onTap: hub.act("reel") }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "sun"; tip: "Edge light"; s: 40; ic: 18; on: cfg.ambrim; onTap: cfg.ambrim = !cfg.ambrim }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "set"; tip: "Settings"; s: 40; ic: 18; on: panel.open; onTap: panel.open = !panel.open }
            Db { anchors.verticalCenter: parent.verticalCenter; n: "shrink"; tip: "Exit"; s: 40; ic: 18; onTap: a.leave() }
        }
    }
    T {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 30 * a.u
        opacity: a.keys ? .6 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        text: Ui.tr("Esc to exit   ·   Space to pause   ·   L for lyrics   ·   S for style   ·   Q for the next songs   ·   G for edge light   ·   , for settings   ·   [ ] to sync lyrics   ·   ? to hide this")
        font.pixelSize: 13
        color: "#ffffff"
    }
}
