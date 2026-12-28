import QtQuick
import QtQuick.Effects

// Rounds the corners of whatever is put inside.
Item {
    id: r
    default property alias content: body.data
    property real radius: 26
    Item { id: body; anchors.fill: parent; visible: false; layer.enabled: true }
    Rectangle { id: mask; anchors.fill: parent; radius: r.radius; visible: false; layer.enabled: true }
    MultiEffect { anchors.fill: parent; source: body; maskEnabled: true; maskSource: mask; maskThresholdMin: .5; maskSpreadAtMin: 1 }
}
