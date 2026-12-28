import QtQuick
import QtQuick.Effects
import "."

Item {
    id: r
    anchors.fill: parent
    property int delay: 0
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    Component.onCompleted: snap.scan()

    function take(m) { root.shut(); snap.take(m, r.delay) }

    component Opt: Row {
        id: op
        property var items: []
        property var pickd: (v) => false
        signal pick(var v)
        spacing: 2
        Repeater {
            model: op.items
            Rectangle {
                id: ob
                required property var modelData
                readonly property bool sel: op.pickd(modelData[0])
                width: ol.implicitWidth + 20
                height: 26
                radius: 8; scale: om.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: sel ? "#f2f2f4" : om.containsMouse ? "#161618" : "transparent"
                Behavior on color { ColorAnimation { duration: 140 } }
                T { id: ol; anchors.centerIn: parent; text: Ui.tr(ob.modelData[1]); font.pixelSize: 11; font.weight: Font.DemiBold; color: ob.sel ? "#0d0d0f" : om.containsMouse ? Ui.fg : Ui.dim; Behavior on color { ColorAnimation { duration: 140 } } }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: op.pick(ob.modelData[0]) }
            }
        }
    }

    component Mode: Rectangle {
        id: md
        property string n
        property string t
        property string d
        property string k
        width: (r.width - 20) / 3
        height: 84
        radius: 12
        color: mm.containsMouse ? "#161618" : r.surf
        border.width: 1
        border.color: mm.containsMouse ? "#303035" : r.line
        scale: mm.pressed ? .97 : 1
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on border.color { ColorAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Ico { x: 14; y: 14; n: md.n; s: 18; w: 1.8; c: mm.containsMouse ? Ui.fg : Ui.dim; Behavior on c { ColorAnimation { duration: 140 } } }
        T { anchors.right: parent.right; anchors.rightMargin: 14; y: 15; text: md.k; color: Ui.faint; font.pixelSize: 11; font.weight: Font.DemiBold; visible: text !== "" }
        Column {
            x: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            spacing: 2
            T { width: md.width - 26; text: Ui.tr(md.t); font.pixelSize: 13; font.weight: Font.Bold }
            T { width: md.width - 26; text: Ui.tr(md.d); font.pixelSize: 11; color: Ui.faint }
        }
        MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.take(md.n === "win" ? "window" : md.n) }
    }

    Item {
        width: parent.width
        height: 24
        T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Screenshot"); font.pixelSize: 14; font.weight: Font.Bold }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            T { anchors.verticalCenter: parent.verticalCenter; text: snap.recent.length ? snap.recent.length + Ui.tr(" saved  ·") : ""; font.pixelSize: 11; color: Ui.faint }
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Save to"); font.pixelSize: 11; color: Ui.faint }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: fr.implicitWidth + 22
                height: 26
                radius: 13; scale: fm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: fm.containsMouse ? "#1e1e21" : r.surf
                Behavior on color { ColorAnimation { duration: 140 } }
                border.width: 1
                border.color: cfg.shotdir ? Qt.rgba(.25, .78, .88, .45) : r.line
                Row {
                    id: fr
                    anchors.centerIn: parent
                    spacing: 6
                    Ico { n: "folder"; s: 12; w: 2; c: cfg.shotdir ? "#40c8e0" : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                    T { text: (snap.dir || "Screenshots").split(/[\\/]/).filter(x => x).slice(-1)[0] || "Screenshots"; width: Math.min(implicitWidth, 170); font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter }
                    Ico { n: "down"; s: 9; w: 2.2; c: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: snap.choose() }
            }
            Btn { visible: !!cfg.shotdir; anchors.verticalCenter: parent.verticalCenter; n: "undo"; s: 26; i: 11; c: Ui.dim; onTap: snap.reset() }
        }
    }

    Row {
        y: 40
        spacing: 10
        Mode { n: "region"; t: "Area"; d: "Drag over what you need"; k: (hub.keys.kshot || "").replace(/ \+ /g, " ") }
        Mode { n: "win"; t: "Window"; d: "Click any window" }
        Mode { n: "full"; t: "Full screen"; d: "Everything on this display" }
    }

    Item {
        y: 140
        width: parent.width
        height: 26
        Row {
            spacing: 10
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Delay"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.faint }
            Opt { items: [[0, "Off"], [3, "3 s"], [5, "5 s"], [10, "10 s"]]; pickd: (v) => r.delay === v; onPick: (v) => r.delay = v }
        }
        Row {
            anchors.right: parent.right
            spacing: 10
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Then"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.faint }
            Opt { items: [[true, "Edit"], [false, "Save"]]; pickd: (v) => !!cfg.shotedit === v; onPick: (v) => cfg.shotedit = v }
            Opt { items: [["c", "Copy"]]; pickd: (v) => !!cfg.shotcopy; onPick: (v) => cfg.shotcopy = !cfg.shotcopy }
        }
    }

    Rectangle { y: 182; width: parent.width; height: 1; color: r.line }

    Item {
        y: 194
        width: parent.width
        height: parent.height - y
        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: rl
            width: parent.width - 44
            height: parent.height
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            model: snap.recent
            currentIndex: -1
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: tc
                required property var modelData
                property bool sure: false
                width: Math.round(height * 16 / 9)
                height: rl.height
                readonly property bool over: hm.containsMouse || hb.containsMouse || db.containsMouse
                onOverChanged: if (!over) sure = false
                Rectangle { anchors.fill: parent; radius: 10; color: r.surf }
                Image { id: th; anchors.fill: parent; source: tc.modelData.u; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 460; visible: false }
                Rectangle { id: tmk; anchors.fill: parent; radius: 10; visible: false; layer.enabled: true }
                MultiEffect { anchors.fill: parent; source: th; visible: th.status === Image.Ready; maskEnabled: true; maskSource: tmk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                Rectangle { anchors.fill: parent; radius: 10; color: "#000000"; opacity: tc.over ? .35 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: 1; border.color: tc.sure ? "#ff3b30" : tc.over ? "#40ffffff" : "#14ffffff" }
                T { anchors.centerIn: parent; text: tc.sure ? Ui.tr("Click again to delete") : Ui.tr("Edit"); visible: tc.over; font.pixelSize: 11; font.weight: Font.DemiBold; color: tc.sure ? "#ff6961" : Ui.fg }
                MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: (e) => e.button === Qt.RightButton ? snap.show(tc.modelData.p) : (root.shut(), snap.reopen(tc.modelData.p)) }
                Row {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 5
                    spacing: 4
                    opacity: tc.over ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                    Rectangle {
                        width: 22
                        height: 22
                        radius: 6; scale: hb.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: hb.containsMouse ? "#26262a" : "#cc0f0f11"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Ico { anchors.centerIn: parent; n: "unseen"; s: 12; w: 2 }
                        MouseArea { id: hb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: snap.hide(tc.modelData.p) }
                    }
                    Rectangle {
                        width: 22
                        height: 22
                        radius: 6; scale: db.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: tc.sure ? "#ff3b30" : db.containsMouse ? "#26262a" : "#cc0f0f11"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Ico { anchors.centerIn: parent; n: "trash"; s: 12; w: 2 }
                        MouseArea { id: db; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (tc.sure) snap.trash(tc.modelData.p); else tc.sure = true } }
                    }
                }
            }
        }
        Item {
            anchors.fill: rl
            visible: rl.count === 0
            Rectangle { anchors.fill: parent; radius: 12; color: r.surf }
            Ico { x: 22; anchors.verticalCenter: parent.verticalCenter; n: "image"; s: 28; w: 1.4; c: Ui.faint }
            Column {
                x: 70
                width: parent.width - x - 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                T { text: Ui.tr("No screenshots yet"); font.pixelSize: 14; font.weight: Font.DemiBold }
                T { width: parent.width; text: Ui.tr("The ones you take land here. Click to edit, right-click to find the file."); font.pixelSize: 12; color: Ui.dim }
            }
        }
        Column {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Btn { n: "folder"; s: 32; i: 15; c: Ui.dim; onTap: snap.folder() }
            Btn { n: "set"; s: 32; i: 15; c: Ui.dim; onTap: snap.choose() }
        }
    }
}
