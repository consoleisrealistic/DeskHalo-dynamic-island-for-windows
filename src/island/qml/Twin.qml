import QtQuick
import QtQuick.Effects
import "."

// The second thing going on, in its own small bubble next to the pill. A click swaps the two.
Item {
    id: b
    property string kind: ""
    property string shown: ""
    property bool on: false
    property real d: 34
    property bool west: false
    onKindChanged: if (kind !== "") shown = kind
    Component.onCompleted: shown = kind
    width: d
    height: d
    property real out: on ? 1 : 0
    Behavior on out { enabled: cfg.anim && !root.calm; SpringAnimation { spring: 4.2; damping: .34; epsilon: .002 } }
    visible: out > .02
    enabled: on
    property real push: tm.pressed ? .92 : tm.containsMouse ? 1.07 : 1
    Behavior on push { enabled: cfg.anim; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    scale: (.35 + .65 * Math.max(0, Math.min(1.06, out))) * push
    opacity: Math.min(1, out * 2)

    component Face: Item {
        property string k
        anchors.fill: parent
        opacity: b.shown === k ? 1 : 0
        scale: b.shown === k ? 1 : .6
        visible: opacity > 0
        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 160 } }
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: cfg.theme >= 6 ? root.themeColors[1] : root.skin
        border.width: cfg.line ? 1 : 0
        border.color: cfg.theme >= 6 ? Qt.alpha(root.accent, .42) : Qt.rgba(1, 1, 1, .1)
    }
    Face {
        k: "media"
        Art { anchors.fill: parent; anchors.margins: 4; rad: width / 2; ico: 12; src: media.art; rotation: spin.r
            QtObject { id: spin; property real r: 0 }
            NumberAnimation { target: spin; property: "r"; from: 0; to: 360; duration: 9000; loops: Animation.Infinite; running: b.on && b.shown === "media" && media.play && cfg.anim && root.pace !== 2 }
        }
    }
    Face {
        k: "timer"
        Ring { anchors.fill: parent; anchors.margins: 3; w: 2.4; c: tmr.run ? Ui.orange : Ui.dim; v: tmr.mode === "down" ? tmr.val / Math.max(1, tmr.total) : 1 }
        T { anchors.centerIn: parent; text: tmr.val >= 3600 ? Math.floor(tmr.val / 3600) + "h" : tmr.val >= 60 ? Math.ceil(tmr.val / 60) + "m" : Math.floor(tmr.val); font.pixelSize: 10; font.weight: Font.Bold; color: Ui.orange; elide: Text.ElideNone }
    }
    Face {
        k: "focus"
        readonly property color c: live.focus.ph === "focus" ? "#bf5af2" : "#30d158"
        Ring { anchors.fill: parent; anchors.margins: 3; w: 2.4; c: parent.c; v: live.focus.total ? live.focus.left / live.focus.total : 0 }
        T { anchors.centerIn: parent; text: Math.ceil((live.focus.left || 0) / 60); font.pixelSize: 11; font.weight: Font.Bold; color: parent.c; elide: Text.ElideNone }
    }
    Face {
        k: "call"
        Rectangle { anchors.fill: parent; anchors.margins: 5; radius: width / 2; color: vol.mic ? "#3a1210" : "#0f3319" }
        Ico { anchors.centerIn: parent; n: vol.mic ? "micoff" : "call"; s: 14; w: 2.1; c: vol.mic ? Ui.red : Ui.green }
    }
    Face {
        k: "voice"
        Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: "#ff375f"
            SequentialAnimation on opacity { running: b.on && b.shown === "voice"; loops: Animation.Infinite; NumberAnimation { to: .35; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
        }
    }
    Face { k: "agent"; Bot { anchors.centerIn: parent; d: 22; ini: crew.top.ini || "?"; tint: crew.top.tint || "#888"; live: true; hue: crew.top.hue || Ui.blue } }
    Face {
        k: "dl"
        Ring { id: dr; anchors.fill: parent; anchors.margins: 3; w: 2.4; c: Ui.blue; v: .28
            NumberAnimation on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: b.on && b.shown === "dl" }
        }
        Ico { anchors.centerIn: parent; n: "down"; s: 13; w: 2.3; c: Ui.blue }
    }
    Face {
        k: "score"
        T { anchors.centerIn: parent; width: 28; horizontalAlignment: Text.AlignHCenter; text: String(live.pinned.sa || "–").split("/")[0] + "·" + String(live.pinned.sb || "–").split("/")[0]; font.pixelSize: 10; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 7; font.weight: Font.Bold; elide: Text.ElideNone }
    }
    Face {
        k: "flight"
        Ring { anchors.fill: parent; anchors.margins: 3; w: 2.4; c: "#64d2ff"; v: fly.top.pct || 0 }
        Ico { anchors.centerIn: parent; n: "fly"; s: 14; w: 1.8; c: "#64d2ff"; rotation: 90 }
    }
    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.lead = b.kind }
}
