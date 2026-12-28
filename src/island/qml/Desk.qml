import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Item {
    id: root
    property var d: ({})
    readonly property string kd: d.k || "clock"
    readonly property bool pg: kd.indexOf("p:") === 0
    readonly property string page: pg ? kd.slice(2) : ""
    readonly property color accent: IslandThemes.get(cfg.theme)[3]
    readonly property real sc: d.sc || 1
    readonly property int sty: d.sty || 0
    // Set by the gallery in Settings, where a widget is only a picture of itself.
    property bool prev: false
    // Moving looks stop during games, and on battery when "Low power on battery" is on.
    readonly property bool lively: cfg.anim && !game.name && !(cfg.ecob && mon.bat >= 0 && !mon.plug)
    readonly property color tint: DkList.tints[d.col || 0] || (cfg.theme >= 6 ? accent : "#ff7a59")
    property string st: "open"
    property bool kb: false
    property bool hold: false
    property string tpane: ""
    property real beat: 0
    readonly property int pace: cfg.fps
    readonly property bool wantpos: false
    readonly property bool wantkb: true
    property date now: new Date()
    readonly property bool hov: hh.hovered || bar.hot
    readonly property var themeColors: IslandThemes.get(0)
    readonly property var pw: ({ home: 700, clip: 700, notes: 720, wx: 700, timer: 720, conv: 720, live: 720, stats: 700, speed: 700, apps: 700, game: 700, ctl: 700, time: 700, cal: 700, feed: 700 })
    readonly property var ph: ({ home: IslandLayout.home(cfg.homecards).some(key => !IslandLayout.defaults.includes(key)) ? 326 : 226, timer: 400, conv: 350, clip: 360, notes: 380, stats: 400, cal: 318, feed: 318, ctl: 300, apps: 318, time: 360, live: 396, speed: 360, game: 400, wx: 340 })
    readonly property var pname: ({ home: "Home", time: "Screen Time", wx: "Weather", game: "Stats", ctl: "Controls", apps: "Apps", timer: "Timers", conv: "Converter", speed: "Speed Test", clip: "Clipboard", notes: "Notes", stats: "System", cal: "Calendar", feed: "Notifications", live: "Live" })
    readonly property int nsty: pg ? 1 : DkList.looks(kd).length
    function time(x) { return cfg.h24 ? Qt.formatTime(x, "HH:mm") : Qt.formatTime(x, "hh:mm AP") }
    function span(s) { const m = Math.max(1, Math.round(s / 60)); return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60 ? m % 60 + " min" : "") : m + " min" }
    function shut() {}
    function open(n) { if (n) hub.act("page:" + n) }

    width: Math.ceil(frame.width * sc)
    height: Math.ceil(frame.height * sc)

    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.now = new Date() }
    HoverHandler { id: hh }

    Item {
        id: frame
        width: body.width + 24
        height: body.height + 24
        scale: root.sc
        transformOrigin: Item.TopLeft
        opacity: root.d.op || 1
        Behavior on opacity { NumberAnimation { duration: 200 } }

        Item {
            id: body
            x: 12
            y: 12
            width: ld.item ? ld.item.width : 10
            height: ld.item ? ld.item.height : 10
            opacity: 0
            scale: .94
            Component.onCompleted: intro.start()
            ParallelAnimation {
                id: intro
                NumberAnimation { target: body; property: "opacity"; to: 1; duration: 420; easing.type: Easing.OutCubic }
                NumberAnimation { target: body; property: "scale"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: .8 }
            }
            MouseArea {
                anchors.fill: parent
                visible: !root.pg && !root.prev
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                onPressed: desk.drag(root.d.id)
            }
            Loader {
                id: ld
                sourceComponent: root.pg ? tile
                                 : root.sty >= 1 && ["greet", "disk", "net", "todo", "tick", "cd", "prog", "moon"].includes(root.kd) ? more
                                 : ({ clock: clock, wx: weather, media: music, sys: system, cal: month, stime: usageW, greet: greet, bat: battery, disk: disks, net: network, note: sticky, todo: tasks, tick: ticker, cd: countdown, prog: progress, moon: moon })[root.kd] || fresh
            }
        }

        Rectangle {
            id: bar
            readonly property bool hot: bm.containsMouse || bb.hovered
            anchors.right: body.right
            anchors.rightMargin: 6
            y: body.y + 6
            z: 10
            width: br.width + 12
            height: 30
            radius: 15
            color: Qt.rgba(.08, .08, .09, .92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .1)
            opacity: root.hov && !root.prev ? 1 : 0
            scale: root.hov ? 1 : .9
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
            HoverHandler { id: bb }
            MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
            Row {
                id: br
                anchors.centerIn: parent
                spacing: 2
                Tb { n: "move"; tip: "Move"; onPress: desk.drag(root.d.id) }
                Tb { n: "minus"; tip: "Smaller"; onTap: desk.set(root.d.id, "sc", Math.round((root.sc - .1) * 10) / 10) }
                Tb { n: "plus"; tip: "Bigger"; onTap: desk.set(root.d.id, "sc", Math.round((root.sc + .1) * 10) / 10) }
                Tb { visible: root.nsty > 1; n: "wand"; tip: "Style"; onTap: desk.set(root.d.id, "sty", (root.sty + 1) % root.nsty) }
                Tb { visible: !root.pg && !DkList.plain.includes(root.kd); n: "drop"; tip: "Colour"; onTap: desk.set(root.d.id, "col", ((root.d.col || 0) + 1) % DkList.tints.length) }
                Tb { n: "x"; tip: "Remove"; hot: Ui.red; onTap: desk.remove(root.d.id) }
            }
        }
    }

    Component { id: more; DkMisc { what: root.kd; sty: root.sty - 1 } }
    Component { id: fresh; DkNew { what: root.kd; sty: root.sty } }

    component Tb: Rectangle {
        id: tb
        property string n
        property string tip
        property color hot: Ui.fg
        signal tap()
        signal press()
        width: 24
        height: 24
        radius: 12
        color: tm.containsMouse ? Qt.rgba(1, 1, 1, .12) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        scale: tm.pressed ? .88 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Ico { anchors.centerIn: parent; n: tb.n; s: 12; w: 2; c: tm.containsMouse ? tb.hot : Ui.dim }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: tb.n === "move" ? Qt.SizeAllCursor : Qt.PointingHandCursor; onClicked: tb.tap(); onPressed: tb.press() }
    }

    component Glass: Rectangle {
        radius: 24
        color: Qt.rgba(.05, .05, .06, .72)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .09)
        Rectangle { anchors.fill: parent; radius: parent.radius; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .05) } GradientStop { position: .5; color: "transparent" } } }
    }

    component Shade: MultiEffect {
        shadowEnabled: true
        shadowColor: "#000000"
        shadowOpacity: .55
        shadowBlur: .7
        shadowVerticalOffset: 2
        blurMax: 24
    }

    Component {
        id: clock
        Item {
            id: ck
            readonly property var dt: root.now
            readonly property string ap: cfg.h24 ? "" : Qt.formatTime(dt, "AP")
            readonly property string hh: cfg.h24 ? Qt.formatTime(dt, "HH") : Qt.formatTime(dt, "hh AP").split(" ")[0]
            readonly property string mm: Qt.formatTime(dt, "mm")
            readonly property string hm: cfg.h24 ? Qt.formatTime(dt, "HH:mm") : Qt.formatTime(dt, "h:mm AP").split(" ")[0]
            width: cl.item ? cl.item.width : 10
            height: cl.item ? cl.item.height : 10
            Loader { id: cl; sourceComponent: root.sty >= 8 ? cx : [c0, c1, c2, c3, c4, c5, c6, c7][root.sty] || c0 }
            Component { id: cx; DkClock { sty: root.sty - 8 } }

            Component {
                id: c0
                Item {
                    width: Math.max(col0.implicitWidth, 300) + 20
                    height: col0.implicitHeight + 16
                    layer.enabled: true
                    layer.effect: Shade {}
                    Column {
                        id: col0
                        anchors.centerIn: parent
                        spacing: 10
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(ck.dt, "dddd").toUpperCase(); font.pixelSize: 64; font.weight: Font.Light; font.letterSpacing: 22; leftPadding: 22; color: "#ffffff" }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(ck.dt, "d  MMMM,  yyyy").toUpperCase() + "."; font.pixelSize: 15; font.weight: Font.DemiBold; font.letterSpacing: 2; color: "#ffffff" }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: "-  " + ck.hm + (ck.ap ? " " + ck.ap : "") + "  -"; font.pixelSize: 14; font.weight: Font.DemiBold; font.letterSpacing: 1.5; color: "#ffffff" }
                    }
                }
            }
            Component {
                id: c1
                Item {
                    width: col1.implicitWidth + 20
                    height: col1.implicitHeight + 16
                    layer.enabled: true
                    layer.effect: Shade {}
                    Column {
                        id: col1
                        anchors.centerIn: parent
                        spacing: -6
                        Row {
                            spacing: 8
                            T { text: ck.hm; font.pixelSize: 108; font.weight: Font.Black; font.letterSpacing: -4; color: "#ffffff"; font.features: { "tnum": 1 } }
                            Column {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 24
                                T { text: Qt.formatTime(ck.dt, "ss"); font.pixelSize: 26; font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, .7); font.features: { "tnum": 1 } }
                                T { text: ck.ap; font.pixelSize: 15; font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, .7) }
                            }
                        }
                        T { text: Ui.fd(ck.dt, "dddd, d MMMM"); font.pixelSize: 20; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .88); leftPadding: 6 }
                    }
                }
            }
            Component {
                id: c2
                Glass {
                    width: 300
                    height: 136
                    T { x: 22; y: 16; text: Ui.fd(ck.dt, "dddd").toUpperCase(); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 2; color: Ui.red }
                    Row {
                        x: 20
                        y: 34
                        spacing: 6
                        T { id: big2; text: ck.hm; font.pixelSize: 56; font.weight: Font.Black; font.letterSpacing: -2; font.features: { "tnum": 1 } }
                        T { anchors.baseline: big2.baseline; text: ck.ap; font.pixelSize: 16; font.weight: Font.Bold; color: Ui.dim }
                    }
                    T { x: 22; y: 104; text: Ui.fd(ck.dt, "d MMMM yyyy"); font.pixelSize: 13; color: Ui.dim }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 20
                        anchors.verticalCenter: parent.verticalCenter
                        width: 56
                        height: 64
                        radius: 14
                        color: Qt.rgba(1, 1, 1, .06)
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 8; text: Ui.fd(ck.dt, "MMM").toUpperCase(); font.pixelSize: 10; font.weight: Font.Black; color: Ui.red; font.letterSpacing: 1 }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: ck.dt.getDate(); font.pixelSize: 28; font.weight: Font.Black }
                    }
                }
            }
            Component {
                id: c3
                Item {
                    width: st3.width + 20
                    height: st3.height + 16
                    layer.enabled: true
                    layer.effect: Shade {}
                    Row {
                        id: st3
                        anchors.centerIn: parent
                        spacing: 18
                        Column {
                            spacing: -28
                            T { text: ck.hh; font.pixelSize: 120; font.weight: Font.Thin; color: "#ffffff"; font.features: { "tnum": 1 } }
                            T { text: ck.mm; font.pixelSize: 120; font.weight: Font.Bold; color: "#ffffff"; font.features: { "tnum": 1 } }
                        }
                        Rectangle { width: 2; height: 190; radius: 1; color: Qt.rgba(1, 1, 1, .5); anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            T { text: Ui.fd(ck.dt, "dddd"); font.pixelSize: 22; font.weight: Font.Bold; color: "#ffffff" }
                            T { text: Ui.fd(ck.dt, "d MMMM"); font.pixelSize: 16; color: Qt.rgba(1, 1, 1, .8) }
                            T { text: Qt.formatDate(ck.dt, "yyyy"); font.pixelSize: 16; color: Qt.rgba(1, 1, 1, .55) }
                            T { visible: ck.ap !== ""; text: ck.ap; font.pixelSize: 13; font.weight: Font.Black; font.letterSpacing: 2; color: Qt.rgba(1, 1, 1, .55); topPadding: 8 }
                        }
                    }
                }
            }
            Component {
                id: c4
                Item {
                    id: an4
                    readonly property real h: ck.dt.getHours() % 12 + ck.dt.getMinutes() / 60
                    readonly property real m: ck.dt.getMinutes() + ck.dt.getSeconds() / 60
                    readonly property real s: ck.dt.getSeconds()
                    width: 220
                    height: 252
                    Item {
                        id: face
                        width: 220
                        height: 220
                        layer.enabled: true
                        layer.effect: Shade {}
                        Rectangle { anchors.fill: parent; radius: 110; color: Qt.rgba(.05, .05, .06, .55); border.width: 1; border.color: Qt.rgba(1, 1, 1, .14) }
                        Repeater {
                            model: 60
                            Rectangle {
                                required property int index
                                readonly property bool hr: index % 5 === 0
                                x: 110 - width / 2
                                y: 8
                                width: hr ? 3 : 1.5
                                height: hr ? 12 : 5
                                radius: 1
                                color: Qt.rgba(1, 1, 1, hr ? .9 : .35)
                                transform: Rotation { origin.x: width / 2; origin.y: 102; angle: index * 6 }
                            }
                        }
                        Rectangle { x: 110 - 3; y: 110 - 56; width: 6; height: 62; radius: 3; color: "#ffffff"; transform: Rotation { origin.x: 3; origin.y: 56; angle: an4.h * 30; Behavior on angle { RotationAnimation { duration: 300; direction: RotationAnimation.Clockwise } } } }
                        Rectangle { x: 110 - 2; y: 110 - 84; width: 4; height: 90; radius: 2; color: "#ffffff"; transform: Rotation { origin.x: 2; origin.y: 84; angle: an4.m * 6; Behavior on angle { RotationAnimation { duration: 300; direction: RotationAnimation.Clockwise } } } }
                        Rectangle { x: 110 - 1; y: 110 - 92; width: 2; height: 110; radius: 1; color: Ui.red; transform: Rotation { origin.x: 1; origin.y: 92; angle: an4.s * 6; Behavior on angle { RotationAnimation { duration: 250; easing.type: Easing.OutBack; direction: RotationAnimation.Clockwise } } } }
                        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: Ui.red; border.width: 2; border.color: "#ffffff" }
                    }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 228; text: Ui.fd(ck.dt, "ddd d MMM").toUpperCase(); font.pixelSize: 12; font.weight: Font.Black; font.letterSpacing: 2; color: "#ffffff"; layer.enabled: true; layer.effect: Shade {} }
                }
            }
            Component {
                id: c5
                Item {
                    width: 230
                    height: 230
                    Item {
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: Shade {}
                        Ring { anchors.centerIn: parent; width: 226; height: 226; w: 9; v: (ck.dt.getHours() % 12 + ck.dt.getMinutes() / 60) / 12; c: "#ff375f"; bg: Qt.rgba(1, 1, 1, .08) }
                        Ring { anchors.centerIn: parent; width: 196; height: 196; w: 9; v: ck.dt.getMinutes() / 60; c: "#ffd60a"; bg: Qt.rgba(1, 1, 1, .08) }
                        Ring { anchors.centerIn: parent; width: 166; height: 166; w: 9; v: ck.dt.getSeconds() / 60; c: "#64d2ff"; bg: Qt.rgba(1, 1, 1, .08) }
                    }
                    Column {
                        anchors.centerIn: parent
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: ck.hm; font.pixelSize: 36; font.weight: Font.Black; font.features: { "tnum": 1 } }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: (ck.ap ? ck.ap + "  ·  " : "") + Ui.fd(ck.dt, "ddd d").toUpperCase(); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 1.5; color: Qt.rgba(1, 1, 1, .7) }
                    }
                }
            }
            Component {
                id: c6
                Item {
                    width: ln.width + 20
                    height: ln.height + 16
                    layer.enabled: true
                    layer.effect: Shade {}
                    Row {
                        id: ln
                        anchors.centerIn: parent
                        spacing: 22
                        T { anchors.verticalCenter: parent.verticalCenter; text: ck.hm; font.pixelSize: 84; font.weight: Font.ExtraLight; color: "#ffffff"; font.features: { "tnum": 1 } }
                        Rectangle { width: 1.5; height: 80; color: Qt.rgba(1, 1, 1, .7); anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            T { text: Ui.fd(ck.dt, "dddd").toUpperCase(); font.pixelSize: 15; font.weight: Font.Black; font.letterSpacing: 4; color: "#ffffff" }
                            T { text: Ui.fd(ck.dt, "MMMM d, yyyy"); font.pixelSize: 15; font.weight: Font.Light; color: "#ffffff" }
                            T { visible: ck.ap !== ""; text: ck.ap; font.pixelSize: 12; font.weight: Font.Bold; font.letterSpacing: 3; color: Qt.rgba(1, 1, 1, .6) }
                        }
                    }
                }
            }
            Component {
                id: c7
                Row {
                    spacing: 10
                    Repeater {
                        model: [ck.hh.charAt(0), ck.hh.charAt(1), ":", ck.mm.charAt(0), ck.mm.charAt(1)]
                        Item {
                            id: fd
                            required property string modelData
                            readonly property bool sep: modelData === ":"
                            width: sep ? 14 : 70
                            height: 100
                            Column { visible: fd.sep; anchors.centerIn: parent; spacing: 22; Rectangle { width: 10; height: 10; radius: 5; color: "#ffffff" } Rectangle { width: 10; height: 10; radius: 5; color: "#ffffff" } }
                            Rectangle {
                                id: card
                                visible: !fd.sep
                                anchors.fill: parent
                                radius: 12
                                color: "#18181b"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, .08)
                                gradient: Gradient { GradientStop { position: 0; color: "#232327" } GradientStop { position: .499; color: "#1c1c20" } GradientStop { position: .5; color: "#141417" } GradientStop { position: 1; color: "#18181b" } }
                                T { anchors.centerIn: parent; text: fd.modelData; font.pixelSize: 64; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                                Rectangle { width: parent.width; height: 2; y: parent.height / 2 - 1; color: "#000000" }
                                transform: Scale { id: fs; origin.y: card.height / 2; yScale: 1 }
                            }
                            onModelDataChanged: if (!sep) flip.restart()
                            SequentialAnimation {
                                id: flip
                                NumberAnimation { target: fs; property: "yScale"; to: 0; duration: 130; easing.type: Easing.InQuad }
                                NumberAnimation { target: fs; property: "yScale"; to: 1; duration: 200; easing.type: Easing.OutBack }
                            }
                        }
                    }
                    T { visible: ck.ap !== ""; anchors.bottom: parent.bottom; text: ck.ap; font.pixelSize: 16; font.weight: Font.Black; color: "#ffffff"; layer.enabled: true; layer.effect: Shade {} }
                }
            }
        }
    }

    Component {
        id: weather
        Item {
            id: wk
            readonly property var dys: wx.days
            readonly property color tint: wx.code >= 51 ? "#64d2ff" : wx.code < 3 && wx.day ? "#ffd60a" : "#c7c7cc"
            readonly property string tmp: wx.ok ? Ui.deg(wx.temp, cfg.wxf) : "--"
            readonly property string cond: wx.ok ? Ui.wxt(wx.code) : (wx.msg || Ui.tr("Set a city in Settings"))
            width: wl.item ? wl.item.width : 10
            height: wl.item ? wl.item.height : 10
            Loader { id: wl; sourceComponent: root.sty >= 4 ? wxx : [w0, w1, w2, w3][root.sty] || w0 }
            Component { id: wxx; DkWx { sty: root.sty - 4 } }
            Component {
                id: w0
                Item {
                    width: 300
                    height: 132
                    layer.enabled: true
                    layer.effect: Shade {}
                    Ico { x: 4; y: 12; n: Ui.wxi(wx.code, wx.day); s: 56; w: 1.3; c: wk.tint }
                    T { x: 76; y: 0; text: wk.tmp; font.pixelSize: 72; font.weight: Font.Light; color: "#ffffff" }
                    T { x: 6; y: 86; width: parent.width - 12; text: wk.cond + (wx.ok && wk.dys.length ? "   ·   H " + Ui.deg(wk.dys[0].hi, cfg.wxf) + "  L " + Ui.deg(wk.dys[0].lo, cfg.wxf) : ""); font.pixelSize: 14; font.weight: Font.DemiBold; color: "#ffffff"; elide: Text.ElideRight }
                    T { x: 6; y: 108; text: wx.city.toUpperCase(); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 2; color: Qt.rgba(1, 1, 1, .75) }
                }
            }
            Component {
                id: w1
                Glass {
                    width: 300
                    height: 150
                    Rectangle { anchors.fill: parent; radius: 24; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(wk.tint.r, wk.tint.g, wk.tint.b, .16) } GradientStop { position: .7; color: "transparent" } } }
                    T { x: 20; y: 16; text: wx.city || Ui.tr("Weather"); font.pixelSize: 13; font.weight: Font.Bold }
                    T { x: 18; y: 34; text: wk.tmp; font.pixelSize: 48; font.weight: Font.Black }
                    Ico { anchors.right: parent.right; anchors.rightMargin: 22; y: 22; n: Ui.wxi(wx.code, wx.day); s: 40; w: 1.4; c: wk.tint }
                    T { anchors.right: parent.right; anchors.rightMargin: 20; y: 70; text: wx.ok ? Ui.wxt(wx.code) : ""; font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
                    Row {
                        x: 20
                        y: 106
                        Repeater {
                            model: wk.dys.slice(1, 6)
                            Column {
                                required property var modelData
                                width: 52
                                spacing: 2
                                T { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.d || ""; font.pixelSize: 10; font.weight: Font.Bold; color: Ui.faint }
                                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.deg(modelData.hi, cfg.wxf); font.pixelSize: 12; font.weight: Font.Bold }
                            }
                        }
                    }
                }
            }
            Component {
                id: w2
                Item {
                    width: lw2.implicitWidth + 24
                    height: 44
                    layer.enabled: true
                    layer.effect: Shade {}
                    Row {
                        id: lw2
                        anchors.centerIn: parent
                        spacing: 10
                        Ico { anchors.verticalCenter: parent.verticalCenter; n: Ui.wxi(wx.code, wx.day); s: 22; w: 1.8; c: wk.tint }
                        T { anchors.verticalCenter: parent.verticalCenter; text: wk.tmp; font.pixelSize: 22; font.weight: Font.Bold; color: "#ffffff" }
                        T { anchors.verticalCenter: parent.verticalCenter; text: wk.cond; font.pixelSize: 16; color: "#ffffff" }
                        T { visible: wx.city !== ""; anchors.verticalCenter: parent.verticalCenter; text: "·  " + wx.city; font.pixelSize: 16; color: Qt.rgba(1, 1, 1, .65) }
                    }
                }
            }
            Component {
                id: w3
                Item {
                    width: 200
                    height: 220
                    layer.enabled: true
                    layer.effect: Shade {}
                    Ico { anchors.horizontalCenter: parent.horizontalCenter; y: 4; n: Ui.wxi(wx.code, wx.day); s: 84; w: 1.1; c: wk.tint }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 92; text: wk.tmp; font.pixelSize: 58; font.weight: Font.Thin; color: "#ffffff" }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 166; text: wk.cond.toUpperCase(); font.pixelSize: 12; font.weight: Font.Black; font.letterSpacing: 2.5; color: "#ffffff" }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 188; text: wx.city; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, .7) }
                }
            }
        }
    }

    Component {
        id: music
        Item {
            id: mk
            readonly property string ttl: media.has ? media.title : Ui.tr("Nothing playing")
            readonly property string art2: media.has ? media.artist : Ui.tr("Play something to see it here")
            readonly property real prog: media.dur > 0 ? Math.min(1, media.pos / media.dur) : 0
            width: ml.item ? ml.item.width : 10
            height: ml.item ? ml.item.height : 10
            Loader { id: ml; sourceComponent: root.sty >= 4 ? mx : [m0, m1, m2, m3][root.sty] || m0 }
            Component { id: mx; DkMedia { sty: root.sty - 4 } }
            component Art: DkClip {
                radius: 16
                Rectangle { anchors.fill: parent; color: "#26262a" }
                Image { asynchronous: true; anchors.fill: parent; source: media.art; fillMode: Image.PreserveAspectCrop; visible: media.has && media.art !== ""; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 300 } } }
                Ico { anchors.centerIn: parent; n: "disc"; s: 26; w: 1.6; c: Ui.faint; visible: !media.has || media.art === "" }
            }
            component Ctrls: Row {
                spacing: 4
                Btn { n: "prev"; s: 34; i: 15; c: Ui.fg; onTap: media.prev() }
                Btn { n: media.play ? "pause" : "play"; s: 34; i: 16; c: Ui.fg; onTap: media.tog() }
                Btn { n: "next"; s: 34; i: 15; c: Ui.fg; onTap: media.next() }
            }
            component Prog: Rectangle {
                height: 3
                radius: 1.5
                color: Qt.rgba(1, 1, 1, .14)
                visible: media.has && media.dur > 0
                Rectangle { width: parent.width * mk.prog; height: 3; radius: 1.5; color: "#ffffff"; Behavior on width { NumberAnimation { duration: 900 } } }
            }
            Component {
                id: m0
                Glass {
                    width: 340
                    height: 120
                    clip: true
                    Rectangle { anchors.fill: parent; radius: 24; color: media.accent; opacity: media.has ? .16 : 0; Behavior on color { ColorAnimation { duration: 600 } } }
                    Art { x: 14; y: 14; width: 92; height: 92 }
                    Column { x: 120; y: 18; width: parent.width - 136; spacing: 2; T { width: parent.width; text: mk.ttl; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideRight } T { width: parent.width; text: mk.art2; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideRight } }
                    Prog { x: 120; y: 62; width: parent.width - 136 }
                    Ctrls { x: 112; y: 72 }
                }
            }
            Component {
                id: m1
                Glass {
                    width: 200
                    height: 250
                    clip: true
                    Rectangle { anchors.fill: parent; radius: 24; color: media.accent; opacity: media.has ? .16 : 0; Behavior on color { ColorAnimation { duration: 600 } } }
                    Art { x: 14; y: 14; width: 172; height: 140 }
                    Column { x: 16; y: 164; width: parent.width - 32; spacing: 2; T { width: parent.width; text: mk.ttl; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideRight } T { width: parent.width; text: mk.art2; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideRight } }
                    Ctrls { anchors.horizontalCenter: parent.horizontalCenter; y: 204 }
                }
            }
            Component {
                id: m2
                Item {
                    width: 380
                    height: 180
                    Item {
                        id: vin
                        x: 70
                        y: 0
                        width: 180
                        height: 180
                        layer.enabled: true
                        layer.effect: Shade {}
                        Rectangle { anchors.fill: parent; radius: 90; color: "#0b0b0c"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .08) }
                        Repeater { model: 5; Rectangle { required property int index; anchors.centerIn: parent; width: 170 - index * 18; height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .05) } }
                        DkClip { anchors.centerIn: parent; width: 70; height: 70; radius: 35; Rectangle { anchors.fill: parent; color: media.accent } Image { asynchronous: true; anchors.fill: parent; source: media.art; fillMode: Image.PreserveAspectCrop; visible: media.has && media.art !== "" } }
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#0b0b0c" }
                        RotationAnimation on rotation { running: media.play && root.lively; loops: Animation.Infinite; from: vin.rotation; to: vin.rotation + 360; duration: 6000 }
                    }
                    Art { x: 0; y: 10; width: 160; height: 160; radius: 12; layer.enabled: true; layer.effect: Shade {} }
                    Column { x: 262; y: 30; width: 118; spacing: 3; layer.enabled: true; layer.effect: Shade {}
                        T { width: parent.width; text: mk.ttl; font.pixelSize: 15; font.weight: Font.Bold; color: "#ffffff"; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        T { width: parent.width; text: mk.art2; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, .75); elide: Text.ElideRight } }
                    Ctrls { x: 256; y: 120 }
                }
            }
            Component {
                id: m3
                Item {
                    width: 340
                    height: 120
                    layer.enabled: true
                    layer.effect: Shade {}
                    T { x: 2; y: 0; text: media.play ? Ui.tr("NOW PLAYING") : media.has ? Ui.tr("PAUSED") : Ui.tr("MUSIC"); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 3; color: Qt.rgba(1, 1, 1, .7) }
                    T { x: 0; y: 18; width: parent.width; text: mk.ttl; font.pixelSize: 34; font.weight: Font.Light; color: "#ffffff"; elide: Text.ElideRight }
                    T { x: 2; y: 64; width: parent.width; text: mk.art2; font.pixelSize: 15; font.weight: Font.DemiBold; color: "#ffffff"; elide: Text.ElideRight }
                    Prog { x: 2; y: 96; width: parent.width - 4; color: Qt.rgba(1, 1, 1, .25) }
                }
            }
        }
    }

    Component {
        id: system
        Item {
            id: sk
            readonly property bool g: mon.gpu.length > 0
            width: sl.item ? sl.item.width : 10
            height: sl.item ? sl.item.height : 10
            Loader { id: sl; sourceComponent: root.sty >= 4 ? sx : [s0, s1, s2, s3][root.sty] || s0 }
            Component { id: sx; DkSys { sty: root.sty - 4 } }
            Component {
                id: s0
                Glass {
                    width: 330
                    height: 150
                    Row {
                        x: 18
                        y: 18
                        spacing: 14
                        Repeater {
                            model: [["CPU", mon.cpu / 100, Math.round(mon.cpu) + "%", Ui.green], ["RAM", mon.ram / 100, Math.round(mon.ram) + "%", Ui.blue], ["GPU", sk.g ? mon.gpu[1] / 100 : 0, sk.g ? Math.round(mon.gpu[1]) + "%" : "–", "#bf5af2"]]
                            Column {
                                required property var modelData
                                spacing: 6
                                Item { width: 88; height: 88; Ring { anchors.fill: parent; v: modelData[1]; w: 7; c: modelData[3]; bg: Qt.rgba(1, 1, 1, .08) } T { anchors.centerIn: parent; text: Ui.tr(modelData[2]); font.pixelSize: 18; font.weight: Font.Black; font.features: { "tnum": 1 } } }
                                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr(modelData[0]); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.5; color: Ui.faint }
                            }
                        }
                    }
                }
            }
            Component {
                id: s1
                Glass {
                    width: 220
                    height: 150
                    Column {
                        x: 18
                        y: 18
                        width: parent.width - 36
                        spacing: 10
                        Repeater {
                            model: [["CPU", mon.cpu / 100, Math.round(mon.cpu) + "%", Ui.green], ["RAM", mon.ram / 100, mon.ramu.toFixed(1) + " GB", Ui.blue], ["GPU", sk.g ? mon.gpu[1] / 100 : 0, sk.g ? Math.round(mon.gpu[1]) + "%" : "–", "#bf5af2"]]
                            Column {
                                required property var modelData
                                width: parent.width
                                spacing: 4
                                Item { width: parent.width; height: 14; T { text: Ui.tr(modelData[0]); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.2; color: Ui.faint } T { anchors.right: parent.right; text: Ui.tr(modelData[2]); font.pixelSize: 11; font.weight: Font.Bold; font.features: { "tnum": 1 } } }
                                Rectangle { width: parent.width; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, .08); Rectangle { width: Math.max(5, parent.width * Math.min(1, modelData[1])); height: 5; radius: 2.5; color: modelData[3]; Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } } }
                            }
                        }
                    }
                    T { x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; text: "↓ " + Ui.rate(mon.down) + "    ↑ " + Ui.rate(mon.up); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim; font.features: { "tnum": 1 } }
                }
            }
            Component {
                id: s2
                Glass {
                    width: 300
                    height: 212
                    Column {
                        x: 18
                        y: 14
                        width: parent.width - 36
                        spacing: 8
                        Repeater {
                            model: [["CPU", Math.round(mon.cpu) + "%", mon.hc, Ui.green, 100], ["MEMORY", Math.round(mon.ram) + "%", mon.hr, Ui.blue, 100], ["NETWORK", "↓ " + Ui.rate(mon.down), mon.hn, Ui.orange, 0]]
                            Item {
                                required property var modelData
                                width: parent.width
                                height: 56
                                T { text: Ui.tr(modelData[0]); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.5; color: Ui.faint }
                                T { anchors.right: parent.right; text: Ui.tr(modelData[1]); font.pixelSize: 12; font.weight: Font.Bold; color: modelData[3]; font.features: { "tnum": 1 } }
                                Spark { y: 18; width: parent.width; height: 36; d: modelData[2]; c: modelData[3]; cap: modelData[4] }
                            }
                        }
                    }
                }
            }
            Component {
                id: s3
                Item {
                    width: 240
                    height: tx3.implicitHeight + 10
                    layer.enabled: true
                    layer.effect: Shade {}
                    Column {
                        id: tx3
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: [["CPU", Math.round(mon.cpu) + "%"], ["RAM", mon.ramu.toFixed(1) + " / " + mon.ramt.toFixed(0) + " GB"], ["GPU", sk.g ? Math.round(mon.gpu[1]) + "%  ·  " + Math.round(mon.gpu[2]) + "°" : "–"], ["DOWN", Ui.rate(mon.down)], ["UP", Ui.rate(mon.up)]]
                            Item {
                                required property var modelData
                                width: parent.width
                                height: 22
                                T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(modelData[0]); font.pixelSize: 13; font.weight: Font.Black; font.letterSpacing: 3; color: "#ffffff" }
                                T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(modelData[1]); font.pixelSize: 14; font.weight: Font.Light; color: "#ffffff"; font.features: { "tnum": 1 } }
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .25) }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: month
        Item {
            id: mo
            readonly property var t: root.now
            readonly property date first: new Date(t.getFullYear(), t.getMonth(), 1)
            readonly property int lead: first.getDay()
            readonly property int span: new Date(t.getFullYear(), t.getMonth() + 1, 0).getDate()
            width: cl2.item ? cl2.item.width : 10
            height: cl2.item ? cl2.item.height : 10
            Loader { id: cl2; sourceComponent: root.sty >= 2 ? kx : [k0, k1][root.sty] || k0 }
            Component { id: kx; DkCal { sty: root.sty - 2 } }
            Component {
                id: k0
                Glass {
                    width: 270
                    height: 262
                    T { x: 20; y: 16; text: Ui.fd(mo.t, "MMMM").toUpperCase(); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 2; color: Ui.red }
                    T { anchors.right: parent.right; anchors.rightMargin: 20; y: 16; text: mo.t.getFullYear(); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint }
                    Grid {
                        x: 14
                        y: 40
                        columns: 7
                        Repeater { model: 7; T { width: 34; height: 24; text: Ui.wd(index, true); horizontalAlignment: Text.AlignHCenter; font.pixelSize: 10; font.weight: Font.Black; color: Ui.faint } }
                        Repeater {
                            model: 42
                            Item {
                                required property int index
                                readonly property int dd: index - mo.lead + 1
                                readonly property bool ok: dd >= 1 && dd <= mo.span
                                readonly property bool now: ok && dd === mo.t.getDate()
                                width: 34
                                height: 32
                                Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: Ui.red; visible: parent.now }
                                T { anchors.centerIn: parent; visible: parent.ok; text: parent.dd; font.pixelSize: 12; font.weight: parent.now ? Font.Black : Font.DemiBold; color: parent.now ? "#ffffff" : index % 7 === 0 || index % 7 === 6 ? Ui.dim : Ui.fg }
                            }
                        }
                    }
                }
            }
            Component {
                id: k1
                Item {
                    width: 7 * 52 + 20
                    height: 110
                    layer.enabled: true
                    layer.effect: Shade {}
                    T { x: 10; y: 0; text: Ui.fd(mo.t, "MMMM yyyy").toUpperCase(); font.pixelSize: 12; font.weight: Font.Black; font.letterSpacing: 3; color: "#ffffff" }
                    Row {
                        x: 10
                        y: 28
                        Repeater {
                            model: 7
                            Column {
                                required property int index
                                readonly property var dd: new Date(mo.t.getFullYear(), mo.t.getMonth(), mo.t.getDate() - mo.t.getDay() + index)
                                readonly property bool on: index === mo.t.getDay()
                                width: 52
                                spacing: 4
                                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(parent.dd, "ddd").toUpperCase(); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 1; color: parent.on ? "#ffffff" : Qt.rgba(1, 1, 1, .55) ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 40
                                    height: 44
                                    radius: 12
                                    color: parent.on ? "#ffffff" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    border.width: parent.on ? 0 : 1
                                    border.color: Qt.rgba(1, 1, 1, .25)
                                    T { anchors.centerIn: parent; text: parent.parent.dd.getDate(); font.pixelSize: 18; font.weight: Font.Black; color: parent.parent.on ? "#0b0b0c" : "#ffffff" ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: usageW
        Item {
            id: us
            property var s: usage.stats("")
            Connections { target: usage; function onChg() { us.s = usage.stats("") } }
            Timer { interval: 60000; running: true; repeat: true; onTriggered: us.s = usage.stats("") }
            function dur(x) { var m = Math.round(x / 60); return m >= 60 ? Math.floor(m / 60) + "h " + (m % 60) + "m" : m + "m" }
            readonly property real wmx: { var m = 1, w = s.week || []; for (var i = 0; i < w.length; i++) m = Math.max(m, w[i].t); return m }
            width: ul.item ? ul.item.width : 10
            height: ul.item ? ul.item.height : 10
            Loader { id: ul; sourceComponent: root.sty >= 2 ? ux : [u0, u1][root.sty] || u0 }
            Component { id: ux; DkMisc { what: "stime"; sty: root.sty - 2 } }
            Component {
                id: u0
                Glass {
                    width: 280
                    height: 196
                    T { x: 20; y: 16; text: Ui.tr("SCREEN TIME"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: "#5e5ce6" }
                    T { x: 18; y: 32; text: us.dur(us.s.tot || 0); font.pixelSize: 38; font.weight: Font.Black }
                    Column {
                        x: 20
                        y: 88
                        width: parent.width - 40
                        spacing: 9
                        Repeater {
                            model: (us.s.apps || []).slice(0, 3)
                            Column {
                                required property var modelData
                                width: parent.width
                                spacing: 4
                                Item { width: parent.width; height: 14; T { width: parent.width - 60; text: modelData.name; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideRight } T { anchors.right: parent.right; text: us.dur(modelData.t); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.dim } }
                                Rectangle { width: parent.width; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, .08); Rectangle { width: Math.max(4, parent.width * modelData.t / Math.max(1, us.s.apps[0].t)); height: 4; radius: 2; color: modelData.col } }
                            }
                        }
                    }
                }
            }
            Component {
                id: u1
                Glass {
                    width: 300
                    height: 170
                    T { x: 20; y: 16; text: Ui.tr("THIS WEEK"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: "#5e5ce6" }
                    T { anchors.right: parent.right; anchors.rightMargin: 20; y: 12; text: us.dur(us.s.tot || 0) + Ui.tr(" today"); font.pixelSize: 13; font.weight: Font.Bold }
                    Row {
                        x: 16
                        y: 40
                        Repeater {
                            model: us.s.week || []
                            Item {
                                required property var modelData
                                width: (300 - 32) / 7
                                height: 116
                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 92 - height; width: 18; height: Math.max(5, 88 * modelData.t / us.wmx); radius: 6; color: modelData.me ? "#5e5ce6" : Qt.rgba(1, 1, 1, .14); Behavior on height { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } }
                                T { anchors.horizontalCenter: parent.horizontalCenter; y: 98; text: modelData.day; font.pixelSize: 10; font.weight: Font.Bold; color: modelData.me ? Ui.fg : Ui.faint }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: greet
        Item {
            readonly property int h: root.now.getHours()
            readonly property string hi: h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : h < 21 ? "Good evening" : "Good night"
            width: gcol.width + 20
            height: gcol.height + 16
            layer.enabled: true
            layer.effect: Shade {}
            Column {
                id: gcol
                anchors.centerIn: parent
                spacing: 2
                T { text: Ui.tr(parent.parent.hi) + (desk.who ? "," : "."); font.pixelSize: 44; font.weight: Font.Light; color: "#ffffff" }
                T { visible: desk.who !== ""; text: desk.who + "."; font.pixelSize: 44; font.weight: Font.Black; color: "#ffffff" }
                T { text: Ui.tr("It's ") + Ui.fd(root.now, "dddd, d MMMM") + (wx.ok ? "  ·  " + Ui.deg(wx.temp, cfg.wxf) + Ui.tr(" and ") + Ui.wxt(wx.code).toLowerCase() : ""); font.pixelSize: 15; color: Qt.rgba(1, 1, 1, .8); topPadding: 6 }
            }
        }
    }

    Component {
        id: battery
        Item {
            id: bt
            readonly property bool ac: mon.bat < 0
            readonly property color tc: ac ? Ui.green : mon.bat <= 20 && !mon.plug ? Ui.red : mon.plug ? Ui.green : "#ffffff"
            width: bl.item ? bl.item.width : 10
            height: bl.item ? bl.item.height : 10
            Loader { id: bl; sourceComponent: root.sty >= 2 ? bx : [b0, b1][root.sty] || b0 }
            Component { id: bx; DkMisc { what: "bat"; sty: root.sty - 2 } }
            Component {
                id: b0
                Glass {
                    width: 170
                    height: 170
                    Ring { anchors.centerIn: parent; anchors.verticalCenterOffset: -8; width: 110; height: 110; w: 9; v: bt.ac ? 1 : mon.bat / 100; c: bt.tc; bg: Qt.rgba(1, 1, 1, .08) }
                    Column { anchors.centerIn: parent; anchors.verticalCenterOffset: -8; Ico { anchors.horizontalCenter: parent.horizontalCenter; n: mon.plug || bt.ac ? "bolt" : "bat"; s: 16; w: 2; c: bt.tc } T { anchors.horizontalCenter: parent.horizontalCenter; text: bt.ac ? "AC" : mon.bat + "%"; font.pixelSize: 22; font.weight: Font.Black } }
                    T { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; width: parent.width - 20; horizontalAlignment: Text.AlignHCenter; text: bt.ac ? Ui.tr("Plugged in") : mon.left || (mon.plug ? Ui.tr("Charging") : Ui.tr("On battery")); font.pixelSize: 11; color: Ui.dim; elide: Text.ElideRight }
                }
            }
            Component {
                id: b1
                Item {
                    width: 230
                    height: 60
                    layer.enabled: true
                    layer.effect: Shade {}
                    Rectangle {
                        y: 6
                        width: 92
                        height: 44
                        radius: 10
                        color: "transparent"
                        border.width: 2.5
                        border.color: "#ffffff"
                        Rectangle { x: 5; y: 5; height: parent.height - 10; width: Math.max(4, (parent.width - 10) * (bt.ac ? 1 : mon.bat / 100)); radius: 5; color: bt.tc; Behavior on width { NumberAnimation { duration: 600 } } }
                        Rectangle { x: parent.width + 2; y: 14; width: 5; height: 16; radius: 2; color: "#ffffff" }
                    }
                    Column { x: 112; y: 4; T { text: bt.ac ? "AC" : mon.bat + "%"; font.pixelSize: 26; font.weight: Font.Black; color: "#ffffff" } T { text: bt.ac ? Ui.tr("Plugged in") : mon.left || (mon.plug ? Ui.tr("Charging") : Ui.tr("On battery")); font.pixelSize: 12; color: Qt.rgba(1, 1, 1, .75) } }
                }
            }
        }
    }

    Component {
        id: disks
        Glass {
            width: 260
            height: 44 + Math.max(1, Math.min(4, mon.drives.length)) * 44
            T { x: 20; y: 16; text: Ui.tr("DRIVES"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: Ui.orange }
            T { visible: !mon.drives.length; x: 20; y: 44; text: Ui.tr("Reading your drives…"); font.pixelSize: 12; color: Ui.faint }
            Column {
                x: 20
                y: 40
                width: parent.width - 40
                spacing: 12
                Repeater {
                    model: mon.drives.slice(0, 4)
                    Column {
                        required property var modelData
                        width: parent.width
                        spacing: 5
                        Item { width: parent.width; height: 14; T { text: modelData.n; font.pixelSize: 12; font.weight: Font.Bold } T { anchors.right: parent.right; text: modelData.f.toFixed(0) + Ui.tr(" GB free"); font.pixelSize: 11; color: Ui.dim } }
                        Rectangle { width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, .08); Rectangle { width: Math.max(6, parent.width * modelData.p / 100); height: 6; radius: 3; color: modelData.p > 90 ? Ui.red : Ui.orange } }
                    }
                }
            }
        }
    }

    Component {
        id: network
        Glass {
            width: 280
            height: 150
            T { x: 20; y: 16; text: mon.online ? (mon.ssid || Ui.tr("ONLINE")).toUpperCase() : Ui.tr("OFFLINE"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: mon.online ? "#64d2ff" : Ui.red }
            T { anchors.right: parent.right; anchors.rightMargin: 20; y: 14; text: mon.ping > 0 ? Math.round(mon.ping) + Ui.tr(" ms") : ""; font.pixelSize: 11; font.weight: Font.Bold; color: Ui.dim }
            Row {
                x: 20
                y: 36
                spacing: 16
                Column { T { text: "↓ " + Ui.rate(mon.down); font.pixelSize: 18; font.weight: Font.Bold; font.features: { "tnum": 1 } } T { text: Ui.tr("Download"); font.pixelSize: 10; color: Ui.faint } }
                Column { T { text: "↑ " + Ui.rate(mon.up); font.pixelSize: 18; font.weight: Font.Bold; color: Ui.dim; font.features: { "tnum": 1 } } T { text: Ui.tr("Upload"); font.pixelSize: 10; color: Ui.faint } }
            }
            Spark { x: 16; y: 92; width: parent.width - 32; height: 44; d: mon.hn; c: "#64d2ff"; cap: 0 }
        }
    }

    Component {
        id: sticky
        Rectangle {
            id: sn
            readonly property var tone: [["#ffe27a", "#3a2c00"], ["#ffb3c7", "#3d0a1a"], ["#a8d8ff", "#062338"], ["#1b1b1f", "#f2f2f4"], ["#b9f0d0", "#06351e"], ["#d9c8ff", "#24104d"], ["#ffc38a", "#3f1d00"], ["#ffffff", "#17171a"]][root.sty] || ["#ffe27a", "#3a2c00"]
            width: 240
            height: 240
            radius: 6
            color: tone[0]
            layer.enabled: true
            layer.effect: Shade {}
            Rectangle { width: parent.width; height: 30; radius: 6; color: Qt.darker(sn.tone[0], 1.08) }
            T { x: 14; y: 8; text: Ui.fd(root.now, "d MMM").toUpperCase(); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.5; color: sn.tone[1]; opacity: .6 }
            Flickable {
                x: 14
                y: 38
                width: parent.width - 28
                height: parent.height - 50
                clip: true
                contentHeight: te.contentHeight
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: te
                    width: parent.width
                    text: root.d.txt || ""
                    wrapMode: TextEdit.Wrap
                    color: sn.tone[1]
                    font.family: Ui.font
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    selectByMouse: true
                    selectionColor: Qt.rgba(0, 0, 0, .2)
                    onTextChanged: desk.edit_note(root.d.id, text)
                    T { visible: !te.text && !te.activeFocus; text: Ui.tr("Write something…"); color: sn.tone[1]; opacity: .45; font.pixelSize: 15 }
                }
            }
        }
    }

    Component {
        id: tasks
        Glass {
            id: tk
            readonly property var open: todo.rows.filter(x => !x.done).slice(0, 6)
            width: 280
            height: 58 + Math.max(1, open.length) * 34
            T { x: 20; y: 16; text: Ui.tr("TASKS"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: Ui.blue }
            T { anchors.right: parent.right; anchors.rightMargin: 20; y: 15; text: todo.rows.filter(x => !x.done).length + Ui.tr(" left"); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.dim }
            T { visible: !tk.open.length; x: 20; y: 46; text: Ui.tr("All done. Nice."); font.pixelSize: 13; color: Ui.dim }
            Column {
                x: 14
                y: 40
                width: parent.width - 28
                Repeater {
                    model: tk.open
                    Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 34
                        radius: 10; scale: tm2.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: tm2.containsMouse ? Qt.rgba(1, 1, 1, .06) : "transparent"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; radius: 9; color: "transparent"; border.width: 1.5; border.color: tm2.containsMouse ? Ui.green : Qt.rgba(1, 1, 1, .35); Behavior on border.color { ColorAnimation { duration: 140 } } }
                        T { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40 - (dl.visible ? dl.width + 8 : 0); text: modelData.t; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        T { id: dl; visible: !!modelData.dl; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: modelData.dl || ""; font.pixelSize: 10; font.weight: Font.Bold; color: Ui.dim }
                        MouseArea { id: tm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: todo.tog(modelData.id) }
                    }
                }
            }
        }
    }

    Component {
        id: ticker
        Glass {
            id: tq
            readonly property var rows: live.ticks.slice(0, 5)
            width: 270
            height: 52 + Math.max(1, rows.length) * 36
            T { x: 20; y: 16; text: Ui.tr("MARKETS"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: Ui.green }
            T { visible: !tq.rows.length; x: 20; y: 44; width: parent.width - 40; text: Ui.tr("Add stocks or crypto in the island's Live page"); font.pixelSize: 12; color: Ui.dim; wrapMode: Text.WordWrap }
            Column {
                x: 20
                y: 40
                width: parent.width - 40
                Repeater {
                    model: tq.rows
                    Item {
                        required property var modelData
                        width: parent.width
                        height: 36
                        Badge { anchors.verticalCenter: parent.verticalCenter; d: 26; u: modelData.ic || ""; bg: modelData.bg || ""; t: modelData.sy || modelData.n || ""; c: modelData.co || "#3a3a40" }
                        Column { x: 36; anchors.verticalCenter: parent.verticalCenter; T { text: modelData.n; width: 104; font.pixelSize: 14; font.weight: Font.Bold } T { visible: text !== modelData.n; text: String(modelData.s || "").replace(/^\^|-USD$|\.NS$|\.BO$/g, ""); font.pixelSize: 11; color: Ui.faint; width: 120; elide: Text.ElideRight } }
                        Column {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            T { anchors.right: parent.right; text: modelData.ps || ""; font.pixelSize: 13; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                            Rectangle {
                                anchors.right: parent.right
                                width: chg.implicitWidth + 12
                                height: 18
                                radius: 6
                                color: modelData.c >= 0 ? Qt.rgba(.19, .82, .35, .18) : Qt.rgba(1, .27, .23, .18)
                                T { id: chg; anchors.centerIn: parent; text: (modelData.c >= 0 ? "+" : "") + Number(modelData.c).toFixed(2) + "%"; font.pixelSize: 10; font.weight: Font.Black; color: modelData.c >= 0 ? Ui.green : Ui.red }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: countdown
        Item {
            id: cdw
            readonly property var nx: { var n = root.now.getTime() / 1000, b = null; var a = live.cds; for (var i = 0; i < a.length; i++) if (a[i].t > n && (!b || a[i].t < b.t)) b = a[i]; return b }
            readonly property real rem: nx ? Math.max(0, nx.t - root.now.getTime() / 1000) : 0
            width: 340
            height: 150
            layer.enabled: true
            layer.effect: Shade {}
            T { x: 4; y: 0; text: cdw.nx ? cdw.nx.n.toUpperCase() : Ui.tr("NO COUNTDOWN"); font.pixelSize: 13; font.weight: Font.Black; font.letterSpacing: 3; color: "#ffffff"; width: parent.width - 8; elide: Text.ElideRight }
            Row {
                x: 0
                y: 26
                spacing: 14
                Repeater {
                    model: [[Math.floor(cdw.rem / 86400), "DAYS"], [Math.floor(cdw.rem % 86400 / 3600), "HRS"], [Math.floor(cdw.rem % 3600 / 60), "MIN"], [Math.floor(cdw.rem % 60), "SEC"]]
                    Column {
                        required property var modelData
                        T { text: String(modelData[0]).padStart(2, "0"); font.pixelSize: 46; font.weight: Font.Light; color: "#ffffff"; font.features: { "tnum": 1 } }
                        T { text: Ui.tr(modelData[1]); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 2; color: Qt.rgba(1, 1, 1, .65) }
                    }
                }
            }
            T { visible: !cdw.nx; x: 4; y: 120; text: Ui.tr("Add one in the island's Timers › Countdowns"); font.pixelSize: 12; color: Qt.rgba(1, 1, 1, .7) }
        }
    }

    Component {
        id: progress
        Glass {
            id: pg
            readonly property var t: root.now
            readonly property real dayp: (t.getHours() * 3600 + t.getMinutes() * 60 + t.getSeconds()) / 86400
            readonly property real weekp: (((t.getDay() + 6) % 7) + dayp) / 7
            readonly property real monthp: (t.getDate() - 1 + dayp) / new Date(t.getFullYear(), t.getMonth() + 1, 0).getDate()
            readonly property real yearp: (t - new Date(t.getFullYear(), 0, 1)) / (new Date(t.getFullYear() + 1, 0, 1) - new Date(t.getFullYear(), 0, 1))
            width: 280
            height: 200
            T { x: 20; y: 16; text: Ui.tr("TIME GOES BY"); font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.8; color: Ui.orange }
            Column {
                x: 20
                y: 42
                width: parent.width - 40
                spacing: 12
                Repeater {
                    model: [["Today", pg.dayp, "#ff9f0a"], ["This week", pg.weekp, "#ff375f"], [Ui.fd(pg.t, "MMMM"), pg.monthp, "#bf5af2"], [String(pg.t.getFullYear()), pg.yearp, "#0a84ff"]]
                    Column {
                        required property var modelData
                        width: parent.width
                        spacing: 5
                        Item { width: parent.width; height: 14; T { text: Ui.tr(modelData[0]); font.pixelSize: 11; font.weight: Font.Bold } T { anchors.right: parent.right; text: (modelData[1] * 100).toFixed(1) + "%"; font.pixelSize: 11; font.weight: Font.Bold; color: Ui.dim; font.features: { "tnum": 1 } } }
                        Rectangle { width: parent.width; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, .08); Rectangle { width: Math.max(5, parent.width * modelData[1]); height: 5; radius: 2.5; color: modelData[2]; Behavior on width { NumberAnimation { duration: 600 } } } }
                    }
                }
            }
        }
    }

    Component {
        id: moon
        Item {
            id: mn
            readonly property real age: { var lp = 2551442.8, nm = Date.UTC(2000, 0, 6, 18, 14) / 1000; return (((root.now.getTime() / 1000 - nm) % lp) + lp) % lp / lp }
            readonly property string nm: ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"][Math.floor(age * 8 + .5) % 8]
            readonly property real lit: (1 - Math.cos(age * 2 * Math.PI)) / 2
            width: 200
            height: 220
            Item {
                id: orb
                anchors.horizontalCenter: parent.horizontalCenter
                width: 150
                height: 150
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#c9d6ff"; shadowOpacity: .45; shadowBlur: 1; blurMax: 40 }
                Rectangle { anchors.fill: parent; radius: 75; color: "#1d2130" }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        id: msp
                        readonly property real k: Math.cos(mn.age * 2 * Math.PI)
                        readonly property bool wax: mn.age < .5
                        fillColor: "#eef1ff"
                        strokeWidth: -1
                        startX: 75; startY: 0
                        PathArc { x: 75; y: 150; radiusX: 75; radiusY: 75; direction: msp.wax ? PathArc.Clockwise : PathArc.Counterclockwise }
                        PathCubic { readonly property real a: (msp.wax ? 75 : -75) * msp.k; x: 75; y: 0; control1X: 75 + a * 1.333; control1Y: 150; control2X: 75 + a * 1.333; control2Y: 0 }
                    }
                }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 166; text: Ui.tr(mn.nm).toUpperCase(); font.pixelSize: 12; font.weight: Font.Black; font.letterSpacing: 2.5; color: "#ffffff"; layer.enabled: true; layer.effect: Shade {} }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 188; text: Math.round(mn.lit * 100) + Ui.tr("% lit"); font.pixelSize: 12; color: Qt.rgba(1, 1, 1, .75); layer.enabled: true; layer.effect: Shade {} }
        }
    }

    Component {
        id: tile
        Rectangle {
            id: tl
            width: (root.pw[root.page] || 548)
            height: (root.ph[root.page] || 300) - 68 + 52
            radius: 30
            color: "#000000"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .08)
            Row {
                x: 20
                y: 14
                spacing: 8
                Ico { n: root.page; s: 13; w: 2; c: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                T { text: Ui.tr(root.pname[root.page] || root.page); font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 1.2; color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { x: 0; y: 0; width: parent.width; height: 36; cursorShape: Qt.SizeAllCursor; onPressed: desk.drag(root.d.id) }
            Loader {
                x: 18
                y: 36
                width: tl.width - 36
                height: tl.height - 52
                source: ({ home: "Home.qml", time: "Usage.qml", wx: "Wx.qml", game: "Game.qml", ctl: "Ctl.qml", apps: "Apps.qml", timer: "Timers.qml", conv: "Convert.qml", speed: "Speed.qml", clip: "Clip.qml", notes: "Notes.qml", stats: "Stats.qml", cal: "Cal.qml", feed: "Feed.qml", live: "Live.qml" })[root.page] || ""
            }
        }
    }
}
