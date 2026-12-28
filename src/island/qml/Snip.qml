import QtQuick
import QtQuick.Effects
import "."

Item {
    id: s
    signal picked(real x, real y, real w, real h, string n)
    signal quit()
    focus: true
    property point a: Qt.point(0, 0)
    property point b: Qt.point(0, 0)
    property point m: Qt.point(-1, -1)
    property bool drag: false
    property bool moved: false
    property bool done: false
    property real t: 0
    readonly property real dpr: snap.iw > 0 ? 1 : 1
    readonly property real px: shot.sourceSize.width > 0 ? shot.sourceSize.width / width : 1
    readonly property rect sel: Qt.rect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(b.x - a.x), Math.abs(b.y - a.y))
    readonly property var hit: {
        if (drag || m.x < 0) return null
        for (var i = 0; i < wins.length; i++) { var w = wins[i]; if (m.x >= w.x && m.x <= w.x + w.w && m.y >= w.y && m.y <= w.y + w.h) return w }
        return null
    }
    readonly property rect box: drag && moved ? sel : hit ? Qt.rect(hit.x, hit.y, hit.w, hit.h) : Qt.rect(0, 0, 0, 0)
    readonly property bool has: box.width > 0
    Component.onCompleted: forceActiveFocus()
    FrameAnimation { running: true; onTriggered: s.t += frameTime }
    function finish(r, n) { if (done) return; done = true; out.start(); fin.r = r; fin.n = n }
    Keys.onEscapePressed: quit()
    Keys.onPressed: (e) => {
        if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { finish(e.key === Qt.Key_Space ? Qt.rect(0, 0, width, height) : has ? box : Qt.rect(0, 0, width, height), ""); e.accepted = true }
    }
    QtObject { id: fin; property rect r; property string n }
    SequentialAnimation {
        id: out
        NumberAnimation { target: flash; property: "opacity"; from: 0; to: .55; duration: 70 }
        NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 120 }
        ScriptAction { script: s.picked(fin.r.x, fin.r.y, fin.r.width, fin.r.height, fin.n) }
    }

    Image { id: shot; anchors.fill: parent; source: snap.full; cache: false; smooth: true; mipmap: false }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: s.has ? 0 : .42; Behavior on opacity { NumberAnimation { duration: 140 } } }
    Item {
        anchors.fill: parent
        visible: s.has
        Rectangle { x: 0; y: 0; width: parent.width; height: s.box.y; color: "#000000"; opacity: .5 }
        Rectangle { x: 0; y: s.box.y + s.box.height; width: parent.width; height: parent.height - y; color: "#000000"; opacity: .5 }
        Rectangle { x: 0; y: s.box.y; width: s.box.x; height: s.box.height; color: "#000000"; opacity: .5 }
        Rectangle { x: s.box.x + s.box.width; y: s.box.y; width: parent.width - x; height: s.box.height; color: "#000000"; opacity: .5 }
    }
    Rectangle {
        x: s.box.x - 1
        y: s.box.y - 1
        width: s.box.width + 2
        height: s.box.height + 2
        visible: s.has
        color: "transparent"
        border.width: 2
        border.color: s.drag ? "#ffffff" : "#0a84ff"
        radius: s.drag ? 0 : 6
        Behavior on x { enabled: !s.drag; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !s.drag; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: !s.drag; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: !s.drag; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: 4; border.color: s.drag ? "#ffffff" : "#0a84ff"; opacity: .22 }
        Repeater {
            model: s.drag ? 4 : 0
            Rectangle {
                required property int index
                x: (index % 2 ? parent.width : 0) - 5
                y: (index > 1 ? parent.height : 0) - 5
                width: 10
                height: 10
                radius: 5
                color: "#ffffff"
                border.width: 2
                border.color: "#0a84ff"
            }
        }
    }
    Rectangle {
        visible: s.has
        readonly property bool up: s.box.y > 40
        x: Math.min(s.width - width - 8, Math.max(8, s.box.x))
        y: up ? s.box.y - height - 8 : Math.min(s.height - height - 8, s.box.y + s.box.height + 8)
        width: lbl.implicitWidth + 20
        height: 26
        radius: 13
        color: Qt.rgba(0, 0, 0, .78)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .16)
        T {
            id: lbl
            anchors.centerIn: parent
            text: Math.round(s.box.width * s.px) + " × " + Math.round(s.box.height * s.px) + (!s.drag && s.hit && s.hit.n ? "   " + s.hit.n : "")
            width: Math.min(implicitWidth, 420)
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
    Rectangle { visible: !s.drag && s.m.x >= 0; x: s.m.x; width: 1; height: parent.height; color: "#ffffff"; opacity: .35 }
    Rectangle { visible: !s.drag && s.m.x >= 0; y: s.m.y; width: parent.width; height: 1; color: "#ffffff"; opacity: .35 }

    Item {
        id: loupe
        visible: s.m.x >= 0
        readonly property real z8: 9
        readonly property real side: 132
        x: s.m.x + 24 + side > s.width ? s.m.x - side - 24 : s.m.x + 24
        y: s.m.y + 24 + side + 30 > s.height ? s.m.y - side - 54 : s.m.y + 24
        width: side
        height: side + 28
        RectangularShadow { anchors.fill: lp; radius: 14; blur: 30; color: "#000000"; opacity: .7 }
        Rectangle {
            id: lp
            width: loupe.side
            height: loupe.side
            radius: 14
            color: "#000000"
            clip: true
            ShaderEffectSource {
                anchors.fill: parent
                sourceItem: shot
                smooth: false
                live: true
                sourceRect: Qt.rect(s.m.x - loupe.side / loupe.z8 / 2, s.m.y - loupe.side / loupe.z8 / 2, loupe.side / loupe.z8, loupe.side / loupe.z8)
                textureSize: Qt.size(Math.round(loupe.side / loupe.z8 * s.px), Math.round(loupe.side / loupe.z8 * s.px))
            }
            Rectangle { anchors.centerIn: parent; width: loupe.z8; height: loupe.z8; color: "transparent"; border.width: 1.5; border.color: "#ffffff" }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 1; height: parent.height; color: "#0a84ff"; opacity: .5 }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; height: 1; width: parent.width; color: "#0a84ff"; opacity: .5 }
            Rectangle { anchors.fill: parent; radius: 14; color: "transparent"; border.width: 1.5; border.color: Qt.rgba(1, 1, 1, .5) }
        }
        Rectangle {
            y: loupe.side + 4
            width: loupe.side
            height: 22
            radius: 11
            color: Qt.rgba(0, 0, 0, .78)
            T { anchors.centerIn: parent; text: Math.round(s.m.x * s.px) + ", " + Math.round(s.m.y * s.px); font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 26
        width: tip.implicitWidth + 36
        height: 40
        radius: 20
        color: Qt.rgba(.05, .05, .07, .86)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .14)
        opacity: s.drag ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Row {
            id: tip
            anchors.centerIn: parent
            spacing: 10
            Ico { anchors.verticalCenter: parent.verticalCenter; n: mode === "window" ? "win" : mode === "ocr" ? "scan" : "region"; s: 16; c: "#0a84ff" }
            T { anchors.verticalCenter: parent.verticalCenter; text: mode === "window" ? Ui.tr("Click a window") : mode === "ocr" ? Ui.tr("Drag over the text to copy, or click a window") : Ui.tr("Drag to select, or click a window"); font.weight: Font.DemiBold; elide: Text.ElideNone }
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Space  full screen     Esc  cancel"); color: Ui.dim; font.pixelSize: 12; elide: Text.ElideNone }
        }
    }
    Rectangle { id: flash; anchors.fill: parent; color: "#ffffff"; opacity: 0 }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPositionChanged: (e) => {
            s.m = Qt.point(e.x, e.y)
            if (s.drag) { s.b = Qt.point(Math.max(0, Math.min(s.width, e.x)), Math.max(0, Math.min(s.height, e.y))); if (Math.abs(s.b.x - s.a.x) + Math.abs(s.b.y - s.a.y) > 6 && mode !== "window" && mode !== "recwin") s.moved = true }
        }
        onExited: s.m = Qt.point(-1, -1)
        onPressed: (e) => { if (e.button === Qt.RightButton) { s.quit(); return } s.a = Qt.point(e.x, e.y); s.b = s.a; s.drag = true; s.moved = false }
        onReleased: (e) => {
            if (e.button !== Qt.LeftButton) return
            var w = s.hit
            s.drag = false
            if (s.moved && s.sel.width > 3 && s.sel.height > 3) s.finish(s.sel, "")
            else {
                var h = null
                for (var i = 0; i < wins.length; i++) { var q = wins[i]; if (e.x >= q.x && e.x <= q.x + q.w && e.y >= q.y && e.y <= q.y + q.h) { h = q; break } }
                if (h) s.finish(Qt.rect(h.x, h.y, h.w, h.h), h.n)
                else if (mode === "window" || mode === "recwin") s.finish(Qt.rect(0, 0, s.width, s.height), "")
            }
            s.moved = false
        }
    }
}
