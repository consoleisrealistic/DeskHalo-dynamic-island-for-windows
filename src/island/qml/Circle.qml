import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

// The frozen screen. Draw around something, and the answer opens beside it.
Item {
    id: s
    signal picked(real x, real y, real w, real h, string n)
    signal quit()
    focus: true
    property var pts: []
    property bool drag: false
    property bool done: false
    property rect box: Qt.rect(0, 0, 0, 0)
    readonly property bool on: done
    readonly property var pal: media.pal.length >= 3 ? media.pal : ["#0a84ff", "#5e5ce6", "#40c8e0"]
    property real t: 0
    property real k: 0
    Component.onCompleted: { forceActiveFocus(); if (cfg.anim) inn.start(); else k = 1 }
    NumberAnimation { id: inn; target: s; property: "k"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
    FrameAnimation { running: s.drag || circle.st === "think"; onTriggered: s.t += frameTime }
    function leave() { quit() }
    function redo() { circle.close(); done = false; pts = []; forceActiveFocus() }
    Keys.onEscapePressed: { if (done) redo(); else leave() }

    function finish() {
        drag = false
        let x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1
        for (const p of pts) { x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y); x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y) }
        if (x1 - x0 < 14 && y1 - y0 < 14) {
            // A click means the window under it.
            const w = wins.find(w => x0 >= w.x && x0 <= w.x + w.w && y0 >= w.y && y0 <= w.y + w.h)
            if (!w) { pts = []; return }
            x0 = w.x; y0 = w.y; x1 = w.x + w.w; y1 = w.y + w.h
        } else if (y1 - y0 < 26) {
            // Underlined, or struck through: the line of text it belongs to.
            y0 -= 26; y1 += 10
        }
        x0 = Math.max(0, x0 - 4); y0 = Math.max(0, y0 - 4); x1 = Math.min(width, x1 + 4); y1 = Math.min(height, y1 + 4)
        box = Qt.rect(x0, y0, x1 - x0, y1 - y0)
        done = true
        if (cfg.anim) lock.start()
        picked(x0, y0, x1 - x0, y1 - y0, "")
    }

    Image { id: shot; anchors.fill: parent; source: snap.full; cache: false; smooth: true }
    Rectangle { anchors.fill: parent; visible: !s.done; color: "#000000"; opacity: .22 * s.k }
    // A band of light runs down the screen once: the screen is listening now.
    Rectangle {
        visible: inn.running
        width: parent.width; height: 260
        y: -260 + (parent.height + 260) * s.k
        opacity: (1 - s.k) * .5
        gradient: Gradient { GradientStop { position: 0; color: "#00ffffff" } GradientStop { position: .8; color: Qt.rgba(1, 1, 1, .5) } GradientStop { position: 1; color: "#00ffffff" } }
    }

    // Everything but the circled part goes dark.
    Item {
        anchors.fill: parent
        visible: s.done
        opacity: s.done ? 1 : 0
        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 260 } }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Qt.rgba(0, 0, 0, .58); strokeColor: "transparent"; fillRule: ShapePath.OddEvenFill
                PathRectangle { width: s.width; height: s.height }
                PathRectangle { x: fr.x; y: fr.y; width: fr.width; height: fr.height; radius: fr.radius }
            }
        }
    }

    // The pen
    Item {
        anchors.fill: parent
        visible: opacity > 0
        opacity: s.done ? 0 : 1
        Behavior on opacity { enabled: cfg.anim && s.done; NumberAnimation { duration: 320 } }
        layer.enabled: s.pts.length > 1
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: s.pal[0]; shadowBlur: 1; blurMax: 40; shadowOpacity: 1; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: "#ffffff"; strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: s.pts } }
        }
    }

    // What was circled
    Rectangle {
        id: fr
        property real grow: 0
        x: s.box.x - grow; y: s.box.y - grow
        width: s.box.width + 2 * grow; height: s.box.height + 2 * grow
        radius: Math.min(16, width / 3, height / 3)
        visible: s.done
        color: "transparent"
        border.width: 2.5
        border.color: circle.st === "think" ? Qt.rgba(1, 1, 1, .55 + .45 * Math.sin(s.t * 5)) : "#ffffff"
        NumberAnimation { id: lock; target: fr; property: "grow"; from: 26; to: 0; duration: 520; easing.type: Easing.OutBack }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: s.done ? Qt.ArrowCursor : Qt.CrossCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: (e) => {
            if (e.button === Qt.RightButton) { if (s.done) s.redo(); else s.leave(); return }
            if (s.done) s.redo()
            s.pts = [Qt.point(e.x, e.y)]; s.drag = true
        }
        onPositionChanged: (e) => {
            if (!s.drag) return
            const l = s.pts[s.pts.length - 1]
            if (Math.abs(e.x - l.x) + Math.abs(e.y - l.y) < 3) return
            s.pts = s.pts.concat([Qt.point(Math.max(0, Math.min(s.width, e.x)), Math.max(0, Math.min(s.height, e.y)))])
        }
        onReleased: (e) => { if (s.drag) s.finish() }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 26 - 60 * (1 - s.k)
        width: tip.implicitWidth + 36
        height: 40
        radius: 20
        color: Qt.rgba(.05, .05, .06, .92)
        opacity: s.drag || s.done ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Row {
            id: tip
            anchors.centerIn: parent
            spacing: 10
            Ico { anchors.verticalCenter: parent.verticalCenter; n: "wand"; s: 16; c: "#ffffff" }
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Circle anything to find out what it is"); font.weight: Font.DemiBold; elide: Text.ElideNone }
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Esc  cancel"); color: Ui.dim; font.pixelSize: 12; elide: Text.ElideNone }
        }
    }

    // The answer, on the side with the most room.
    Item {
        id: card
        readonly property real gap: 16
        readonly property bool toR: s.box.x + s.box.width + gap + width + 12 <= s.width
        readonly property bool toL: !toR && s.box.x - gap - width - 12 >= 0
        readonly property bool below: !toR && !toL && s.box.y + s.box.height + gap + height + 12 <= s.height
        width: Math.min(400, s.width - 24)
        height: body.height + 28
        x: toR ? s.box.x + s.box.width + gap : toL ? s.box.x - gap - width : Math.max(12, Math.min(s.width - width - 12, s.box.x + s.box.width / 2 - width / 2))
        y: toR || toL ? Math.max(12, Math.min(s.height - height - 12, s.box.y + Math.min(0, s.box.height - height) / 2)) : below ? s.box.y + s.box.height + gap : Math.max(12, Math.min(s.height - height - 12, s.box.y - gap - height))
        visible: s.done
        opacity: s.done ? 1 : 0
        scale: s.done ? 1 : .94
        transformOrigin: toR ? Item.Left : toL ? Item.Right : below ? Item.Top : Item.Bottom
        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 240 } }
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
        Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        RectangularShadow { anchors.fill: parent; radius: 20; blur: 50; offset.y: 14; color: Qt.rgba(0, 0, 0, .55) }
        Rectangle { anchors.fill: parent; radius: 20; color: "#0d0d0f"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .1) }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: (e) => e.accepted = true }
        Item {
            anchors.fill: parent
            clip: true
            Column {
                id: body
                x: 18; y: 16
                width: parent.width - 36
                spacing: 10
                Item {
                    width: parent.width; height: Math.max(26, ti.implicitHeight)
                    T { id: ti; width: parent.width - 34; anchors.verticalCenter: parent.verticalCenter; text: circle.title || (circle.st === "think" ? Ui.tr("Looking…") : circle.st === "text" ? Ui.tr("Text in the circle") : circle.st === "no" ? Ui.tr("That did not work") : ""); font.pixelSize: 17; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    Btn { anchors.right: parent.right; anchors.rightMargin: -6; n: "x"; s: 28; i: 11; c: Ui.dim; onTap: s.leave() }
                }
                T { width: parent.width; visible: circle.asks.length > 0; text: circle.asks.length ? circle.asks[circle.asks.length - 1] : ""; color: Ui.dim; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 3 }
                // Lines that wait for the answer
                Column {
                    visible: circle.st === "think"
                    width: parent.width
                    spacing: 9
                    Repeater { model: [1, .92, .6]; Rectangle { required property var modelData; required property int index; width: body.width * modelData; height: 11; radius: 5.5; color: "#26262a"; opacity: .55 + .45 * Math.sin(s.t * 5 - index * .7) } }
                }
                Flickable {
                    id: fk
                    visible: an.text !== ""
                    width: parent.width
                    height: Math.min(an.implicitHeight, s.height * .42)
                    contentHeight: an.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Text {
                        id: an
                        width: fk.width
                        text: circle.st === "text" ? "" : circle.text
                        textFormat: Text.MarkdownText
                        wrapMode: Text.Wrap
                        color: "#e6e6ea"
                        linkColor: Ui.blue
                        font.family: Ui.font
                        font.pixelSize: 14
                        lineHeight: 1.12
                    }
                }
                T { width: parent.width; visible: text !== ""; text: circle.st === "text" ? (circle.words || Ui.tr("No text found in that area")) : circle.msg; color: circle.st === "text" ? "#e6e6ea" : Ui.dim; font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 9 }
                T { width: parent.width; visible: circle.st === "text"; text: circle.msg; color: Ui.dim; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3 }
                Flow {
                    width: parent.width
                    spacing: 6
                    visible: circle.st === "ok" || circle.st === "no" || circle.st === "text"
                    Chip { objectName: "circleKey"; visible: circle.st === "text"; height: 30; sel: true; c: "#f2f2f4"; t: "Add the key"; onTap: circle.setup() }
                    Chip { visible: circle.st === "no"; height: 30; sel: true; c: "#f2f2f4"; t: "Try again"; onTap: circle.again() }
                    Chip { id: cp; property bool ok: false; visible: circle.st === "ok"; height: 30; bg: "#26262a"; t: ok ? "Copied" : "Copy"; onTap: { ok = circle.copy(); ct.restart() } Timer { id: ct; interval: 1400; onTriggered: cp.ok = false } }
                    Chip { id: cw; property bool ok: false; objectName: "circleWords"; visible: circle.words !== ""; height: 30; bg: "#26262a"; t: ok ? "Copied" : "Copy the text"; onTap: { ok = circle.copywords(); cu.restart() } Timer { id: cu; interval: 1400; onTriggered: cw.ok = false } }
                    Chip { visible: circle.st === "ok" && circle.words !== ""; height: 30; bg: "#26262a"; t: "Translate"; onTap: circle.translate() }
                    Chip { visible: circle.st === "ok" || circle.words !== ""; height: 30; bg: "#26262a"; t: "Search the web"; onTap: circle.web() }
                }
                Rectangle {
                    visible: circle.st === "ok"
                    width: parent.width; height: 38; radius: 12
                    color: "#1a1a1d"
                    TextInput {
                        id: mq
                        objectName: "circleAsk"
                        x: 14; width: parent.width - 54
                        anchors.verticalCenter: parent.verticalCenter
                        color: Ui.fg; font.family: Ui.font; font.pixelSize: 13; clip: true; selectByMouse: true; selectionColor: Ui.blue
                        onAccepted: { if (text.trim()) { circle.more(text); text = "" } }
                        Keys.onEscapePressed: { s.forceActiveFocus(); s.redo() }
                        T { visible: !mq.text; text: Ui.tr("Ask more about it"); color: Ui.faint; font.pixelSize: 13 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { mq.forceActiveFocus(); e.accepted = false } }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; n: "send"; s: 30; i: 14; c: mq.text.trim() ? Ui.fg : Ui.faint; onTap: mq.accepted() }
                }
            }
        }
    }
}
