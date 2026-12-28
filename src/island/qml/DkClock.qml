import QtQuick
import QtQuick.Effects
import "."

// More clock looks. sty counts from 0 here.
Item {
    id: ck
    property int sty: 0
    readonly property var dt: root.now
    readonly property color tint: root.tint
    readonly property string ap: cfg.h24 ? "" : Qt.formatTime(dt, "AP")
    readonly property string hh: cfg.h24 ? Qt.formatTime(dt, "HH") : Qt.formatTime(dt, "hh AP").split(" ")[0]
    readonly property string h1: String(Number(hh))
    readonly property string mm: Qt.formatTime(dt, "mm")
    readonly property string mono: Qt.platform.os === "windows" ? "Consolas" : "DejaVu Sans Mono"
    readonly property real day: (dt.getHours() * 60 + dt.getMinutes()) / 1440
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    Loader { id: ld; sourceComponent: [dots, stack, words, orbit, neon, ring, tape, term][ck.sty] || dots }

    Component {
        id: dots
        DkGlass {
            width: row.width + 48
            height: 150
            color: Qt.rgba(.03, .03, .035, .92)
            Row {
                id: row
                x: 24
                y: 24
                spacing: 9
                DkDots { text: ck.hh; dot: 8; gap: 2.5 }
                DkDots { text: ":"; dot: 8; gap: 2.5; on: ck.tint; opacity: ck.dt.getSeconds() % 2 ? .35 : 1; Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 300 } } }
                DkDots { text: ck.mm; dot: 8; gap: 2.5 }
            }
            DkDots { x: 24; y: 113; text: ck.dt.toLocaleString(Qt.locale("en"), "ddd d MMM"); dot: 2.4; gap: .9; ghost: false; on: Ui.dim }
            DkDots { anchors.right: parent.right; anchors.rightMargin: 24; y: 113; text: ck.ap || Qt.formatTime(ck.dt, "ss"); dot: 2.4; gap: .9; ghost: false; on: ck.tint }
        }
    }
    Component {
        id: stack
        Item {
            width: big.width + 24
            height: 296
            layer.enabled: true
            layer.effect: DkShade {}
            Item {
                id: big
                x: 8
                width: Math.max(b1.width, b2.width)
                T { id: b1; y: 134 - baselineOffset; text: ck.hh; font.pixelSize: 172; font.weight: Font.Black; font.letterSpacing: -10; color: ck.tint; elide: Text.ElideNone }
                T { id: b2; y: 274 - baselineOffset; text: ck.mm; font.pixelSize: 172; font.weight: Font.Black; font.letterSpacing: -10; color: "#ffffff"; elide: Text.ElideNone }
            }
        }
    }
    Component {
        id: words
        DkGlass {
            id: wd
            width: 300
            height: 268
            readonly property var rows: ["ITSNABOUTRWE", "FIVETENAHALF", "TWENTYLFIVEK", "MQUARTERPAST", "TOONETWOSIXG", "THREEFOURTEN", "NINESEVENJAM", "EIGHTELEVENS", "FIVETWELVEPM", "OCLOCKDAYSUN"]
            readonly property var hours: [[8, 4, 10], [4, 2, 5], [4, 5, 8], [5, 0, 5], [5, 5, 9], [8, 0, 4], [4, 8, 11], [6, 4, 9], [7, 0, 5], [6, 0, 4], [5, 9, 12], [7, 5, 11]]
            readonly property var lit: {
                const m = Math.floor((ck.dt.getMinutes() + 2) / 5) % 12
                const up = ck.dt.getMinutes() >= 33 ? 1 : 0
                const h = (ck.dt.getHours() + up) % 12
                const out = [[0, 0, 3], [0, 4, 9], hours[h]]
                const five = [1, 0, 4], ten = [1, 4, 7], q = [3, 1, 8], tw = [2, 0, 6], fv = [2, 7, 11], half = [1, 8, 12]
                out.push.apply(out, [[], [five], [ten], [q], [tw], [tw, fv], [half], [tw, fv], [tw], [q], [ten], [five]][m])
                out.push(m === 0 ? [9, 0, 6] : m <= 6 ? [3, 8, 12] : [4, 0, 2])
                return out
            }
            function has(r, c) { return lit.some(x => x[0] === r && c >= x[1] && c < x[2]) }
            Grid {
                anchors.centerIn: parent
                columns: 12
                Repeater {
                    model: 120
                    T {
                        required property int index
                        readonly property bool on: wd.has(Math.floor(index / 12), index % 12)
                        width: 22
                        height: 23
                        horizontalAlignment: Text.AlignHCenter
                        text: wd.rows[Math.floor(index / 12)][index % 12]
                        font.pixelSize: 15
                        font.weight: on ? Font.Bold : Font.Normal
                        color: on ? ck.tint : Qt.rgba(1, 1, 1, .16)
                        elide: Text.ElideNone
                        Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 700 } }
                    }
                }
            }
        }
    }
    Component {
        id: orbit
        Item {
            width: 240
            height: 240
            layer.enabled: true
            layer.effect: DkShade {}
            component Body: Item {
                id: bo
                property real a
                property real rad
                property real d
                property color c
                property string t
                x: 120
                y: 120
                rotation: a
                Behavior on rotation { enabled: cfg.anim; RotationAnimation { duration: 700; direction: RotationAnimation.Shortest; easing.type: Easing.InOutCubic } }
                Rectangle { x: -bo.d / 2; y: -bo.rad - bo.d / 2; width: bo.d; height: bo.d; radius: bo.d / 2; color: bo.c; T { anchors.centerIn: parent; rotation: -bo.rotation; text: bo.t; font.pixelSize: bo.d * .46; font.weight: Font.Bold; color: "#0b0b0c"; elide: Text.ElideNone } }
            }
            Repeater { model: [112, 80, 0]; Rectangle { required property int modelData; anchors.centerIn: parent; width: modelData * 2; height: width; radius: modelData; color: modelData === 112 ? Qt.rgba(.05, .05, .06, .5) : "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .22) } }
            Rectangle { anchors.centerIn: parent; width: 84; height: 84; radius: 42; color: ck.tint
                Column { anchors.centerIn: parent; spacing: -4; T { anchors.horizontalCenter: parent.horizontalCenter; text: ck.dt.getDate(); font.pixelSize: 34; font.weight: Font.Bold; color: "#0b0b0c"; elide: Text.ElideNone } T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(ck.dt, "ddd"); font.pixelSize: 12; font.weight: Font.DemiBold; color: "#0b0b0c"; elide: Text.ElideNone } } }
            Body { a: (ck.dt.getHours() % 12 + ck.dt.getMinutes() / 60) * 30; rad: 80; d: 38; c: "#ffffff"; t: ck.h1 }
            Body { a: ck.dt.getMinutes() * 6; rad: 104; d: 30; c: "#d5d5da"; t: ck.mm }
            Body { a: ck.dt.getSeconds() * 6; rad: 112; d: 7; c: ck.tint }
        }
    }
    Component {
        id: neon
        Item {
            width: nt.width + 60
            height: 150
            T {
                id: nt
                anchors.centerIn: parent
                text: ck.h1 + ":" + ck.mm
                font.pixelSize: 104
                font.weight: Font.Thin
                color: Qt.lighter(ck.tint, 1.6)
                elide: Text.ElideNone
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: ck.tint; shadowOpacity: 1; shadowBlur: 1; shadowVerticalOffset: 0; shadowHorizontalOffset: 0; blurMax: 48; shadowScale: 1.01; autoPaddingEnabled: true }
            }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 134; width: nt.width * ck.dt.getSeconds() / 59; height: 2; radius: 1; color: ck.tint; Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 900 } } }
        }
    }
    Component {
        id: ring
        Item {
            width: 250
            height: 250
            layer.enabled: true
            layer.effect: DkShade {}
            Rectangle { anchors.fill: parent; radius: 125; color: Qt.rgba(.04, .04, .05, .6) }
            Repeater {
                model: 96
                Rectangle {
                    required property int index
                    readonly property bool past: index / 96 <= ck.day
                    readonly property bool cur: Math.floor(ck.day * 96) === index
                    x: 125 - width / 2
                    y: 10
                    width: cur ? 4 : 2
                    height: cur ? 24 : index % 4 === 0 ? 16 : 10
                    radius: 1
                    color: cur ? "#ffffff" : past ? ck.tint : Qt.rgba(1, 1, 1, .2)
                    transform: Rotation { origin.x: width / 2; origin.y: 115; angle: index * 3.75 }
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 0
                T { anchors.horizontalCenter: parent.horizontalCenter; text: ck.h1 + ":" + ck.mm; font.pixelSize: 50; font.weight: Font.DemiBold; elide: Text.ElideNone }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.fd(ck.dt, "ddd d MMM"); font.pixelSize: 14; color: Qt.rgba(1, 1, 1, .7); elide: Text.ElideNone }
                T { anchors.horizontalCenter: parent.horizontalCenter; topPadding: 6; text: Math.round(ck.day * 100) + "%"; font.pixelSize: 12; font.weight: Font.DemiBold; color: ck.tint; elide: Text.ElideNone }
            }
        }
    }
    Component {
        id: tape
        DkClip {
            id: tp
            readonly property int at: ck.dt.getHours() * 60 + ck.dt.getMinutes()
            readonly property int base: Math.floor(at / 5) * 5
            width: 440
            height: 128
            Rectangle { anchors.fill: parent; color: "#0b0b0d" }
            Item {
                x: 220 - (tp.at + ck.dt.getSeconds() / 60 - tp.base) * 14
                width: 1
                height: parent.height
                Repeater {
                    model: 45
                    Item {
                        required property int index
                        readonly property int m: (tp.base + index - 20 + 1440) % 1440
                        x: (index - 20) * 14
                        Rectangle { x: -1; y: 0; width: 2; height: parent.m % 5 === 0 ? 30 : 14; color: parent.m % 60 === 0 ? ck.tint : Qt.rgba(1, 1, 1, parent.m % 5 === 0 ? .8 : .3) }
                        T { visible: parent.m % 5 === 0; x: -width / 2; y: 36; text: (cfg.h24 ? String(Math.floor(parent.m / 60)).padStart(2, "0") : String((Math.floor(parent.m / 60) + 11) % 12 + 1)) + ":" + String(parent.m % 60).padStart(2, "0"); font.pixelSize: 13; font.weight: parent.m % 60 === 0 ? Font.Bold : Font.Normal; color: parent.m % 60 === 0 ? ck.tint : Ui.dim; elide: Text.ElideNone }
                    }
                }
            }
            Rectangle { width: 120; height: parent.height; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#0b0b0d" } GradientStop { position: 1; color: "#000b0b0d" } } }
            Rectangle { x: parent.width - 120; width: 120; height: parent.height; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#000b0b0d" } GradientStop { position: 1; color: "#0b0b0d" } } }
            Rectangle { x: 219; y: 0; width: 3; height: 56; radius: 1.5; color: ck.tint }
            T { x: 24; y: 74; text: ck.h1 + ":" + ck.mm; font.pixelSize: 34; font.weight: Font.DemiBold; elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 24; y: 88; text: Ui.fd(ck.dt, "dddd, d MMMM"); font.pixelSize: 14; color: Ui.dim; elide: Text.ElideNone }
        }
    }
    Component {
        id: term
        Rectangle {
            width: 330
            height: 168
            radius: 14
            color: Qt.rgba(.04, .05, .06, .92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .1)
            Row { x: 14; y: 12; spacing: 7; Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]; Rectangle { required property string modelData; width: 10; height: 10; radius: 5; color: modelData } } }
            Column {
                x: 16
                y: 36
                spacing: 5
                component Ln: Row { id: ln; property string k; property string v; property color c: "#ffffff"; spacing: 10; T { text: "$ " + ln.k; font.family: ck.mono; font.pixelSize: 13; color: Ui.dim; width: 78 } T { text: ln.v; font.family: ck.mono; font.pixelSize: 13; color: ln.c; elide: Text.ElideNone } }
                Ln { k: "time"; v: Qt.formatTime(ck.dt, cfg.h24 ? "HH:mm:ss" : "h:mm:ss AP"); c: ck.tint }
                Ln { k: "date"; v: Qt.formatDate(ck.dt, "yyyy-MM-dd") }
                Ln { k: "day"; v: Ui.fd(ck.dt, "dddd") }
                Ln { k: "uptime"; v: mon.age || "…" }
                Row { spacing: 10; T { text: "$"; font.family: ck.mono; font.pixelSize: 13; color: Ui.dim } Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 15; color: ck.tint; opacity: ck.dt.getSeconds() % 2 ? 1 : 0 } }
            }
        }
    }
}
