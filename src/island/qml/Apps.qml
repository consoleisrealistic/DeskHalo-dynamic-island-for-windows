import QtQuick
import "."

// The launcher: what is in the Start menu without the tools and manuals, with a mark under everything that is open.
Item {
    id: r
    anchors.fill: parent
    property string cat: "all"
    property var menu: null         // the app whose menu is open
    property bool spin: false
    readonly property bool main: root.hold !== undefined     // the island's own page, not the desktop widget
    readonly property bool on: visible && main && root.st === "open"
    onOnChanged: { apps.watch(on); if (on) last = apps.recent }
    Component.onCompleted: { last = apps.recent; if (on) apps.watch(true) }
    // The last used ones as they were when the page opened, so nothing jumps away under the pointer.
    property var last: []
    Component.onDestruction: if (on) apps.watch(false)

    readonly property var pinset: { const m = {}; apps.pins.forEach(x => m[x.p] = 1); return m }
    // Pinned ones first, then the last used, then the rest from A to Z.
    readonly property var every: {
        apps.count
        const seen = {}, out = []
        const now = {}
        apps.find("").forEach(x => now[x.p] = x)
        apps.pins.concat(last.filter(x => now[x.p]).map(x => now[x.p])).concat(apps.find("")).forEach(x => { if (!seen[x.p]) { seen[x.p] = 1; out.push(x) } })
        return out
    }
    readonly property int live: every.filter(x => apps.live[x.p]).length
    readonly property var cats: {
        const n = {}
        every.forEach(x => n[x.c] = (n[x.c] || 0) + 1)
        const out = [["all", "All", 0]]
        if (live) out.push(["run", "Running", live])
        for (const c of [["code", "AI & Code"], ["web", "Web"], ["media", "Media"], ["chat", "Chat"], ["games", "Games"], ["apps", "Apps"]]) if (n[c[0]]) out.push([c[0], c[1], 0])
        if (apps.hidden.length) out.push(["hidden", "Hidden", apps.hidden.length])
        return out
    }
    onCatsChanged: if (!cats.some(c => c[0] === cat)) cat = "all"
    readonly property var rows: cat === "all" ? every : cat === "hidden" ? apps.hidden : cat === "run" ? every.filter(x => apps.live[x.p]) : every.filter(x => x.c === cat)

    // "Microsoft Word" and "Google Chrome" would all be cut off after the same first word.
    function brief(n) { return n === "Visual Studio Code" ? "VS Code" : n.replace(/^(Microsoft|Google|Mozilla|Adobe|File) (?=\S)/, "") }
    function go(x, fresh) {
        if (fresh) apps.run(x.p)
        else apps.front(x.p)
        if (!main || !root.hold) root.shut()
    }
    function ask(x, it, mx, my) { pop.at = it.mapToItem(r, mx, my); menu = x }

    component Face: Item {
        id: fc
        property var m
        property bool press: false
        property bool hot: false
        scale: press ? .88 : hot ? 1.07 : 1
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            radius: width * .26
            visible: im.status !== Image.Ready
            color: "#232327"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .06)
            T { anchors.centerIn: parent; text: (r.brief(fc.m.n) || "?").slice(0, 1).toUpperCase(); font.pixelSize: fc.width * .44; font.weight: Font.DemiBold; elide: Text.ElideNone }
        }
        Image { id: im; anchors.fill: parent; source: fc.m.i; asynchronous: true; mipmap: true; fillMode: Image.PreserveAspectFit }
    }
    component Mark: Rectangle {
        property bool up: false
        width: up ? 10 : 0
        height: 3
        radius: 1.5
        color: Ui.green
        opacity: up ? 1 : 0
        Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 160 } }
    }

    Item {
        id: bar
        width: parent.width
        height: 32
        Rectangle {
            id: box
            width: q.text ? parent.width : 164
            height: parent.height
            radius: 16
            color: q.activeFocus ? "#232327" : Ui.card
            border.width: 1
            border.color: q.activeFocus ? Qt.rgba(1, 1, 1, .16) : "transparent"
            Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 14; c: Ui.dim }
            TextInput {
                objectName: "appq"
                id: q
                x: 34
                width: parent.width - x - (text ? 40 : 10)
                anchors.verticalCenter: parent.verticalCenter
                color: Ui.fg
                font.pixelSize: 13
                clip: true
                selectByMouse: true
                selectionColor: Ui.blue
                Keys.onPressed: (e) => {
                    if (!q.text) return
                    if (e.key === Qt.Key_Down) fl.move(1)
                    else if (e.key === Qt.Key_Up) fl.move(-1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) fl.go(e.modifiers & Qt.ControlModifier)
                    else if (e.key === Qt.Key_Escape) q.text = ""
                    else return
                    e.accepted = true
                }
                onActiveFocusChanged: if (activeFocus) { root.kb = true; seek.warm() }
                T { visible: !q.text; width: q.width; text: r.every.length ? Ui.tr("Search {n} apps").replace("{n}", r.every.length) : Ui.tr("Search apps, files and emoji"); color: Ui.dim }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; q.forceActiveFocus(); e.accepted = false } }
            Btn { visible: q.text !== ""; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 24; i: 11; c: Ui.dim; onTap: q.text = "" }
        }

        Flickable {
            id: strip
            x: box.width + 10
            width: side.x - x - 8 - (over ? 22 : 0)
            readonly property bool over: chips.width > side.x - x - 8
            height: parent.height
            visible: !q.text
            contentWidth: chips.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            WheelHandler { onWheel: (e) => strip.contentX = Math.max(0, Math.min(Math.max(0, strip.contentWidth - strip.width), strip.contentX - e.angleDelta.y * .5)) }
            Row {
                id: chips
                height: parent.height
                spacing: 2
                Repeater {
                    model: r.cats
                    Rectangle {
                        id: ch
                        required property var modelData
                        readonly property bool sel: r.cat === modelData[0]
                        objectName: "appcat_" + modelData[0]
                        anchors.verticalCenter: parent.verticalCenter
                        width: cr.width + 18
                        height: 26
                        radius: 13
                        color: sel ? "#38383d" : cm.containsMouse ? "#1f1f22" : "transparent"
                        Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 130 } }
                        Row {
                            id: cr
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle { visible: ch.modelData[0] === "run"; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: Ui.green }
                            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(ch.modelData[1]); font.pixelSize: 12; font.weight: ch.sel ? Font.DemiBold : Font.Medium; color: ch.sel ? Ui.fg : "#a6a6ad"; elide: Text.ElideNone }
                            T { visible: ch.modelData[2] > 0; anchors.verticalCenter: parent.verticalCenter; text: ch.modelData[2]; font.pixelSize: 11; color: Ui.dim; elide: Text.ElideNone }
                        }
                        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.cat = ch.modelData[0]; gv.contentY = 0; lv.contentY = 0 } }
                    }
                }
            }
        }

        Btn { visible: strip.visible && strip.over; x: strip.x + strip.width; anchors.verticalCenter: parent.verticalCenter; n: strip.contentX > strip.contentWidth - strip.width - 4 ? "left" : "right"; s: 22; i: 11; c: "#a6a6ad"; onTap: { slide.to = n === "left" ? 0 : Math.min(strip.contentWidth - strip.width, strip.contentX + strip.width * .8); slide.restart() } }
        NumberAnimation { id: slide; target: strip; property: "contentX"; duration: cfg.anim ? 240 : 0; easing.type: Easing.OutCubic }

        Row {
            id: side
            anchors.right: parent.right
            height: parent.height
            visible: !q.text
            spacing: 2
            Btn { objectName: "appView"; anchors.verticalCenter: parent.verticalCenter; n: cfg.applist ? "grid" : "ul"; s: 28; i: 14; c: "#a6a6ad"; onTap: cfg.applist = !cfg.applist }
            Btn {
                objectName: "appRefresh"
                anchors.verticalCenter: parent.verticalCenter
                n: "sync"
                s: 28
                i: 14
                c: "#a6a6ad"
                dis: apps.reading
                onTap: apps.refresh()
                RotationAnimation on rotation { running: apps.reading && r.visible && cfg.anim; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onStopped: if (target) target.rotation = 0 }
            }
            // Locked, the page stays open while apps are started from it.
            Rectangle {
                objectName: "appLock"
                visible: r.main
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool up: r.main && root.hold
                width: lk.width + 18
                height: 26
                radius: 13
                color: up ? Qt.alpha(Ui.green, .18) : lm.containsMouse ? "#1f1f22" : "transparent"
                Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 130 } }
                Row {
                    id: lk
                    anchors.centerIn: parent
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; n: "lock"; s: 12; w: 2; c: parent.parent.up ? Ui.green : "#a6a6ad" }
                    T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Lock"); font.pixelSize: 12; font.weight: Font.Medium; color: parent.parent.up ? Ui.green : "#a6a6ad"; elide: Text.ElideNone }
                }
                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.hold = !root.hold }
            }
        }
    }

    GridView {
        id: gv
        objectName: "appGrid"
        visible: !q.text && !cfg.applist
        y: 46
        width: parent.width
        height: parent.height - y
        cellWidth: width / Math.max(4, Math.floor(width / 90))
        cellHeight: 80
        clip: true
        model: visible ? r.rows : []
        boundsBehavior: Flickable.StopAtBounds
        Glide { on: gv }
        delegate: Item {
            id: tile
            required property var modelData
            readonly property bool up: !!apps.live[modelData.p]
            width: gv.cellWidth
            height: gv.cellHeight
            Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 14; color: ma.containsMouse || r.menu && r.menu.p === tile.modelData.p ? "#1b1b1e" : "transparent"; Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 120 } } }
            Face { anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 36; height: 36; m: tile.modelData; press: ma.pressed; hot: ma.containsMouse; opacity: r.cat === "hidden" ? .55 : 1 }
            Ico { visible: !!r.pinset[tile.modelData.p]; x: parent.width - 21; y: 9; n: "pin"; s: 10; w: 2; c: Ui.faint }
            T { x: 5; y: 51; width: parent.width - 10; text: r.brief(tile.modelData.n); font.pixelSize: 11; font.weight: Font.Medium; horizontalAlignment: Text.AlignHCenter }
            Mark { anchors.horizontalCenter: parent.horizontalCenter; y: 69; up: tile.up }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (e) => { if (e.button === Qt.RightButton) r.ask(tile.modelData, ma, e.x, e.y); else r.go(tile.modelData, e.modifiers & Qt.ControlModifier) }
            }
        }
    }
    GridView {
        id: lv
        objectName: "appList"
        visible: !q.text && cfg.applist
        y: 42
        width: parent.width
        height: parent.height - y
        cellWidth: width / 2
        cellHeight: 42
        clip: true
        model: visible ? r.rows : []
        boundsBehavior: Flickable.StopAtBounds
        Glide { on: lv }
        delegate: Item {
            id: line
            required property var modelData
            readonly property bool up: !!apps.live[modelData.p]
            width: lv.cellWidth
            height: lv.cellHeight
            Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 11; color: mb.containsMouse || r.menu && r.menu.p === line.modelData.p ? "#1b1b1e" : "transparent"; Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 120 } } }
            Face { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; m: line.modelData; press: mb.pressed; opacity: r.cat === "hidden" ? .55 : 1 }
            T { x: 48; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 48 - 42; text: line.modelData.n; font.pixelSize: 12; font.weight: Font.Medium }
            Ico { visible: !!r.pinset[line.modelData.p]; x: parent.width - 42; anchors.verticalCenter: parent.verticalCenter; n: "pin"; s: 11; w: 2; c: Ui.faint }
            Mark { x: parent.width - 16 - width / 2; anchors.verticalCenter: parent.verticalCenter; up: line.up }
            MouseArea {
                id: mb
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (e) => { if (e.button === Qt.RightButton) r.ask(line.modelData, mb, e.x, e.y); else r.go(line.modelData, e.modifiers & Qt.ControlModifier) }
            }
        }
    }

    // Typing looks through everything, not only apps.
    FindList { id: fl; y: 44; width: parent.width; height: parent.height - y; visible: q.text !== ""; text: q.text; onOpened: root.shut() }

    // Nothing to show yet: say what the search box can also do, with examples you can press.
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 88
        width: parent.width - 80
        visible: r.every.length === 0 && r.cat !== "hidden" && !q.text
        spacing: 4
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Indexing your Start menu…"); font.pixelSize: 15; font.weight: Font.DemiBold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("This box also calculates and converts"); color: Ui.dim; font.pixelSize: 12 }
        Item { width: 1; height: 8 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Repeater {
                model: ["18% of 2400", "5 km in miles", "100 usd in eur"]
                Chip { required property string modelData; t: modelData; height: 30; bg: "#161618"; onTap: { q.text = modelData; root.kb = true; q.forceActiveFocus() } }
            }
        }
    }

    // The menu of one app
    MouseArea { anchors.fill: parent; z: 40; visible: r.menu !== null; acceptedButtons: Qt.LeftButton | Qt.RightButton; onPressed: r.menu = null; onWheel: r.menu = null }
    Rectangle {
        id: pop
        objectName: "appMenu"
        z: 41
        property point at
        x: Math.max(0, Math.min(r.width - width, at.x + 4))
        y: Math.max(0, Math.min(r.height - height, at.y + 4))
        width: 172
        height: items.height + 10
        radius: 13
        color: "#1c1c1f"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .1)
        visible: opacity > 0
        opacity: r.menu ? 1 : 0
        scale: r.menu ? 1 : .95
        transformOrigin: Item.TopLeft
        Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 110 } }
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        property var of: null
        Connections { target: r; function onMenuChanged() { if (r.menu) pop.of = r.menu } }
        readonly property bool up: of !== null && !!apps.live[of.p]
        readonly property bool out: of !== null && apps.hidden.some(x => x.p === of.p)
        component Act: Rectangle {
            id: ac
            property string t
            property string n
            property color c: Ui.fg
            signal tap()
            x: 5
            width: 162
            height: visible ? 30 : 0
            radius: 9
            color: am.containsMouse ? Ui.hov : "transparent"
            Ico { x: 9; anchors.verticalCenter: parent.verticalCenter; n: ac.n; s: 13; c: ac.c }
            T { x: 31; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 38; text: Ui.tr(ac.t); font.pixelSize: 12; font.weight: Font.Medium; color: ac.c }
            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ac.tap(); r.menu = null } }
        }
        Column {
            id: items
            y: 5
            Act { t: pop.up ? "Bring to front" : "Open"; n: pop.up ? "wins" : "ext"; onTap: r.go(pop.of, false) }
            Act { objectName: "appNew"; visible: pop.up; t: "Open again"; n: "plus"; onTap: r.go(pop.of, true) }
            Act { objectName: "appPin"; visible: !pop.out; t: pop.of && r.pinset[pop.of.p] ? "Unpin" : "Pin"; n: "pin"; onTap: apps.pin(pop.of.p) }
            Act { visible: pop.of !== null && pop.of.p.slice(0, 6) !== "shell:"; t: "Show in folder"; n: "folder"; onTap: { apps.reveal(pop.of.p); if (!r.main || !root.hold) root.shut() } }
            Act { objectName: "appHide"; t: pop.out ? "Show on this page" : "Hide"; n: pop.out ? "check" : "unseen"; c: pop.out ? Ui.green : Ui.fg; onTap: apps.veil(pop.of.p, !pop.out) }
        }
    }
}
