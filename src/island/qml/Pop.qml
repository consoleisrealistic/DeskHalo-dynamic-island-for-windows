import QtQuick
import QtQuick.Effects
import "."

// One look for every pop-up: icon, two lines of text, a small countdown ring that turns into a close button.
Item {
    id: p
    readonly property var v: root.tv
    readonly property string kind: String(v.i || "")
    readonly property bool otp: kind.indexOf("otp:") === 0
    readonly property bool app: root.nt || otp
    readonly property bool cover: kind === "art" || kind === "shot"
    readonly property bool level: v.v >= 0
    readonly property bool acts: list.length > 0
    // Copied text has a slim row of its own: a gold check, where it came from, the text, how many are kept.
    readonly property bool slip: kind === "copied"
    readonly property bool intro: kind === "intro"
    readonly property real ic: intro ? 44 : app ? 40 : cover ? 38 : 34
    readonly property real gapx: 12
    readonly property real tx: 12 + icw + gapx
    readonly property real icw: kind === "shot" ? 56 : ic
    property bool copied: false
    property real go: 1
    // Kept by the pointer: nothing closes or opens under a button you are about to press.
    readonly property bool busy: rg.containsMouse || acts || otp

    readonly property var list: {
        if (kind === "rem" || kind === "todo") {
            const o = kind === "rem" ? rem : todo, id = v.s
            const a = [{ t: "Done", c: Ui.green, f: () => kind === "rem" ? o.done(id) : o.tog(id) },
                       { t: Ui.local ? "+10 min" : "Snooze 10 min", f: () => o.snooze(id, 10) }, { t: Ui.local ? "+60 min" : "1 hour", f: () => o.snooze(id, 60) }]
            return kind === "todo" ? a.concat([{ t: "Open", f: () => root.open("todo") }]) : a
        }
        if (kind === "meet") return [{ t: "Join now", c: Ui.green, f: () => meet.join(v.s) }, { t: Ui.local ? "+2 min" : "Snooze 2 min", f: () => meet.snooze(v.s, 2) }]
        return root.tacts.map(x => ({ t: x[0], f: () => hub.tact(x[1]) }))
    }
    // What is written: the title, the second line, and a short word at the end of the first line.
    readonly property string t1: otp ? hub.otpshow(v.t) : app ? v.t : root.said(v.t)
    readonly property bool ids: kind === "rem" || kind === "todo" || kind === "meet"
    readonly property string t2: otp ? (Ui.tr("Code from") + " " + v.s) : app ? root.tbody : ids ? root.said(root.tbody) : root.said(root.tbody || String(v.s || ""))
    readonly property string t3: otp || ids ? "" : app ? v.s : root.tbody ? root.said(String(v.s || "")) : ""

    TextMetrics { id: m2; font.family: a2.font.family; font.pixelSize: a2.font.pixelSize; font.weight: a2.font.weight; text: p.t2 }
    readonly property real m2w: Math.ceil(m2.advanceWidth) + 2
    readonly property real cap: acts ? 400 : 344
    readonly property real endw: 34
    readonly property real textw: Math.min(cap, Math.max(a1.implicitWidth + (t3 ? Math.min(130, a3.implicitWidth) + 14 : 0), t2 ? m2w : 0, acts ? rowb.implicitWidth : 0))
    readonly property bool twolines: !otp && t2 !== "" && m2w > textw + 1 && (app || acts || kind === "talk")
    readonly property real headh: otp ? 64 : t2 === "" ? (app ? 60 : 46) : intro ? 66 : twolines ? (app ? 80 : 74) : app ? 64 : 54
    readonly property real slipw: Math.min(230, Math.max(sl1.implicitWidth, sl2.implicitWidth))
    readonly property real side: Math.max(38, sl3.implicitWidth + 20)
    readonly property real ww: slip ? Math.max(236, slipw + 2 * (side + 26)) : level ? 330 : Math.max(intro ? 260 : app ? 280 : 210, tx + (otp ? Math.max(a1.implicitWidth, m2w) + 18 + cp.width : textw) + endw + 8)
    readonly property real hh: slip ? 44 : level ? 44 : headh + (acts ? 40 : 0)

    function hue(s) { return Qt.hsla((String(s || "").split("").reduce((a, c) => a + c.charCodeAt(0), 0) % 360) / 360, .55, .45, 1) }
    // How far one part of the greeting is, when it runs from a to b of the whole.
    function soft(a, b) { const t = Math.max(0, Math.min(1, (go - a) / (b - a))); return 1 - Math.pow(1 - t, 3) }
    function close() { root.latch = root.hov; root.tst = null }
    Connections {
        target: root
        function onTstChanged() {
            if (!root.tst) return
            p.copied = p.otp && root.tv.b === "copied"
            if (cfg.anim) enter.restart()
            ring.start()
        }
        function onHovChanged() { ring.start() }
    }
    NumberAnimation { id: enter; target: p; property: "go"; from: 0; to: 1; duration: p.intro ? 1300 : 420; easing.type: p.intro ? Easing.Linear : Easing.OutCubic }

    Item {
        id: icon
        x: 12
        y: p.level ? (p.height - height) / 2 : (p.headh - height) / 2
        width: p.icw
        height: p.level ? 24 : p.ic
        visible: !p.level && !p.slip
        scale: p.intro ? .7 + .3 * p.soft(0, .35) : .6 + .4 * Math.min(1, p.go * 1.5)
        Art { anchors.fill: parent; rad: 11; ico: 16; src: p.kind === "shot" ? root.tv.b : media.art; visible: p.cover }
        Rectangle {
            anchors.fill: parent
            radius: 10
            visible: !p.cover && !p.intro && !(p.app && im.status === Image.Ready)
            readonly property color base: p.app ? p.hue(p.v.s) : p.v.c
            // White and grey tones become a quiet dark tile, colours a solid one.
            readonly property bool pale: !p.app && (base.hslSaturation < .15 || base.hslLightness > .95)
            gradient: Gradient {
                GradientStop { position: 0; color: icon.children[1].pale ? "#3a3a40" : Qt.lighter(icon.children[1].base, 1.12) }
                GradientStop { position: 1; color: icon.children[1].pale ? "#26262a" : Qt.darker(icon.children[1].base, 1.18) }
            }
            T { visible: p.app; anchors.centerIn: parent; text: (p.v.s || "?").slice(0, 1).toUpperCase(); font.pixelSize: 17; font.weight: Font.Bold; elide: Text.ElideNone }
            Ico {
                id: gl
                visible: !p.app
                anchors.centerIn: parent
                n: p.app || p.cover ? "" : p.kind
                s: 19
                w: 2.1
                c: parent.pale || parent.base.hslLightness < .62 && !(parent.base.g > .7 && parent.base.r > .8) ? "#ffffff" : "#0d0d0f"
                SequentialAnimation on rotation {
                    running: root.alarm
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { to: 16; duration: 70 }
                    NumberAnimation { to: -16; duration: 140 }
                    NumberAnimation { to: 10; duration: 120 }
                    NumberAnimation { to: 0; duration: 90 }
                    PauseAnimation { duration: 700 }
                }
            }
        }
        Loader { anchors.fill: parent; active: p.intro; sourceComponent: Greet { say: String(p.v.t); go: Math.min(1, p.go * 1.15); play: cfg.anim && root.tst !== null } }
        Image { id: im; anchors.fill: parent; source: p.app && p.kind.indexOf(":") > 0 && /^(file|image|qrc|data):/.test(p.kind.slice(4)) ? p.kind.slice(4) : ""; sourceSize.width: 96; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true; visible: false }
        Rectangle { id: mk; anchors.fill: parent; radius: 10; visible: false; layer.enabled: true }
        MultiEffect { anchors.fill: parent; source: im; visible: p.app && im.status === Image.Ready; maskEnabled: true; maskSource: mk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
    }

    Item {
        x: p.tx
        y: 0
        width: p.width - p.tx - p.endw - 8
        height: p.headh
        visible: !p.level && !p.slip
        opacity: p.intro ? 1 : Math.min(1, p.go * 1.3)
        transform: Translate { y: p.intro ? 0 : (1 - p.go) * 7 }
        T {
            id: a1
            y: p.t2 === "" ? (parent.height - height) / 2 : p.otp ? 26 : p.twolines ? 13 : parent.height / 2 - height + 1
            width: parent.width - (p.t3 ? a3.width + 14 : 0) - (p.otp ? cp.width + 8 : 0)
            text: p.t1
            opacity: p.intro ? p.soft(.12, .5) : 1
            transform: Translate { y: p.intro ? (1 - p.soft(.12, .55)) * 12 : 0 }
            font.pixelSize: p.otp ? 23 : p.intro ? 16 : p.app ? 14 : 13
            font.weight: Font.Bold
            font.letterSpacing: p.otp ? 2 : 0
        }
        T {
            id: a3
            anchors.right: parent.right
            y: a1.y + (a1.height - height) / 2 + (p.app ? .5 : 0)
            width: Math.min(130, implicitWidth)
            visible: p.t3 !== ""
            text: p.t3
            font.pixelSize: 11
            font.weight: Font.Medium
            color: p.app || p.kind === "art" ? Ui.dim : p.v.c
        }
        T {
            id: a2
            y: p.otp ? 10 : a1.y + a1.height + (p.twolines ? 2 : 1)
            width: parent.width
            visible: p.t2 !== ""
            text: p.t2
            opacity: p.intro ? p.soft(.28, .66) : 1
            transform: Translate { y: p.intro ? (1 - p.soft(.28, .72)) * 10 : 0 }
            font.pixelSize: p.otp ? 11 : 12
            font.weight: p.otp ? Font.Medium : Font.Normal
            color: p.otp ? Ui.dim : "#b9b9c0"
            wrapMode: p.twolines ? Text.Wrap : Text.NoWrap
            maximumLineCount: p.twolines ? 2 : 1
            elide: Text.ElideRight
            lineHeight: 1.04
        }
        Rectangle {
            id: cp
            visible: p.otp
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: cpl.implicitWidth + 30
            height: 34
            radius: 17
            scale: cpm.pressed ? .94 : 1
            Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            color: p.copied ? "#123a1d" : cpm.containsMouse ? "#ffffff" : "#ececef"
            Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 160 } }
            T { id: cpl; anchors.centerIn: parent; text: p.copied ? Ui.tr("Copied") : Ui.tr("Copy"); font.pixelSize: 12; font.weight: Font.Bold; color: p.copied ? Ui.green : "#0d0d0f"; elide: Text.ElideNone }
            MouseArea { id: cpm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (hub.otpcopy(p.v.t)) { p.copied = true; done.restart() } }
            Timer { id: done; interval: 1100; onTriggered: if (p.otp) p.close() }
        }
    }

    Row {
        id: rowb
        x: p.tx
        y: p.headh - 4
        spacing: 6
        visible: p.acts
        opacity: Math.max(0, Math.min(1, p.go * 2 - .8))
        Repeater {
            model: p.list
            Chip {
                required property var modelData
                required property int index
                t: modelData.t
                height: 30
                pad: 26
                sel: index === 0
                c: index === 0 ? (modelData.c || "#f2f2f4") : Ui.fg
                bg: "#26262a"
                onTap: { const f = modelData.f; p.close(); f() }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: p.slip
        Rectangle {
            x: 13
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            radius: 13
            color: "#4a3410"
            border.width: 1
            border.color: "#6b4c18"
            scale: .5 + .5 * p.soft(0, .7)
            Ico { anchors.centerIn: parent; n: "check"; s: 13; w: 3; c: "#ffc04a" }
        }
        Column {
            anchors.centerIn: parent
            width: p.width - 2 * (p.side + 20)
            opacity: Math.min(1, p.go * 1.4)
            transform: Translate { y: (1 - p.go) * 6 }
            T { id: sl1; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: p.v.s ? Ui.tr("Copied from {app}").replace("{app}", p.v.s) : Ui.tr("Copied"); font.pixelSize: 11; color: "#8e8e94" }
            T { id: sl2; objectName: "copiedText"; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: p.slip ? String(p.v.t) : ""; textFormat: Text.PlainText; font.pixelSize: 13; font.weight: Font.Bold; maximumLineCount: 1 }
        }
        Rectangle {
            visible: Number(p.v.b) > 0
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: sl3.implicitWidth + 18
            height: 22
            radius: 11
            color: "#2a2a2e"
            opacity: Math.min(1, p.go * 1.2)
            T { id: sl3; anchors.centerIn: parent; text: p.slip ? Ui.tr("{n} saved").replace("{n}", p.v.b) : ""; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#c4c4ca"; elide: Text.ElideNone }
        }
    }

    // Volume, brightness and battery: icon, bar, number.
    Item {
        anchors.fill: parent
        visible: p.level
        Ico { x: 16; anchors.verticalCenter: parent.verticalCenter; n: p.level ? p.kind : ""; s: 20; w: 2; c: p.v.c }
        Bar { x: 48; width: parent.width - 48 - 58; anchors.verticalCenter: parent.verticalCenter; live: false; h: 7; v: Math.max(0, p.v.v); glide: 120 }
        T { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: root.said(p.v.s); font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideNone }
    }

    Item {
        id: ring
        property real f: 1
        anchors.right: parent.right
        anchors.rightMargin: 15
        y: (p.headh - height) / 2
        width: 18
        height: 18
        visible: !p.level && !p.slip
        opacity: !p.intro ? 1 : root.hov ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        function start() { run.stop(); f = 1; if (root.tst && !root.hov) { run.duration = tt.interval; run.start() } }
        NumberAnimation { id: run; target: ring; property: "f"; from: 1; to: 0 }
        Rectangle { anchors.fill: parent; anchors.margins: -2; radius: 10; color: rg.containsMouse ? "#3a3a40" : "transparent"; Behavior on color { ColorAnimation { duration: 120 } } }
        Ring { anchors.fill: parent; w: 1.7; bg: Qt.rgba(1, 1, 1, .08); c: Qt.rgba(1, 1, 1, .36); v: ring.f; sv: ring.f; visible: !rg.containsMouse }
        Ico { anchors.centerIn: parent; n: "x"; s: 8; w: 2.8; c: rg.containsMouse ? "#ffffff" : Ui.dim; opacity: rg.containsMouse || root.hov ? 1 : root.nq.length ? 0 : .6; Behavior on opacity { NumberAnimation { duration: 140 } } }
        // How many more are waiting behind this one.
        T { anchors.centerIn: parent; visible: root.nq.length > 0 && !rg.containsMouse && !root.hov; text: root.nq.length; font.pixelSize: 11; font.weight: Font.Bold; color: "#b9b9c0"; elide: Text.ElideNone }
        MouseArea { id: rg; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.close() }
    }
}
