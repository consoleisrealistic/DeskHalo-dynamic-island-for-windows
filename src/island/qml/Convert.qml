import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property var o: conv.opts
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    readonly property var sizes: [["orig", "Original"], ["3840", "4K · 3840"], ["1920", "1920 px"], ["1280", "1280 px"], ["800", "800 px"], ["512", "512 px"], ["50", "Half size"]]
    readonly property var targets: [50, 100, 200, 500, 1024, 2048]

    component Lbl: T { font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint;  }
    component Pickr: Item {
        id: pk
        property var opts: []
        property string cur
        signal pick(string v)
        width: pl.implicitWidth + 18
        height: 24
        Row {
            id: pl
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            T { text: Ui.tr((pk.opts.find(x => x[0] === pk.cur) || pk.opts[0] || ["", ""])[1]); font.pixelSize: 12; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            Ico { n: "down"; s: 10; w: 2.2; c: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { const i = pk.opts.findIndex(x => x[0] === pk.cur); pk.pick(pk.opts[(i + 1) % pk.opts.length][0]) }
        }
    }

    Item {
        id: lpane
        width: 280
        height: parent.height
        Lbl { y: 6; text: conv.items.length ? conv.items.length + (conv.items.length === 1 ? " FILE · " : " FILES · ") + conv.total : Ui.cap(Ui.tr("IMAGES")) }
        Row {
            anchors.right: parent.right
            spacing: 2
            Btn { n: "plus"; s: 28; i: 14; c: Ui.dim; onTap: conv.choose() }
            Btn { n: "trash"; s: 28; i: 13; c: Ui.dim; visible: conv.items.length > 0; onTap: conv.clear() }
        }
        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: lv
            y: 34
            width: parent.width
            height: parent.height - y - (conv.items.length ? 54 : 0)
            clip: true
            spacing: 2
            model: conv.items
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property var modelData
                width: lv.width
                height: 46
                radius: 10
                color: rm.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Item {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    Rectangle { anchors.fill: parent; radius: 8; color: "#161618" }
                    Image { id: ti; anchors.fill: parent; source: row.modelData.u; sourceSize.width: 80; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: false }
                    Rectangle { id: tk; anchors.fill: parent; radius: 8; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: ti; visible: ti.status === Image.Ready; maskEnabled: true; maskSource: tk; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                }
                Column {
                    x: 50
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 86
                    spacing: 2
                    T { width: parent.width; text: row.modelData.n; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                    T { text: row.modelData.x + " · " + row.modelData.sz + (row.modelData.w > 0 ? " · " + row.modelData.w + "×" + row.modelData.h : ""); font.pixelSize: 11; color: Ui.faint }
                }
                Btn { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 26; i: 11; c: Ui.dim; opacity: rm.containsMouse || hot ? 1 : .5; property bool hot: false; HoverHandler { onHoveredChanged: parent.hot = hovered } onTap: conv.rm(row.modelData.p) }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton; z: -1 }
            }
        }
        Item {
            id: dz
            y: conv.items.length ? parent.height - 46 : 34
            width: parent.width
            height: conv.items.length ? 46 : parent.height - 34
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: drop.containsDrag ? Ui.blue : "#26262a"
                    strokeWidth: 1
                    fillColor: drop.containsDrag ? "#0d1a2b" : "transparent"
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [3, 3]
                    PathRectangle { x: .5; y: .5; width: dz.width - 1; height: dz.height - 1; radius: 14 }
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 6
                Ico { visible: !conv.items.length; anchors.horizontalCenter: parent.horizontalCenter; n: "image"; s: 26; w: 1.6; c: Ui.dim }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: conv.items.length ? Ui.tr("Drop more images, or click to add") : Ui.tr("Drop images here"); font.pixelSize: conv.items.length ? 11 : 13; font.weight: conv.items.length ? Font.Normal : Font.Bold; color: conv.items.length ? Ui.faint : Ui.fg }
                T { visible: !conv.items.length; anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("or click to pick · JPG, PNG, WEBP, GIF, BMP, ICO"); font.pixelSize: 11; color: Ui.faint }
                T { visible: !conv.items.length; anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Everything stays on this PC"); font.pixelSize: 11; color: "#30d158" }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: conv.choose() }
            DropArea { id: drop; anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) { conv.add(d.urls.map(x => String(x))); d.acceptProposedAction() } } }
        }
        DropArea { anchors.fill: lv; onDropped: (d) => { if (d.hasUrls) { conv.add(d.urls.map(x => String(x))); d.acceptProposedAction() } } }
    }

    Rectangle { x: lpane.width + 14; width: 1; height: parent.height; color: r.line }

    Item {
        id: right
        x: lpane.width + 29
        width: parent.width - x
        height: parent.height

        Lbl { y: 6; text: Ui.cap(Ui.tr("FORMAT")) }
        Rectangle {
            id: fmt
            y: 24
            width: parent.width
            height: 36
            radius: 12
            color: r.surf
            border.width: 1
            border.color: r.line
            Row {
                anchors.fill: parent
                anchors.margins: 3
                Repeater {
                    model: [["jpg", "JPG"], ["png", "PNG"], ["webp", "WEBP"], ["pdf", "PDF"], ["ico", "ICO"]]
                    Rectangle {
                        required property var modelData
                        readonly property bool sel: r.o.fmt === modelData[0]
                        width: (fmt.width - 6) / 5
                        height: 30
                        radius: 8; scale: fm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: sel ? "#f2f2f4" : fm.containsMouse ? "#161618" : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                        T { anchors.centerIn: parent; text: Ui.tr(modelData[1]); font.pixelSize: 12; font.weight: Font.Bold; color: parent.sel ? "#0d0d0f" : Ui.dim ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: conv.set("fmt", parent.modelData[0]) }
                    }
                }
            }
        }

        Item {
            id: size
            y: 72
            width: parent.width
            height: 64
            readonly property bool can: r.o.fmt === "jpg" || r.o.fmt === "webp"
            Lbl { y: 4; text: Ui.cap(Ui.tr("SIZE")) }
            Row {
                anchors.right: parent.right
                spacing: 14
                visible: size.can
                Repeater {
                    model: [["quality", "Quality"], ["target", "Target size"]]
                    T {
                        required property var modelData
                        text: Ui.tr(modelData[1])
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: r.o.mode === modelData[0] ? Ui.fg : Ui.faint; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: conv.set("mode", parent.modelData[0]) }
                    }
                }
            }
            Item {
                y: 26
                width: parent.width
                height: 30
                visible: !size.can || r.o.mode === "quality"
                Rectangle {
                    id: tr
                    width: parent.width - 54
                    height: 4
                    radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#26262a"
                    opacity: r.o.fmt === "pdf" || r.o.fmt === "ico" ? .35 : 1
                    Rectangle { width: parent.width * (r.o.q - 5) / 95; height: parent.height; radius: 2; color: "#f2f2f4" }
                    Rectangle {
                        x: parent.width * (r.o.q - 5) / 95 - 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        radius: 8
                        color: "#ffffff"
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -10
                        enabled: r.o.fmt !== "pdf" && r.o.fmt !== "ico"
                        cursorShape: Qt.PointingHandCursor
                        function at(x) { conv.set("q", Math.round(5 + 95 * Math.max(0, Math.min(1, (x - 10) / tr.width)))) }
                        onPressed: (e) => at(e.x)
                        onPositionChanged: (e) => { if (pressed) at(e.x) }
                    }
                }
                T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: r.o.fmt === "png" ? (r.o.q >= 60 ? Ui.tr("Fast") : Ui.tr("Smaller")) : r.o.fmt === "pdf" || r.o.fmt === "ico" ? Ui.tr("Best") : r.o.q + "%"; font.pixelSize: 13; font.weight: Font.Bold; font.features: { "tnum": 1 } }
            }
            Row {
                y: 26
                spacing: 5
                visible: size.can && r.o.mode === "target"
                Repeater {
                    model: r.targets
                    Rectangle {
                        required property var modelData
                        readonly property bool sel: r.o.kb === modelData
                        width: tl.implicitWidth + 18
                        height: 28
                        radius: 8; scale: km.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: sel ? "#f2f2f4" : km.containsMouse ? "#161618" : r.surf
                        Behavior on color { ColorAnimation { duration: 140 } }
                        border.width: 1
                        border.color: r.line
                        T { id: tl; anchors.centerIn: parent; text: "≤ " + (parent.modelData >= 1024 ? parent.modelData / 1024 + " MB" : parent.modelData + " KB"); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.sel ? "#0d0d0f" : Ui.fg ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
                        MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: conv.set("kb", parent.modelData) }
                    }
                }
            }
        }
        T { y: 138; text: r.o.fmt === "pdf" ? Ui.tr("All images go into one PDF, one per page") : r.o.dest === "same" ? Ui.tr("Saved next to each original · never overwrites") : Ui.tr("Saved to Downloads › DeskHalo Converted"); font.pixelSize: 11; color: Ui.faint }

        Rectangle { y: 160; width: parent.width; height: 1; color: r.line }
        Item {
            y: 166
            width: parent.width
            height: 30
            Lbl { anchors.verticalCenter: parent.verticalCenter; text: Ui.cap(Ui.tr("RESIZE")) }
            Pickr { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; opts: r.sizes; cur: r.o.size; onPick: (v) => conv.set("size", v) }
        }
        Rectangle { y: 198; width: parent.width; height: 1; color: r.line }
        Item {
            y: 204
            width: parent.width
            height: 30
            Lbl { anchors.verticalCenter: parent.verticalCenter; text: Ui.cap(Ui.tr("SAVE TO")) }
            Pickr { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; opts: [["same", "Same folder"], ["downloads", "Downloads"]]; cur: r.o.dest; onPick: (v) => conv.set("dest", v) }
        }

        Item {
            y: parent.height - 40
            width: parent.width
            height: 40
            T { anchors.verticalCenter: parent.verticalCenter; text: conv.busy || conv.est; font.pixelSize: 11; color: Ui.faint }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(gl.implicitWidth + 36, conv.busy ? 150 : 0)
                height: 36
                radius: 18; scale: gm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                clip: true
                opacity: conv.items.length || conv.busy ? 1 : .4
                color: conv.busy ? "#1e1e21" : gm.containsMouse ? "#ffffff" : "#f2f2f4"
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Rectangle {
                    visible: !!conv.busy
                    height: parent.height
                    width: parent.width * Math.max(.06, conv.prog)
                    radius: 16
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#0a84ff" } GradientStop { position: 1; color: "#30d158" } }
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                }
                T { id: gl; color: conv.busy ? "#ffffff" : "#0d0d0f"; anchors.centerIn: parent; text: conv.busy ? Math.round(conv.prog * 100) + "%" : conv.items.length > 1 ? (r.o.fmt === "pdf" ? Ui.tr("Make PDF") : Ui.tr("Convert ") + conv.items.length + Ui.tr(" files")) : Ui.tr("Convert"); font.pixelSize: 13; font.weight: Font.Bold }
                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: conv.items.length > 0 && !conv.busy; onClicked: conv.go() }
            }
        }
    }

    Item {
        id: done
        anchors.fill: parent
        readonly property var d: conv.res
        readonly property bool ok: !!d.n
        property bool shown: false
        visible: opacity > 0
        opacity: shown ? 1 : 0
        z: 50
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Connections {
            target: conv
            function onChg() {
                if (conv.res.at && conv.res.at !== done.seen) { done.seen = conv.res.at; done.shown = true; pop.restart(); auto.restart() }
                else if (!conv.res.at) done.shown = false
            }
        }
        property real seen: 0
        Timer { id: auto; interval: 9000; onTriggered: { done.shown = false; conv.dismiss() } }
        Rectangle { anchors.fill: parent; radius: 16; color: Qt.rgba(0, 0, 0, .62) }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: { done.shown = false; conv.dismiss() } }
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: 360
            height: done.ok ? 214 : 170
            radius: 20
            color: "#0d0d0f"
            border.width: 1
            border.color: done.ok ? Qt.rgba(.19, .82, .35, .35) : Qt.rgba(1, .27, .23, .35)
            scale: .9
            MouseArea { anchors.fill: parent }
            SequentialAnimation {
                id: pop
                ParallelAnimation {
                    NumberAnimation { target: card; property: "scale"; from: .86; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                    NumberAnimation { target: ring; property: "scale"; from: .4; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                    NumberAnimation { target: halo; property: "scale"; from: .6; to: 1.9; duration: 900; easing.type: Easing.OutCubic }
                    NumberAnimation { target: halo; property: "opacity"; from: .7; to: 0; duration: 900 }
                }
            }
            Rectangle {
                id: halo
                anchors.horizontalCenter: parent.horizontalCenter
                y: 22
                width: 54
                height: 54
                radius: 27
                color: "transparent"
                border.width: 2
                border.color: done.ok ? "#30d158" : "#ff453a"
                opacity: 0
            }
            Rectangle {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                y: 22
                width: 54
                height: 54
                radius: 27
                gradient: Gradient { GradientStop { position: 0; color: done.ok ? "#34d17a" : "#ff6961" } GradientStop { position: 1; color: done.ok ? "#1fa95a" : "#d63a31" } }
                Ico { anchors.centerIn: parent; n: done.ok ? "check" : "x"; s: 24; w: 3; c: "#ffffff" }
            }
            Column {
                y: 88
                width: parent.width
                spacing: 4
                T { anchors.horizontalCenter: parent.horizontalCenter; text: done.ok ? (done.d.n === 1 ? (done.d.fmt === "PDF" ? Ui.tr("PDF ready") : Ui.tr("Image converted")) : done.d.n + Ui.tr(" images converted")) : Ui.tr("Couldn't convert"); font.pixelSize: 17; font.weight: Font.DemiBold }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: done.ok
                    textFormat: Text.StyledText
                    text: done.d.before + "  →  <b>" + done.d.after + "</b>" + (done.d.pct > 0 ? "  <font color='#30d158'>· " + done.d.pct + "% smaller</font>" : "")
                    font.pixelSize: 12
                    color: Ui.dim
                }
                T { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, card.width - 40); text: done.ok ? Ui.tr("Saved in ") + done.d.folder + (done.d.fail ? " · " + done.d.fail + Ui.tr(" skipped") : "") : Ui.tr("Those images could not be read"); font.pixelSize: 11; color: Ui.faint; elide: Text.ElideMiddle }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 6
                Repeater {
                    model: done.ok ? [["Show in folder", "folder", 1], ["Open", "link", 2], ["Done", "", 0]] : [["OK", "", 0]]
                    Rectangle {
                        required property var modelData
                        readonly property bool main: modelData[2] === 1
                        width: br.implicitWidth + 26
                        height: 32
                        radius: 16; scale: bm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        color: main ? (bm.containsMouse ? "#ffffff" : "#f2f2f4") : bm.containsMouse ? "#26262a" : "#1e1e21"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Row {
                            id: br
                            anchors.centerIn: parent
                            spacing: 6
                            Ico { visible: !!parent.parent.modelData[1]; n: parent.parent.modelData[1] || "x"; s: 12; w: 2; c: parent.parent.main ? "#0d0d0f" : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                            T { text: Ui.tr(parent.parent.modelData[0]); font.pixelSize: 12; font.weight: Font.Bold; color: parent.parent.main ? "#0d0d0f" : Ui.fg; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            id: bm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { const k = parent.modelData[2]; if (k === 1) conv.reveal(); else if (k === 2) conv.openit(); done.shown = false; conv.dismiss() }
                        }
                    }
                }
            }
        }
    }
}
