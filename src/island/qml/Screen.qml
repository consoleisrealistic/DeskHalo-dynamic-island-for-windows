import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Item {
    id: root
    signal quit()
    focus: true
    property real k: 0
    property bool closing: false
    property string iso: ""
    property string view: "day"
    property var d: usage.stats(iso)
    property real grow: 0
    property int hh: -1
    property string pick: ""
    readonly property real fw: Math.min(width - 56, 1480)
    readonly property real fh: height - 84
    readonly property var lv: usage.live
    readonly property real maxh: { var m = 1; for (var i = 0; i < d.hours.length; i++) m = Math.max(m, d.hours[i].t + d.hours[i].i); return Math.max(m, 900) }
    readonly property real maxw: { var m = 1; for (var i = 0; i < d.week.length; i++) m = Math.max(m, d.week[i].t); return m }
    function dur(s) { var m = Math.round(s / 60); return m >= 60 ? Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m" : m + "m" }
    function short(s) { var m = Math.round(s / 60); return m >= 60 ? Math.floor(m / 60) + "h" + (m % 60 ? " " + (m % 60) + "m" : "") : m + "m" }
    function clock(s) { if (s < 0) return "–"; var h = Math.floor(s / 3600) % 24, m = Math.floor(s % 3600 / 60); return (h % 12 || 12) + ":" + String(m).padStart(2, "0") + (h < 12 ? " AM" : " PM") }
    function hour(h) { return cfg.h24 ? String(h).padStart(2, "0") + ":00" : h === 0 ? "12 AM" : h < 12 ? h + " AM" : h === 12 ? "12 PM" : (h - 12) + " PM" }
    function hello() { var h = new Date().getHours(); return h < 5 ? Ui.tr("Late night") : h < 12 ? Ui.tr("Good morning") : h < 17 ? Ui.tr("Good afternoon") : Ui.tr("Good evening") }
    function go(x) { if (!x) return; iso = x === Qt.formatDate(new Date(), "yyyy-MM-dd") ? "" : x; view = "day"; again() }
    function again() { grow = 0; rise.restart() }
    function shut() { if (closing) return; closing = true; shrink.start() }
    Component.onCompleted: { open.start(); forceActiveFocus(); again() }
    Keys.onEscapePressed: shut()
    Keys.onLeftPressed: go(d.prev)
    Keys.onRightPressed: go(d.next)
    Timer { interval: 30000; repeat: true; running: root.d.today && root.view === "day"; onTriggered: if (!sa.running && !fl.moving) root.d = usage.stats(root.iso) }
    onIsoChanged: d = usage.stats(iso)

    NumberAnimation { id: open; target: root; property: "k"; from: 0; to: 1; duration: 620; easing.type: Easing.OutBack; easing.overshoot: .7 }
    NumberAnimation { id: rise; target: root; property: "grow"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
    SequentialAnimation { id: shrink; NumberAnimation { target: root; property: "k"; to: 0; duration: 320; easing.type: Easing.InCubic } ScriptAction { script: root.quit() } }

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: .55 * Math.min(1, root.k) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: (m) => { if (m.y < shell.y || m.y > shell.y + shell.height || m.x < shell.x || m.x > shell.x + shell.width) root.shut() } }

    component Lab: T { color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold;  }
    component Card: Rectangle {
        radius: 20
        color: "#161618"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .055)
    }
    component Seg: Rectangle {
        id: sg
        property string t
        property bool on
        signal tap()
        width: st.implicitWidth + 30
        height: 32
        radius: 10
        color: on ? "#303035" : sm.containsMouse ? "#1e1e21" : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }
        T { id: st; anchors.centerIn: parent; text: Ui.tr(sg.t); font.pixelSize: 13; font.weight: Font.DemiBold; color: sg.on ? Ui.fg : Ui.dim }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sg.tap() }
    }
    component Round: Rectangle {
        id: rb
        property string n
        property bool dis
        signal tap()
        width: 34
        height: 34
        radius: 17
        opacity: dis ? .3 : 1
        color: rm.containsMouse && !dis ? "#26262a" : "#1e1e21"
        scale: rm.pressed && !dis ? .9 : rm.containsMouse && !dis ? 1.06 : 1
        Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
        Behavior on color { ColorAnimation { duration: 140 } }
        Ico { anchors.centerIn: parent; n: rb.n; s: 16; c: Ui.fg }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: rb.dis ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: if (!rb.dis) rb.tap() }
    }
    component Pic: Item {
        id: pc
        property string src
        property string name
        property color col
        property real s: 28
        width: s
        height: s
        Rectangle { anchors.fill: parent; radius: pc.s * .28; color: Qt.rgba(pc.col.r, pc.col.g, pc.col.b, .18); visible: !im.visible }
        T { anchors.centerIn: parent; visible: !im.visible; text: (pc.name || "?").charAt(0).toUpperCase(); color: pc.col; font.pixelSize: pc.s * .46; font.weight: Font.Bold }
        Image { asynchronous: true; id: im; anchors.fill: parent; source: pc.src; visible: pc.src !== "" && status === Image.Ready; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true; fillMode: Image.PreserveAspectFit }
    }
    component Tile: Card {
        id: tl
        property string lab
        property string big
        property string sub
        property string icon
        property string pic
        property color tint: Ui.fg
        height: 112
        Behavior on scale { SpringAnimation { spring: 5; damping: .4 } }
        scale: tm.containsMouse ? 1.025 : 1
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true }
        Rectangle { anchors.fill: parent; radius: parent.radius; opacity: tm.containsMouse ? .1 : .04; gradient: Gradient { GradientStop { position: 0; color: tl.tint } GradientStop { position: 1; color: "transparent" } } Behavior on opacity { NumberAnimation { duration: 180 } } }
        Column {
            x: 20
            y: 18
            width: parent.width - 40
            spacing: 6
            Row {
                spacing: 8
                Ico { visible: tl.icon !== ""; n: tl.icon; s: 14; c: tl.tint; anchors.verticalCenter: parent.verticalCenter }
                Lab { width: Math.min(implicitWidth, tl.width - 40 - (tl.icon !== "" ? 22 : 0)); text: Ui.tr(tl.lab); anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                spacing: 8
                Pic { visible: tl.pic !== ""; src: tl.pic; s: 26; anchors.verticalCenter: parent.verticalCenter }
                T { text: tl.big; font.pixelSize: 26; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            }
            T { width: parent.width; text: Ui.tr(tl.sub); color: Ui.dim; font.pixelSize: 12 }
        }
    }

    Item {
        id: shell
        readonly property real kk: Math.max(0, root.k)
        width: 210 + (root.fw - 210) * kk
        height: 36 + (root.fh - 36) * kk
        x: (root.width - width) / 2
        y: 8 + (56 - 8) * Math.min(1, kk)
        RectangularShadow { anchors.fill: parent; radius: 20; blur: 80; spread: 4; color: "#000000"; opacity: .75 * Math.min(1, root.k) }
        Rectangle { id: mk; anchors.fill: parent; radius: 20; visible: false; layer.enabled: true }
        Item {
            anchors.fill: parent
            layer.enabled: root.k < .995 || root.closing
            layer.smooth: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: mk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
            Rectangle { anchors.fill: parent; color: "#0d0d0f"; radius: 30 }
            Rectangle {
                width: parent.width * .7
                height: 420
                x: -width * .15
                y: -160
                radius: height / 2
                opacity: .22
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: .5; color: root.lv.col || "#5e7bff" }
                    GradientStop { position: 1; color: "transparent" }
                }
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64 }
                Behavior on opacity { NumberAnimation { duration: 600 } }
            }
            Item {
                width: root.fw
                height: root.fh
                x: (shell.width - width) / 2
                opacity: Math.max(0, Math.min(1, (root.k - .35) / .5))

                Item {
                    id: top
                    width: parent.width
                    height: 76
                    Row {
                        x: 28
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 14
                        Rectangle {
                            width: 42; height: 42; radius: 12
                            gradient: Gradient { GradientStop { position: 0; color: "#7d8bff" } GradientStop { position: 1; color: "#4a3cc9" } }
                            Ico { anchors.centerIn: parent; n: "hour"; s: 22; c: "#ffffff" }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            T { text: Ui.tr("Screen Time"); font.pixelSize: 19; font.weight: Font.Bold }
                            T { text: Ui.tr("Stays on this PC"); color: Ui.dim; font.pixelSize: 12 }
                        }
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: root.view === "day"
                        Round { n: "left"; dis: !root.d.prev; onTap: root.go(root.d.prev); anchors.verticalCenter: parent.verticalCenter }
                        T { width: 250; horizontalAlignment: Text.AlignHCenter; text: root.d.today ? Ui.tr("Today · ") + root.d.label.split(", ")[1] : root.d.label; font.pixelSize: 15; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        Round { n: "right"; dis: !root.d.next; onTap: root.go(root.d.next); anchors.verticalCenter: parent.verticalCenter }
                        Rectangle {
                            visible: !root.d.today
                            anchors.verticalCenter: parent.verticalCenter
                            width: 70; height: 30; radius: 15
                            color: tm2.containsMouse ? "#303035" : "#26262a"
                            Behavior on color { ColorAnimation { duration: 140 } }
                            T { anchors.centerIn: parent; text: Ui.tr("Today"); font.pixelSize: 12; font.weight: Font.DemiBold }
                            MouseArea { id: tm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.go(Qt.formatDate(new Date(), "yyyy-MM-dd")) }
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 14
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: sr.width + 8; height: 40; radius: 12; color: "#161618"
                            Row { id: sr; anchors.centerIn: parent; spacing: 2; Seg { t: "Day"; on: root.view === "day"; onTap: { root.view = "day"; root.again() } } Seg { t: "Week"; on: root.view === "week"; onTap: { root.view = "week"; root.again() } } }
                        }
                        Round { n: "x"; onTap: root.shut(); anchors.verticalCenter: parent.verticalCenter }
                    }
                }

                Flickable {
                    id: fl
                    y: top.height
                    width: parent.width
                    height: parent.height - top.height
                    contentHeight: (root.view === "day" ? dayc.height : weekc.height) + 40
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickDeceleration: 2600
                    maximumFlickVelocity: 5200
                    pixelAligned: true
                    property real goal: 0
                    NumberAnimation { id: sa; target: fl; property: "contentY"; duration: 520; easing.type: Easing.OutQuint }
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (e) => {
                            var lim = Math.max(0, fl.contentHeight - fl.height)
                            if (e.pixelDelta.y !== 0) { sa.stop(); fl.contentY = Math.max(0, Math.min(lim, fl.contentY - e.pixelDelta.y)); return }
                            fl.goal = Math.max(0, Math.min(lim, (sa.running ? fl.goal : fl.contentY) - e.angleDelta.y * 1.25))
                            sa.from = fl.contentY
                            sa.to = fl.goal
                            sa.restart()
                        }
                    }

                    Column {
                        id: dayc
                        visible: root.view === "day"
                        x: 28
                        width: parent.width - 56
                        spacing: 16

                        Card {
                            width: parent.width
                            height: Math.max(268, hero.height + 60)
                            Row {
                                x: 34
                                y: 30
                                spacing: 46
                                Column {
                                    id: hero
                                    width: dayc.width - 34 - 46 - 360
                                    spacing: 10
                                    T { text: root.d.today ? root.hello() + Ui.tr(" · Today") : root.d.label; color: Ui.dim; font.pixelSize: 14 }
                                    Row {
                                        spacing: 18
                                        T { id: tot; text: root.dur(root.d.tot * Math.min(1, root.grow * 1.4)); font.pixelSize: 78; font.weight: Font.DemiBold; font.letterSpacing: -2 }
                                        Rectangle {
                                            readonly property real df: root.d.tot - root.d.yesterday
                                            visible: root.d.yesterday > 0
                                            anchors.bottom: tot.bottom
                                            anchors.bottomMargin: 16
                                            width: dt.implicitWidth + 22; height: 28; radius: 14
                                            color: Qt.rgba(df <= 0 ? .19 : 1, df <= 0 ? .82 : .62, df <= 0 ? .35 : .04, .15)
                                            T { id: dt; anchors.centerIn: parent; text: (parent.df <= 0 ? "↓ " : "↑ ") + root.dur(Math.abs(parent.df)) + (parent.df <= 0 ? Ui.tr(" less") : Ui.tr(" more")) + Ui.tr(" than the day before"); color: parent.df <= 0 ? Ui.green : Ui.orange; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        }
                                    }
                                    Item {
                                        width: parent.width
                                        height: 14
                                        Rectangle { anchors.fill: parent; radius: 6; color: "#1e1e21" }
                                        Row {
                                            id: cb
                                            width: parent.width * root.grow
                                            height: parent.height
                                            spacing: 3
                                            Repeater {
                                                model: root.d.cats.filter(c => c.t > 0)
                                                Rectangle {
                                                    required property var modelData
                                                    width: Math.max(4, (cb.width - 40) * modelData.t / Math.max(1, root.d.tot))
                                                    height: cb.height
                                                    radius: 6
                                                    color: modelData.col
                                                }
                                            }
                                        }
                                    }
                                    Flow {
                                        width: parent.width
                                        spacing: 16
                                        Repeater {
                                            model: root.d.cats.filter(c => c.t > 0)
                                            Row {
                                                required property var modelData
                                                spacing: 6
                                                Rectangle { width: 8; height: 8; radius: 4; color: parent.modelData.col; anchors.verticalCenter: parent.verticalCenter }
                                                T { text: Ui.tr(parent.modelData.name); color: Ui.dim; font.pixelSize: 12 }
                                                T { text: root.short(parent.modelData.t); font.pixelSize: 12; font.weight: Font.DemiBold }
                                            }
                                        }
                                    }
                                    Item { width: 1; height: 2 }
                                    Rectangle {
                                        visible: root.d.today && root.lv.name !== undefined
                                        width: lr.width + 26; height: 36; radius: 18
                                        color: "#1e1e21"
                                        border.width: 1; border.color: Qt.rgba(1, 1, 1, .06)
                                        Row {
                                            id: lr
                                            anchors.centerIn: parent
                                            spacing: 9
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 9; height: 9; radius: 5
                                                color: root.lv.st === "a" ? Ui.green : root.lv.st === "p" ? Ui.orange : Ui.dim
                                                SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: .35; duration: 800 } NumberAnimation { to: 1; duration: 800 } }
                                            }
                                            T { text: root.lv.st === "i" ? Ui.tr("Away from") : root.lv.st === "p" ? Ui.tr("Watching") : Ui.tr("Using"); color: Ui.dim; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                            Pic { src: root.lv.icon || ""; name: root.lv.name || ""; col: root.lv.col || "#888"; s: 20; anchors.verticalCenter: parent.verticalCenter }
                                            T { text: Ui.tr(root.lv.name || ""); font.pixelSize: 13; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                                            T { text: "· " + root.dur(root.lv.secs || 0); color: Ui.dim; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                    }
                                }
                                Item {
                                    width: 360
                                    height: 210
                                    Item {
                                        id: ring
                                        width: 170; height: 170
                                        anchors.verticalCenter: parent.verticalCenter
                                        readonly property real all: Math.max(1, root.d.active + root.d.passive + root.d.idle)
                                        Shape {
                                            anchors.fill: parent
                                            preferredRendererType: Shape.CurveRenderer
                                            ShapePath { strokeColor: "#1e1e21"; strokeWidth: 16; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 85; centerY: 85; radiusX: 74; radiusY: 74; startAngle: 0; sweepAngle: 360 } }
                                            ShapePath { strokeColor: "#ffb340"; strokeWidth: 16; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 85; centerY: 85; radiusX: 74; radiusY: 74; startAngle: -90; sweepAngle: 359.9 * root.grow * root.d.active / ring.all } }
                                            ShapePath { strokeColor: "#ff6f91"; strokeWidth: 16; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 85; centerY: 85; radiusX: 74; radiusY: 74; startAngle: -90 + 360 * root.d.active / ring.all + 4; sweepAngle: Math.max(0, 359.9 * root.grow * root.d.passive / ring.all - 4) } }
                                        }
                                        Column {
                                            anchors.centerIn: parent
                                            T { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(100 * root.d.active / ring.all) + "%"; font.pixelSize: 32; font.weight: Font.DemiBold }
                                            Lab { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.cap(Ui.tr("ACTIVE")) }
                                        }
                                    }
                                    Column {
                                        x: 200
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 14
                                        Repeater {
                                            model: [["Active", "Typing, clicking, moving", root.d.active, "#ffb340"], ["Passive", "Watching or listening", root.d.passive, "#ff6f91"], ["Idle", "Screen on, away", root.d.idle, Ui.faint]]
                                            Column {
                                                required property var modelData
                                                spacing: 1
                                                Row {
                                                    spacing: 7
                                                    Rectangle { width: 8; height: 8; radius: 4; color: parent.parent.modelData[3]; anchors.verticalCenter: parent.verticalCenter }
                                                    T { text: Ui.tr(parent.parent.modelData[0]); font.pixelSize: 13; font.weight: Font.DemiBold }
                                                    T { text: root.dur(parent.parent.modelData[2]); color: Ui.fg; font.pixelSize: 13 }
                                                }
                                                T { x: 15; width: Math.min(implicitWidth, 156); text: Ui.tr(parent.modelData[1]); color: Ui.dim; font.pixelSize: 11 }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            id: tiles
                            width: parent.width
                            spacing: 14
                            readonly property real tw: (width - 4 * 14) / 5
                            Tile { width: tiles.tw; lab: "FIRST USE"; icon: "sun"; tint: "#ffcc33"; big: root.clock(root.d.first); sub: root.d.first >= 0 ? Ui.tr("When your day started") : Ui.tr("Nothing yet") }
                            Tile { width: tiles.tw; lab: "LAST ACTIVE"; icon: "moon"; tint: "#7d8bff"; big: root.clock(root.d.last); sub: root.d.today ? Ui.tr("Updates as you go") : Ui.tr("When you wrapped up") }
                            Tile { width: tiles.tw; lab: "LONGEST FOCUS"; icon: "bolt"; tint: "#30d158"; big: root.d.focus.t > 0 ? root.dur(root.d.focus.t) : "–"; pic: root.d.focus.icon; sub: root.d.focus.name ? root.d.focus.name + Ui.tr(" from ") + root.clock(root.d.focus.b) : Ui.tr("No long stretch yet") }
                            Tile { width: tiles.tw; lab: "APP SWITCHES"; icon: "swap"; tint: "#ff9f0a"; big: String(root.d.switches); sub: root.d.tot > 0 ? Ui.tr("About ") + Math.round(root.d.switches / Math.max(1, root.d.tot / 3600)) + Ui.tr(" an hour") : Ui.tr("No switching yet") }
                            Tile { width: tiles.tw; lab: "BUSIEST HOUR"; icon: "stats"; tint: "#ff6f91"; big: root.d.peak >= 0 ? root.hour(root.d.peak) : "–"; sub: root.d.peak >= 0 ? root.dur(root.d.hours[root.d.peak].t) + Ui.tr(" on screen") : Ui.tr("Waiting for data") }
                        }

                        Card {
                            id: day
                            width: parent.width
                            height: 404
                            Lab { x: 28; y: 24; text: Ui.cap(Ui.tr("YOUR 24 HOURS")) }
                            T { anchors.right: parent.right; anchors.rightMargin: 28; y: 21; text: root.hh >= 0 ? root.hour(root.hh) + " – " + root.hour((root.hh + 1) % 24) : Ui.tr("Hover any hour or moment"); color: Ui.dim; font.pixelSize: 12 }
                            Item {
                                id: bars
                                x: 28
                                y: 58
                                width: parent.width - 56
                                height: 200
                                readonly property real cw: width / 24
                                Repeater {
                                    model: 4
                                    Rectangle { required property int index; y: bars.height * index / 4; width: bars.width; height: 1; color: Qt.rgba(1, 1, 1, .04) }
                                }
                                Repeater {
                                    model: root.d.hours
                                    Item {
                                        id: col
                                        required property var modelData
                                        required property int index
                                        readonly property bool on: root.hh === index
                                        readonly property real now: new Date().getHours()
                                        x: index * bars.cw
                                        width: bars.cw
                                        height: bars.height
                                        Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 8; color: Qt.rgba(1, 1, 1, col.on ? .05 : 0); Behavior on color { ColorAnimation { duration: 120 } } }
                                        Rectangle {
                                            visible: col.modelData.t + col.modelData.i < 1
                                            anchors.bottom: parent.bottom
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: bars.cw * .62; height: 4; radius: 2
                                            color: root.d.today && col.index > col.now ? "#161618" : "#26262a"
                                        }
                                        Column {
                                            id: stack
                                            anchors.bottom: parent.bottom
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: bars.cw * .62
                                            spacing: 2
                                            scale: col.on ? 1.04 : 1
                                            transformOrigin: Item.Bottom
                                            Behavior on scale { SpringAnimation { spring: 5; damping: .35 } }
                                            Rectangle {
                                                visible: col.modelData.i > 30
                                                width: parent.width
                                                height: Math.max(3, (bars.height - 10) * root.grow * col.modelData.i / root.maxh)
                                                radius: 4
                                                color: "#26262a"
                                            }
                                            Repeater {
                                                model: col.modelData.cats.map((v, i) => ({ v: v, c: root.d.cats[i].col })).filter(x => x.v > 20).reverse()
                                                Rectangle {
                                                    required property var modelData
                                                    required property int index
                                                    width: stack.width
                                                    height: Math.max(3, (bars.height - 10) * root.grow * modelData.v / root.maxh)
                                                    radius: 4
                                                    color: modelData.c
                                                    Behavior on height { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                                                }
                                            }
                                        }
                                        MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.hh = col.index; onExited: if (root.hh === col.index) root.hh = -1 }
                                    }
                                }
                                Rectangle {
                                    id: tip
                                    readonly property var h: root.hh >= 0 ? root.d.hours[root.hh] : null
                                    visible: opacity > 0
                                    opacity: h && h.t + h.i > 0 ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 140 } }
                                    width: 250
                                    height: tc.height + 26
                                    radius: 16
                                    color: "#1e1e21"
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, .09)
                                    x: Math.max(0, Math.min(bars.width - width, (root.hh + .5) * bars.cw - width / 2))
                                    y: -height + 40
                                    z: 5
                                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Column {
                                        id: tc
                                        x: 16; y: 13
                                        width: parent.width - 32
                                        spacing: 7
                                        Row {
                                            spacing: 8
                                            T { text: tip.h ? root.hour(root.hh) + " – " + root.hour((root.hh + 1) % 24) : ""; font.pixelSize: 13; font.weight: Font.Bold }
                                            T { text: tip.h ? root.dur(tip.h.t) : ""; color: Ui.dim; font.pixelSize: 13 }
                                        }
                                        Repeater {
                                            model: tip.h ? tip.h.top : []
                                            Row {
                                                required property var modelData
                                                spacing: 8
                                                width: tc.width
                                                Pic { src: parent.modelData.icon; name: parent.modelData.name; col: parent.modelData.col; s: 18; anchors.verticalCenter: parent.verticalCenter }
                                                T { width: tc.width - 26 - 56; text: Ui.tr(parent.modelData.name); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                                                T { width: 48; horizontalAlignment: Text.AlignRight; text: root.short(parent.modelData.t); color: Ui.dim; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                                            }
                                        }
                                        T { visible: tip.h && tip.h.i > 30; text: tip.h ? Ui.tr("Away ") + root.dur(tip.h.i) : ""; color: Ui.dim; font.pixelSize: 11 }
                                    }
                                }
                            }
                            Item {
                                id: rib
                                x: 28
                                y: bars.y + bars.height + 22
                                width: parent.width - 56
                                height: 44
                                property real hx: -1
                                readonly property var at: { if (hx < 0) return null; var s = hx / width * 86400, r = root.d.rib; for (var i = 0; i < r.length; i++) if (r[i].b <= s && r[i].e >= s) return r[i]; return null }
                                Rectangle { anchors.fill: parent; radius: 12; color: "#161618" }
                                Item {
                                    anchors.fill: parent
                                    layer.enabled: true
                                    layer.effect: MultiEffect { maskEnabled: true; maskSource: rm2; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                                    Repeater {
                                        model: root.d.rib
                                        Rectangle {
                                            required property var modelData
                                            x: modelData.b / 86400 * rib.width
                                            width: Math.max(1, (modelData.e - modelData.b) / 86400 * rib.width * Math.min(1, root.grow * 1.2))
                                            height: rib.height
                                            color: modelData.col
                                            opacity: modelData.st === "p" ? .55 : 1
                                        }
                                    }
                                    Rectangle { visible: rib.hx >= 0; x: rib.hx; width: 2; height: rib.height; color: "#ffffff" }
                                }
                                Rectangle { id: rm2; anchors.fill: parent; radius: 12; visible: false; layer.enabled: true }
                                Rectangle {
                                    visible: root.d.today
                                    readonly property real s: { var n = new Date(); return n.getHours() * 3600 + n.getMinutes() * 60 + usage.rev * 0 }
                                    x: s / 86400 * rib.width - 1
                                    y: -6
                                    width: 2; height: rib.height + 12; radius: 1
                                    color: "#ffffff"
                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: -6; width: 8; height: 8; radius: 4; color: "#ffffff" }
                                    SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: .4; duration: 900 } NumberAnimation { to: 1; duration: 900 } }
                                }
                                MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: (m) => { rib.hx = m.x; root.hh = Math.floor(m.x / width * 24) } onExited: { rib.hx = -1; root.hh = -1 } }
                                Rectangle {
                                    visible: rib.hx >= 0
                                    x: Math.max(0, Math.min(rib.width - width, rib.hx - width / 2))
                                    y: rib.height + 10
                                    width: rt.width + 22; height: 30; radius: 10; z: 6
                                    color: "#26262a"
                                    Row {
                                        id: rt
                                        anchors.centerIn: parent
                                        spacing: 7
                                        T { text: root.clock(rib.hx / rib.width * 86400); font.pixelSize: 12; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                                        Rectangle { visible: !!rib.at; width: 6; height: 6; radius: 3; color: rib.at ? rib.at.col : "transparent"; anchors.verticalCenter: parent.verticalCenter }
                                        T { text: rib.at ? (rib.at.st === "i" ? Ui.tr("Away") : rib.at.name) : Ui.tr("Not on screen"); color: Ui.dim; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                }
                            }
                            Item {
                                x: 28
                                y: rib.y + rib.height + 10
                                width: parent.width - 56
                                height: 20
                                opacity: rib.hx >= 0 ? 0 : 1
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                Repeater {
                                    model: [0, 3, 6, 9, 12, 15, 18, 21, 24]
                                    T {
                                        required property int modelData
                                        x: modelData / 24 * parent.width - (modelData === 24 ? width : modelData === 0 ? 0 : width / 2)
                                        text: modelData === 24 ? "11:59 PM" : root.hour(modelData)
                                        color: Ui.dim
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 16
                            Card {
                                id: appc
                                width: (parent.width - 16) * .52
                                height: 560
                                Lab { x: 26; y: 24; text: Ui.tr("APPS · ") + root.d.apps.length }
                                T { anchors.right: parent.right; anchors.rightMargin: 26; y: 21; visible: root.pick !== ""; text: Ui.tr("Show all"); color: Ui.blue; font.pixelSize: 12; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pick = "" } }
                                ListView {
                                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                                    remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                                    displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                                    id: alv
                                    x: 14
                                    y: 54
                                    width: parent.width - 28
                                    height: parent.height - 66
                                    clip: true
                                    model: root.d.apps
                                    spacing: 2
                                    boundsBehavior: Flickable.StopAtBounds
                                    property real goal: 0
                                    NumberAnimation { id: aan; target: alv; property: "contentY"; duration: 480; easing.type: Easing.OutQuint }
                                    WheelHandler {
                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                        onWheel: (e) => {
                                            var lo = alv.originY, hi = alv.originY + Math.max(0, alv.contentHeight - alv.height)
                                            if (e.pixelDelta.y !== 0) { aan.stop(); alv.contentY = Math.max(lo, Math.min(hi, alv.contentY - e.pixelDelta.y)); return }
                                            alv.goal = Math.max(lo, Math.min(hi, (aan.running ? alv.goal : alv.contentY) - e.angleDelta.y * 1.2))
                                            aan.from = alv.contentY
                                            aan.to = alv.goal
                                            aan.restart()
                                        }
                                    }
                                    delegate: Rectangle {
                                        id: ar
                                        required property var modelData
                                        required property int index
                                        width: ListView.view.width
                                        height: 62
                                        radius: 12
                                        color: root.pick === modelData.k ? "#26262a" : am.containsMouse ? "#1e1e21" : "transparent"
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                        Pic { x: 12; anchors.verticalCenter: parent.verticalCenter; src: ar.modelData.icon; name: ar.modelData.name; col: ar.modelData.col; s: 34 }
                                        Column {
                                            x: 58
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 58 - 96
                                            spacing: 6
                                            Row {
                                                spacing: 8
                                                T { text: ar.modelData.name; font.pixelSize: 14; font.weight: Font.DemiBold }
                                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: cn.implicitWidth + 12; height: 18; radius: 9; color: Qt.rgba(Qt.color(ar.modelData.col).r, Qt.color(ar.modelData.col).g, Qt.color(ar.modelData.col).b, .16); T { id: cn; anchors.centerIn: parent; text: Ui.tr(ar.modelData.catname); color: ar.modelData.col; font.pixelSize: 11; font.weight: Font.Bold } }
                                            }
                                            Item {
                                                width: parent.width
                                                height: 6
                                                Rectangle { anchors.fill: parent; radius: 2; color: "#1e1e21" }
                                                Rectangle { width: parent.width * root.grow * ar.modelData.t / Math.max(1, root.d.apps[0].t); height: parent.height; radius: 2; color: ar.modelData.col; Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } } }
                                            }
                                            T { text: ar.modelData.n + (ar.modelData.n === 1 ? Ui.tr(" session") : Ui.tr(" sessions")) + " · " + root.clock(ar.modelData.first) + " – " + root.clock(ar.modelData.last); color: Ui.dim; font.pixelSize: 11 }
                                        }
                                        Column {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 14
                                            anchors.verticalCenter: parent.verticalCenter
                                            T { anchors.right: parent.right; text: root.dur(ar.modelData.t); font.pixelSize: 15; font.weight: Font.Bold }
                                            T { anchors.right: parent.right; text: Math.round(100 * ar.modelData.t / Math.max(1, root.d.tot)) + "%"; color: Ui.dim; font.pixelSize: 11 }
                                        }
                                        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pick = root.pick === ar.modelData.k ? "" : ar.modelData.k }
                                    }
                                    T { anchors.centerIn: parent; visible: root.d.apps.length === 0; text: Ui.tr("Nothing tracked for this day"); color: Ui.dim; font.pixelSize: 13 }
                                }
                            }
                            Card {
                                width: (parent.width - 16) * .48
                                height: 560
                                Lab { x: 26; y: 24; text: root.pick ? Ui.tr("TIMELINE · ") + (root.d.apps.filter(a => a.k === root.pick)[0] || {name: ""}).name.toUpperCase() : Ui.cap(Ui.tr("TIMELINE")) }
                                ListView {
                                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                                    remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                                    displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                                    id: tlv
                                    x: 18
                                    y: 54
                                    width: parent.width - 36
                                    height: parent.height - 66
                                    clip: true
                                    model: root.d.tl.filter(x => !root.pick || x.k === root.pick)
                                    boundsBehavior: Flickable.StopAtBounds
                                    property real goal: 0
                                    NumberAnimation { id: tan; target: tlv; property: "contentY"; duration: 480; easing.type: Easing.OutQuint }
                                    WheelHandler {
                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                        onWheel: (e) => {
                                            var lo = tlv.originY, hi = tlv.originY + Math.max(0, tlv.contentHeight - tlv.height)
                                            if (e.pixelDelta.y !== 0) { tan.stop(); tlv.contentY = Math.max(lo, Math.min(hi, tlv.contentY - e.pixelDelta.y)); return }
                                            tlv.goal = Math.max(lo, Math.min(hi, (tan.running ? tlv.goal : tlv.contentY) - e.angleDelta.y * 1.2))
                                            tan.from = tlv.contentY
                                            tan.to = tlv.goal
                                            tan.restart()
                                        }
                                    }
                                    delegate: Item {
                                        id: tr
                                        required property var modelData
                                        required property int index
                                        readonly property bool head: index === 0 || Math.floor(tlv.model[index - 1].b / 3600) !== Math.floor(modelData.b / 3600)
                                        width: tlv.width
                                        height: (head ? 30 : 0) + 58
                                        T { visible: tr.head; x: 6; y: 8; text: root.hour(Math.floor(tr.modelData.b / 3600)); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold }
                                        Item {
                                            y: tr.head ? 30 : 0
                                            width: parent.width
                                            height: 58
                                            T { x: 6; y: 10; width: 66; text: root.clock(tr.modelData.b).replace(" ", " "); font.pixelSize: 12; font.weight: Font.DemiBold }
                                            T { x: 6; y: 28; width: 66; text: root.clock(tr.modelData.e).replace(" ", " "); color: Ui.dim; font.pixelSize: 11 }
                                            Rectangle { x: 82; y: 0; width: 2; height: 58; color: "#26262a" }
                                            Rectangle { x: 77; y: 14; width: 12; height: 12; radius: 6; color: tr.modelData.col; border.width: 3; border.color: "#161618" }
                                            Rectangle {
                                                x: 102
                                                y: 4
                                                width: parent.width - 102
                                                height: 50
                                                radius: 12
                                                color: tm3.containsMouse ? "#1e1e21" : "#161618"
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                                Rectangle { width: 4; height: parent.height - 18; y: 9; x: 0; radius: 2; color: tr.modelData.col }
                                                Pic { x: 14; anchors.verticalCenter: parent.verticalCenter; src: tr.modelData.icon; name: tr.modelData.name; col: tr.modelData.col; s: 26 }
                                                Column {
                                                    x: 50
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: parent.width - 50 - 80
                                                    T { width: parent.width; text: tr.modelData.name; font.pixelSize: 13; font.weight: Font.DemiBold }
                                                    T { width: parent.width; text: tr.modelData.cat + (tr.modelData.pas ? " · watching" : ""); color: Ui.dim; font.pixelSize: 11 }
                                                }
                                                T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: root.dur(tr.modelData.d); font.pixelSize: 13; font.weight: Font.Bold }
                                                MouseArea { id: tm3; anchors.fill: parent; hoverEnabled: true; onEntered: root.hh = Math.floor(tr.modelData.b / 3600); onExited: root.hh = -1 }
                                            }
                                        }
                                    }
                                    T { anchors.centerIn: parent; visible: tlv.count === 0; text: Ui.tr("Sessions longer than a minute show up here"); color: Ui.dim; font.pixelSize: 13 }
                                }
                            }
                        }
                    }

                    Column {
                        id: weekc
                        visible: root.view === "week"
                        x: 28
                        width: parent.width - 56
                        spacing: 16
                        Card {
                            width: parent.width
                            height: 470
                            readonly property real sum: root.d.week.reduce((a, w) => a + w.t, 0)
                            Column {
                                x: 34; y: 30
                                spacing: 4
                                Lab { text: Ui.cap(Ui.tr("LAST 7 DAYS")) }
                                T { text: root.dur(parent.parent.sum); font.pixelSize: 54; font.weight: Font.DemiBold; font.letterSpacing: -1.5 }
                                T { text: Ui.tr("About ") + root.dur(parent.parent.sum / 7) + " a day"; color: Ui.dim; font.pixelSize: 14 }
                            }
                            Item {
                                id: wk
                                x: 34
                                y: 160
                                width: parent.width - 68
                                height: 250
                                readonly property real bw: width / 7
                                Rectangle {
                                    readonly property real avg: parent.parent.sum / 7
                                    y: wk.height - 30 - (wk.height - 60) * avg / root.maxw
                                    width: wk.width; height: 1
                                    color: Qt.rgba(1, 1, 1, .18)
                                    T { x: -2; y: -18; text: Ui.tr("Daily average ") + root.short(parent.avg); color: Ui.dim; font.pixelSize: 11 }
                                }
                                Repeater {
                                    model: root.d.week
                                    Item {
                                        id: wd
                                        required property var modelData
                                        required property int index
                                        x: index * wk.bw
                                        width: wk.bw
                                        height: wk.height
                                        Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 12; color: wm.containsMouse ? Qt.rgba(1, 1, 1, .04) : "transparent" }
                                        Column {
                                            id: wc
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 30
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: wk.bw * .42
                                            spacing: 2
                                            scale: wm.containsMouse ? 1.05 : 1
                                            transformOrigin: Item.Bottom
                                            Behavior on scale { SpringAnimation { spring: 5; damping: .35 } }
                                            Repeater {
                                                model: wd.modelData.cats.map((v, i) => ({ v: v, c: root.d.cats[i].col })).filter(x => x.v > 60).reverse()
                                                Rectangle { required property var modelData; width: parent.width; height: Math.max(3, (wk.height - 60) * root.grow * modelData.v / root.maxw); radius: 6; color: modelData.c }
                                            }
                                        }
                                        T { anchors.horizontalCenter: parent.horizontalCenter; y: wk.height - 22; text: wd.modelData.day + " " + wd.modelData.date; color: wd.modelData.me ? Ui.fg : Ui.dim; font.pixelSize: 12; font.weight: wd.modelData.me ? Font.Bold : Font.Normal }
                                        T { anchors.horizontalCenter: parent.horizontalCenter; y: wc.y - 22; text: wd.modelData.t > 0 ? root.short(wd.modelData.t) : ""; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.go(wd.modelData.iso) }
                                    }
                                }
                            }
                        }
                        Card {
                            width: parent.width
                            height: 120
                            Lab { x: 28; y: 22; text: Ui.cap(Ui.tr("WHERE THE WEEK WENT")) }
                            Row {
                                x: 28; y: 54
                                spacing: 26
                                Repeater {
                                    model: root.d.cats.map((c, i) => ({ name: c.name, col: c.col, t: root.d.week.reduce((a, w) => a + w.cats[i], 0) })).filter(x => x.t > 60).sort((a, b) => b.t - a.t)
                                    Column {
                                        required property var modelData
                                        spacing: 4
                                        Row { spacing: 6; Rectangle { width: 8; height: 8; radius: 4; color: parent.parent.modelData.col; anchors.verticalCenter: parent.verticalCenter } T { text: parent.parent.modelData.name; color: Ui.dim; font.pixelSize: 12 } }
                                        T { text: root.dur(parent.modelData.t); font.pixelSize: 20; font.weight: Font.Bold }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
