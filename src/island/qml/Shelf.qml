import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    property var sel: ({})
    property bool picking: false
    property string order: "recent"
    property bool adding: false
    readonly property var keys: Object.keys(sel).filter(k => sel[k])
    readonly property var tones: ({ doc: "#ff6b5e", img: "#ffb340", vid: "#ff375f", aud: "#30d158", zip: "#bf5af2", code: "#64d2ff", app: "#5e5ce6", dir: "#0a84ff", file: Ui.dim })
    readonly property var rows: {
        const a = shelf.items.slice()
        if (order === "name") a.sort((x, y) => x.n.localeCompare(y.n))
        else if (order === "size") a.sort((x, y) => y.b - x.b)
        else if (order === "type") a.sort((x, y) => (x.k + x.n).localeCompare(y.k + y.n))
        return a
    }
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    onVisibleChanged: if (!visible) { sel = ({}); picking = false }
    Connections { target: shelf; function onCurChanged() { r.sel = ({}); r.picking = false } }

    function flip(p) { const s = Object.assign({}, sel); s[p] = !s[p]; sel = s }
    function all() { return keys.length ? keys : shelf.items.map(x => x.p) }

    component Act: Rectangle {
        id: ac
        property string n
        property string t
        property bool hot: false
        signal tap()
        height: 28
        width: ar.implicitWidth + 20
        radius: 8; scale: am.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: hot ? (am.containsMouse ? "#ffffff" : "#f2f2f4") : am.containsMouse ? "#1e1e21" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Row {
            id: ar
            anchors.centerIn: parent
            spacing: 6
            Ico { n: ac.n; s: 13; w: 2; c: ac.hot ? "#0d0d0f" : Ui.fg; anchors.verticalCenter: parent.verticalCenter; visible: !!ac.n }
            T { text: Ui.tr(ac.t); font.pixelSize: 11; font.weight: Font.DemiBold; color: ac.hot ? "#0d0d0f" : Ui.fg; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone }
        }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ac.tap() }
    }

    Item {
        id: side
        width: 148
        height: parent.height
        T { text: Ui.cap(Ui.tr("SHELVES")); font.pixelSize: 11; font.weight: Font.Bold;  color: Ui.faint; x: 4 }
        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: sv
            y: 20
            width: parent.width
            height: parent.height - y - 40
            clip: true
            spacing: 2
            model: shelf.shelves
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: sd
                required property var modelData
                readonly property bool on: shelf.cur === modelData.n
                width: sv.width
                height: 32
                radius: 8; scale: sdm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: on ? "#1e1e21" : sdm.containsMouse || dropin.containsDrag ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                border.width: dropin.containsDrag ? 1 : 0
                border.color: Ui.blue
                Ico { x: 9; anchors.verticalCenter: parent.verticalCenter; n: "folder"; s: 14; w: 1.8; c: sd.on ? Ui.fg : Ui.dim }
                T { x: 31; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter; text: sd.modelData.n; font.pixelSize: 12; font.weight: sd.on ? Font.DemiBold : Font.Normal; color: sd.on ? Ui.fg : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } elide: Text.ElideRight }
                T { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: sd.modelData.c; font.pixelSize: 11; color: Ui.faint; visible: !sdm.containsMouse || shelf.shelves.length < 2 }
                Btn { anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 22; i: 10; c: Ui.faint; visible: sdm.containsMouse && shelf.shelves.length > 1 && sd.modelData.c === 0; onTap: shelf.delshelf(sd.modelData.n) }
                MouseArea { id: sdm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton; onClicked: shelf.pick(sd.modelData.n); z: -1 }
                DropArea { id: dropin; anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) { const u = d.urls.map(x => String(x)); if (!sd.on) { shelf.pick(sd.modelData.n) } shelf.add(u); d.acceptProposedAction() } } }
            }
        }
        Rectangle { y: parent.height - 34; width: parent.width; height: 1; color: r.line }
        Item {
            y: parent.height - 28
            width: parent.width
            height: 28
            Row {
                visible: !r.adding
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                Ico { n: "plus"; s: 13; w: 2; c: nsm.containsMouse ? Ui.fg : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                T { text: Ui.tr("New shelf"); font.pixelSize: 11; color: nsm.containsMouse ? Ui.fg : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: nsm; anchors.fill: parent; visible: !r.adding; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.adding = true; root.kb = true; nsi.forceActiveFocus() } }
            Rectangle {
                visible: r.adding
                anchors.fill: parent
                radius: 8
                color: r.surf
                border.width: 1
                border.color: "#3a3a40"
                TextInput {
                    id: nsi
                    x: 9
                    width: parent.width - 38
                    anchors.verticalCenter: parent.verticalCenter
                    color: Ui.fg
                    font.pixelSize: 11
                    clip: true
                    function make() { if (text.trim()) shelf.newshelf(text); text = ""; r.adding = false }
                    onAccepted: make()
                    onActiveFocusChanged: if (!activeFocus && r.adding) { if (text.trim()) shelf.newshelf(text); text = ""; r.adding = false }
                    Keys.onEscapePressed: { text = ""; r.adding = false }
                    T { visible: !nsi.text; text: Ui.tr("Name"); color: Ui.faint; font.pixelSize: 11 }
                }
                Btn { anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; n: "check"; s: 22; i: 11; c: nsi.text.trim() ? Ui.green : Ui.faint; onTap: nsi.make() }
            }
        }
    }

    Rectangle { x: side.width + 12; width: 1; height: parent.height; color: r.line }

    Item {
        id: main
        x: side.width + 25
        width: parent.width - x
        height: parent.height

        Item {
            id: head
            width: parent.width
            height: 28
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                T { text: shelf.cur; font.pixelSize: 15; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                T { text: shelf.items.length ? shelf.items.length + (shelf.items.length === 1 ? Ui.tr(" item") : Ui.tr(" items")) + " · " + shelf.total : Ui.tr("Empty"); font.pixelSize: 11; color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                visible: shelf.items.length > 0
                Act { t: ({ recent: Ui.tr("Recent"), name: Ui.tr("Name"), size: Ui.tr("Size"), type: Ui.tr("Type") })[r.order]; n: "sort"; onTap: r.order = ({ recent: "name", name: "size", size: "type", type: "recent" })[r.order] }
                Act { t: r.picking ? Ui.tr("Done") : Ui.tr("Select"); onTap: { r.picking = !r.picking; if (!r.picking) r.sel = ({}) } }
                Act { t: "Clear"; onTap: { shelf.wipe(); r.sel = ({}) } }
            }
        }

        GridView {
            id: gv
            y: 38
            width: parent.width + 10
            height: parent.height - y - 48
            clip: true
            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 112)))
            cellHeight: 112
            model: r.rows
            boundsBehavior: Flickable.StopAtBounds
            add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic } }
            delegate: Item {
                id: tile
                required property var modelData
                readonly property bool on: !!r.sel[modelData.p]
                readonly property color tone: r.tones[modelData.k] || r.tones.file
                width: gv.cellWidth
                height: gv.cellHeight
                Rectangle {
                    id: tb
                    width: parent.width - 10
                    height: parent.height - 8
                    radius: 12; scale: tm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    color: tile.on ? "#16202e" : tm.containsMouse ? "#161618" : "transparent"
                    border.width: tile.on ? 1 : 0
                    border.color: "#550a84ff"
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Drag.active: dh.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.mimeData: ({ "text/uri-list": (tile.on && r.keys.length > 1 ? r.rows.filter(x => r.sel[x.p]).map(x => x.u) : [tile.modelData.u]).join("\r\n") })
                    DragHandler { id: dh; target: null; onActiveChanged: root.hold = active }
                    Item {
                        id: art
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 8
                        width: 60
                        height: 60
                        Rectangle {
                            visible: !tile.modelData.img || ti.status !== Image.Ready
                            anchors.fill: parent
                            radius: 16
                            color: Qt.rgba(tile.tone.r, tile.tone.g, tile.tone.b, .14)
                            border.width: 1
                            border.color: Qt.rgba(tile.tone.r, tile.tone.g, tile.tone.b, .25)
                            Ico { anchors.centerIn: parent; anchors.verticalCenterOffset: tile.modelData.d ? 0 : -4; n: tile.modelData.d ? "folder" : tile.modelData.k === "img" ? "image" : tile.modelData.k === "code" ? "code" : "file"; s: 22; w: 1.6; c: tile.tone }
                            T { visible: !tile.modelData.d; anchors.horizontalCenter: parent.horizontalCenter; y: 39; text: tile.modelData.x || Ui.cap(Ui.tr("FILE")); font.pixelSize: 11; font.weight: Font.Bold;  color: tile.tone }
                        }
                        Image { id: ti; anchors.fill: parent; visible: false; source: tile.modelData.img ? tile.modelData.u : ""; sourceSize.width: 140; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        Rectangle { id: tmk; anchors.fill: parent; radius: 12; visible: false; layer.enabled: true }
                        MultiEffect { anchors.fill: parent; visible: tile.modelData.img && ti.status === Image.Ready; source: ti; maskEnabled: true; maskSource: tmk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                        Rectangle { visible: tile.modelData.img && ti.status === Image.Ready; anchors.fill: parent; radius: 12; color: "transparent"; border.width: 1; border.color: "#22ffffff" }
                    }
                    T { x: 6; y: 73; width: parent.width - 16; text: tile.modelData.n; font.pixelSize: 11; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle }
                    T { x: 6; y: 88; width: parent.width - 16; text: tile.modelData.sz; font.pixelSize: 11; color: Ui.faint; horizontalAlignment: Text.AlignHCenter }
                    Rectangle {
                        x: 7
                        y: 7
                        width: 18
                        height: 18
                        radius: 9
                        visible: r.picking || tile.on
                        color: tile.on ? Ui.blue : "#cc0f0f11"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        border.width: tile.on ? 0 : 1.5
                        border.color: "#66ffffff"
                        Ico { anchors.centerIn: parent; visible: tile.on; n: "check"; s: 11; w: 2.6; c: "#ffffff" }
                    }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; n: "x"; s: 22; i: 10; c: Ui.dim; bg: "#d00f0f11"; visible: tm.containsMouse && !r.picking; onTap: shelf.rm(tile.modelData.p) }
                    MouseArea {
                        id: tm
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (e) => {
                            if (e.button === Qt.RightButton) shelf.show(tile.modelData.p)
                            else if (r.picking || (e.modifiers & Qt.ControlModifier)) { r.picking = true; r.flip(tile.modelData.p) }
                            else shelf.open(tile.modelData.p)
                        }
                    }
                }
            }
        }

        Item {
            id: none
            y: 38
            width: parent.width
            height: parent.height - y
            visible: shelf.items.length === 0
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: dz.containsDrag ? Ui.blue : "#3a3a40"
                    strokeWidth: 1.5
                    fillColor: dz.containsDrag ? "#160a84ff" : "#0d0d0f"
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [4, 4]
                    PathRectangle { x: 1; y: 1; width: none.width - 2; height: none.height - 2; radius: 16 }
                }
            }
            DropArea { id: dz; anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) { shelf.add(d.urls.map(x => String(x))); d.acceptProposedAction() } } }
            Column {
                anchors.centerIn: parent
                spacing: 4
                Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "shelf"; s: 30; w: 1.4; c: Ui.dim }
                Item { width: 1; height: 4 }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Park files here"); font.pixelSize: 15; font.weight: Font.Bold }
                T { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, none.width - 32); text: Ui.tr("Drop anything on the island, then copy, zip, move or send it anywhere."); font.pixelSize: 12; color: Ui.dim }
                Item { width: 1; height: 8 }
                Act { anchors.horizontalCenter: parent.horizontalCenter; t: "Choose files"; hot: true; onTap: shelf.choose() }
            }
        }

        Item {
            id: bar
            visible: shelf.items.length > 0
            y: parent.height - 38
            width: parent.width
            height: 38
            Shape {
                anchors.fill: parent
                visible: r.keys.length === 0 && !r.picking
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "#26262a"
                    strokeWidth: 1
                    fillColor: "transparent"
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [3, 3]
                    PathRectangle { x: .5; y: .5; width: bar.width - 1; height: bar.height - 1; radius: 12 }
                }
            }
            Row {
                visible: r.keys.length === 0 && !r.picking
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Ico { n: "down"; s: 13; w: 2; c: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
                T { text: shelf.busy || (shelf.items.length ? Ui.tr("Drag files out to use them") : Ui.tr("Drop files on the island")); font.pixelSize: 11; color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                visible: r.keys.length === 0 && !r.picking
                anchors.right: parent.right
                anchors.rightMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Act { visible: shelf.items.length > 0; n: "copy"; t: "Copy all"; onTap: shelf.copy(r.all()) }
                Act { visible: shelf.items.length > 0; n: "zip"; t: "Zip all"; onTap: shelf.zipit(r.all()) }
                Act { t: "Choose files"; hot: true; onTap: shelf.choose() }
            }
            Rectangle {
                anchors.fill: parent
                visible: r.keys.length > 0 || r.picking
                radius: 12
                color: "#161618"
                border.width: 1
                border.color: r.line
                T { x: 14; anchors.verticalCenter: parent.verticalCenter; text: r.keys.length ? r.keys.length + Ui.tr(" selected") : Ui.tr("Tap files to select"); font.pixelSize: 11; font.weight: Font.DemiBold; color: r.keys.length ? Ui.fg : Ui.faint }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Act { t: r.keys.length === shelf.items.length ? Ui.tr("None") : Ui.tr("All"); onTap: { if (r.keys.length === shelf.items.length) r.sel = ({}); else { const s = {}; shelf.items.forEach(x => s[x.p] = true); r.sel = s } } }
                    Act { visible: r.keys.length > 0; n: "copy"; t: "Copy"; onTap: shelf.copy(r.keys) }
                    Act { visible: r.keys.length > 0; n: "zip"; t: "Zip"; onTap: shelf.zipit(r.keys) }
                    Act { visible: r.keys.length > 0 && shelf.items.some(x => r.sel[x.p] && x.img); n: "conv"; t: "Convert"; onTap: { conv.add(r.keys); r.sel = ({}); root.page = "conv" } }
                    Act { visible: r.keys.length > 0; n: "folder"; t: "Move"; onTap: { shelf.moveto(r.keys); r.sel = ({}) } }
                    Act { visible: r.keys.length > 0 && shelf.shelves.length > 1; n: "shelf"; t: Ui.tr("To ") + (shelf.shelves.filter(x => x.n !== shelf.cur)[0] || { n: "" }).n; onTap: { shelf.moveshelf(r.keys, shelf.shelves.filter(x => x.n !== shelf.cur)[0].n); r.sel = ({}) } }
                    Act { visible: r.keys.length > 0; n: "trash"; t: "Remove"; onTap: { shelf.rmmany(r.keys); r.sel = ({}) } }
                }
            }
        }
    }
}
