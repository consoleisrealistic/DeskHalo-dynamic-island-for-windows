import QtQuick
import "."

// Search for everything. Opens with the cursor in the box.
Item {
    id: r
    anchors.fill: parent
    readonly property var kinds: [["all", "All"], ["apps", "Apps"]].concat(cfg.ffiles ? [["files", "Files"]] : []).concat([["text", "Notes and clipboard"], ["emoji", "Emoji"]])
    property string only: "all"
    function ready() { root.kb = true; q.forceActiveFocus(); q.selectAll(); seek.warm() }
    function step(d) { const i = kinds.findIndex(k => k[0] === only); only = kinds[(i + d + kinds.length) % kinds.length][0] }
    Component.onCompleted: Qt.callLater(() => { if (root.page === "find") r.ready() })
    onVisibleChanged: if (visible) { q.text = ""; only = "all"; if (doer.st === "done" || doer.st === "no") doer.clear(); Qt.callLater(r.ready) }
    readonly property bool doing: dg.busy
    onDoingChanged: if (!doing && visible) q.forceActiveFocus()

    Rectangle {
        id: box
        width: parent.width
        height: 44
        radius: 14
        color: "#161618"
        Ico { x: 15; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 17; c: q.text ? Ui.fg : Ui.dim }
        TextInput {
            id: q
            objectName: "findInput"
            x: 44
            width: parent.width - 58 - (cfg.wtell ? 40 : 0) - (seek.busy ? 90 : 0)
            anchors.verticalCenter: parent.verticalCenter
            color: Ui.fg
            font.pixelSize: 16
            font.family: Ui.font
            clip: true
            selectByMouse: true
            selectionColor: Ui.blue
            onActiveFocusChanged: if (activeFocus) root.kb = true
            Keys.onPressed: (e) => {
                if (r.doing) {
                    if (e.key === Qt.Key_Escape) { if (talk.st !== "") talk.cancel(); else doer.clear() }
                    else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && doer.st === "sure") doer.sure()
                    else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && talk.st === "on") talk.order()
                }
                else if (e.key === Qt.Key_Down) fl.move(1)
                else if (e.key === Qt.Key_Up) fl.move(-1)
                else if (e.key === Qt.Key_PageDown) fl.move(6)
                else if (e.key === Qt.Key_PageUp) fl.move(-6)
                else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) r.step(e.key === Qt.Key_Tab ? 1 : -1)
                else if (e.key === Qt.Key_Right && q.cursorPosition === q.text.length && fl.side(1)) { }
                else if (e.key === Qt.Key_Left && q.cursorPosition === q.text.length && fl.col > 0 && fl.side(-1)) { }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) fl.go(e.modifiers & Qt.ControlModifier)
                else if (e.key === Qt.Key_Escape) { if (q.text) q.text = ""; else root.shut() }
                else return
                e.accepted = true
            }
            T { visible: !q.text; text: cfg.wtell ? Ui.tr("Search, or say what to do") : Ui.tr("Search apps, files, notes, emoji and more"); color: Ui.faint; font.pixelSize: 16 }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; q.forceActiveFocus(); e.accepted = false } }
        T { visible: seek.busy; anchors.right: parent.right; anchors.rightMargin: cfg.wtell ? 52 : 16; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Reading files…"); font.pixelSize: 11; color: Ui.faint; elide: Text.ElideNone }
    }
    Btn { objectName: "tellMic"; visible: cfg.wtell; x: parent.width - 40; y: 6; s: 32; i: 16; n: "mic"; c: talk.order_ && talk.st === "on" ? Ui.blue : Ui.dim; onTap: { q.forceActiveFocus(); doer.clear(); talk.order() } }
    Doing { id: dg; typed: q.text; y: 52; width: parent.width; height: parent.height - y; visible: busy; onOver: root.shut() }
    Row {
        visible: !r.doing
        y: 54
        spacing: 4
        Repeater {
            model: r.kinds
            Rectangle {
                id: kc
                required property var modelData
                readonly property bool on: r.only === modelData[0]
                objectName: "find_" + modelData[0]
                width: kt.implicitWidth + 24
                height: 28
                radius: 14
                color: on ? "#f2f2f4" : km.containsMouse ? "#26262a" : "#161618"
                Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 140 } }
                T { id: kt; anchors.centerIn: parent; text: Ui.tr(kc.modelData[1]); font.pixelSize: 12; font.weight: Font.DemiBold; color: kc.on ? "#0d0d0f" : Ui.dim; elide: Text.ElideNone }
                MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.only = kc.modelData[0]; q.forceActiveFocus() } }
            }
        }
    }
    FindList { id: fl; y: 92; width: parent.width; height: parent.height - y; text: q.text; only: r.only; visible: q.text !== "" && !r.doing; onOpened: root.shut() }

    // An empty box shows what it can do, with examples to press.
    Column {
        visible: !q.text && !r.doing
        y: 104
        width: parent.width
        spacing: 2
        Repeater {
            model: (cfg.wtell ? [["wand", "Do several things at once", "volume 40, dark mode on, 25 min focus"]] : []).concat([["apps", "Open an app", "chrome"], ["file", "Find a file by any part of its name", "resume"], ["spark", "Paste an emoji", ":fire"], ["calc", "Work something out", "18% of 2400"], ["set", "Jump to a setting", "theme"], ["todo", "Add a task", "call mom tomorrow 5pm"]])
            Rectangle {
                id: ex
                required property var modelData
                width: parent.width
                height: cfg.wtell ? 36 : 40
                radius: 12
                color: exm.containsMouse ? "#1e1e21" : "transparent"
                Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 120 } }
                Ico { x: 14; anchors.verticalCenter: parent.verticalCenter; n: ex.modelData[0]; s: 15; c: Ui.dim }
                T { x: 44; anchors.verticalCenter: parent.verticalCenter; width: parent.width * .55; text: Ui.tr(ex.modelData[1]); font.pixelSize: 13 }
                T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: ex.modelData[2]; font.pixelSize: 12; color: Ui.faint; elide: Text.ElideNone }
                MouseArea { id: exm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { q.text = ex.modelData[2]; q.forceActiveFocus() } }
            }
        }
    }
}
