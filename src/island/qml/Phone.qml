import QtQuick
import QtQuick.Effects
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property bool lv: link.live
    readonly property color tone: "#30d158"
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"

    component Card: Rectangle {
        radius: 16
        color: r.surf
        border.width: 1
        border.color: r.line
    }

    Card {
        id: lpane
        width: 274
        height: parent.height

        Item {
            anchors.fill: parent
            anchors.margins: 16
            visible: !r.lv
            T { text: Ui.tr("Your phone, as a remote"); font.pixelSize: 15; font.weight: Font.Bold }
            T { y: 22; width: parent.width; text: Ui.tr("No app needed. Scan once, done."); font.pixelSize: 11; color: Ui.faint; wrapMode: Text.WordWrap }
            Grid {
                y: 48
                columns: 2
                columnSpacing: 6
                rowSpacing: 8
                Repeater {
                    model: [["play", "Music & lyrics"], ["mouse", "Trackpad & keys"], ["screen", "Live screen"], ["file", "Send files"], ["clip", "Clipboard"], ["vol", "Windows & sound"], ["apps", "Launch apps"], ["power", "Sleep & power"]]
                    Row {
                        required property var modelData
                        width: (lpane.width - 38) / 2
                        spacing: 7
                        Rectangle { width: 24; height: 24; radius: 6; color: "#161618"; Ico { anchors.centerIn: parent; n: modelData[0]; s: 12; w: 2; c: Ui.dim } }
                        T { width: Math.min(implicitWidth, parent.width - 32); text: Ui.tr(modelData[1]); font.pixelSize: 11; color: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            anchors.margins: 16
            visible: r.lv
            T { text: link.peers.length ? (link.peers.length === 1 ? Ui.tr("1 phone connected") : link.peers.length + Ui.tr(" phones connected")) : Ui.tr("Waiting for your phone"); font.pixelSize: 11; color: Ui.faint }
            Column {
                y: 22
                width: parent.width
                spacing: 8
                Repeater {
                    model: link.peers
                    Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 48
                        radius: 12
                        color: "#161618"
                        Rectangle {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            radius: 8
                            color: "#1a30d158"
                            Ico { anchors.centerIn: parent; n: "phone"; s: 15; w: 1.8; c: r.tone }
                        }
                        Column {
                            x: 50
                            anchors.verticalCenter: parent.verticalCenter
                            T { text: modelData.ua; font.pixelSize: 12; font.weight: Font.DemiBold }
                            T { text: (modelData.bat >= 0 ? modelData.bat + "% battery · " : "") + modelData.ip; font.pixelSize: 11; color: Ui.faint }
                        }
                        Chip { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Ring"; onTap: link.ring() }
                    }
                }
                Rectangle {
                    visible: !link.peers.length
                    width: parent.width
                    height: 48
                    radius: 12
                    color: "#161618"
                    Rectangle {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8
                        height: 8
                        radius: 4
                        color: Ui.orange
                        SequentialAnimation on opacity { running: r.lv && !link.peers.length && r.visible; loops: Animation.Infinite; NumberAnimation { to: .25; duration: 800 } NumberAnimation { to: 1; duration: 800 } }
                    }
                    T { x: 32; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Scan the code with your camera"); font.pixelSize: 12; color: Ui.dim }
                }
            }

            Item {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 40
                width: parent.width
                height: 76
                visible: link.peers.length > 0
                T { text: Ui.cap(Ui.tr("SEND TO PHONE")); font.pixelSize: 11; font.weight: Font.Bold;  color: Ui.faint }
                Rectangle {
                    y: 18
                    width: parent.width
                    height: 34
                    radius: 10
                    color: "#161618"
                    border.width: 1
                    border.color: pti.activeFocus ? "#3a3a40" : "transparent"
                    TextInput {
                        id: pti
                        x: 12
                        width: parent.width - 110
                        anchors.verticalCenter: parent.verticalCenter
                        color: Ui.fg
                        font.pixelSize: 12
                        clip: true
                        selectByMouse: true
                        onActiveFocusChanged: if (activeFocus) root.kb = true
                        onAccepted: if (text.trim()) { link.push(text); text = "" }
                        T { visible: !pti.text; text: Ui.tr("A link or a note…"); color: Ui.faint; font.pixelSize: 12 }
                    }
                    MouseArea { anchors.fill: pti; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; pti.forceActiveFocus(); e.accepted = false } }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: sl.implicitWidth + 22
                        height: 26
                        radius: 8; scale: sm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: sm.containsMouse ? "#ffffff" : "#f2f2f4"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        T { id: sl; anchors.centerIn: parent; text: pti.text.trim() ? Ui.tr("Send") : Ui.tr("Clipboard"); font.pixelSize: 11; font.weight: Font.Bold; color: "#0d0d0f" }
                        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (pti.text.trim()) { link.push(pti.text); pti.text = "" } else link.push((clipb.items.find(x => String(x.t).indexOf("img:") !== 0) || { t: "" }).t) } }
                    }
                }
                T { y: 60; text: Ui.tr("Pops up on the phone with Copy and Open"); font.pixelSize: 11; color: Ui.faint }
            }
        }
    }

    Row {
        x: 16
        y: parent.height - 44
        spacing: 6
        Chip { height: 30; t: "Received files"; onTap: hub.act("phonefiles") }
        Chip { height: 30; t: "Settings"; onTap: hub.act("prefs:phone") }
    }

    Card {
        id: right
        x: lpane.width + 12
        width: parent.width - x
        height: parent.height

        Item {
            id: qrw
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 150
            height: 150
            RectangularShadow { anchors.fill: qb; radius: qb.radius; blur: 36; color: r.tone; opacity: r.lv ? .22 : 0; Behavior on opacity { NumberAnimation { duration: 400 } } }
            Rectangle {
                id: qb
                anchors.fill: parent
                radius: 20
                color: r.lv ? "#ffffff" : "#161618"
                border.width: 1
                border.color: r.lv ? "#ffffff" : r.line
                Behavior on color { ColorAnimation { duration: 260 } }
                Image { anchors.fill: parent; anchors.margins: 12; source: link.qr; visible: r.lv && link.qr !== ""; smooth: false; fillMode: Image.PreserveAspectFit }
                Rectangle {
                    anchors.centerIn: parent
                    visible: r.lv && link.qr !== ""
                    width: 36
                    height: 36
                    radius: 10
                    color: "#ffffff"
                    Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 8; color: "#0d0d0f"; Rectangle { anchors.centerIn: parent; width: 18; height: 6; radius: 3; color: "#ffffff"; Rectangle { x: 12; y: 1.5; width: 3; height: 3; radius: 1.5; color: r.tone } } }
                }
                Column {
                    anchors.centerIn: parent
                    visible: !r.lv
                    spacing: 8
                    Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "qr"; s: 34; w: 1.6; c: "#3a3a40" }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Off"); font.pixelSize: 11; color: Ui.faint; font.weight: Font.DemiBold }
                }
            }
        }

        Item {
            x: qrw.x + qrw.width + 22
            y: 18
            width: parent.width - x - 18
            height: parent.height - 36
            Column {
                width: parent.width
                spacing: 6
                T { width: parent.width; text: r.lv ? Ui.tr("Scan with your phone camera") : Ui.tr("Connect your phone"); font.pixelSize: 15; font.weight: Font.Bold; wrapMode: Text.WordWrap }
                Item {
                    id: pinbox
                    property real now: Date.now() / 1000
                    Timer { interval: 1000; repeat: true; running: link.pincode !== ""; onTriggered: pinbox.now = Date.now() / 1000 }
                    readonly property real lft: Math.max(0, link.pinend - now)
                    visible: r.lv && link.pincode !== "" && lft > 0
                    width: parent.width
                    height: visible ? 78 : 0
                    Row {
                        y: 4
                        spacing: 6
                        Repeater {
                            model: link.pincode.split("")
                            Rectangle {
                                required property string modelData
                                width: Math.min(38, (pinbox.width - 30) / 6)
                                height: 48
                                radius: 12
                                color: "#161618"
                                border.width: 1
                                border.color: Qt.rgba(r.tone.r, r.tone.g, r.tone.b, .55)
                                T { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 26; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                            }
                        }
                    }
                    T { y: 60; width: parent.width; text: Ui.tr("Type this PIN on your phone · ") + Math.floor(pinbox.lft / 60) + ":" + String(Math.floor(pinbox.lft % 60)).padStart(2, "0"); font.pixelSize: 11; color: r.tone; font.features: { "tnum": 1 } }
                }
                T {
                    visible: !pinbox.visible
                    width: parent.width
                    text: r.lv ? Ui.tr("Same Wi‑Fi as this PC. Nothing leaves your network") + (cfg.linkpin !== false ? Ui.tr(", and new phones get a PIN right here.") : ".") : Ui.tr("Turn it on, scan the code, done. The link and code change every time.")
                    font.pixelSize: 11
                    color: Ui.dim
                    wrapMode: Text.WordWrap
                    lineHeight: 1.2
                }
            }
            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: 10
                Row {
                    spacing: 6
                    visible: r.lv
                    Rectangle {
                        height: 22
                        width: pr.implicitWidth + 16
                        radius: 6
                        color: "#161618"
                        Row { id: pr; anchors.centerIn: parent; spacing: 5; Ico { n: "lock"; s: 10; w: 2; c: r.tone; anchors.verticalCenter: parent.verticalCenter } T { text: cfg.linkpin !== false ? Ui.tr("PIN pairing") : Ui.tr("No PIN"); font.pixelSize: 11; color: Ui.dim } }
                    }
                    T { text: link.url.replace(/^http:\/\//, "").replace(/\/[^/]*\/$/, ""); color: Ui.faint; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 } }
                }
                T { text: Ui.tr(link.err); visible: link.err !== ""; color: Ui.red; font.pixelSize: 11; width: parent.width; wrapMode: Text.WordWrap }
                Row {
                    width: parent.width
                    spacing: 6
                    Rectangle {
                        width: tl.implicitWidth + 34
                        height: 34
                        radius: 17; scale: tm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: r.lv ? (tm.containsMouse ? "#26262a" : "#1e1e21") : (tm.containsMouse ? "#3ddc68" : r.tone)
                        Behavior on color { ColorAnimation { duration: 140 } }
                        T { id: tl; anchors.centerIn: parent; text: r.lv ? Ui.tr("Turn off") : Ui.tr("Turn on"); font.pixelSize: 12; font.weight: Font.Bold; color: r.lv ? Ui.fg : "#00210a" }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: link.toggle(!r.lv) }
                    }
                }
            }
        }
    }
}
