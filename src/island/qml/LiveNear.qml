import QtQuick
import "."

// Other PCs with DeskHalo on the same Wi-Fi, found by a sweeping radar.
Item {
    id: r
    readonly property bool on: cfg.lnear
    readonly property var peers: live.peers

    Rectangle {
        id: sky
        width: parent.height
        height: parent.height
        radius: 24
        color: li.surf
        clip: true
        Repeater { model: 3; Rectangle { required property int index; anchors.centerIn: parent; width: 90 + index * 78; height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .12 - index * .03) } }
        Repeater {
            model: 2
            Rectangle {
                id: wave
                required property int index
                anchors.centerIn: parent
                width: 246; height: 246; radius: 123
                color: "transparent"
                border.width: 2
                border.color: li.tint
                opacity: 0
                SequentialAnimation {
                    running: r.on && li.motion && wave.visible
                    loops: Animation.Infinite
                    PauseAnimation { duration: wave.index * 1500 }
                    ParallelAnimation { NumberAnimation { target: wave; property: "scale"; from: .2; to: 1; duration: 3000; easing.type: Easing.OutCubic } NumberAnimation { target: wave; property: "opacity"; from: .7; to: 0; duration: 3000 } }
                    PauseAnimation { duration: (1 - wave.index) * 1500 }
                }
            }
        }
        Rectangle { anchors.centerIn: parent; width: 54; height: 54; radius: 27; color: r.on ? li.tint : li.high; Behavior on color { enabled: li.motion; ColorAnimation { duration: 240 } } Ico { anchors.centerIn: parent; n: "screen"; s: 24; w: 1.8; c: r.on ? li.ink : Ui.dim } }
        Repeater {
            model: r.peers
            Item {
                id: pe
                required property var modelData
                required property int index
                readonly property real a: (index * 137.5 - 50) * Math.PI / 180
                x: sky.width / 2 + Math.cos(a) * (84 + index % 2 * 18) - 22
                y: sky.height / 2 + Math.sin(a) * (84 + index % 2 * 18) - 22
                width: 44; height: 44
                scale: 0
                Component.onCompleted: li.motion ? arrive.start() : scale = 1
                NumberAnimation { id: arrive; target: pe; property: "scale"; from: 0; to: 1; duration: 480; easing.type: Easing.OutBack }
                Rectangle { anchors.fill: parent; radius: 22; color: li.hue(pe.modelData.n); T { anchors.centerIn: parent; text: pe.modelData.n.slice(0, 1).toUpperCase(); font.pixelSize: 18; font.weight: Font.Bold; elide: Text.ElideNone } }
            }
        }
    }
    Item {
        x: sky.width + 24
        width: parent.width - x
        height: parent.height
        T { y: 4; width: parent.width; text: Ui.tr(r.on ? (r.peers.length ? "Ready to send" : "Looking for nearby PCs…") : "Nearby share is off"); font.pixelSize: 20; font.weight: Font.Bold }
        T { y: 32; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; font.pixelSize: 13; color: Ui.dim; text: r.on ? Ui.tr("Sends your Shelf (") + shelf.items.length + (shelf.items.length === 1 ? Ui.tr(" item") : Ui.tr(" items")) + Ui.tr(") to another PC on this Wi‑Fi") : Ui.tr("Find other PCs running DeskHalo on this Wi‑Fi and send them files") }
        LiveGo { visible: !r.on; y: 78; t: "Turn on"; onTap: cfg.lnear = true }
        T { visible: r.on && !r.peers.length; y: 78; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; text: Ui.tr("Open DeskHalo on another PC on the same Wi‑Fi."); font.pixelSize: 13; color: Ui.dim }
        ListView {
            id: nl
            visible: count > 0
            y: 78
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: r.on ? r.peers : []
            delegate: Rectangle {
                id: nd
                required property var modelData
                width: nl.width; height: 56; radius: 14
                color: li.surf
                Rectangle { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: li.hue(nd.modelData.n); T { anchors.centerIn: parent; text: nd.modelData.n.slice(0, 1).toUpperCase(); font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone } }
                T { x: 56; y: 11; width: parent.width - 150; text: nd.modelData.n; font.pixelSize: 13; font.weight: Font.DemiBold }
                T { x: 56; y: 30; width: parent.width - 150; text: nd.modelData.ip; font.pixelSize: 11; color: Ui.dim }
                LiveGo { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; height: 32; t: "Send"; onTap: live.send(nd.modelData.id) }
            }
        }
    }
}
