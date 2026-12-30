import QtQuick
import QtQuick.Effects
import "."

Item {
    id: r
    anchors.fill: parent
    property string tab: "all"
    property string cur: ""
    property bool seek: false
    property bool done: false
    property real now: Date.now() / 1000
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    Timer { interval: 30000; repeat: true; running: r.visible; onTriggered: r.now = Date.now() / 1000 }

    function kind(x) { return x.img ? "img" : /^\s*https?:\/\/\S+\s*$/.test(x.t) ? "link" : /^\s*#?([0-9a-fA-F]{6}|[0-9a-fA-F]{3})\s*$/.test(x.t) && /[#a-fA-F]/.test(x.t) ? "color" : "text" }
    function ago(a) { if (!a) return Ui.tr("Pinned"); const d = r.now - a; return d < 60 ? Ui.tr("just now") : d < 3600 ? Math.floor(d / 60) + "m ago" : d < 86400 ? Math.floor(d / 3600) + "h ago" : Math.floor(d / 86400) + "d ago" }
    function words(t) { return t.trim() ? t.trim().split(/\s+/).length : 0 }
    function hex(t) { let h = t.trim().replace("#", ""); if (h.length === 3) h = h.split("").map(c => c + c).join(""); return "#" + h.toUpperCase() }
    readonly property var all: clipb.items.map(x => Object.assign({ k: kind(x), g: x.p ? Ui.tr("Pinned") : (x.a && r.now - x.a < 86400 && new Date(x.a * 1000).getDate() === new Date().getDate()) ? Ui.tr("Today") : Ui.tr("Earlier") }, x))
    readonly property var counts: ({ all: all.length, text: all.filter(x => x.k === "text" || x.k === "color").length, img: all.filter(x => x.k === "img").length, link: all.filter(x => x.k === "link").length })
    readonly property var rows: all.filter(x => (tab === "all" || (tab === "text" ? (x.k === "text" || x.k === "color") : x.k === tab)) && (!q.text || (!x.img && x.t.toLowerCase().indexOf(q.text.toLowerCase()) >= 0)))
    readonly property var it: rows.find(x => x.t === cur) || rows[0] || null
    Timer { id: dn; interval: 1400; onTriggered: r.done = false }

    Item {
        id: lpane
        width: 268
        height: parent.height

        Row {
            id: tabs
            spacing: 14
            visible: !r.seek
            Repeater {
                model: [["all", "All"], ["text", "Text"], ["img", "Images"], ["link", "Links"]]
                Item {
                    required property var modelData
                    readonly property bool on: r.tab === modelData[0]
                    width: tr.implicitWidth
                    height: 26
                    Row {
                        id: tr
                        spacing: 4
                        anchors.verticalCenter: parent.verticalCenter
                        T { text: Ui.tr(modelData[1]); font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.parent.on ? Ui.fg : tm.containsMouse ? Ui.dim : Ui.faint ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                        T { text: r.counts[modelData[0]]; font.pixelSize: 11; color: Ui.faint; anchors.baseline: parent.children[0].baseline }
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; radius: 1; color: Ui.fg; visible: parent.on }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.tab = modelData[0] }
                }
            }
        }
        Rectangle {
            visible: r.seek
            width: parent.width - 34
            height: 28
            radius: 8
            color: r.surf
            border.width: 1
            border.color: "#3a3a40"
            Ico { x: 9; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 12; w: 2; c: Ui.dim }
            TextInput {
                id: q
                x: 28
                width: parent.width - 36
                anchors.verticalCenter: parent.verticalCenter
                color: Ui.fg
                font.pixelSize: 12
                clip: true
                onActiveFocusChanged: if (activeFocus) root.kb = true
                Keys.onEscapePressed: { text = ""; r.seek = false }
                T { visible: !q.text; text: Ui.tr("Search clipboard"); color: Ui.faint; font.pixelSize: 12 }
            }
        }
        Btn { anchors.right: parent.right; y: -2; n: r.seek ? "x" : "search"; s: 30; i: 14; c: Ui.dim; onTap: { r.seek = !r.seek; if (r.seek) { root.kb = true; q.forceActiveFocus() } else q.text = "" } }

        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: lv
            y: 38
            width: parent.width
            height: parent.height - y
            clip: true
            model: r.rows
            boundsBehavior: Flickable.StopAtBounds
            section.property: "g"
            section.delegate: Item {
                required property string section
                width: lv.width
                height: 26
                T { y: 8; x: 4; text: Ui.tr(parent.section); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint;  }
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool on: r.it && r.it.t === modelData.t
                width: lv.width
                height: 46
                radius: 10; scale: rm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: on ? "#1e1e21" : rm.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Item {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        visible: row.modelData.k !== "img"
                        color: row.modelData.k === "color" ? r.hex(row.modelData.t) : "#161618"
                        border.width: 1
                        border.color: "#22ffffff"
                        Ico { visible: row.modelData.k !== "color"; anchors.centerIn: parent; n: row.modelData.k === "link" ? "link" : "text"; s: 14; w: 1.8; c: row.modelData.k === "link" ? Ui.blue : Ui.dim }
                    }
                    Image { id: ri; anchors.fill: parent; visible: false; source: row.modelData.img || ""; sourceSize.width: 80; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    Rectangle { id: rk; anchors.fill: parent; radius: 8; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; visible: row.modelData.k === "img"; source: ri; maskEnabled: true; maskSource: rk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                }
                Column {
                    x: 48
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 70
                    spacing: 2
                    T { width: parent.width; text: row.modelData.k === "img" ? Ui.tr("Image") : row.modelData.t.trim().split("\n")[0]; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    T { width: parent.width; text: (row.modelData.k === "img" ? row.modelData.w + " × " + row.modelData.h : row.modelData.k === "link" ? row.modelData.t.replace(/^\s*https?:\/\/(www\.)?/, "").split("/")[0] : row.modelData.k === "color" ? Ui.tr("Colour") : r.words(row.modelData.t) + Ui.tr(" words")) + " · " + r.ago(row.modelData.a); font.pixelSize: 11; color: Ui.faint; elide: Text.ElideRight }
                }
                Ico { visible: row.modelData.p; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; n: "pin"; s: 11; w: 2; c: Ui.orange }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.cur = row.modelData.t; onDoubleClicked: { clipb.copy(row.modelData.t); r.done = true; dn.restart() } }
            }
        }
        Column {
            anchors.centerIn: lv
            visible: lv.count === 0
            spacing: 4
            T { anchors.horizontalCenter: parent.horizontalCenter; text: q.text ? Ui.tr("Nothing matches") : Ui.tr("Nothing copied yet"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Copy text, links or images and they land here"); font.pixelSize: 11; color: Ui.faint }
        }
    }

    Rectangle { x: lpane.width + 14; width: 1; height: parent.height; color: r.line }

    Item {
        id: det
        x: lpane.width + 29
        width: parent.width - x
        height: parent.height
        visible: r.it !== null
        readonly property var d: r.it || ({ t: "", k: "text" })

        T { y: 6; text: ({ text: Ui.tr("Text"), link: Ui.tr("Link"), color: Ui.tr("Colour"), img: Ui.tr("Image") })[det.d.k] + " · " + r.ago(det.d.a); font.pixelSize: 11; color: Ui.faint }
        Row {
            anchors.right: parent.right
            spacing: 2
            Btn { n: "pin"; s: 30; i: 14; c: det.d.p ? Ui.orange : Ui.dim; onTap: clipb.pin(det.d.t) }
            Btn { n: "trash"; s: 30; i: 14; c: Ui.dim; onTap: clipb.rm(det.d.t) }
        }

        Item {
            id: body
            y: 40
            width: parent.width
            height: parent.height - y - 52
            Flickable {
                anchors.fill: parent
                visible: det.d.k === "text" || det.d.k === "link"
                contentHeight: bt.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: bt
                    width: parent.width
                    readOnly: true
                    selectByMouse: true
                    wrapMode: Text.Wrap
                    text: det.d.img ? "" : det.d.t
                    color: det.d.k === "link" ? "#7db4ff" : Ui.fg
                    font.pixelSize: det.d.t.length < 120 ? 17 : 13
                    font.family: Ui.font
                    selectionColor: "#3d6dff"
                }
            }
            Column {
                visible: det.d.k === "color"
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Rectangle { width: 120; height: 80; radius: 16; color: det.d.k === "color" ? r.hex(det.d.t) : "black"; border.width: 1; border.color: "#22ffffff" }
                T { text: det.d.k === "color" ? r.hex(det.d.t) : ""; font.pixelSize: 18; font.weight: Font.Bold }
            }
            Item {
                anchors.fill: parent
                visible: det.d.k === "img"
                Image { id: di; anchors.fill: parent; source: det.d.img || ""; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize.width: 900 }
            }
        }

        Item {
            y: parent.height - 40
            width: parent.width
            height: 40
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: det.d.k === "img" ? (det.d.w + " × " + det.d.h) : r.words(det.d.t) + Ui.tr(" words · ") + det.d.t.length + Ui.tr(" chars")
                font.pixelSize: 11
                color: Ui.faint
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Btn { visible: det.d.k === "link"; n: "link"; s: 34; i: 15; c: Ui.dim; onTap: Qt.openUrlExternally(det.d.t.trim()) }
                Btn { visible: det.d.k === "text" || det.d.k === "link"; n: "save"; s: 34; i: 15; c: Ui.dim; onTap: { notes.put(notes.make(), det.d.t.trim().split("\n")[0].slice(0, 60), det.d.t.split("\n").map(x => "<p>" + x.replace(/&/g, "&amp;").replace(/</g, "&lt;") + "</p>").join("")); r.done = true; dn.restart() } }
                Rectangle {
                    width: cr.implicitWidth + 34
                    height: 34
                    radius: 17; scale: cm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    color: cm.containsMouse ? "#ffffff" : "#f2f2f4"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Row {
                        id: cr
                        anchors.centerIn: parent
                        spacing: 7
                        Ico { n: r.done ? "check" : "copy"; s: 14; w: 2; c: "#0d0d0f"; anchors.verticalCenter: parent.verticalCenter }
                        T { text: r.done ? Ui.tr("Done") : Ui.tr("Copy"); font.pixelSize: 13; font.weight: Font.Bold; color: "#0d0d0f"; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { clipb.copy(det.d.t); r.done = true; dn.restart() } }
                }
            }
        }
    }
    Column {
        x: det.x
        width: det.width
        anchors.verticalCenter: parent.verticalCenter
        visible: r.it === null
        spacing: 4
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Your clipboard, remembered"); font.pixelSize: 13; font.weight: Font.Bold; color: Ui.dim }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Pick something on the left to preview it"); font.pixelSize: 11; color: Ui.faint }
    }
}
