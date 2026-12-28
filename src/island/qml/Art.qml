import QtQuick
import QtQuick.Effects
import QtQuick.Window
import "."

Item {
    id: r
    property string src
    property real rad: 8
    property real ico: 16

    Rectangle {
        anchors.fill: parent
        radius: r.rad
        color: Ui.card
        visible: im.status !== Image.Ready
        Ico { anchors.centerIn: parent; n: "note"; s: r.ico; c: Ui.dim }
    }
    Image {
        id: im
        anchors.fill: parent
        source: r.src
        visible: false
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: Math.max(256, Math.ceil(r.width * Screen.devicePixelRatio * 2))
        sourceSize.height: Math.max(256, Math.ceil(r.height * Screen.devicePixelRatio * 2))
        asynchronous: true
        smooth: true
        mipmap: false
    }
    Rectangle { id: mk; anchors.fill: parent; radius: r.rad; visible: false; layer.enabled: true; layer.smooth: true }
    MultiEffect {
        anchors.fill: parent
        source: im
        visible: im.status === Image.Ready
        layer.enabled: false
        maskEnabled: true
        maskSource: mk
        maskThresholdMin: .5
        maskSpreadAtMin: 1
    }
}
