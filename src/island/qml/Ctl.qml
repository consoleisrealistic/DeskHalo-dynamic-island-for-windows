import QtQuick
import "."

Item {
    id: r
    objectName: "ctlr"
    anchors.fill: parent
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    readonly property real cw: (width - 10) / 2
    property string pk: ""
    property bool devs: false
    readonly property var cur: (pk === "in" ? vol.ins : vol.outs).filter(x => x.on)[0] || null
    readonly property real qh: 64
    Component.onCompleted: { vol.peek(); qs.peek() }
    onVisibleChanged: if (!visible) { pk = ""; devs = false }
    function kind(n) { n = String(n).toLowerCase(); return /head|buds|airpod|earphone|wh-|wf-|bose|jbl tune/.test(n) ? "head" : /mic/.test(n) ? "mic" : /hdmi|display|monitor|tv/.test(n) ? "tv" : "vol" }

    component Card: Rectangle {
        property string t
        property string n
        property color tint: Ui.dim
        property string chip
        property color chipc: Ui.green
        signal chipTap()
        default property alias body: inner.data
        width: r.cw
        radius: 16
        color: r.surf
        border.width: 1
        border.color: r.line
        Row {
            x: 14
            y: 11
            spacing: 6
            Ico { n: parent.parent.n; s: 11; w: 2; c: parent.parent.tint; anchors.verticalCenter: parent.verticalCenter }
            T { text: Ui.cap(Ui.tr(parent.parent.t)); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
        }
        Item { id: inner; x: 12; y: 32; width: parent.width - 24; height: parent.height - 40 }
        Rectangle {
            visible: !!parent.chip
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 7
            width: ct.implicitWidth + 22
            height: 22
            radius: 11
            color: Qt.rgba(parent.chipc.r, parent.chipc.g, parent.chipc.b, .16)
            T { id: ct; anchors.centerIn: parent; text: parent.parent.chip; font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.parent.chipc }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.chipTap() }
        }
    }
    component Slide: Item {
        id: sl
        property string n
        property color c: Ui.fg
        property real v
        property real dv: -1
        readonly property real sv: dv >= 0 ? dv : v
        property string label
        property bool off: false
        signal moved(real v)
        signal done(real v)
        signal icon()
        width: parent ? parent.width : 100
        height: 34
        onMoved: (x) => dv = x
        onDone: (x) => { dv = x; hold.restart() }
        Timer { id: hold; interval: 4500; onTriggered: sl.dv = -1 }
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: "#161618"
            Rectangle {
                width: Math.max(34, parent.width * Math.min(1, sl.off ? 0 : sl.sv))
                height: parent.height
                radius: 12
                color: Qt.rgba(sl.c.r, sl.c.g, sl.c.b, .22)
                Behavior on width { enabled: !ma.pressed; NumberAnimation { duration: 160 } }
            }
            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: sl.n; s: 14; w: 2; c: sl.off ? Ui.red : sl.c }
            T { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(sl.label); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.dim; font.features: { "tnum": 1 } }
            MouseArea {
                id: ma
                anchors.fill: parent
                anchors.leftMargin: 34
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function f(x) { return Math.max(0, Math.min(1, (x + 34) / sl.width)) }
                onPressed: (e) => sl.moved(f(e.x))
                onPositionChanged: (e) => { if (pressed) sl.moved(f(e.x)) }
                onReleased: (e) => sl.done(f(e.x))
                onWheel: (e) => { const nv = Math.max(0, Math.min(1, sl.sv + (e.angleDelta.y > 0 ? .05 : -.05))); sl.moved(nv); sl.done(nv) }
            }
            MouseArea { width: 34; height: parent.height; cursorShape: Qt.PointingHandCursor; onClicked: sl.icon() }
        }
    }
    component Dev: Rectangle {
        id: dv
        property var d
        property string n
        width: parent ? parent.width : 100
        height: 30
        radius: 10; scale: dm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: d.on ? Qt.rgba(1, 1, 1, .06) : dm.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Ico { x: 8; anchors.verticalCenter: parent.verticalCenter; n: dv.n; s: 13; w: 2; c: dv.d.on ? Ui.fg : Ui.faint }
        T { x: 30; width: parent.width - 58; anchors.verticalCenter: parent.verticalCenter; text: dv.d.n; font.pixelSize: 12; font.weight: dv.d.on ? Font.Bold : Font.Normal; color: dv.d.on ? Ui.fg : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } elide: Text.ElideRight }
        Rectangle { visible: dv.d.on; anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: Ui.green; Ico { anchors.centerIn: parent; n: "check"; s: 9; w: 3; c: "#000000" } }
        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: vol.use(dv.d.id) }
    }
    component Pick: Rectangle {
        id: pi
        property string k
        property string n
        property string lab
        property var d: (k === "in" ? vol.ins : vol.outs).filter(x => x.on)[0] || null
        property bool off: false
        signal icon()
        width: parent ? parent.width : 100
        height: 34
        radius: 12; scale: pm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: pm.containsMouse ? "#161618" : "#161618"
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            width: 34; height: 34; radius: 12
            color: pi.off ? Qt.rgba(1, .27, .23, .18) : "transparent"
            Ico { anchors.centerIn: parent; n: pi.n; s: 14; w: 2; c: pi.off ? Ui.red : Ui.dim }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pi.icon() }
        }
        Column {
            x: 38
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 38 - 30
            T { text: Ui.cap(Ui.tr(pi.lab)); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint;  }
            T { width: parent.width; text: pi.d ? pi.d.n : Ui.tr("None found"); font.pixelSize: 11; font.weight: Font.Bold; color: pi.d ? Ui.fg : Ui.faint; elide: Text.ElideRight }
        }
        Ico { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; n: "down"; s: 10; w: 2.2; c: Ui.faint }
        MouseArea { id: pm; anchors.fill: parent; anchors.leftMargin: 34; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { vol.peek(); r.pk = pi.k } }
    }
    component Act: Rectangle {
        id: ac
        property string t
        property string n
        property color tint: Ui.fg
        signal tap()
        width: (parent.width - 12) / 3
        height: 34
        radius: 12
        color: am.containsMouse ? Qt.rgba(tint.r, tint.g, tint.b, .14) : "#161618"
        Behavior on color { ColorAnimation { duration: 120 } }
        scale: am.pressed ? .95 : 1
        Behavior on scale { NumberAnimation { duration: 100 } }
        Row {
            anchors.centerIn: parent
            spacing: 6
            Ico { n: ac.n; s: 12; w: 2; c: am.containsMouse ? ac.tint : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
            T { text: Ui.tr(ac.t); font.pixelSize: Ui.local && Ui.tr(ac.t).length > 9 ? 9 : 11; font.weight: Font.Bold; color: am.containsMouse ? Ui.fg : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ac.tap() }
    }

    component Quick: Rectangle {
        id: qk
        property string t
        property string n
        property int on: 0
        property color tint: Ui.blue
        readonly property bool busy: qs.wait.indexOf(k) >= 0
        property string k
        signal tap()
        width: (r.width - 50) / 6
        height: r.qh
        radius: 16
        opacity: on < 0 ? .55 : 1
        color: on > 0 ? Qt.rgba(tint.r, tint.g, tint.b, qm.containsMouse ? .28 : .2) : qm.containsMouse ? "#161618" : r.surf
        border.width: 1
        border.color: on > 0 ? Qt.rgba(tint.r, tint.g, tint.b, .35) : r.line
        Behavior on color { ColorAnimation { duration: 180 } }
        Behavior on border.color { ColorAnimation { duration: 180 } }
        scale: qm.pressed ? .94 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 9
            width: 28
            height: 28
            radius: 14
            color: qk.on > 0 ? qk.tint : Qt.rgba(1, 1, 1, .07)
            Behavior on color { ColorAnimation { duration: 180 } }
            Ico { anchors.centerIn: parent; n: qk.n; s: 14; w: 2; c: qk.on > 0 ? "#ffffff" : Ui.dim }
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: "transparent"
                border.width: 2
                border.color: Qt.rgba(1, 1, 1, .7)
                visible: qk.busy
                opacity: .2
                SequentialAnimation on opacity { running: qk.busy; loops: Animation.Infinite; NumberAnimation { to: 1; duration: 450 } NumberAnimation { to: .2; duration: 450 } }
            }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 42; text: Ui.tr(qk.t); font.pixelSize: 11; font.weight: Font.Bold; color: qk.on > 0 ? Ui.fg : Ui.dim; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight }
        MouseArea { id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: qk.tap() }
        // Opens a list behind the switch.
        property bool more: false
        signal list()
        Rectangle { visible: qk.more; anchors.right: parent.right; anchors.rightMargin: 6; y: 6; width: 22; height: 22; radius: 11; color: qx.containsMouse ? Qt.rgba(1, 1, 1, .2) : Qt.rgba(1, 1, 1, .08); Ico { anchors.centerIn: parent; n: "right"; s: 9; w: 2.4; c: Ui.fg } MouseArea { id: qx; objectName: "blueOpen"; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: qk.list() } }
    }

    Row {
        spacing: 10
        Quick { t: "Wi-Fi"; n: "wifi"; k: "wifi"; on: qs.wifi; tint: Ui.blue; onTap: qs.tog("wifi") }
        Quick { t: "Bluetooth"; n: "bt"; k: "bt"; on: qs.bt; tint: Ui.blue; onTap: qs.tog("bt"); more: true; onList: r.devs = true }
        Quick { t: "Hotspot"; n: "hot"; k: "hot"; on: qs.hot; tint: Ui.green; onTap: qs.tog("hot") }
        Quick { t: "Airplane"; n: "plane"; k: "air"; on: qs.air; tint: "#ff9f0a"; onTap: qs.tog("air") }
        Quick { t: "Dark mode"; n: "half"; k: "dark"; on: qs.dark; tint: "#5e5ce6"; onTap: qs.tog("dark") }
        Quick { t: vol.mic ? Ui.tr("Mic off") : Ui.tr("Mic on"); n: vol.mic ? "micoff" : "mic"; k: "mic"; on: vol.mic ? 0 : 1; tint: vol.mic ? Ui.red : Ui.green; onTap: vol.hush() }
    }

    Card {
        id: snd
        y: r.qh + 10
        t: "SOUND"
        n: "vol"
        tint: Ui.blue
        height: r.height - r.qh - 10
        Column {
            width: parent.width
            spacing: 6
            Slide { n: vol.mute || vol.v <= 0 ? "mute" : "vol"; c: Ui.blue; v: vol.v; off: vol.mute; label: vol.mute ? Ui.tr("Muted") : Math.round(sv * 100) + "%"; onMoved: (v) => vol.set(v); onIcon: vol.tog() }
            Pick { k: "out"; n: r.kind(d ? d.n : ""); lab: "OUTPUT"; onIcon: vol.tog(); off: vol.mute }
            Pick { k: "in"; n: vol.mic ? "micoff" : "mic"; lab: vol.mic ? "INPUT · MUTED" : Ui.cap(Ui.tr("INPUT")); off: vol.mic; onIcon: vol.hush() }
        }
        Rectangle {
            x: -12
            y: -32
            width: parent.width + 24
            height: parent.height + 40
            radius: 16
            color: r.surf
            visible: opacity > 0
            opacity: r.pk ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            MouseArea { anchors.fill: parent }
            Row {
                x: 14
                y: 11
                spacing: 6
                Ico { n: r.pk === "in" ? "mic" : "vol"; s: 11; w: 2; c: Ui.blue; anchors.verticalCenter: parent.verticalCenter }
                T { text: r.pk === "in" ? Ui.cap(Ui.tr("CHOOSE INPUT")) : Ui.cap(Ui.tr("CHOOSE OUTPUT")); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
            }
            Btn { anchors.right: parent.right; anchors.rightMargin: 6; y: 4; n: "x"; s: 24; i: 10; c: Ui.dim; onTap: r.pk = "" }
            ListView {
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                x: 12
                y: 32
                width: parent.width - 24
                height: parent.height - 40
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: r.pk === "in" ? vol.ins : r.pk ? vol.outs : []
                delegate: Dev {
                    required property var modelData
                    width: ListView.view.width
                    d: modelData
                    n: r.pk === "in" ? "mic" : r.kind(modelData.n)
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { vol.use(parent.d.id); r.pk = "" } }
                }
            }
        }
    }

    Card {
        x: r.cw + 10
        y: r.qh + 10
        t: "DISPLAY"
        n: "sun"
        tint: "#ffd60a"
        height: r.height - r.qh - 10
        Column {
            width: parent.width
            spacing: 6
            Slide { visible: bri.ok; n: "sun"; c: "#ffd60a"; v: bri.v / 100; label: Math.round(sv * 100) + "%"; onMoved: (v) => bri.set(v) }
            Rectangle { visible: !bri.ok; width: parent.width; height: 34; radius: 12; color: "#161618"; Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: "sun"; s: 14; w: 2; c: Ui.faint } T { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; elide: Text.ElideRight; text: Ui.tr("Brightness not supported here"); font.pixelSize: 11; color: Ui.faint } }
            Slide { n: "moon"; c: "#ff9f0a"; v: hub.warm; label: sv > 0 ? Ui.tr("Night light ") + Math.round(sv * 100) + "%" : Ui.tr("Night light off"); onDone: (v) => hub.ctl("warm", v); onIcon: hub.ctl("warm", hub.warm > 0 ? 0 : .5) }
            Row {
                width: parent.width
                spacing: 6
                Act { t: "Lock"; n: "lock"; tint: Ui.blue; onTap: hub.ctl("power", "lock") }
                Act { t: "Display off"; n: "screen"; tint: "#bf5af2"; onTap: hub.ctl("power", "screenoff") }
                Act { t: "Sleep"; n: "power"; tint: "#ff9f0a"; onTap: hub.ctl("power", "sleep") }
            }
        }
    }
    BlueList { anchors.fill: parent; z: 5; on: r.devs; onShut: r.devs = false }
}
