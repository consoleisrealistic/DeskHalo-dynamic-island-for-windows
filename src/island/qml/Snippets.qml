import QtQuick
import "."

// The list of text shortcuts in Settings, with one editor that opens in place.
Column {
    id: r
    spacing: 0
    property string open: ""
    property bool adding: false
    function edit(k, t) { snips.calm(); open = k; adding = k === ""; kf.text = k; tf.text = t; Qt.callLater(() => kf.forceActiveFocus()) }
    function close() { open = ""; adding = false; snips.calm() }
    function save() { if (snips.put_(open, kf.text, tf.text)) close() }

    Item {
        width: r.width
        height: r.adding || r.open !== "" ? 214 : 0
        visible: height > 0
        Rectangle {
            x: 0; y: 6; width: parent.width; height: 200; radius: 12; color: "#161618"; border.width: 1; border.color: "#26262a"
            T { x: 18; y: 16; text: Ui.tr("When I type"); font.pixelSize: 12; color: Ui.dim }
            Rectangle {
                x: 18; y: 36; width: 150; height: 34; radius: 10; color: "#26262a"; border.width: kf.activeFocus ? 1 : 0; border.color: Ui.faint
                TextInput { id: kf; objectName: "snipKey"; x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter; color: Ui.fg; font.pixelSize: 14; font.weight: Font.DemiBold; maximumLength: 24; clip: true; selectByMouse: true; onTextEdited: snips.calm(); KeyNavigation.tab: tf; onAccepted: tf.forceActiveFocus()
                    T { visible: !kf.text; text: ";addr"; color: Ui.faint; font.pixelSize: 14 } }
            }
            T { x: 186; y: 16; text: Ui.tr("write this"); font.pixelSize: 12; color: Ui.dim }
            Rectangle {
                x: 186; y: 36; width: parent.width - 204; height: 108; radius: 10; color: "#26262a"; border.width: tf.activeFocus ? 1 : 0; border.color: Ui.faint
                Flickable {
                    id: tfl; anchors.fill: parent; anchors.margins: 10; clip: true; contentHeight: tf.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                    TextEdit { id: tf; objectName: "snipText"; width: tfl.width; height: Math.max(tfl.height, implicitHeight); color: Ui.fg; font.pixelSize: 13; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; selectionColor: Ui.blue
                        onCursorRectangleChanged: { const c = cursorRectangle; if (c.y < tfl.contentY) tfl.contentY = c.y; else if (c.y + c.height > tfl.contentY + tfl.height) tfl.contentY = c.y + c.height - tfl.height }
                        T { visible: !tf.text; text: Ui.tr("Your full address, a reply, an email…"); color: Ui.faint; font.pixelSize: 13 } }
                }
            }
            Row {
                x: 18; y: 84; spacing: 4; visible: true
                T { width: 150; wrapMode: Text.Wrap; maximumLineCount: 4; text: snips.err ? Ui.tr(snips.err) : Ui.tr("Start with a sign such as ; so it never fires by accident."); color: snips.err ? "#ff6961" : Ui.dim; font.pixelSize: 11 }
            }
            Row {
                x: 186; y: 154; spacing: 6
                Repeater {
                    model: [["{date}", "Date"], ["{time}", "Time"], ["{clipboard}", "Clipboard"], ["{cursor}", "Cursor"]]
                    Chip { required property var modelData; t: modelData[1]; height: 26; pad: 18; fs: 11; bg: "#26262a"; c: Ui.dim; onTap: { tf.insert(tf.cursorPosition, modelData[0]); tf.forceActiveFocus() } }
                }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 152; spacing: 6
                Chip { t: "Cancel"; height: 30; bg: "#26262a"; onTap: r.close() }
                Chip { t: "Save"; height: 30; pad: 30; sel: true; c: "#f2f2f4"; onTap: r.save() }
            }
        }
    }
    Repeater {
        model: snips.items
        Rectangle {
            id: it
            required property var modelData
            required property int index
            width: r.width
            height: 54
            color: im.containsMouse ? "#1e1e21" : "#161618"
            topLeftRadius: index === 0 ? 14 : 0
            topRightRadius: topLeftRadius
            bottomLeftRadius: index === snips.items.length - 1 ? 14 : 0
            bottomRightRadius: bottomLeftRadius
            Rectangle { visible: it.index > 0; x: 18; width: parent.width - 36; height: 1; color: Qt.rgba(1, 1, 1, .06) }
            MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.edit(it.modelData.k, it.modelData.t) }
            Rectangle {
                id: kb; x: 18; anchors.verticalCenter: parent.verticalCenter; width: Math.min(170, kl.implicitWidth + 20); height: 28; radius: 8; color: "#26262a"
                T { id: kl; anchors.centerIn: parent; width: Math.min(150, implicitWidth); text: it.modelData.k; font.pixelSize: 13; font.weight: Font.Bold }
            }
            T { x: kb.x + kb.width + 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 60; text: it.modelData.t.replace(/\s+/g, " "); font.pixelSize: 13; color: "#b9b9c0" }
            Btn { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 30; i: 11; c: Ui.dim; onTap: { if (r.open === it.modelData.k) r.close(); snips.remove(it.modelData.k) } }
        }
    }
}
