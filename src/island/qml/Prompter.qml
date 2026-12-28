import QtQuick
import "."

// The script on its way past the webcam. The bright line is the one to read.
Item {
    id: q
    readonly property bool on: prompt.on
    readonly property real fs: cfg.psize
    readonly property real lh: Math.round(fs * 1.42)
    readonly property real hh: 26 + lh * 3 + 38
    property real pos: 0
    property int wait: 0
    readonly property real far: Math.max(1, body.height - lh)
    readonly property bool ended: pos >= far - .5
    // With the voice, half of the speed is the one you set and half the one you speak at, so one odd second changes little.
    readonly property bool ear: cfg.pvoice && prompt.hearing === "on"
    readonly property real set_: cfg.pspeed / 60 * body.height / Math.max(1, prompt.count)
    readonly property real own: prompt.rate > 0 ? prompt.rate * body.height / Math.max(1, prompt.syll) : set_
    readonly property real rate: ear ? Math.max(set_ * .55, Math.min(set_ * 1.8, .4 * set_ + .6 * own)) : set_
    // Starts and stops softly instead of jerking at every breath.
    property real go: 0
    focus: root.pkb
    onVisibleChanged: if (visible && root.pkb) forceActiveFocus()
    Connections { target: root; function onPkbChanged() { if (root.pkb) q.forceActiveFocus() } }
    Keys.onPressed: (e) => {
        if (!q.on) return
        e.accepted = true
        if (e.key === Qt.Key_Space) q.press()
        else if (e.key === Qt.Key_Up) q.nudge(-q.lh)
        else if (e.key === Qt.Key_Down) q.nudge(q.lh)
        else if (e.key === Qt.Key_Left) cfg.pspeed = Math.max(60, cfg.pspeed - 10)
        else if (e.key === Qt.Key_Right) cfg.pspeed = Math.min(260, cfg.pspeed + 10)
        else if (e.key === Qt.Key_Home) q.pos = 0
        else if (e.key === Qt.Key_Escape) prompt.end()
        else e.accepted = false
    }
    function press() { if (q.ended) { q.pos = 0; prompt.run(true) } else prompt.run(!prompt.play) }
    readonly property int rest: Math.max(0, Math.round((far - pos) / Math.max(1, rate)))
    onOnChanged: if (on) { pos = 0; go = 0; wait = cfg.pwait ? 3 : 0 } else wait = 0

    function html(t) {
        const e = t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        return e.replace(/\[([^\]\n]*)\]/g, "<font color=\"#6e6e76\">[$1]</font>").trim().replace(/\s*\n\s*/g, "<br>")
    }
    function nudge(d) { pos = Math.max(0, Math.min(far, pos + d)) }

    Timer { interval: 1000; repeat: true; running: q.on && prompt.play && q.wait > 0; onTriggered: q.wait-- }
    FrameAnimation {
        running: q.on && prompt.play && q.wait === 0 && !q.ended
        onTriggered: { const dt = Math.min(.1, frameTime), to = !q.ear || prompt.talking ? 1 : 0; q.go += (to - q.go) * (1 - Math.exp(-dt * (to ? 7 : 5))); q.pos = Math.min(q.far, q.pos + q.rate * q.go * dt) }
    }
    onEndedChanged: if (ended && on) prompt.run(false)

    Item {
        id: win
        x: 26
        y: 18
        width: parent.width - 52
        height: q.lh * 3
        clip: true
        transform: Scale { origin.x: win.width / 2; xScale: cfg.pmirror ? -1 : 1 }
        Text {
            id: body
            y: q.lh * .55 - q.pos
            width: parent.width
            text: q.on ? q.html(prompt.text) : ""
            textFormat: Text.StyledText
            wrapMode: Text.Wrap
            horizontalAlignment: cfg.pleft ? Text.AlignLeft : Text.AlignHCenter
            color: "#ffffff"
            font.pixelSize: q.fs
            font.weight: Font.DemiBold
            lineHeightMode: Text.FixedHeight
            lineHeight: q.lh
            opacity: q.wait > 0 ? .35 : 1
            Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 250 } }
        }
        // Words that were read fade out at the top; the ones further on wait dimmed at the bottom.
        Rectangle { width: parent.width; height: q.lh * .7; gradient: Gradient { GradientStop { position: 0; color: root.themeColors[1] } GradientStop { position: 1; color: Qt.alpha(root.themeColors[1], 0) } } }
        Rectangle { width: parent.width; height: q.lh * 1.35; anchors.bottom: parent.bottom; gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(root.themeColors[1], 0) } GradientStop { position: 1; color: root.themeColors[1] } } }
    }
    MouseArea {
        anchors.fill: win
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: { root.pkb = true; q.press() }
        onWheel: (e) => { if (e.modifiers & Qt.ControlModifier) cfg.pspeed = Math.max(60, Math.min(260, cfg.pspeed + (e.angleDelta.y > 0 ? 10 : -10))); else q.nudge(-e.angleDelta.y / 120 * q.lh) }
    }
    Rectangle {
        anchors.centerIn: win
        width: 58; height: 58; radius: 29
        color: Qt.rgba(.1, .1, .11, .92)
        opacity: q.on && q.wait > 0 ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 180 } }
        T { anchors.centerIn: parent; text: Math.max(1, q.wait); font.pixelSize: 28; font.weight: Font.Bold; elide: Text.ElideNone }
    }
    Item {
        x: 22
        width: parent.width - 44
        height: 30
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 9
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Btn { n: q.ended ? "reset" : prompt.play ? "pause" : "play"; s: 30; i: 14; bg: "#26262a"; onTap: q.press() }
            Rectangle {
                objectName: "promptEar"
                anchors.verticalCenter: parent.verticalCenter
                width: 30; height: 30; radius: 15
                color: q.ear ? Qt.rgba(.65, .55, 1, .16 + .30 * (prompt.talking ? 1 : 0)) : em.containsMouse ? Ui.hov : "transparent"
                Behavior on color { ColorAnimation { duration: 160 } }
                Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: "transparent"; border.width: 1.5; border.color: "#a78bff"; scale: 1 + prompt.level * .28; opacity: q.ear && prompt.talking ? .8 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } Behavior on scale { NumberAnimation { duration: 90 } } }
                Ico { anchors.centerIn: parent; n: cfg.pvoice && prompt.hearing === "no" ? "micoff" : "mic"; s: 14; c: q.ear ? "#c9b6ff" : cfg.pvoice ? Ui.orange : Ui.dim }
                MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfg.pvoice = !cfg.pvoice }
            }
            Btn { n: "minus"; s: 26; i: 12; c: Ui.dim; onTap: cfg.pspeed = Math.max(60, cfg.pspeed - 10) }
            T { anchors.verticalCenter: parent.verticalCenter; width: 82; horizontalAlignment: Text.AlignHCenter; text: cfg.pspeed + Ui.tr(" words/min"); font.pixelSize: 11; color: Ui.dim; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8; elide: Text.ElideNone }
            Btn { n: "plus"; s: 26; i: 12; c: Ui.dim; onTap: cfg.pspeed = Math.min(260, cfg.pspeed + 10) }
        }
        Rectangle {
            id: bar
            x: 208
            width: parent.width - 208 - 168
            anchors.verticalCenter: parent.verticalCenter
            height: 3
            radius: 1.5
            color: Qt.rgba(1, 1, 1, .12)
            Rectangle { height: 3; radius: 1.5; width: parent.width * Math.min(1, q.pos / q.far); color: "#f2f2f4" }
            MouseArea { anchors.fill: parent; anchors.margins: -9; cursorShape: Qt.PointingHandCursor; onPressed: (e) => q.pos = q.far * Math.max(0, Math.min(1, (e.x - 9) / bar.width)); onPositionChanged: (e) => q.pos = q.far * Math.max(0, Math.min(1, (e.x - 9) / bar.width)) }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Ico { visible: cfg.phide; anchors.verticalCenter: parent.verticalCenter; n: prompt.hidden ? "unseen" : "awake"; s: 14; w: 1.9; c: prompt.hidden ? Ui.dim : Ui.orange }
            Item { width: 6; height: 1 }
            T { anchors.verticalCenter: parent.verticalCenter; width: 40; horizontalAlignment: Text.AlignHCenter; text: q.ended ? Ui.tr("Done") : Ui.clock(q.rest); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim; elide: Text.ElideNone }
            Btn { s: 26; n: "smaller"; i: 13; c: Ui.dim; onTap: cfg.psize = Math.max(16, cfg.psize - 2) }
            Btn { s: 26; n: "bigger"; i: 15; c: Ui.dim; onTap: cfg.psize = Math.min(44, cfg.psize + 2) }
            Btn { s: 28; n: "x"; i: 11; c: Ui.dim; onTap: prompt.end() }
        }
    }
}
