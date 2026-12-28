import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    property var d: usage.stats("")
    readonly property var lv: usage.live
    readonly property real rw: 250
    readonly property real lw: width - rw - 10
    readonly property real wmx: { var m = 1; for (var i = 0; i < d.week.length; i++) m = Math.max(m, d.week[i].t); return m }
    readonly property real avg: { var s = 0, n = 0; for (var i = 0; i < d.week.length; i++) if (d.week[i].t > 0) { s += d.week[i].t; n++ } return n ? s / n : 0 }
    readonly property real all: Math.max(1, d.active + d.passive + d.idle)
    function dur(s) { var m = Math.round(s / 60); return m >= 60 ? Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m" : m + "m" }
    function short(s) { var m = Math.round(s / 60); return m >= 60 ? Math.floor(m / 60) + "h" + (m % 60 ? " " + (m % 60) + "m" : "") : m + "m" }
    Connections { target: usage; function onChg() { if (r.visible) r.d = usage.stats("") } }
    onVisibleChanged: if (visible) d = usage.stats("")

    component Card: Rectangle {
        radius: 16
        color: r.surf
        border.width: 1
        border.color: r.line
    }
    component Lbl: T { font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint;  }

    Item {
        width: parent.width
        height: 28
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            T { text: Ui.tr("Screen Time"); font.pixelSize: 15; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            T { text: Ui.fd(new Date(), "ddd, d MMM"); font.pixelSize: 12; color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
            Rectangle { visible: !cfg.sttrack; width: tf.implicitWidth + 16; height: 20; radius: 10; color: Qt.rgba(1, .62, .04, .15); anchors.verticalCenter: parent.verticalCenter; T { id: tf; anchors.centerIn: parent; text: Ui.tr("Tracking off"); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.orange } }
        }
        Chip { objectName: "openRecap"; anchors.right: parent.right; anchors.rightMargin: ot.implicitWidth + 32; anchors.verticalCenter: parent.verticalCenter; height: 26; pad: 22; fs: 11; t: "Weekly recap"; bg: "#1e1e21"; onTap: root.page = "recap" }
        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: ot.implicitWidth + 24
            height: 26
            radius: 13
            color: om.containsMouse ? "#1e1e21" : r.surf
            Behavior on color { ColorAnimation { duration: 140 } }
            border.width: 1
            border.color: r.line
            scale: om.pressed ? .95 : 1
            Behavior on scale { NumberAnimation { duration: 100 } }
            Row { id: ot; anchors.centerIn: parent; spacing: 6; T { text: Ui.tr("Full view"); font.pixelSize: 11; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter } Ico { n: "expand"; s: 11; w: 2; c: Ui.dim; anchors.verticalCenter: parent.verticalCenter } }
            MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.act("screentime") }
        }
    }

    Card {
        id: today
        y: 38
        width: r.lw
        height: 96
        Rectangle { anchors.fill: parent; radius: 16; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(.37, .36, .9, .10) } GradientStop { position: .7; color: "transparent" } } }
        Row {
            anchors.fill: parent
            Item {
                width: parent.width * .38
                height: parent.height
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: r.dur(r.d.tot); font.pixelSize: 26; font.weight: Font.DemiBold; font.letterSpacing: -.5 }
                    T {
                        anchors.horizontalCenter: parent.horizontalCenter
                        readonly property real df: r.d.tot - r.d.yesterday
                        text: r.d.yesterday > 0 ? (df <= 0 ? "↓ " : "↑ ") + r.short(Math.abs(df)) + Ui.tr(" vs yesterday") : Ui.tr("Screen time")
                        color: r.d.yesterday > 0 ? (df <= 0 ? Ui.green : Ui.orange) : Ui.dim
                        font.pixelSize: 11
                    }
                }
            }
            Rectangle { width: 1; height: 52; anchors.verticalCenter: parent.verticalCenter; color: r.line }
            Item {
                width: parent.width * .36
                height: parent.height
                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Item {
                        width: 40; height: 40
                        anchors.verticalCenter: parent.verticalCenter
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath { strokeColor: "#1e1e21"; strokeWidth: 5; fillColor: "transparent"; PathAngleArc { centerX: 20; centerY: 20; radiusX: 17; radiusY: 17; startAngle: 0; sweepAngle: 360 } }
                            ShapePath { strokeColor: "#ffb340"; strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 20; centerY: 20; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 359.9 * r.d.active / r.all } }
                        }
                        T { anchors.centerIn: parent; text: Math.round(100 * r.d.active / r.all); font.pixelSize: 11; font.weight: Font.DemiBold }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        T { text: r.d.focus.t > 0 ? r.short(r.d.focus.t) : "–"; font.pixelSize: 20; font.weight: Font.DemiBold }
                        T { text: Ui.tr("longest focus"); font.pixelSize: 11; color: Ui.dim }
                    }
                }
            }
            Rectangle { width: 1; height: 52; anchors.verticalCenter: parent.verticalCenter; color: r.line }
            Item {
                width: parent.width * .26 - 2
                height: parent.height
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: String(r.d.apps.length); font.pixelSize: 26; font.weight: Font.DemiBold }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Apps used"); font.pixelSize: 11; color: Ui.dim }
                }
            }
        }
    }

    Card {
        id: wk
        y: today.y + today.height + 10
        width: r.lw
        height: r.height - y
        Row {
            x: 14
            y: 12
            spacing: 6
            Ico { n: "cal"; s: 11; w: 2; c: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
            Lbl { text: Ui.cap(Ui.tr("LAST 7 DAYS")); anchors.verticalCenter: parent.verticalCenter }
        }
        T { anchors.right: parent.right; anchors.rightMargin: 14; y: 10; text: "avg " + r.short(r.avg); font.pixelSize: 11; color: Ui.dim }
        Row {
            id: bars
            x: 12
            y: 32
            width: parent.width - 24
            height: parent.height - 40
            Repeater {
                model: r.d.week
                Item {
                    id: bc
                    required property var modelData
                    width: bars.width / 7
                    height: bars.height
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: bc.modelData.t > 0 ? r.short(bc.modelData.t) : "–"; font.pixelSize: 11; font.weight: bc.modelData.me ? Font.Bold : Font.Normal; color: bc.modelData.me ? Ui.fg : Ui.faint; font.features: { "tnum": 1 } }
                    Rectangle {
                        readonly property real full: bc.height - 34
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 16 + full - height
                        width: Math.min(30, bc.width * .5)
                        height: Math.max(6, full * bc.modelData.t / r.wmx)
                        radius: 8
                        color: bc.modelData.me ? "#f2f2f4" : bm.containsMouse ? "#3a3a40" : "#26262a"
                        Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    T { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: bc.modelData.day; font.pixelSize: 11; font.weight: bc.modelData.me ? Font.Bold : Font.Normal; color: bc.modelData.me ? Ui.fg : Ui.dim }
                    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.act("screentime") }
                }
            }
        }
    }

    Card {
        x: r.lw + 10
        y: 38
        width: r.rw
        height: r.height - y
        Row {
            x: 14
            y: 12
            spacing: 6
            Ico { n: "stats"; s: 11; w: 2; c: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
            Lbl { text: Ui.cap(Ui.tr("BY APP")); anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle {
            visible: r.lv.name !== undefined
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 9
            width: lr.width + 14
            height: 18
            radius: 9
            color: Qt.rgba(.19, .82, .35, .12)
            Row {
                id: lr
                anchors.centerIn: parent
                spacing: 5
                Rectangle { width: 6; height: 6; radius: 3; color: r.lv.st === "a" ? Ui.green : Ui.orange; anchors.verticalCenter: parent.verticalCenter; SequentialAnimation on opacity { running: r.visible; loops: Animation.Infinite; NumberAnimation { to: .3; duration: 800 } NumberAnimation { to: 1; duration: 800 } } }
                T { text: Ui.tr("Live"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.green }
            }
        }
        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: al
            x: 8
            y: 34
            width: parent.width - 16
            height: parent.height - 40
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: r.d.apps
            delegate: Rectangle {
                id: ap
                required property var modelData
                required property int index
                width: al.width
                height: 44
                radius: 12; scale: am.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: am.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Item {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26
                    Rectangle { anchors.fill: parent; radius: 8; visible: !ai.visible; color: Qt.rgba(Qt.color(ap.modelData.col).r, Qt.color(ap.modelData.col).g, Qt.color(ap.modelData.col).b, .2); T { anchors.centerIn: parent; text: ap.modelData.name.charAt(0); color: ap.modelData.col; font.pixelSize: 12; font.weight: Font.Bold } }
                    Image { asynchronous: true; id: ai; anchors.fill: parent; source: ap.modelData.icon; visible: ap.modelData.icon !== "" && status === Image.Ready; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true }
                }
                T { x: 40; y: 7; width: parent.width - 40 - 60; text: ap.modelData.name; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight }
                T { anchors.right: parent.right; anchors.rightMargin: 6; y: 7; text: r.short(ap.modelData.t); font.pixelSize: 12; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                Rectangle {
                    x: 40
                    y: 28
                    width: parent.width - 40 - 40
                    height: 4
                    radius: 2
                    color: "#1e1e21"
                    Rectangle { width: Math.max(4, parent.width * ap.modelData.t / Math.max(1, r.d.apps[0].t)); height: 4; radius: 2; color: ap.modelData.col }
                }
                T { anchors.right: parent.right; anchors.rightMargin: 6; y: 24; text: Math.round(100 * ap.modelData.t / Math.max(1, r.d.tot)) + "%"; font.pixelSize: 11; color: Ui.faint; font.features: { "tnum": 1 } }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.act("screentime") }
            }
        }
        Column {
            visible: r.d.apps.length === 0
            anchors.centerIn: parent
            spacing: 6
            Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "hour"; s: 20; w: 1.8; c: Ui.faint }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Apps show up as you use them"); font.pixelSize: 11; color: Ui.faint }
        }
    }
}
