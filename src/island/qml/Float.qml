import QtQuick
import QtQuick.Effects
import "."

// The floating player: a slim bar, a square cover, or a tall card with lyrics and the next songs. Drag it anywhere.
Item {
    id: f
    signal moved()
    readonly property int look: Math.max(0, Math.min(2, cfg.floatsty))
    readonly property bool hot: hv.hovered
    readonly property color tint: media.accent
    readonly property string pic: media.hd !== "" ? media.hd : media.art
    readonly property string title: media.has ? media.title : Ui.tr("Nothing playing")
    readonly property string artist: media.has ? media.artist : Ui.tr("Play something and it appears here")
    readonly property bool sung: cfg.lyrics && media.lines.length > 0
    // Room around the player for its shadow.
    readonly property int rim: 16
    readonly property real iw: [336, 224, 300][look]
    readonly property real ih: [68, 224, 424][look]
    readonly property real rr: [34, 30, 34][look]
    property real t: 0
    property real k: look === 2 && cfg.floatpane !== "" ? 1 : 0
    Behavior on k { enabled: cfg.anim; NumberAnimation { duration: 640; easing.type: Easing.InOutQuint } }
    function mix(x, y) { return x + (y - x) * k }
    width: iw + 2 * rim
    height: ih + 2 * rim
    HoverHandler { id: hv }
    FrameAnimation { running: f.visible && media.play && cfg.anim && !game.name; onTriggered: f.t += Math.min(.1, frameTime) }
    onLookChanged: if (cfg.anim) pop.restart()
    Component.onCompleted: if (cfg.anim) pop.restart()
    ParallelAnimation {
        id: pop
        NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
        NumberAnimation { target: body; property: "scale"; from: .9; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
    }
    component Fade: NumberAnimation { duration: cfg.anim ? 200 : 0; easing.type: Easing.OutCubic }

    // A picture that dissolves into the next one.
    component Pic: Item {
        id: pk
        property int px: 700
        property real down: 0
        property bool one: true
        property string src: f.pic
        onSrcChanged: { const o = one ? pb : pa; o.source = src; o.z = 1; (one ? pa : pb).z = 0; one = !one; pn.target = o; pn.old = one ? pb : pa; if (cfg.anim && src !== "") { o.opacity = 0; pn.restart() } else { o.opacity = 1; pn.old.source = "" } }
        Component.onCompleted: pa.source = src
        Image { id: pa; anchors.fill: parent; sourceSize.width: pk.px; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; z: 1 }
        Image { id: pb; anchors.fill: parent; sourceSize.width: pk.px; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
        NumberAnimation { id: pn; property var old; property: "opacity"; to: 1; duration: 850; easing.type: Easing.InOutSine; onFinished: if (old) old.source = "" }
    }
    // A text that rises in when it changes.
    component Say: Item {
        id: sy
        property string text
        property string was
        property string now
        property real px: 13
        property int wt: Font.Bold
        property color c: "#ffffff"
        property int al: Text.AlignLeft
        property real q: 1
        height: px * 1.4
        onTextChanged: { was = now; now = text; if (cfg.anim && was !== "") sn.restart(); else q = 1 }
        Component.onCompleted: now = text
        NumberAnimation { id: sn; target: sy; property: "q"; from: 0; to: 1; duration: 620; easing.type: Easing.OutQuint }
        T { width: parent.width; y: -sy.q * 9; opacity: 1 - Math.min(1, sy.q * 1.8); visible: opacity > 0; text: sy.was; font.pixelSize: sy.px; font.weight: sy.wt; color: sy.c; horizontalAlignment: sy.al }
        T { width: parent.width; y: (1 - sy.q) * 9; opacity: sy.q; text: sy.now; font.pixelSize: sy.px; font.weight: sy.wt; color: sy.c; horizontalAlignment: sy.al }
    }

    Item {
        id: body
        x: f.rim; y: f.rim
        width: f.iw; height: f.ih
        RectangularShadow { anchors.fill: parent; radius: f.rr; blur: 22; offset.y: 5; color: Qt.rgba(0, 0, 0, .55) }
        RectangularShadow { anchors.fill: parent; anchors.margins: 14; radius: f.rr; blur: 34; offset.y: 8; color: f.tint; opacity: media.play ? .4 : .1; Behavior on opacity { NumberAnimation { duration: 600 } } Behavior on color { ColorAnimation { duration: 900 } } }

        DkClip {
            anchors.fill: parent
            radius: f.rr
            Rectangle { anchors.fill: parent; color: "#111114" }
            // The same picture again, soft, as the ground everything sits on.
            Item {
                id: sf
                width: parent.width; height: parent.height
                visible: false
                layer.enabled: true
                Pic { anchors.fill: parent; anchors.margins: -20; px: 96 }
            }
            // Inside a clipped area an effect needs its own item; as a layer effect it would not be drawn.
            MultiEffect { anchors.fill: parent; source: sf; blurEnabled: true; blur: 1; blurMax: 64; saturation: .25; brightness: -.12; autoPaddingEnabled: false }
            Rectangle { anchors.fill: parent; color: "#0c0c0f"; opacity: f.look === 0 ? .5 : f.look === 1 ? 0 : .26 + .22 * f.k }
            Item {
                opacity: f.look > 0 ? 1 : 0
                x: f.mix(0, 18); y: f.mix(0, 18)
                width: f.look === 1 ? f.iw : f.mix(f.iw, 58); height: f.look === 1 ? f.ih : f.mix(f.iw + 6, 58)
                DkClip {
                    id: cov
                    anchors.fill: parent
                    visible: false
                    radius: f.mix(0, 14)
                    layer.enabled: true
                    Pic { id: big; anchors.fill: parent; px: 900; scale: 1.02 + Math.sin(f.t * .2) * .018 * (1 - f.k) }
                }
                ShaderEffect { id: mel; anchors.fill: parent; property variant source: cov; property real edge: 0; property real down: f.look === 2 ? .46 * (1 - f.k) : 0; fragmentShader: Qt.resolvedUrl("fx/melt.frag.qsb") }
            }
            Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, .5); opacity: f.look === 1 && (f.hot || !media.has) ? 1 : 0; Behavior on opacity { Fade {} } }
            Rectangle { opacity: f.look === 1 ? 1 : 0; anchors.bottom: parent.bottom; width: parent.width; height: 100; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#c8000000" } } }
        }
        // One light line on top, like the edge of glass.
        Rectangle { anchors.fill: parent; radius: f.rr; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .14) }
        Ico { visible: f.pic === "" && f.look > 0; x: (parent.width - 56) / 2; y: f.look === 1 ? 60 : 110; n: "note"; s: 56; w: 1.2; c: Qt.rgba(1, 1, 1, .35); opacity: 1 - f.k }

        MouseArea {
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
            property point at
            onPressed: (e) => at = Qt.point(e.x, e.y)
            onPositionChanged: (e) => { if (pressed && Math.abs(e.x - at.x) + Math.abs(e.y - at.y) > 5) f.moved() }
            onDoubleClicked: hub.act("ambient")
            onWheel: (e) => { vol.set(Math.max(0, Math.min(1, vol.v + (e.angleDelta.y > 0 ? .04 : -.04)))); vhud.show() }
        }

        // Bar
        Item {
            visible: f.look === 0
            anchors.fill: parent
            Item {
                x: 8; y: 8; width: 52; height: 52
                Ring { anchors.fill: parent; w: 2.5; v: media.dur > 0 ? media.pos / media.dur : 0; c: f.tint; bg: Qt.rgba(1, 1, 1, .16) }
                Item {
                    anchors.fill: parent; anchors.margins: 5
                    rotation: f.t * 22 % 360
                    DkClip { anchors.fill: parent; radius: width / 2; Rectangle { anchors.fill: parent; color: "#26262a" } Pic { anchors.fill: parent; px: 160 } }
                }
                Ico { visible: f.pic === ""; anchors.centerIn: parent; n: "note"; s: 18; c: Ui.dim }
            }
            Item {
                x: 72; width: parent.width - x - 22; height: parent.height
                readonly property real tw: width - (f.hot ? 116 : 34)
                Say { y: 15; width: parent.tw; text: f.title; px: 14 }
                Say { y: 35; width: parent.tw; text: media.has && cfg.lyrics && media.line ? media.line : f.artist; px: 12; wt: Font.Medium; c: media.has && cfg.lyrics && media.line ? Qt.tint(f.tint, Qt.rgba(1, 1, 1, .45)) : Qt.rgba(1, 1, 1, .7) }
                Eq { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; h: 18; c: Qt.tint(f.tint, Qt.rgba(1, 1, 1, .3)); run: media.play; t: f.t; opacity: f.hot || !media.has ? 0 : 1; Behavior on opacity { Fade {} } }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: -8; anchors.verticalCenter: parent.verticalCenter
                    opacity: f.hot ? 1 : 0; visible: opacity > 0
                    Behavior on opacity { Fade {} }
                    Gl { n: "prev"; s: 34; i: 18; dis: !media.has; onTap: media.prev() }
                    Gl { objectName: "floatPlay"; n: media.play ? "pause" : "play"; s: 38; i: 23; dis: !media.has; onTap: media.tog() }
                    Gl { n: "next"; s: 34; i: 18; dis: !media.has; onTap: media.next() }
                }
            }
        }

        // Cover
        Item {
            visible: f.look === 1
            anchors.fill: parent
            Row {
                anchors.centerIn: parent; anchors.verticalCenterOffset: -8
                spacing: 6
                opacity: f.hot ? 1 : 0; visible: opacity > 0
                scale: .88 + .12 * opacity
                Behavior on opacity { Fade {} }
                Gl { anchors.verticalCenter: parent.verticalCenter; n: "prev"; s: 46; i: 26; onTap: media.prev() }
                Gl { n: media.play ? "pause" : "play"; s: 60; i: 38; onTap: media.tog() }
                Gl { anchors.verticalCenter: parent.verticalCenter; n: "next"; s: 46; i: 26; onTap: media.next() }
            }
            Say { x: 18; y: parent.height - 56; width: parent.width - 36; text: f.title; px: 15 }
            Say { x: 18; y: parent.height - 36; width: parent.width - 36; text: media.has ? media.artist : ""; px: 12; wt: Font.Medium; c: Qt.rgba(1, 1, 1, .75) }
            Rectangle { x: 18; y: parent.height - 13; width: parent.width - 36; height: 3; radius: 1.5; color: Qt.rgba(1, 1, 1, .25); Rectangle { height: 3; radius: 1.5; color: "#ffffff"; width: Math.max(3, parent.width * (media.dur > 0 ? Math.min(1, media.pos / media.dur) : 0)); Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 900 } } } }
        }

        // Card
        Item {
            visible: f.look === 2
            anchors.fill: parent
            Say { x: f.mix(22, 90); y: f.mix(268, 26); width: parent.width - x - f.mix(58, 22); text: f.title; px: f.mix(19, 15) }
            Say { x: f.mix(22, 90); y: f.mix(293, 47); width: parent.width - x - f.mix(58, 22); text: f.artist; px: f.mix(14, 13); wt: Font.Medium; c: Qt.rgba(1, 1, 1, .72) }
            Eq { anchors.right: parent.right; anchors.rightMargin: 22; y: 278; h: 20; c: "#ffffff"; run: media.play; t: f.t; opacity: (1 - f.k * 2) * (media.has ? .9 : 0); visible: opacity > 0 }

            // Lyrics or the next songs, in the place the cover leaves.
            Item {
                x: 20; y: 90 + (1 - f.k) * 40; width: parent.width - 40; height: 222
                opacity: Math.max(0, f.k * 2 - 1)
                visible: opacity > 0
                ListView {
                    id: fl
                    anchors.fill: parent
                    visible: opacity > 0 && f.sung
                    opacity: cfg.floatpane === "lyrics" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    clip: true
                    interactive: false
                    model: f.k > 0 ? media.lines : []
                    currentIndex: Math.max(0, media.at)
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    preferredHighlightBegin: 62; preferredHighlightEnd: 62
                    highlightMoveDuration: 0
                    // Goes to the line right away when the words arrive, and glides from then on.
                    onCountChanged: if (count > 0) { highlightMoveDuration = 0; currentIndex = Qt.binding(() => Math.max(0, media.at)); positionViewAtIndex(currentIndex, ListView.Center); jump.restart() }
                    Timer { id: jump; interval: 150; onTriggered: { fl.currentIndex = Qt.binding(() => Math.max(0, media.at)); if (cfg.anim) fl.highlightMoveDuration = 800 } }
                    spacing: 11
                    delegate: Text {
                        required property string modelData
                        required property int index
                        readonly property bool on: index === media.at
                        width: fl.width
                        text: modelData || "♪"
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: "#ffffff"
                        font.family: Ui.font; font.pixelSize: 18; font.weight: Font.Bold
                        opacity: on ? 1 : Math.max(.14, .46 - Math.abs(index - media.at) * .08)
                        scale: on ? 1 : .95
                        transformOrigin: Item.Left
                        Behavior on opacity { NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                    }
                    layer.enabled: true
                    layer.effect: ShaderEffect { property real fade: .14; fragmentShader: Qt.resolvedUrl("fx/fade.frag.qsb") }
                }
                T { visible: cfg.floatpane === "lyrics" && !f.sung; anchors.centerIn: parent; text: cfg.lyrics ? Ui.tr("No lyrics for this song") : Ui.tr("Lyrics are off"); font.pixelSize: 14; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .7) }
                Loader { anchors.fill: parent; active: cfg.floatpane === "queue"; sourceComponent: UpNext { u: .82; head: false; who: "float" } }
            }

            Bar { x: 22; y: 322; width: parent.width - 44; h: 4; c: "#ffffff"; live: media.has && media.dur > 0; v: media.dur > 0 ? media.pos / media.dur : 0; glide: 900; onDone: (v) => media.seek(v) }
            T { x: 22; y: 337; text: Ui.clock(media.pos); font.pixelSize: 10; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .6); elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 22; y: 337; text: "-" + Ui.clock(Math.max(0, media.dur - media.pos)); font.pixelSize: 10; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .6); elide: Text.ElideNone }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 352
                spacing: 4
                Gl { anchors.verticalCenter: parent.verticalCenter; objectName: "floatLyrics"; s: 38; i: 17; n: "quote"; tip: "Lyrics"; on: cfg.floatpane === "lyrics"; onTap: cfg.floatpane = cfg.floatpane === "lyrics" ? "" : "lyrics" }
                Gl { anchors.verticalCenter: parent.verticalCenter; s: 48; i: 28; n: "prev"; dis: !media.has; onTap: media.prev() }
                Gl { s: 58; i: 38; n: media.play ? "pause" : "play"; dis: !media.has; onTap: media.tog() }
                Gl { anchors.verticalCenter: parent.verticalCenter; s: 48; i: 28; n: "next"; dis: !media.has; onTap: media.next() }
                Gl { anchors.verticalCenter: parent.verticalCenter; objectName: "floatQueue"; s: 38; i: 17; n: "queue"; tip: "Playing next"; on: cfg.floatpane === "queue"; onTap: cfg.floatpane = cfg.floatpane === "queue" ? "" : "queue" }
            }
        }

        // The volume, for a moment after the wheel.
        Rectangle {
            id: vhud
            function show() { opacity = 1; vt.restart() }
            anchors.horizontalCenter: parent.horizontalCenter
            y: f.look === 0 ? 20 : 14
            width: 130; height: 28; radius: 14
            color: Qt.rgba(.06, .06, .08, .92)
            opacity: 0; visible: opacity > 0
            Behavior on opacity { Fade {} }
            Timer { id: vt; interval: 1100; onTriggered: vhud.opacity = 0 }
            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: vol.v <= 0 ? "mute" : "vol"; s: 13; c: "#ffffff" }
            Rectangle { x: 32; anchors.verticalCenter: parent.verticalCenter; width: 84; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, .25); Rectangle { width: parent.width * vol.v; height: 4; radius: 2; color: "#ffffff"; Behavior on width { NumberAnimation { duration: 120 } } } }
        }

        Row {
            anchors.right: parent.right; anchors.rightMargin: f.look === 0 ? 26 : 12
            y: f.look === 0 ? -9 : 12
            spacing: 4
            opacity: f.hot && !(f.look === 2 && f.k > .3) ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { Fade {} }
            component Tiny: Rectangle {
                id: ty
                property string n
                signal tap()
                width: 22; height: 22; radius: 11
                color: tm.containsMouse ? "#4a4a52" : Qt.rgba(.12, .12, .14, .92)
                Behavior on color { ColorAnimation { duration: 140 } }
                scale: tm.pressed ? .88 : 1
                Behavior on scale { NumberAnimation { duration: 90 } }
                Ico { anchors.centerIn: parent; n: ty.n; s: 10; w: 2.4; c: "#f2f2f4" }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ty.tap() }
            }
            Tiny { objectName: "floatShape"; n: ["expand", "full", "minus"][f.look]; onTap: cfg.floatsty = (f.look + 1) % 3 }
            Tiny { n: "screen"; onTap: hub.act("ambient") }
            Tiny { objectName: "floatClose"; n: "x"; onTap: cfg.floaton = false }
        }
    }
}
