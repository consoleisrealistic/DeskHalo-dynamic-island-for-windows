import QtQuick
import "."

// Every page in one place. Type to find one, Enter opens the first.
Item {
    id: r
    anchors.fill: parent
    readonly property var all: IslandLayout.visibleTabs(cfg, meet.linked).concat(["todo", "rem", "water"].filter(k => cfg["w" + k] !== false))
    readonly property var mine: IslandLayout.gridTabs(cfg, meet.linked).concat(["todo", "rem", "water"].filter(k => cfg["w" + k] !== false))
    readonly property var also: ({ timer: "pomodoro stopwatch countdown alarm focus", find: "files apps emoji launcher spotlight", recap: "week music report", wins: "switch snap window layout alt tab", song: "shazam music recognition detect gaana what song", codes: "2fa otp authenticator totp two step password", cal: "date holidays agenda events prayer namaz", live: "news trending flights scores cricket football stocks crypto markets nearby share", ask: "gemini translate summarize rewrite copy text ocr", ctl: "wifi bluetooth hotspot sound brightness night light volume",
                                   stats: "cpu ram gpu fps temperature network ping battery drives processes", conv: "image jpg png webp pdf resize", clip: "copy history paste", shelf: "files drop zip", phone: "remote send files", agents: "claude codex cursor", time: "usage apps", feed: "alerts messages", prompt: "script", speed: "internet", apps: "launcher calculator currency" })
    function label(k) { return Ui.tr(k === "todo" ? "Tasks" : k === "rem" ? "Reminders" : k === "water" ? "Water" : root.pname[k] || k) }
    readonly property var hits: { const k = q.text.trim().toLowerCase(); return !k ? mine : all.filter(x => label(x).toLowerCase().indexOf(k) >= 0 || (also[x] || "").indexOf(k) >= 0) }
    Component.onCompleted: Qt.callLater(() => { if (root.page === "all") q.forceActiveFocus() })
    onVisibleChanged: if (visible) { q.text = ""; Qt.callLater(() => q.forceActiveFocus()) }

    Rectangle {
        width: parent.width - sortb.width - 8
        height: 36
        radius: 12
        color: "#161618"
        Ico { x: 13; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 15; c: Ui.dim }
        TextInput {
            id: q
            objectName: "pageSearch"
            x: 38
            width: parent.width - 52
            anchors.verticalCenter: parent.verticalCenter
            color: Ui.fg
            font.pixelSize: 13
            clip: true
            selectByMouse: true
            selectionColor: Ui.blue
            onAccepted: if (r.hits.length) root.open(r.hits[0])
            Keys.onEscapePressed: { if (text) text = ""; else root.shut() }
            T { visible: !q.text; text: Ui.tr("Find a page"); color: Ui.faint; font.pixelSize: 13 }
        }
    }
    Chip { id: sortb; anchors.right: parent.right; y: 3; t: "Customize"; height: 30; bg: "#161618"; onTap: hub.act("prefs:tabOrder") }

    GridView {
        id: gv
        y: 48
        width: parent.width
        height: parent.height - y
        clip: true
        cellWidth: width / 7
        cellHeight: 78
        model: r.hits
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: c
            required property string modelData
            required property int index
            readonly property bool first: q.text !== "" && index === 0
            width: gv.cellWidth
            height: gv.cellHeight
            Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 12; color: cm.containsMouse || c.first ? "#1e1e21" : "transparent"; Behavior on color { ColorAnimation { duration: 120 } } }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 9
                width: 38
                height: 38
                radius: 12
                color: "#1e1e21"
                Ico { anchors.centerIn: parent; n: c.modelData; s: 18; w: 1.7 }
            }
            T { x: 6; y: 53; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; text: r.label(c.modelData); font.pixelSize: 12; color: cm.containsMouse || c.first ? Ui.fg : Ui.dim }
            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.open(c.modelData) }
        }
    }
    T { anchors.horizontalCenter: gv.horizontalCenter; y: 130; visible: gv.count === 0; text: Ui.tr("No page matches"); color: Ui.dim }
}
