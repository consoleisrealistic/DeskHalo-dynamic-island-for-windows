import QtQuick
import "."

// A round logo: a team, a company, a coin or a flag. Letters stand in until the picture is here, or when there is none.
// bg is the colour the logo sits on, "full" when the picture is already round, "crop" when it should be cut round.
Item {
    id: bd
    property string u
    property string bg
    property string t
    property color c: "#26262a"
    property int d: 36
    readonly property bool ok: im.status === Image.Ready
    readonly property bool whole: bg === "full" || bg === "crop"
    width: d
    height: d
    Rectangle { anchors.fill: parent; radius: bd.d / 2; color: !bd.ok ? bd.c : bd.whole ? "transparent" : bd.bg || "#1e1e21"; antialiasing: true }
    T { visible: !bd.ok; anchors.centerIn: parent; width: bd.d - 4; horizontalAlignment: Text.AlignHCenter; text: bd.t.slice(0, 3); font.pixelSize: Math.max(7, bd.d * .32); font.weight: Font.Bold; elide: Text.ElideNone }
    Image {
        id: im
        anchors.fill: parent
        anchors.margins: bd.whole ? 0 : bd.d * .15
        source: bd.u
        sourceSize.width: 160
        fillMode: bd.bg === "crop" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        asynchronous: true
        mipmap: true
        visible: bd.ok && bd.bg !== "crop"
    }
    Loader {
        anchors.fill: parent
        active: bd.bg === "crop" && bd.ok
        sourceComponent: DkClip { radius: bd.d / 2; Image { asynchronous: true; anchors.fill: parent; source: bd.u; sourceSize.width: 160; fillMode: Image.PreserveAspectCrop; mipmap: true } }
    }
}
