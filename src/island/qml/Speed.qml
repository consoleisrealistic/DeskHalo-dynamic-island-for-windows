import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property bool run: spd.state === "find" || spd.state === "ping" || spd.state === "down" || spd.state === "up"
    readonly property color cp: "#ffd60a"
    readonly property color cd: "#40c8e0"
    readonly property color cu: "#bf5af2"
    readonly property color c: spd.state === "find" ? Ui.dim : spd.state === "ping" ? cp : spd.state === "up" ? cu : spd.state === "fail" ? Ui.red : cd
    readonly property real aim: run ? spd.live : spd.state === "done" ? spd.down : 0
    readonly property real frac: spd.state === "ping" ? Math.min(1, aim / 200) : Math.min(1, Math.log(1 + Math.max(0, aim)) / Math.log(1001))
    property real pos: frac
    property real num: aim
    property real t: 0
    Behavior on pos { SpringAnimation { spring: 3.2; damping: .34; epsilon: .0005 } }
    Behavior on num { NumberAnimation { duration: 160 } }
    FrameAnimation { running: r.visible && r.run; onTriggered: r.t += frameTime }
    Component.onCompleted: spd.fresh()
    function fmt(v) { return v < 0 ? "--" : v >= 100 ? v.toFixed(0) : v >= 10 ? v.toFixed(1) : v.toFixed(2) }

    Item {
        id: dial
        width: 236
        height: parent.height
        readonly property real cx: 118
        readonly property real cy: 124
        readonly property real rad: 98
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.rgba(1, 1, 1, .09)
                strokeWidth: 12
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: dial.cx; centerY: dial.cy; radiusX: dial.rad; radiusY: dial.rad; startAngle: 135; sweepAngle: 270 }
            }
        }
        Item {
            anchors.fill: parent
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: r.pos > .004 ? r.c : "transparent"
                    strokeWidth: 12
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: dial.cx; centerY: dial.cy; radiusX: dial.rad; radiusY: dial.rad; startAngle: 135; sweepAngle: 270 * Math.max(.004, Math.min(1, r.pos)) }
                }
            }
            layer.enabled: r.run || spd.state === "done"
            layer.effect: MultiEffect { shadowEnabled: true; shadowColor: r.c; shadowBlur: 1; blurMax: 40; shadowOpacity: .8; shadowHorizontalOffset: 0; shadowVerticalOffset: 0; autoPaddingEnabled: true }
        }
        Repeater {
            model: spd.state === "ping" ? [0, 50, 100, 150, 200] : [0, 5, 20, 50, 100, 250, 500, 1000]
            T {
                required property var modelData
                readonly property real f: spd.state === "ping" ? modelData / 200 : Math.log(1 + modelData) / Math.log(1001)
                readonly property real an: (135 + 270 * f) * Math.PI / 180
                x: dial.cx + Math.cos(an) * (dial.rad - 22) - width / 2
                y: dial.cy + Math.sin(an) * (dial.rad - 22) - height / 2
                text: modelData
                color: r.pos >= f - .01 && (r.run || spd.state === "done") ? Ui.fg : Ui.faint
                font.pixelSize: 11
                font.weight: Font.DemiBold
                elide: Text.ElideNone
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
        Rectangle {
            readonly property real an: (135 + 270 * Math.max(0, Math.min(1, r.pos))) * Math.PI / 180
            x: dial.cx + Math.cos(an) * dial.rad - width / 2
            y: dial.cy + Math.sin(an) * dial.rad - height / 2
            width: 18
            height: 18
            radius: 9
            color: "#ffffff"
            visible: r.run
            scale: 1 + .12 * Math.sin(r.t * 9)
            RectangularShadow { anchors.fill: parent; radius: 8; blur: 22; color: r.c; z: -1 }
        }
        Column {
            x: dial.cx - width / 2
            y: dial.cy - 30
            visible: (r.run && spd.state !== "find") || spd.state === "done"
            spacing: -3
            T { anchors.horizontalCenter: parent.horizontalCenter; text: r.fmt(r.num); font.family: Ui.font; font.pixelSize: 42; font.weight: Font.Bold; elide: Text.ElideNone }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: spd.state === "ping" ? "ms" : Ui.tr("Mbps"); color: Ui.dim; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        Row {
            x: dial.cx - width / 2
            y: dial.cy - 54
            spacing: 5
            visible: (r.run && spd.state !== "find") || spd.state === "done"
            Ico { anchors.verticalCenter: parent.verticalCenter; n: spd.state === "up" ? "up" : spd.state === "ping" ? "wifi" : "down"; s: 12; w: 2.4; c: r.c }
            T { text: spd.state === "ping" ? Ui.tr("Latency") : spd.state === "up" ? Ui.tr("Upload") : Ui.tr("Download"); color: r.c; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        Column {
            x: dial.cx - width / 2
            y: dial.cy - 22
            visible: spd.state === "find"
            spacing: 6
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Repeater {
                    model: 3
                    Rectangle { required property int index; width: 8; height: 8; radius: 4; color: Ui.fg; opacity: .25 + .75 * Math.max(0, Math.sin(r.t * 5 - index * .9)) }
                }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Finding the nearest server"); color: Ui.dim; font.pixelSize: 11 }
        }
        Item {
            id: go
            x: dial.cx - 46
            y: dial.cy - 46
            width: 92
            height: 92
            visible: !r.run && spd.state !== "done"
            scale: gm.pressed ? .93 : gm.containsMouse ? 1.05 : 1
            Behavior on scale { SpringAnimation { spring: 5; damping: .3 } }
            RectangularShadow { anchors.fill: parent; radius: 20; blur: 40; color: r.c; opacity: gm.containsMouse ? .7 : .4 }
            Rectangle { anchors.fill: parent; radius: 20; color: "#07222a"; border.width: 2; border.color: r.c }
            T { anchors.centerIn: parent; text: spd.state === "fail" ? Ui.cap(Ui.tr("RETRY")) : "GO"; color: r.c; font.pixelSize: spd.state === "fail" ? 17 : 26; font.weight: Font.Bold;  }
            MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: spd.go() }
        }
        Rectangle {
            x: dial.cx - 60
            y: dial.cy + 78
            width: 120
            height: 3
            radius: 1.5
            color: Qt.rgba(1, 1, 1, .1)
            visible: r.run
            Rectangle { width: parent.width * spd.prog; height: 3; radius: 1.5; color: r.c }
        }
    }

    Column {
        id: mid
        x: 252
        width: Math.min(250, parent.width - 252 - 200)
        spacing: 7
        component Card: Rectangle {
            id: cd
            property string k
            property string i
            property string v
            property string u
            property string sub
            property color tone
            property bool on: false
            width: parent.width
            height: 46
            radius: 16
            color: on ? Qt.rgba(tone.r * .16, tone.g * .16, tone.b * .16, 1) : Ui.card
            border.width: on ? 1 : 0
            border.color: Qt.rgba(tone.r, tone.g, tone.b, .5 + .3 * Math.sin(r.t * 6))
            Behavior on color { ColorAnimation { duration: 250 } }
            Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 14; color: Qt.rgba(cd.tone.r * .25, cd.tone.g * .25, cd.tone.b * .25, 1); Ico { anchors.centerIn: parent; n: cd.i; s: 14; w: 2.2; c: cd.tone } }
            T { x: 48; y: 7; text: Ui.cap(Ui.tr(cd.k)); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold;  }
            T { x: 48; y: 22; text: Ui.tr(cd.sub); color: Ui.faint; font.pixelSize: 11; visible: cd.sub !== "" }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                T { anchors.baseline: un.baseline; text: cd.v; font.family: Ui.font; font.pixelSize: 21; font.weight: Font.Bold; color: cd.v === "--" ? Ui.faint : Ui.fg; elide: Text.ElideNone }
                T { id: un; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 3; text: cd.u; color: Ui.dim; font.pixelSize: 11 }
            }
        }
        Card { k: "PING"; i: "wifi"; tone: r.cp; on: spd.state === "ping"; v: spd.state === "ping" ? r.fmt(spd.live) : spd.ping < 0 ? "--" : Math.round(spd.ping); u: "ms"; sub: spd.jit >= 0 && spd.state !== "ping" ? "jitter " + spd.jit.toFixed(1) + (spd.load >= 0 ? "  ·  loaded " + Math.round(spd.load) : "") + (spd.loss > 0 ? "  ·  loss " + Math.round(spd.loss) + "%" : "") : "" }
        Card { k: "DOWNLOAD"; i: "down"; tone: r.cd; on: spd.state === "down"; v: spd.state === "down" ? r.fmt(spd.live) : r.fmt(spd.down); u: "Mbps"; sub: spd.down >= 0 && spd.state !== "down" ? (spd.down / 8).toFixed(1) + " MB/s" : "" }
        Card { k: "UPLOAD"; i: "up"; tone: r.cu; on: spd.state === "up"; v: spd.state === "up" ? r.fmt(spd.live) : r.fmt(spd.up); u: "Mbps"; sub: spd.up >= 0 && spd.state !== "up" ? (spd.up / 8).toFixed(1) + " MB/s" : spd.warn !== "" && spd.state === "done" ? Ui.tr("not measured") : "" }
        Item {
            width: parent.width
            height: 34
            Row {
                id: tr
                anchors.bottom: parent.bottom
                spacing: 2
                readonly property real peak: Math.max(1, Math.max.apply(null, spd.trail.length ? spd.trail : [1]))
                Repeater {
                    model: 52
                    Rectangle {
                        required property int index
                        readonly property int k: spd.trail.length - 52 + index
                        readonly property real v: k >= 0 ? spd.trail[k] / tr.peak : 0
                        anchors.bottom: parent.bottom
                        width: (tr.parent.width - 51 * 2) / 52
                        height: Math.max(2, 32 * v)
                        radius: width / 2
                        color: k >= 0 ? r.c : Qt.rgba(1, 1, 1, .07)
                        opacity: k >= 0 ? .35 + .65 * (index / 51) : 1
                    }
                }
            }
        }
        Item {
            width: parent.width
            height: 30
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 96
                T { width: parent.width; text: spd.state === "fail" ? Ui.tr("Test failed") : spd.state === "find" ? Ui.tr("Checking servers") : r.run ? spd.where || Ui.tr("Testing") : spd.where !== "" ? spd.where : Ui.tr("Picks the nearest public test server"); color: spd.state === "fail" ? Ui.red : Ui.fg; font.pixelSize: 11; font.weight: Font.DemiBold }
                T { width: parent.width; color: spd.state === "fail" ? Ui.dim : spd.warn !== "" && !r.run ? Ui.orange : Ui.dim; text: spd.state === "fail" ? spd.err : spd.warn !== "" && !r.run ? spd.warn : r.run ? Ui.tr("Counts toward your data plan") : spd.when !== "" ? Ui.tr("Last run ") + spd.when : Ui.tr("Nothing is sent until you start"); font.pixelSize: 11 }
            }
            Chip { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; t: r.run ? Ui.tr("Stop") : spd.state === "done" || spd.ping >= 0 ? Ui.tr("Run again") : Ui.tr("Start"); c: r.run ? Ui.red : r.cd; bg: r.run ? "#2e0f0d" : "#0a2530"; onTap: r.run ? spd.stop() : spd.go() }
        }
    }

    Column {
        id: side
        x: mid.x + mid.width + 14
        width: parent.width - x
        spacing: 8
        readonly property bool has: spd.down >= 0 && !r.run
        T { text: Ui.cap(Ui.tr("GOOD FOR")); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint }
        Repeater {
            model: [
                ["4K streaming", "play", spd.down >= 25, spd.down >= 15],
                ["Video calls", "cam", spd.down >= 5 && spd.up >= 3 && spd.ping < 150, spd.down >= 2 && spd.up >= 1],
                ["Online gaming", "game", spd.ping >= 0 && spd.ping < 50 && (spd.jit < 0 || spd.jit < 15), spd.ping >= 0 && spd.ping < 90],
                ["Big downloads", "down", spd.down >= 100, spd.down >= 40]
            ]
            Rectangle {
                required property var modelData
                readonly property int lv: !side.has ? -1 : modelData[2] ? 2 : modelData[3] ? 1 : 0
                width: side.width
                height: 30
                radius: 10
                color: Ui.card
                Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: parent.modelData[1]; s: 12; w: 2; c: Ui.dim }
                T { x: 30; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(parent.modelData[0]); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.lv < 0 ? Ui.faint : Ui.fg }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: vl.implicitWidth + 12
                    height: 18
                    radius: 9
                    color: parent.lv === 2 ? "#0f2a18" : parent.lv === 1 ? "#2b2108" : parent.lv === 0 ? "#2e0f0d" : "#161618"
                    T { id: vl; anchors.centerIn: parent; text: parent.parent.lv === 2 ? Ui.tr("Great") : parent.parent.lv === 1 ? "OK" : parent.parent.lv === 0 ? Ui.tr("Weak") : "—"; font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.parent.lv === 2 ? Ui.green : parent.parent.lv === 1 ? Ui.orange : parent.parent.lv === 0 ? Ui.red : Ui.faint }
                }
            }
        }
        Item {
            width: side.width
            height: 18
            T { anchors.bottom: parent.bottom; text: Ui.cap(Ui.tr("HISTORY")); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint }
            T {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                visible: spd.hist.length > 1
                text: "avg " + (spd.hist.reduce((a, h) => a + h.down, 0) / spd.hist.length).toFixed(0) + Ui.tr(" Mbps")
                font.pixelSize: 11
                color: Ui.dim
            }
        }
        Rectangle {
            width: side.width
            height: 64
            radius: 12
            color: Ui.card
            Row {
                id: hb
                x: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                spacing: 4
                readonly property var hs: spd.hist.slice(-10)
                readonly property real peak: Math.max(1, Math.max.apply(null, hs.length ? hs.map(h => h.down) : [1]))
                Repeater {
                    model: hb.hs
                    Rectangle {
                        required property var modelData
                        required property int index
                        anchors.bottom: parent.bottom
                        width: (side.width - 20 - 9 * 4) / 10
                        height: Math.max(3, 34 * modelData.down / hb.peak)
                        radius: 2
                        color: index === hb.hs.length - 1 ? r.cd : Qt.rgba(r.cd.r, r.cd.g, r.cd.b, .4)
                    }
                }
            }
            T { anchors.centerIn: parent; visible: spd.hist.length === 0; text: Ui.tr("Your runs show up here"); font.pixelSize: 11; color: Ui.faint }
            T { x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; visible: spd.hist.length > 0; text: spd.hist.length + (spd.hist.length === 1 ? Ui.tr(" run") : Ui.tr(" runs")) + " · best " + Math.max.apply(null, spd.hist.map(h => h.down)).toFixed(0); font.pixelSize: 11; color: Ui.faint }
        }
        Row {
            spacing: 4
            Chip { visible: side.has; t: "Copy result"; height: 26; pad: 16; fs: 11; c: r.cd; bg: "#0a2530"; onTap: { asker.clip(spd.summary()); t = "Copied" } }
            Chip { visible: spd.hist.length > 0 && !r.run; t: "Clear"; height: 26; pad: 16; fs: 11; c: Ui.dim; onTap: spd.wipe() }
        }
    }
}
