import QtQuick
import "."

// Donations. Every wallet is listed here and nowhere else.
Column {
    id: r
    property int qv: 0
    Connections { target: hub; function onQrrev() { r.qv++ } }
    property real room: 780
    property int at: 0
    readonly property bool tight: room < 620
    // coin, name, network, address, icon of the network when the coin runs on another one
    readonly property var all: [
        ["btc", "Bitcoin", "Bitcoin", "16qJusAvdstE3LHW2rtQZejDY1dabJb4vS", "", "BTC"],
        ["eth", "Ethereum", "Ethereum", "0xe32d2def7677c55457a1c2f4b4f3ce69fd817d88", "", "ETH"],
        ["usdt", "Tether", "TRON (TRC20)", "TQdz7CZ64mPcALcPeZCRBC21PRf44BHrCh", "trx", "USDT"],
        ["usdt", "Tether", "BNB Smart Chain (BEP20)", "0xe32d2def7677c55457a1c2f4b4f3ce69fd817d88", "bnb", "USDT"],
        ["sol", "Solana", "Solana", "6apxUkdtjam2YfJoJA26i3rz6vSWwyhuNMUU4kYY3ZTA", "", "SOL"],
        ["ltc", "Litecoin", "Litecoin", "Lc2A7pjGafv74CEmW3Yegc4SBgMs4JjZAw", "", "LTC"]
    ]
    readonly property var cur: all[at]
    readonly property bool motion: cfg.anim
    property bool copied: false
    function pick(i) { if (i === at) return; at = i; copied = false; if (motion) swap.restart() }
    function img(k) { return Qt.resolvedUrl("../assets/coins/" + k + ".png") }
    width: room
    spacing: 12

    component Coin: Item {
        id: co
        property var m
        property int d: 36
        property color ring: "#1e1e21"
        width: d
        height: d
        Image { asynchronous: true; anchors.fill: parent; source: r.img(co.m[0]); sourceSize.width: 72; mipmap: true }
        Rectangle {
            visible: co.m[4] !== ""
            x: parent.width - width * .72; y: x
            width: co.d * .5; height: width; radius: width / 2
            color: co.ring
            Behavior on color { enabled: r.motion; ColorAnimation { duration: 160 } }
            Image { asynchronous: true; anchors.fill: parent; anchors.margins: 2; source: co.m[4] ? r.img(co.m[4]) : ""; sourceSize.width: 72; mipmap: true }
        }
    }

    T { width: parent.width; bottomPadding: 6; leftPadding: 4; text: Ui.tr("DeskHalo is made by one person. If it helps you, a small tip keeps new features coming."); font.pixelSize: 12; color: Ui.dim; wrapMode: Text.WordWrap; lineHeight: 1.15 }

    Grid {
        columns: r.tight ? 2 : 3
        spacing: 10
        Repeater {
            model: r.all
            Rectangle {
                id: ti
                required property var modelData
                required property int index
                readonly property bool on: r.at === index
                objectName: "coin" + index
                width: (r.width - (r.tight ? 10 : 20)) / (r.tight ? 2 : 3)
                height: 64
                radius: 16
                color: on ? "#2a2a2e" : tm.containsMouse ? "#242427" : "#1e1e21"
                border.width: on ? 2 : 0
                border.color: "#f2f2f4"
                scale: tm.pressed ? .98 : 1
                Behavior on color { enabled: r.motion; ColorAnimation { duration: 160 } }
                Behavior on scale { enabled: r.motion; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Coin { x: 14; y: 14; m: ti.modelData; ring: ti.color }
                T { x: 62; y: 14; width: parent.width - 74; text: ti.modelData[4] ? ti.modelData[5] : ti.modelData[1]; font.pixelSize: 13; font.weight: Font.DemiBold }
                T { x: 62; y: 34; width: parent.width - 74; text: ti.modelData[4] ? ti.modelData[2] : ti.modelData[5]; font.pixelSize: 11; color: Ui.dim }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.pick(ti.index) }
            }
        }
    }

    Rectangle {
        width: parent.width
        height: r.tight ? 232 + info.implicitHeight + 24 : 232
        radius: 16
        color: "#1e1e21"
        Item {
            id: body
            anchors.fill: parent
            ParallelAnimation {
                id: swap
                NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
                NumberAnimation { target: qrb; property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic }
            }
            Rectangle {
                id: qrb
                x: 20; y: 20; width: 192; height: 192; radius: 14
                color: "#ffffff"
                Image { objectName: "giveQr"; anchors.fill: parent; anchors.margins: 8; source: hub.qr(r.cur[3], r.qv); sourceSize.width: 528; sourceSize.height: 528; smooth: true; mipmap: true }
                Rectangle { anchors.centerIn: parent; width: 42; height: 42; radius: 21; color: "#ffffff"; Coin { anchors.centerIn: parent; d: 34; m: r.cur; ring: "#ffffff" } }
            }
            Column {
                id: info
                x: r.tight ? 20 : 236
                y: r.tight ? 232 : (232 - implicitHeight) / 2
                width: parent.width - x - 24
                spacing: 6
                T { width: parent.width; text: r.cur[1] + " · " + r.cur[5]; font.pixelSize: 17; font.weight: Font.Bold }
                T { width: parent.width; text: Ui.tr("Network: ") + r.cur[2]; font.pixelSize: 12; color: Ui.dim }
                Rectangle {
                    width: parent.width
                    height: ad.implicitHeight + 24
                    radius: 10
                    color: "#121214"
                    T { id: ad; objectName: "giveAddress"; x: 14; y: 12; width: parent.width - 28; text: r.cur[3]; font.family: "Consolas"; font.pixelSize: 13; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone; lineHeight: 1.15 }
                }
                Item { width: 1; height: 2 }
                Chip {
                    objectName: "giveCopy"
                    height: 34; pad: 32
                    bg: "#26262a"
                    sel: !r.copied
                    c: r.copied ? Ui.green : "#f2f2f4"
                    t: r.copied ? Ui.tr("Copied") + "  ✓" : Ui.tr("Copy address")
                    onTap: { hub.copytext(r.cur[3]); r.copied = true; back.restart() }
                    Timer { id: back; interval: 2200; onTriggered: r.copied = false }
                }
                T { width: parent.width; topPadding: 4; text: Ui.tr("Send only {coin} on this network. Anything else sent here is lost.").replace("{coin}", r.cur[5]); font.pixelSize: 11; color: "#ffb340"; wrapMode: Text.WordWrap }
            }
        }
    }
}
