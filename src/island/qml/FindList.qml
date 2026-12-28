import QtQuick
import "."

// What a search found, grouped. The arrow keys move through it; Enter opens, Ctrl + Enter shows a file in its folder.
Item {
    id: r
    property string text
    property string only: "all"
    property int at: -1
    readonly property var rows: seek.rows
    readonly property var stops: rows.map((x, i) => x.k === "head" ? -1 : i).filter(i => i >= 0)
    property int col: 0
    readonly property bool none: text.trim() !== "" && !rows.length
    signal opened()
    onTextChanged: wait.restart()
    onOnlyChanged: wait.restart()
    // Letters come faster than files can be read through, so a short pause waits for the next one.
    Timer { id: wait; interval: 45; onTriggered: { seek.look(r.text, r.only); r.first() } }
    function first() { col = 0; at = stops.length ? stops[0] : -1; ls.contentY = 0 }
    function flush() { if (wait.running) { wait.stop(); seek.look(r.text, r.only); first() } }
    function move(d) {
        const i = stops.indexOf(at)
        if (!stops.length) return
        at = stops[Math.max(0, Math.min(stops.length - 1, i + d))]
        ls.positionViewAtIndex(at, ListView.Contain)
        if (at === stops[0]) ls.contentY = 0
    }
    function side(d) {
        const x = rows[at]
        if (!x || x.k !== "emoji") return false
        col = Math.max(0, Math.min(x.es.length - 1, col + d))
        return true
    }
    function go(alt) {
        flush()
        const x = rows[at]
        if (!x) return
        if (x.k === "emoji") { seek.pick(x.es[Math.min(col, x.es.length - 1)].e); r.opened(); return }
        if (seek.run(x, !!alt)) r.opened()
    }
    ListView {
        id: ls
        anchors.fill: parent
        visible: count > 0
        clip: true
        model: r.rows
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 200
        delegate: Item {
            id: d
            required property var modelData
            required property int index
            readonly property bool head: modelData.k === "head"
            readonly property bool emo: modelData.k === "emoji"
            readonly property bool on: r.at === index
            width: ls.width
            height: head ? (index ? 30 : 22) : emo ? 52 : 46
            T { visible: d.head; x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; text: Ui.tr(d.modelData.t); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.faint }
            Rectangle {
                visible: !d.head && !d.emo
                anchors.fill: parent
                anchors.bottomMargin: 2
                radius: 12
                color: d.on ? "#26262a" : "transparent"
                Item {
                    x: 8; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30
                    readonly property color c: d.modelData.c || "#3a3a40"
                    Rectangle { anchors.fill: parent; radius: 8; visible: pi.status !== Image.Ready; color: d.modelData.k === "file" ? Qt.alpha(parent.c, .16) : "#1e1e21" }
                    Ico { visible: pi.status !== Image.Ready; anchors.centerIn: parent; n: d.head || d.emo ? "" : d.modelData.ic || ""; s: 15; w: 1.9; c: d.modelData.k === "file" ? parent.c : Ui.fg }
                    Image { id: pi; anchors.fill: parent; source: d.modelData.pic || ""; sourceSize.width: 64; sourceSize.height: 64; asynchronous: true; mipmap: true; fillMode: d.modelData.k === "app" ? Image.PreserveAspectFit : Image.PreserveAspectCrop }
                }
                readonly property bool two: !!d.modelData.d
                T { x: 50; y: parent.two ? 5 : (parent.height - height) / 2; width: parent.width - 50 - hint.width - 24; text: d.modelData.loc && ["page", "set", "act"].includes(d.modelData.k) ? Ui.tr(d.modelData.t) : d.modelData.t || ""; font.pixelSize: 13; font.weight: Font.DemiBold; textFormat: Text.PlainText }
                T { visible: parent.two; x: 50; y: 23; width: parent.width - 50 - hint.width - 24; text: d.modelData.loc ? Ui.tr(d.modelData.d) : d.modelData.d || ""; font.pixelSize: 11; color: Ui.dim; elide: d.modelData.k === "file" ? Text.ElideMiddle : Text.ElideRight; textFormat: Text.PlainText }
                T { id: hint; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: 11; color: Ui.faint
                    text: !d.on ? d.modelData.tag || "" : d.modelData.k === "file" ? Ui.tr("Ctrl + Enter: show in folder") : d.modelData.k === "sum" || d.modelData.k === "clip" ? Ui.tr("Enter to copy") : "" }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPositionChanged: r.at = d.index
                    onClicked: (e) => { r.at = d.index; r.go(e.button === Qt.RightButton || (e.modifiers & Qt.ControlModifier)) }
                }
            }
            Row {
                visible: d.emo
                Repeater {
                    model: d.emo ? d.modelData.es : []
                    Rectangle {
                        id: em
                        required property var modelData
                        required property int index
                        readonly property bool sel: d.on && r.col === index
                        width: ls.width / 12
                        height: 48
                        radius: 12
                        color: sel ? "#26262a" : "transparent"
                        Text { anchors.centerIn: parent; text: em.modelData.e; font.pixelSize: 26; font.family: "Segoe UI Emoji"; scale: em.sel ? 1.12 : 1; Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } } }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: { r.at = d.index; r.col = em.index } onClicked: { r.at = d.index; r.col = em.index; r.go(false) } }
                    }
                }
            }
        }
    }
    Column {
        visible: r.none && !wait.running && !(seek.busy && r.only === "files")
        anchors.centerIn: parent
        spacing: 4
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Nothing found"); font.pixelSize: 15; font.weight: Font.DemiBold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: r.only === "files" ? Ui.tr("Looks in Desktop, Documents, Downloads, Pictures, Videos and Music") : Ui.tr("Try fewer letters or another word"); font.pixelSize: 12; color: Ui.dim }
    }
}
