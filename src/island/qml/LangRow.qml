import QtQuick
import "."

// A setting that picks one of all the languages. Closed it is one line; open it has a search box and the list.
Rectangle {
    id: r
    property string key
    property string t
    property string d
    property var first: []
    property var skip: []
    property bool open: false
    property string q: ""
    readonly property var all: first.concat(asker.langs.filter(x => !skip.includes(x.c)))
    readonly property var cur: all.find(x => x.c === cfg[key]) || all[0]
    readonly property var hits: { const k = q.trim().toLowerCase(); return !k ? all : all.filter(x => x.n.toLowerCase().includes(k) || (x.x || "").toLowerCase().includes(k) || Ui.tr(x.n).toLowerCase().includes(k)) }
    height: 66 + (open ? 262 : 0)
    clip: true
    color: "#1e1e21"
    Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    function choose(c) { cfg[r.key] = c; r.open = false; r.q = ""; qi.text = "" }

    Rectangle { x: 18; width: parent.width - 36; height: 1; color: Qt.rgba(1, 1, 1, .05) }
    T { x: 18; y: 14; text: Ui.tr(r.t); font.pixelSize: 13; font.weight: Font.DemiBold }
    T { x: 18; y: 36; width: r.width - 260; text: Ui.tr(r.d); color: Ui.dim; font.pixelSize: 11 }
    Rectangle {
        objectName: "langButton"
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 17
        width: Math.min(230, lb.implicitWidth + 52)
        height: 32
        radius: 10
        color: bm.containsMouse || r.open ? "#34343a" : "#26262a"
        Behavior on color { ColorAnimation { duration: 140 } }
        activeFocusOnTab: true
        Keys.onSpacePressed: r.open = !r.open
        border.width: activeFocus ? 2 : 0
        border.color: Qt.rgba(1, 1, 1, .5)
        T { id: lb; x: 14; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(r.cur.n) + (r.cur.x && r.cur.x !== r.cur.n ? "  ·  " + r.cur.x : ""); font.pixelSize: 12; font.weight: Font.DemiBold }
        Ico { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; n: "down"; s: 11; w: 2.2; c: Ui.dim; rotation: r.open ? 180 : 0; Behavior on rotation { NumberAnimation { duration: 200 } } }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.open = !r.open; if (r.open) { root.kb = true; qi.forceActiveFocus() } } }
    }
    Item {
        visible: r.height > 70
        x: 12
        y: 66
        width: r.width - 24
        height: 252
        Rectangle {
            width: parent.width
            height: 32
            radius: 10
            color: "#0d0d0f"
            Ico { x: 11; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 13; c: Ui.dim }
            TextInput {
                id: qi
                objectName: "langSearch"
                x: 32
                width: parent.width - 44
                anchors.verticalCenter: parent.verticalCenter
                color: Ui.fg
                font.pixelSize: 12
                clip: true
                selectByMouse: true
                onTextChanged: r.q = text
                onActiveFocusChanged: if (activeFocus) root.kb = true
                onAccepted: if (r.hits.length) r.choose(r.hits[0].c)
                Keys.onEscapePressed: r.open = false
                T { visible: !qi.text; text: Ui.tr("Search ") + r.all.length + Ui.tr(" languages"); color: Ui.dim; font.pixelSize: 12 }
            }
        }
        GridView {
            id: gv
            y: 40
            width: parent.width
            height: parent.height - y
            cellWidth: width / 3
            cellHeight: 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: r.open ? r.hits : []
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: cfg[r.key] === modelData.c
                objectName: "lang_" + modelData.c
                width: gv.cellWidth - 4
                height: 36
                radius: 10
                color: on ? "#f2f2f4" : lm.containsMouse ? "#2c2c31" : "transparent"
                T { x: 11; y: modelData.x && modelData.x !== modelData.n ? 4 : 10; width: parent.width - 20; text: Ui.tr(parent.modelData.n); font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.on ? "#111113" : Ui.fg }
                T { x: 11; y: 19; width: parent.width - 20; visible: !!parent.modelData.x && parent.modelData.x !== parent.modelData.n; text: parent.modelData.x || ""; font.pixelSize: 11; color: parent.on ? "#55555c" : Ui.dim }
                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.choose(parent.modelData.c) }
            }
        }
    }
}
