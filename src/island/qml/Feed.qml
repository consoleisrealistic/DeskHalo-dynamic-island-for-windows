import QtQuick
import QtQuick.Effects
import "."

// Notifications, one card per app, the newest app first.
Item {
    id: r
    anchors.fill: parent
    property var wide: ({})
    readonly property var groups: {
        const seen = {}, out = []
        hub.feed.forEach(x => {
            const k = x.a || "?"
            if (!seen[k]) { seen[k] = { a: k, ic: x.ic || "", rows: [] }; out.push(seen[k]) }
            if (!seen[k].ic && x.ic) seen[k].ic = x.ic
            seen[k].rows.push(x)
        })
        return out
    }
    function flip(a) { const w = Object.assign({}, wide); w[a] = !w[a]; wide = w }
    function hue(s) { return Qt.hsla((String(s || "").split("").reduce((a, c) => a + c.charCodeAt(0), 0) % 360) / 360, .5, .42, 1) }

    Row {
        x: 2
        y: 4
        spacing: 8
        T { text: Ui.tr("Notifications"); font.pixelSize: 17; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
        T { visible: hub.feed.length > 0; text: hub.feed.length; font.pixelSize: 13; color: Ui.dim; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone }
    }
    Chip { anchors.right: parent.right; visible: hub.feed.length > 0; t: "Clear all"; height: 30; bg: "#161618"; c: Ui.dim; onTap: hub.hush() }

    ListView {
        id: lv
        y: 42
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 8
        model: r.groups
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: g
            required property var modelData
            readonly property bool all: !!r.wide[modelData.a]
            readonly property var rows: all ? modelData.rows : modelData.rows.slice(0, 1)
            readonly property int more: modelData.rows.length - 1
            width: lv.width
            height: Math.max(60, body.height + 20)
            radius: 16
            color: "#161618"
            Item {
                x: 12
                y: 12
                width: 36
                height: 36
                Rectangle { anchors.fill: parent; radius: 10; color: r.hue(g.modelData.a); visible: im.status !== Image.Ready; T { anchors.centerIn: parent; text: g.modelData.a.slice(0, 1).toUpperCase(); font.pixelSize: 16; font.weight: Font.Bold; elide: Text.ElideNone } }
                Image { id: im; anchors.fill: parent; source: g.modelData.ic; sourceSize.width: 72; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true; visible: false }
                Rectangle { id: mk; anchors.fill: parent; radius: 10; visible: false; layer.enabled: true }
                MultiEffect { anchors.fill: parent; source: im; visible: im.status === Image.Ready; maskEnabled: true; maskSource: mk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
            }
            Column {
                id: body
                x: 60
                y: Math.max(10, (60 - height) / 2)
                width: parent.width - 60 - 12
                spacing: 8
                Repeater {
                    model: g.rows
                    Item {
                        id: it
                        required property var modelData
                        required property int index
                        width: body.width
                        height: ti.height + (tb.visible ? tb.height + 1 : 0)
                        HoverHandler { id: hh }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.MiddleButton; onClicked: hub.unnote(it.modelData.i) }
                        T { id: ti; width: parent.width - meta.width - 12; text: it.modelData.t; font.pixelSize: 13; font.weight: Font.DemiBold }
                        T { id: meta; anchors.right: parent.right; anchors.rightMargin: hh.hovered ? 28 : 0; y: 1; text: (it.index === 0 && it.modelData.a !== it.modelData.t ? it.modelData.a + "  " : "") + it.modelData.h; font.pixelSize: 11; color: Ui.dim; elide: Text.ElideNone }
                        T { id: tb; y: ti.height + 1; width: parent.width - 32; visible: !!it.modelData.b; text: it.modelData.b || ""; font.pixelSize: 12; color: Ui.dim; wrapMode: Text.Wrap; maximumLineCount: 2 }
                        Btn { visible: hh.hovered; anchors.right: parent.right; anchors.rightMargin: -4; y: -3; n: "x"; s: 24; i: 10; c: Ui.dim; onTap: hub.unnote(it.modelData.i) }
                    }
                }
                T {
                    visible: g.more > 0
                    text: g.all ? Ui.tr("Show less") : "+" + g.more + Ui.tr(" more")
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: ml.containsMouse ? Ui.fg : Ui.dim
                    MouseArea { id: ml; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.flip(g.modelData.a) }
                }
            }
        }
    }
    Column {
        anchors.centerIn: parent
        visible: hub.feed.length === 0
        spacing: 6
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "bell"; s: 30; w: 1.4; c: Ui.faint }
        Item { width: 1; height: 2 }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("All caught up"); font.pixelSize: 15; font.weight: Font.Bold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("New Windows notifications collect here"); font.pixelSize: 12; color: Ui.dim }
    }
}
