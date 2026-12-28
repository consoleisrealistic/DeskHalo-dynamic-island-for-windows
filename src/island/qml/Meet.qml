import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property real t: root.now.getTime() / 1000
    readonly property var tone: ({ gmeet: "#30d158", zoom: "#0a84ff", teams: "#7b83eb" })
    function until(s, e) {
        var d = s - t
        if (d <= 0) return t < e ? "now" : "ended"
        if (d < 3600) return "in " + Math.max(1, Math.round(d / 60)) + Ui.tr(" min")
        if (d < 86400) return "in " + Math.floor(d / 3600) + " h " + Math.floor(d % 3600 / 60) + " m"
        return "in " + Math.floor(d / 86400) + " d"
    }

    T { y: 8; text: Ui.tr("Meetings"); font.pixelSize: 14; font.weight: Font.DemiBold }
    T { x: 84; y: 10; width: parent.width - 180; text: Ui.tr(meet.msg); color: Ui.orange; font.pixelSize: 11 }
    Btn { anchors.right: parent.right; n: "reset"; bg: Ui.card; c: Ui.dim; dis: !meet.linked; onTap: meet.refresh() }

    Rectangle {
        y: 44
        width: parent.width
        height: 38
        radius: 12
        color: "#0c2a14"
        visible: meet.live !== ""
        Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: "cam"; s: 16; c: Ui.green }
        T { x: 38; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("In meeting  ·  ") + Ui.clock(Math.max(0, r.t - meet.since)); color: Ui.green; font.weight: Font.DemiBold }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Chip { t: "Return"; height: 26; bg: Ui.hov; onTap: meet.join(meet.live) }
            Chip { t: "Done"; height: 26; bg: Ui.hov; c: Ui.dim; onTap: meet.hang() }
        }
    }

    ListView {
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
        remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
        displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
        id: lv
        y: meet.live !== "" ? 88 : 44
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 4
        model: meet.items
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property string eta: r.until(modelData.s, modelData.e)
            width: lv.width
            height: 48
            radius: 12
            color: Ui.card
            Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 26; radius: 2; color: r.tone[row.modelData.plat] || Ui.faint }
            T { x: 24; y: 7; width: parent.width - 24 - 170; text: row.modelData.t; font.weight: Font.DemiBold }
            T { x: 24; y: 26; width: parent.width - 24 - 170; text: row.modelData.w + (row.modelData.pn ? "  ·  " + row.modelData.pn : "") + (row.modelData.who ? "  ·  " + row.modelData.who : "") + (row.modelData.n ? "  ·  " + row.modelData.n + Ui.tr(" people") : ""); color: Ui.dim; font.pixelSize: 11 }
            T { anchors.right: jb.visible ? jb.left : parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: row.eta; color: row.eta === "now" ? Ui.green : row.eta.indexOf("min") > 0 ? Ui.orange : Ui.dim; font.pixelSize: 12; font.weight: Font.DemiBold }
            Chip { id: jb; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; height: 28; t: "Join"; visible: row.modelData.url !== ""; c: Ui.green; sel: true; onTap: meet.join(row.modelData.id) }
        }
    }
    Column {
        anchors.centerIn: lv
        visible: meet.items.length === 0
        spacing: 8
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "cam"; s: 26; c: Ui.faint }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: !meet.linked ? Ui.tr("Connect Google Calendar in Settings › Connect") : meet.busy ? Ui.tr("Syncing…") : Ui.tr("Nothing in the next 7 days"); color: Ui.dim }
    }
}
