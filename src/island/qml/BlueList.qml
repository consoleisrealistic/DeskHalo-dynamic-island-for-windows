import QtQuick
import "."

// Paired Bluetooth devices over the Controls page.
Rectangle {
    id: r
    property bool on: false
    signal shut()
    radius: 16
    color: "#0d0d0f"
    border.width: 1
    border.color: "#1e1e21"
    opacity: on ? 1 : 0
    visible: opacity > 0
    scale: on ? 1 : .98
    Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 160 } }
    Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    onOnChanged: if (on) blue.look()
    MouseArea { anchors.fill: parent }
    Ico { x: 18; y: 18; n: "bt"; s: 16; w: 2; c: Ui.blue }
    T { x: 44; y: 15; text: Ui.tr("Bluetooth devices"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 4
        Chip { anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Add a device"; bg: "#1e1e21"; onTap: blue.settings() }
        Btn { id: rl; n: "sync"; s: 30; i: 13; c: blue.busy ? Ui.blue : Ui.dim; onTap: blue.look(); RotationAnimation on rotation { running: blue.busy && cfg.anim; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onRunningChanged: if (!running) rl.rotation = 0 } }
        Btn { objectName: "blueClose"; n: "x"; s: 30; i: 12; c: Ui.dim; onTap: r.shut() }
    }
    ListView {
        id: ls
        x: 10; y: 50
        width: parent.width - 20
        height: parent.height - y - 8
        visible: count > 0
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: blue.rows
        delegate: Rectangle {
            id: d
            required property var modelData
            readonly property bool wait: blue.wait === modelData.id
            width: ls.width
            height: 48
            radius: 12
            color: dh.hovered ? "#161618" : "transparent"
            HoverHandler { id: dh }
            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: d.modelData.on ? Ui.blue : "#1e1e21"; Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 200 } } Ico { anchors.centerIn: parent; n: d.modelData.ic; s: 15; w: 1.9; c: d.modelData.on ? "#ffffff" : Ui.dim } }
            T { x: 52; y: 7; width: parent.width - 52 - 210; text: d.modelData.n; font.pixelSize: 13; font.weight: Font.DemiBold; textFormat: Text.PlainText }
            T { x: 52; y: 25; width: parent.width - 52 - 210; text: d.wait ? Ui.tr(d.modelData.on ? "Disconnecting…" : "Connecting…") : d.modelData.on ? Ui.tr("Connected") : d.modelData.audio ? Ui.tr("Not connected") : Ui.tr("Connects by itself when you switch it on"); font.pixelSize: 11; color: d.modelData.on ? Ui.green : Ui.dim }
            Row {
                visible: d.modelData.b >= 0
                anchors.right: parent.right; anchors.rightMargin: d.modelData.audio ? 118 : 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                readonly property color c: d.modelData.b <= 20 ? "#ff453a" : Ui.green
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 26; height: 12; radius: 4; color: "transparent"; border.width: 1; border.color: Ui.dim; Rectangle { x: 2; y: 2; height: 8; radius: 2; width: Math.max(2, 22 * d.modelData.b / 100); color: parent.parent.c } }
                T { anchors.verticalCenter: parent.verticalCenter; text: d.modelData.b + "%"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
            }
            Chip { visible: d.modelData.audio; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; height: 30; width: 100; enabled: blue.wait === ""; opacity: enabled || d.wait ? 1 : .5; bg: "#1e1e21"; sel: !d.modelData.on; c: Ui.fg; fs: 11; t: d.wait ? "…" : d.modelData.on ? "Disconnect" : "Connect"; onTap: blue.tog(d.modelData.id) }
        }
    }
    Column {
        visible: !ls.count
        anchors.centerIn: parent
        spacing: 5
        T { anchors.horizontalCenter: parent.horizontalCenter; text: blue.busy || !blue.known ? Ui.tr("Looking for your devices…") : Ui.tr("No paired devices"); font.pixelSize: 14; font.weight: Font.DemiBold }
        T { visible: blue.known && !blue.busy; anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Pair one in Windows once and it shows up here"); font.pixelSize: 12; color: Ui.dim }
    }
}
