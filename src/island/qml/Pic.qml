import QtQuick
import "."

// A picture with round corners that fades in once it is there.
DkClip {
    id: p
    property alias src: im.source
    property real rad: 12
    radius: rad
    opacity: im.status === Image.Ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 240 } }
    Image { id: im; anchors.fill: parent; sourceSize.width: 360; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
}
