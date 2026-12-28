import QtQuick
import "."

Rectangle {
    id: b
    property string ini: "?"
    property color tint: Ui.faint
    property bool live: false
    property color hue: tint
    property real d: 30
    readonly property var logos: ({ "C": "claude", "D": "claude-desktop", "Cx": "codex", "Cu": "cursor", "G": "gemini", "A": "antigravity", "Co": "copilot", "O": "opencode", "Am": "amp", "H": "hermes" })
    readonly property string own: logos[b.ini] || ""
    readonly property bool full: b.own === "codex" || b.own === "gemini"
    readonly property string pic: b.own ? "agents/" + b.own + ".png" : ((typeof crew !== "undefined" && crew.icons[b.ini]) || "")
    width: d
    height: d
    radius: d * .3
    gradient: Gradient {
        GradientStop { position: 0; color: im.status === Image.Ready ? (b.full ? "transparent" : "#26262a") : Qt.lighter(b.tint, 1.15) }
        GradientStop { position: 1; color: im.status === Image.Ready ? (b.full ? "transparent" : "#161618") : Qt.darker(b.tint, 1.35) }
    }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: im.status === Image.Ready && !b.full
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .09)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            opacity: .22
            gradient: Gradient {
                GradientStop { position: 0; color: b.tint }
                GradientStop { position: 1; color: "transparent" }
            }
        }
    }
    Image {
        id: im
        anchors.centerIn: parent
        width: b.full ? parent.width : parent.width * (b.own ? .62 : .58)
        height: width
        source: b.pic
        sourceSize.width: 128
        sourceSize.height: 128
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
    }
    T {
        anchors.centerIn: parent
        visible: im.status !== Image.Ready
        text: b.ini
        color: b.tint.hslLightness > .72 ? "#0d0d0f" : "#ffffff"
        font.pixelSize: b.d * (b.ini.length > 1 ? .36 : .46)
        font.weight: Font.DemiBold
        elide: Text.ElideNone
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: parent.radius + 3
        color: "transparent"
        border.width: 2
        border.color: b.hue
        visible: b.live
        opacity: 0
        SequentialAnimation on opacity {
            running: b.live && b.visible
            loops: Animation.Infinite
            NumberAnimation { from: .9; to: .15; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { from: .15; to: .9; duration: 900; easing.type: Easing.InOutSine }
        }
    }
}
