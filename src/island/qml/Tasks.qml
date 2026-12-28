import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    property string view: "today"
    property string lst: ""
    property string q: ""
    property string sort: cfg.tsort || "smart"
    property string open: ""
    property bool find: false
    signal focusOn()
    readonly property var c: todo.counts
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    readonly property real ratio: c.todaytotal > 0 ? c.donetoday / c.todaytotal : 0
    function apply() { todo.pick(view, lst, q, sort) }
    function tone(p) { return p === 3 ? "#ff453a" : p === 2 ? "#ff9f0a" : p === 1 ? "#0a84ff" : "#3a3a40" }
    function dtone(k) { return k === "over" ? "#ff453a" : k === "today" ? "#30d158" : k === "soon" ? "#0a84ff" : Ui.dim }
    function add() { if (todo.add(inp.text)) { inp.text = ""; pop.restart() } }
    Component.onCompleted: apply()
    onViewChanged: { open = ""; apply() }
    onLstChanged: { open = ""; apply() }
    onQChanged: apply()
    onSortChanged: { cfg.tsort = sort; apply() }

    component Pill: Rectangle {
        id: pl
        property string t
        property string n
        property bool on: false
        property color tint: "#ffffff"
        property int cnt: -1
        signal tap()
        width: pr.implicitWidth + 18
        height: 26
        radius: 13; scale: pm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: on ? "#f2f2f4" : pm.containsMouse ? "#1e1e21" : "transparent"
        border.width: on ? 0 : 1
        border.color: r.line
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: pr
            anchors.centerIn: parent
            spacing: 5
            Ico { visible: !!pl.n; n: pl.n || "plus"; s: 11; w: 2; c: pl.on ? "#0d0d0f" : pl.tint; anchors.verticalCenter: parent.verticalCenter }
            T { text: Ui.tr(pl.t); font.pixelSize: 11; font.weight: Font.Bold; color: pl.on ? "#0d0d0f" : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } anchors.verticalCenter: parent.verticalCenter }
            T { visible: pl.cnt > 0; text: pl.cnt; font.pixelSize: 11; font.weight: Font.Bold; color: pl.on ? Ui.faint : Ui.faint; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.tap() }
    }

    // Today, Upcoming, All, then your lists, each with its own icon and colour
    component Tab: Rectangle {
        id: tb
        property string t
        property string n
        property color k: Ui.dim
        property bool on: false
        property int cnt: 0
        signal tap()
        signal alt()
        width: tr_.implicitWidth + 24
        height: 32
        radius: 16
        color: on ? "#2a2a2f" : tm.containsMouse ? "#18181b" : "transparent"
        scale: tm.pressed ? .97 : 1
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Row {
            id: tr_
            anchors.centerIn: parent
            spacing: 7
            Ico { anchors.verticalCenter: parent.verticalCenter; n: tb.n; s: 14; w: 1.9; c: tb.on && tb.k === Ui.dim ? Ui.fg : tb.k }
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(tb.t); font.pixelSize: 12; font.weight: Font.DemiBold; color: tb.on ? Ui.fg : Ui.dim; elide: Text.ElideNone }
            T { visible: tb.cnt > 0; anchors.verticalCenter: parent.verticalCenter; text: tb.cnt; font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.faint; elide: Text.ElideNone }
        }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: (e) => e.button === Qt.RightButton ? tb.alt() : tb.tap() }
    }
    function goview(v) { r.lst = ""; r.view = v; r.pop_ = "" }
    function golist(n) { r.view = "all"; r.lst = n; r.pop_ = ""; seet.restart() }
    // The chosen tab comes into view.
    Timer { id: seet; interval: 60; onTriggered: { for (const k of tabr.children) if (k.visible && k.on && k.width > 0) { tabs.contentX = Math.max(0, Math.min(Math.max(0, tabs.contentWidth - tabs.width), k.x + k.width / 2 - tabs.width / 2)); break } } }
    property string pop_: ""        // "list" to make or change one, "more" for the menu
    property string was: ""         // the list that is being changed

    Item {
        id: head
        width: parent.width
        height: 32
        z: 3
        Flickable {
            id: tabs
            width: parent.width - 98
            height: parent.height
            contentWidth: tabr.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Behavior on contentX { enabled: cfg.anim && !tabs.moving; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            WheelHandler { onWheel: (e) => { tabs.contentX = Math.max(0, Math.min(Math.max(0, tabs.contentWidth - tabs.width), tabs.contentX - (e.angleDelta.y || -e.angleDelta.x) * .6)) } }
            Row {
                id: tabr
                spacing: 2
                Tab { objectName: "tabToday"; t: "Today"; n: "sun"; on: r.view === "today" && !r.lst; cnt: r.c.today || 0; onTap: r.goview("today") }
                Tab { objectName: "tabUpcoming"; t: "Upcoming"; n: "cal"; on: (r.view === "upcoming" || r.view.startsWith("day:")) && !r.lst; cnt: r.c.upcoming || 0; onTap: r.goview("upcoming") }
                Tab { objectName: "tabAll"; t: "All"; n: "lines"; on: r.view === "all" && !r.lst; cnt: r.c.all || 0; onTap: r.goview("all") }
                Tab { visible: r.view === "done"; t: "Done"; n: "check"; k: "#30d158"; on: true }
                Tab { t: "Inbox"; n: "inbox"; k: "#8b6cff"; on: r.lst === "Inbox"; cnt: r.c.inbox || 0; onTap: r.golist("Inbox") }
                Repeater { model: todo.lists; Tab { required property var modelData; objectName: "list_" + modelData.n; t: modelData.n; n: modelData.ic; k: modelData.k; on: r.lst === modelData.n; cnt: modelData.c; onTap: r.golist(modelData.n); onAlt: { r.was = modelData.n; r.pop_ = "list" } } }
            }
        }
        // More lists wait to the right
        Rectangle { visible: tabs.contentX + tabs.width < tabs.contentWidth - 4; x: tabs.width - 26; width: 26; height: 32; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(root.themeColors[1], 0) } GradientStop { position: 1; color: root.themeColors[1] } } }
        Row {
            anchors.right: parent.right
            Btn { objectName: "newList"; n: "plus"; s: 32; i: 15; c: Ui.dim; onTap: { r.was = ""; r.pop_ = r.pop_ === "list" ? "" : "list" } }
            Btn { objectName: "findTask"; n: "search"; s: 32; i: 14; c: r.find ? Ui.fg : Ui.dim; onTap: { r.find = !r.find; inp.text = ""; r.q = ""; if (r.find) { root.kb = true; inp.forceActiveFocus() } } }
            Btn { objectName: "moreTask"; n: "more"; s: 32; i: 16; c: Ui.dim; onTap: r.pop_ = r.pop_ === "more" ? "" : "more" }
        }
    }

    Rectangle {
        id: bar
        y: 40
        width: parent.width
        height: 40
        radius: 14
        color: "#141416"
        border.width: 1
        border.color: inp.activeFocus ? "#3f3f46" : "transparent"
        Rectangle {
            id: plus
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 8
            color: inp.text.trim() && !r.find ? "#f2f2f4" : "#232327"
            Behavior on color { ColorAnimation { duration: 150 } }
            Ico { anchors.centerIn: parent; n: r.find ? "search" : "plus"; s: 13; w: 2.4; c: inp.text.trim() && !r.find ? "#000000" : Ui.dim }
            SequentialAnimation on scale { id: pop; running: false; NumberAnimation { to: 1.22; duration: 110 } NumberAnimation { to: 1; duration: 260; easing.type: Easing.OutBack } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.find ? (inp.text = "") : r.add() }
        }
        TextInput {
            id: inp
            x: 42
            width: parent.width - 42 - 64
            anchors.verticalCenter: parent.verticalCenter
            color: Ui.fg
            font.pixelSize: 13
            clip: true
            selectByMouse: true
            selectionColor: Ui.blue
            maximumLength: 300
            onActiveFocusChanged: if (activeFocus) root.kb = true
            onTextChanged: if (r.find) r.q = text
            onAccepted: if (!r.find) r.add()
            Keys.onEscapePressed: { text = ""; if (r.find) { r.find = false; r.q = "" } focus = false }
            T { visible: !inp.text; text: r.find ? Ui.tr("Search tasks, notes, #tags or lists") : r.lst ? Ui.tr("Add to ") + Ui.tr(r.lst) : Ui.tr("Add a task, try: call mom tomorrow 6pm !! #family"); color: Ui.faint; font.pixelSize: 13 }
        }
        MouseArea { x: 42; width: inp.width; height: parent.height; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; inp.forceActiveFocus(); e.accepted = false } }
        Chip { objectName: "taskAdd"; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; visible: inp.text.trim() !== "" && !r.find; height: 28; pad: 26; fs: 12; t: "Add"; sel: true; c: "#f2f2f4"; onTap: r.add() }
        Btn { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; visible: r.find; n: "x"; s: 28; i: 11; c: Ui.dim; onTap: { r.find = false; inp.text = ""; r.q = "" } }
    }

    Item {
        id: hint
        y: 86
        width: parent.width
        readonly property var pv: inp.text.trim() && !r.find ? todo.peek(inp.text) : null
        readonly property bool week: !pv && !r.find && !r.lst && (r.view === "upcoming" || r.view.startsWith("day:"))
        readonly property bool prog: !pv && !r.find && !r.lst && r.view === "today" && (r.c.todaytotal || 0) > 0
        height: pv ? 24 : week ? 54 : prog ? 22 : 0
        Row {
            visible: !!hint.pv
            spacing: 5
            Repeater {
                model: hint.pv ? hint.pv.bits : []
                Rectangle {
                    required property var modelData
                    readonly property color k: ({ due: "#36d399", pri: "#ff6b81", rep: "#c79bff", list: "#4aa8ff", tag: "#ffb13d" })[modelData[0]] || Ui.dim
                    width: hb.implicitWidth + 36
                    height: 22
                    radius: 11
                    color: Qt.rgba(k.r, k.g, k.b, .16)
                    Ico { x: 9; anchors.verticalCenter: parent.verticalCenter; n: ({ due: "cal", pri: "flag", rep: "sync", list: "folder", tag: "lines" })[parent.modelData[0]] || "check"; s: 11; w: 2; c: parent.k }
                    T { id: hb; x: 25; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(String(parent.modelData[1])); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.k; elide: Text.ElideNone }
                }
            }
            T { visible: !!hint.pv && !hint.pv.bits.length; height: 22; verticalAlignment: Text.AlignVCenter; text: Ui.tr("Add dates like tomorrow 6pm, !! for priority, #tags, @list"); font.pixelSize: 11; color: Ui.faint }
        }
        Row {
            visible: hint.week
            spacing: 5
            Repeater {
                model: todo.week
                Rectangle {
                    id: wd
                    required property var modelData
                    required property int index
                    readonly property string v: "day:" + modelData.d
                    readonly property bool on: r.view === v
                    objectName: "week" + index
                    width: (hint.width - 30) / 7
                    height: 50
                    radius: 14
                    color: on ? "#f2f2f4" : wm.containsMouse ? "#222226" : "#141416"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 6; text: wd.index === 0 ? Ui.tr("Today") : new Date(wd.modelData.d * 1000).toLocaleString(Ui.loc, "ddd"); font.pixelSize: 11; font.weight: Font.Medium; color: wd.on ? "#55555c" : Ui.dim }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: wd.modelData.n; font.pixelSize: 14; font.weight: Font.Bold; color: wd.on ? "#111113" : Ui.fg }
                    Row { anchors.horizontalCenter: parent.horizontalCenter; y: 41; spacing: 3; Repeater { model: Math.min(4, wd.modelData.c); Rectangle { width: 4; height: 4; radius: 2; color: wd.modelData.hot ? "#ff6b81" : wd.on ? "#111113" : "#36d399" } } }
                    MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.view = wd.on ? "upcoming" : wd.v }
                }
            }
        }
        Item {
            visible: hint.prog
            width: parent.width
            height: 20
            Meter { anchors.verticalCenter: parent.verticalCenter; width: parent.width - pt.implicitWidth - 12 - (late.visible ? late.width + 8 : 0); v: r.ratio; a: r.ratio >= 1 ? "#22b35e" : "#ff9f43"; b: r.ratio >= 1 ? "#4fe08a" : "#ffc46b" }
            T { id: pt; anchors.right: parent.right; anchors.rightMargin: late.visible ? late.width + 8 : 0; anchors.verticalCenter: parent.verticalCenter; text: r.ratio >= 1 ? Ui.tr("All done for today") : r.c.donetoday + Ui.tr(" of ") + r.c.todaytotal; font.pixelSize: 11; font.weight: Font.DemiBold; color: r.ratio >= 1 ? "#4fe08a" : Ui.dim; elide: Text.ElideNone }
            Chip { id: late; objectName: "catchup"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: (r.c.over || 0) > 0; height: 20; pad: 18; fs: 11; t: "Move late ones to today"; bg: "#33191c"; c: "#ff8a99"; onTap: todo.catchup() }
        }
    }

    ListView {
        id: lv
        y: hint.y + hint.height + (hint.height ? 6 : 4)
        width: parent.width
        height: parent.height - y - (undo.visible ? 40 : 0)
        clip: true
        spacing: 5
        model: todo.rows
        property string keepId: ""
        property real keepOff: 0
        property bool reset: false
        function mark() {
            if (reset) return
            const i = indexAt(10, contentY + 1)
            const it = i >= 0 ? itemAtIndex(i) : null
            keepId = contentY > originY && it ? String(it.modelData.id) : ""
            keepOff = it ? contentY - it.y : 0
        }
        onContentYChanged: if (contentY > originY || moving) mark()
        onModelChanged: {
            const id = keepId, off = keepOff
            if (!id) return
            reset = true
            Qt.callLater(() => {
                const i = (todo.rows || []).findIndex(x => x.id === id)
                if (i >= 0) {
                    lv.positionViewAtIndex(i, ListView.Beginning)
                    lv.contentY = Math.max(lv.originY, Math.min(lv.contentY + off, lv.originY + lv.contentHeight - lv.height))
                }
                lv.reset = false
                lv.mark()
            })
        }
        cacheBuffer: 200
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property string g: modelData.g || ""
            readonly property bool showg: !!g && (index === 0 || (todo.rows[index - 1] || {}).g !== g)
            width: lv.width
            height: (showg ? 24 : 0) + row.height
            T { visible: cell.showg; y: 7; text: Ui.tr(cell.g); font.pixelSize: 11; font.weight: Font.DemiBold;  color: cell.g === "Overdue" ? "#ff453a" : cell.g === "Today" ? "#30d158" : Ui.faint }
        Rectangle {
            id: row
            y: cell.showg ? 24 : 0
            readonly property var m: cell.modelData
            readonly property bool ex: r.open === m.id
            width: lv.width
            height: ex ? 46 + det.height + 8 : 46
            onExChanged: if (ex) jump.restart()
            Timer { id: jump; interval: 230; onTriggered: lv.positionViewAtIndex(cell.index, ListView.Contain) }
            radius: 14
            color: ex || rm.containsMouse ? "#1c1c1f" : "#121214"
            clip: true
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            Rectangle {
                id: box
                x: 10
                y: 12
                width: 22
                height: 22
                radius: 11; scale: bm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: row.m.done ? "#30d158" : "transparent"
                border.width: row.m.done ? 0 : 2
                border.color: r.tone(row.m.p)
                Behavior on color { ColorAnimation { duration: 160 } }
                Ico { anchors.centerIn: parent; visible: row.m.done; n: "check"; s: 11; w: 3; c: "#000000" }
                Rectangle { anchors.centerIn: parent; visible: !row.m.done && bm.containsMouse; width: 10; height: 10; radius: 5; color: r.tone(row.m.p); opacity: .5 }
                MouseArea { id: bm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { tick.restart(); todo.tog(row.m.id) } }
                SequentialAnimation on scale { id: tick; running: false; NumberAnimation { to: 1.3; duration: 100 } NumberAnimation { to: 1; duration: 240; easing.type: Easing.OutBack } }
            }
            Column {
                x: 42
                y: row.m.dl || row.m.list || row.m.sn || row.m.tags.length || row.m.rep ? 6 : 14
                width: parent.width - 42 - (rm.containsMouse || row.ex ? 98 : 12); Behavior on width { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                spacing: 2
                T { width: parent.width; text: row.m.t; font.pixelSize: 13; font.weight: Font.DemiBold; color: row.m.done ? Ui.faint : Ui.fg; font.strikeout: row.m.done; elide: Text.ElideRight }
                Row {
                    spacing: 8
                    visible: !!(row.m.dl || row.m.list || row.m.sn || row.m.tags.length || row.m.rep)
                    Row { visible: !!row.m.dl; spacing: 3; Ico { n: "cal"; s: 9; w: 2; c: r.dtone(row.m.dc); anchors.verticalCenter: parent.verticalCenter } T { text: row.m.dl; font.pixelSize: 11; font.weight: Font.DemiBold; color: r.dtone(row.m.dc) } }
                    Row { visible: !!row.m.rep; spacing: 3; Ico { n: "sync"; s: 9; w: 2; c: Ui.faint; anchors.verticalCenter: parent.verticalCenter } T { text: row.m.rl; font.pixelSize: 11; color: Ui.faint } }
                    Row { visible: row.m.sn > 0; spacing: 3; Ico { n: "check"; s: 9; w: 2; c: row.m.sd === row.m.sn ? "#30d158" : Ui.faint; anchors.verticalCenter: parent.verticalCenter } T { text: row.m.sd + "/" + row.m.sn; font.pixelSize: 11; color: Ui.faint } }
                    Row { id: li; visible: !!row.m.list && !r.lst; spacing: 3; readonly property var l: todo.lists.find(x => x.n === row.m.list) || ({ ic: "folder", k: "#8b6cff" }); Ico { n: li.l.ic; s: 10; w: 2; c: li.l.k; anchors.verticalCenter: parent.verticalCenter } T { text: row.m.list; font.pixelSize: 11; color: li.l.k } }
                    T { visible: row.m.tags.length > 0; text: row.m.tags.map(x => "#" + x).join(" "); font.pixelSize: 11; color: "#64d2ff" }
                    T { visible: !!row.m.note; text: "· note"; font.pixelSize: 11; color: Ui.faint }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 4
                y: 9
                visible: rm.containsMouse || row.ex
                Btn { visible: !row.m.done && !row.ex; n: "next"; s: 28; i: 12; c: Ui.dim; onTap: todo.when(row.m.id, "tomorrow") }
                Btn { visible: !row.m.done; n: "timer"; s: 28; i: 13; c: "#ff9f0a"; onTap: { cfg.ftask = row.m.t; if (!live.focus.on) live.focuson(cfg.pfocus || 25, live.focus.sound || "off"); r.focusOn() } }
                Btn { n: row.ex ? "up" : "down"; s: 28; i: 12; c: Ui.dim; onTap: r.open = row.ex ? "" : row.m.id }
            }
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton; z: -1 }
            MouseArea { x: 40; width: parent.width - 120; height: 46; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: r.open = row.ex ? "" : row.m.id }

            Column {
                id: det
                x: 42
                y: 48
                width: parent.width - 54
                spacing: 8
                visible: row.ex
                Rectangle {
                    width: parent.width
                    height: Math.max(30, nt.implicitHeight + 14)
                    radius: 8
                    color: r.surf
                    border.width: 1
                    border.color: nt.activeFocus ? "#3a3a40" : r.line
                    TextEdit {
                        id: nt
                        x: 10
                        y: 7
                        width: parent.width - 20
                        text: row.m.note
                        wrapMode: TextEdit.Wrap
                        color: Ui.fg
                        font.pixelSize: 12
                        selectByMouse: true
                        onActiveFocusChanged: { if (activeFocus) root.kb = true; else if (text !== row.m.note) todo.notes(row.m.id, text) }
                        Component.onDestruction: if (activeFocus && text !== row.m.note) { const m = todo, i = row.m.id, t = text; Qt.callLater(() => m.notes(i, t)) }
                        T { visible: !nt.text; text: Ui.tr("Add a note"); color: Ui.faint; font.pixelSize: 12 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; nt.forceActiveFocus(); e.accepted = false } }
                }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: row.m.subs
                        Item {
                            required property var modelData
                            required property int index
                            width: parent.width
                            height: 24
                            Rectangle {
                                y: 5
                                width: 14
                                height: 14
                                radius: 4
                                color: parent.modelData.d ? "#30d158" : "transparent"
                                border.width: parent.modelData.d ? 0 : 1.5
                                border.color: Ui.faint
                                Ico { anchors.centerIn: parent; visible: parent.parent.modelData.d; n: "check"; s: 8; w: 3; c: "#000000" }
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: todo.subtog(row.m.id, parent.parent.index) }
                            }
                            T { x: 22; y: 4; width: parent.width - 50; text: Ui.tr(parent.modelData.t); font.pixelSize: 12; color: parent.modelData.d ? Ui.faint : Ui.dim; font.strikeout: !!parent.modelData.d }
                            Btn { anchors.right: parent.right; n: "x"; s: 22; i: 9; c: Ui.faint; onTap: todo.subrm(row.m.id, parent.index) }
                        }
                    }
                    Item {
                        width: parent.width
                        height: 24
                        Ico { y: 6; n: "plus"; s: 12; w: 2; c: si.text.trim() ? Ui.fg : Ui.faint }
                        TextInput {
                            id: si
                            x: 22
                            y: 4
                            width: parent.width - 22 - 56
                            color: Ui.fg
                            font.pixelSize: 12
                            clip: true
                            onActiveFocusChanged: if (activeFocus) root.kb = true
                            function add() { if (text.trim()) todo.sub(row.m.id, text); text = "" }
                            onAccepted: add()
                            T { visible: !si.text; text: Ui.tr("Add a step"); color: Ui.faint; font.pixelSize: 12 }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; si.forceActiveFocus(); e.accepted = false } }
                        Chip { anchors.right: parent.right; visible: si.text.trim() !== ""; height: 24; pad: 20; fs: 11; t: "Add"; sel: true; c: "#f2f2f4"; onTap: si.add() }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: [["None", 0], ["Low", 1], ["Medium", 2], ["High", 3]]
                        Pill { required property var modelData; t: modelData[0]; height: 24; n: modelData[1] ? "flag" : ""; tint: r.tone(modelData[1]); on: row.m.p === modelData[1]; onTap: todo.pri(row.m.id, modelData[1]) }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: [["Today", "today"], ["Tomorrow", "tomorrow"], ["Next week", "next week"], ["No date", "none"]]
                        Pill { required property var modelData; t: modelData[0]; n: "cal"; tint: Ui.dim; height: 24; onTap: todo.when(row.m.id, modelData[1]) }
                    }
                    Repeater {
                        model: [["Once", ""], ["Daily", "day"], ["Weekdays", "wkd"], ["Weekly", "week"], ["Monthly", "month"]]
                        Pill { required property var modelData; t: modelData[0]; height: 24; on: row.m.rep === modelData[1]; onTap: todo.rep(row.m.id, modelData[1]) }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    visible: todo.lists.length > 0
                    Repeater { model: [{ n: "Inbox", ic: "inbox", k: "#8b6cff" }].concat(todo.lists); Pill { required property var modelData; t: modelData.n; n: modelData.ic; tint: modelData.k; height: 24; on: (row.m.list || "Inbox") === modelData.n; onTap: todo.move(row.m.id, modelData.n) } }
                }
                Row {
                    spacing: 4
                    Pill { visible: !row.m.done; t: "Focus on this"; n: "timer"; tint: "#ff9f0a"; height: 26; onTap: { cfg.ftask = row.m.t; if (!live.focus.on) live.focuson(cfg.pfocus || 25, live.focus.sound || "off"); r.focusOn() } }
                    Pill { visible: !row.m.done; t: "Snooze 1h"; n: "bell"; tint: Ui.dim; height: 26; onTap: todo.snooze(row.m.id, 60) }
                    Pill { t: "Delete"; n: "trash"; tint: "#ff453a"; height: 26; onTap: { r.open = ""; todo.rm(row.m.id) } }
                }
            }
        }
        }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 } NumberAnimation { property: "x"; from: -12; to: 0; duration: 240; easing.type: Easing.OutCubic } }
        displaced: Transition { NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic } }
    }

    Column {
        anchors.horizontalCenter: lv.horizontalCenter
        y: lv.y + Math.max(8, (lv.height - 124) / 2 - 8)
        visible: lv.count === 0
        spacing: 7
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 58
            height: 58
            radius: 20
            readonly property var l: todo.lists.find(x => x.n === r.lst) || null
            readonly property color k: r.view === "today" && r.c.donetoday ? "#36d399" : l ? l.k : r.lst === "Inbox" ? "#8b6cff" : "#d9dae0"
            color: Qt.rgba(k.r, k.g, k.b, .12)
            Ico { anchors.centerIn: parent; n: r.q ? "search" : parent.l ? parent.l.ic : r.lst === "Inbox" ? "inbox" : r.view === "today" ? (r.c.donetoday ? "check" : "sun") : r.view === "done" ? "check" : r.view === "all" ? "lines" : "cal"; s: 25; w: 1.7; c: parent.k }
        }
        Item { width: 1; height: 1 }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: r.q ? Ui.tr("No matches") : r.lst ? Ui.tr("This list is empty") : r.view === "today" ? (r.c.donetoday ? Ui.tr("All done for today") : Ui.tr("Nothing due today")) : r.view === "done" ? Ui.tr("Nothing finished yet") : r.view === "upcoming" ? Ui.tr("Nothing coming up") : r.view.startsWith("day:") ? Ui.tr("Nothing on this day") : Ui.tr("No tasks yet"); font.pixelSize: 14; font.weight: Font.Bold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: r.q ? Ui.tr("Try another word or #tag") : r.view === "today" && !r.lst ? Ui.tr("Add a task above and it is due today") : r.view.startsWith("day:") ? Ui.tr("A task you add now is due on this day") : Ui.tr("Type above and press Enter"); font.pixelSize: 12; color: Ui.faint }
    }

    Rectangle {
        id: undo
        anchors.bottom: parent.bottom
        width: parent.width
        height: 34
        radius: 10
        visible: !!todo.gone
        color: "#1e1e21"
        Timer { running: undo.visible; interval: 6000; onTriggered: todo.forget() }
        T { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; text: Ui.tr("Deleted “") + todo.gone + "”"; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideRight }
        Pill { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; t: "Undo"; n: "undo"; tint: "#ff9f0a"; onTap: todo.undo() }
    }

    // Menus
    MouseArea { anchors.fill: parent; visible: r.pop_ !== ""; z: 8; onClicked: r.pop_ = "" }
    component Pop: Rectangle {
        property bool on: false
        default property alias inside: pin.data
        z: 9
        y: 38
        radius: 18
        color: "#1c1c1f"
        border.width: 1
        border.color: "#2e2e33"
        opacity: on ? 1 : 0
        visible: opacity > 0
        scale: on ? 1 : .95
        transformOrigin: Item.TopRight
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }
        Item { id: pin; anchors.fill: parent }
    }
    Pop {
        id: lp
        on: r.pop_ === "list"
        anchors.right: parent.right
        width: 292
        height: 206
        property string ic: "folder"
        property string k: "#8b6cff"
        property bool own: false
        function go() { const n = todo.shape(r.was, ln.text, ic, k); if (n) r.golist(n) }
        onOnChanged: if (on) { own = r.was !== ""; const l = todo.lists.find(x => x.n === r.was); ln.text = r.was; ic = l ? l.ic : "folder"; k = l ? l.k : "#8b6cff"; root.kb = true; ln.forceActiveFocus() }
        Rectangle {
            x: 12; y: 12; width: parent.width - 24; height: 38; radius: 12; color: "#0d0d0f"
            Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: lp.ic; s: 16; c: lp.k }
            TextInput {
                id: ln
                objectName: "listName"
                x: 38; width: parent.width - 48; height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: Ui.fg; font.pixelSize: 13; font.weight: Font.DemiBold; maximumLength: 24; clip: true; selectByMouse: true
                onActiveFocusChanged: if (activeFocus) root.kb = true
                onAccepted: lp.go()
                onTextChanged: if (lp.on && !lp.own) { const g = text.trim() ? todo.guess(text) : ["folder", "#8b6cff"]; lp.ic = g[0]; lp.k = g[1] }
                Keys.onEscapePressed: r.pop_ = ""
                T { anchors.verticalCenter: parent.verticalCenter; visible: !ln.text; text: Ui.tr("Name of the list"); font.pixelSize: 13; color: Ui.faint }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; ln.forceActiveFocus(); e.accepted = false } }
        }
        Grid {
            x: 12; y: 60; columns: 8; spacing: 4
            Repeater {
                model: ["folder", "cart", "work", "bolt", "home", "book", "heart", "plane", "gift", "note", "call", "spark", "cam", "game", "flag", "pet"]
                Rectangle { required property string modelData; width: 30; height: 28; radius: 9; color: lp.ic === modelData ? "#34343a" : im.containsMouse ? "#26262a" : "transparent"; Ico { anchors.centerIn: parent; n: parent.modelData; s: 15; w: 1.9; c: lp.ic === parent.modelData ? lp.k : Ui.dim } MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { lp.ic = parent.modelData; lp.own = true } } }
            }
        }
        Row {
            x: 14; y: 130; spacing: 12
            Repeater {
                model: ["#8b6cff", "#4aa8ff", "#36d399", "#ffb13d", "#ff6b81", "#ff8fd0", "#5ad1e6", "#c0c4cc"]
                Rectangle { required property string modelData; width: 22; height: 22; radius: 11; color: modelData; border.width: lp.k === modelData ? 2 : 0; border.color: "#ffffff"; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { lp.k = parent.modelData; lp.own = true } } }
            }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 12; y: 164; spacing: 6
            Chip { visible: r.was !== ""; t: "Delete list"; height: 30; bg: "transparent"; c: "#ff8a99"; onTap: { todo.rmlist(r.was); r.goview("all") } }
            Chip { objectName: "listSave"; t: r.was ? "Save" : "Create list"; height: 30; pad: 30; sel: true; c: ln.text.trim() ? "#f2f2f4" : "#7a7a82"; onTap: lp.go() }
        }
    }
    Pop {
        id: mp
        on: r.pop_ === "more"
        anchors.right: parent.right
        width: 206
        height: mc.height + 16
        component It: Rectangle {
            id: it
            property string t
            property string n
            property bool on: false
            property color k: Ui.fg
            signal tap()
            width: mc.width; height: 30; radius: 10
            color: im2.containsMouse ? "#2a2a2f" : "transparent"
            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: it.n; s: 13; w: 1.9; c: it.k === Ui.fg ? Ui.dim : it.k }
            T { x: 32; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(it.t); font.pixelSize: 12; font.weight: Font.Medium; color: it.k }
            Ico { visible: it.on; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; n: "check"; s: 12; w: 2.4; c: "#36d399" }
            MouseArea { id: im2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.pop_ = ""; it.tap() } }
        }
        Column {
            id: mc
            x: 8; y: 8; width: parent.width - 16
            It { t: "Smart order"; n: "spark"; on: r.sort === "smart"; onTap: r.sort = "smart" }
            It { t: "By priority"; n: "flag"; on: r.sort === "pri"; onTap: r.sort = "pri" }
            It { t: "By date"; n: "cal"; on: r.sort === "due"; onTap: r.sort = "due" }
            It { t: "As added"; n: "lines"; on: r.sort === "manual"; onTap: r.sort = "manual" }
            Item { width: 1; height: 9; Rectangle { y: 4; width: mc.width; height: 1; color: "#2e2e33" } }
            It { t: r.view === "done" ? "Back to today" : "Finished tasks"; n: "check"; onTap: r.goview(r.view === "done" ? "today" : "done") }
            It { visible: (r.c.done || 0) > 0; t: "Clear finished"; n: "trash"; k: "#ff8a99"; onTap: todo.sweep() }
            It { visible: r.lst !== "" && r.lst !== "Inbox"; t: "Change this list"; n: "pen"; onTap: { r.was = r.lst; r.pop_ = "list" } }
        }
    }
}
