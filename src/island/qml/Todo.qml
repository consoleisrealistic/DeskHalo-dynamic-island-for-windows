import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    property string view: "today"
    property string lst: ""
    property string q: ""
    property string sort: "smart"
    property string open: ""
    property bool find: false
    property bool menu: false
    readonly property var c: todo.counts
    readonly property var sorts: [["smart", "Smart"], ["pri", "Priority"], ["due", "Due date"], ["manual", "Manual"]]
    function apply() { todo.pick(view, lst, q, sort) }
    function later(f) { lt.jobs.push(f); lt.restart() }
    Timer { id: lt; interval: 0; property var jobs: []; onTriggered: { var j = jobs; jobs = []; for (var i = 0; i < j.length; i++) j[i]() } }
    function tone(p) { return p === 3 ? Ui.red : p === 2 ? Ui.orange : p === 1 ? Ui.blue : Ui.faint }
    function dtone(k) { return k === "over" ? Ui.red : k === "today" ? Ui.green : k === "soon" ? Ui.blue : Ui.dim }
    function add() { if (todo.add(inp.text)) { inp.text = ""; pop.restart() } }
    Component.onCompleted: apply()
    onViewChanged: { open = ""; apply() }
    onLstChanged: { open = ""; apply() }
    onQChanged: apply()
    onSortChanged: apply()

    Rectangle {
        id: bar
        width: parent.width
        height: 38
        radius: 19
        color: Ui.card
        border.width: inp.activeFocus ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, .18)
        Rectangle {
            id: plus
            x: 5
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 14
            color: inp.text.trim() ? Ui.orange : Ui.hov
            Behavior on color { ColorAnimation { duration: 150 } }
            Ico { anchors.centerIn: parent; n: r.find ? "search" : "plus"; s: 14; w: 2.4; c: inp.text.trim() && !r.find ? "#000000" : Ui.dim }
            SequentialAnimation on scale { id: pop; running: false; NumberAnimation { to: 1.25; duration: 110 } NumberAnimation { to: 1; duration: 260; easing.type: Easing.OutBack } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.find ? (inp.text = "") : r.add() }
        }
        TextInput {
            id: inp
            x: 42
            width: parent.width - 42 - 44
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
            T { visible: !inp.text; text: r.find ? Ui.tr("Search tasks, notes, #tags or lists") : Ui.tr("Add a task, try: call mom tomorrow 6pm !! #home"); color: Ui.dim; font.pixelSize: 13 }
        }
        MouseArea { x: 42; width: inp.width; height: parent.height; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; inp.forceActiveFocus(); e.accepted = false } }
        Btn {
            anchors.right: parent.right
            anchors.rightMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            n: r.find ? "x" : "search"
            s: 28
            i: 13
            c: Ui.dim
            onTap: { r.find = !r.find; inp.text = ""; r.q = ""; if (r.find) { root.kb = true; inp.forceActiveFocus() } }
        }
    }

    Item {
        id: strip
        y: 44
        width: parent.width
        height: 28
        readonly property var pv: inp.text.trim() && !r.find ? todo.peek(inp.text) : null
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            visible: !!strip.pv
            T { anchors.verticalCenter: parent.verticalCenter; text: strip.pv && strip.pv.bits.length ? Ui.tr("Will add:") : Ui.tr("Plain task"); color: Ui.dim; font.pixelSize: 11 }
            Repeater {
                model: strip.pv ? strip.pv.bits : []
                Rectangle {
                    required property var modelData
                    readonly property color k: modelData[0] === "due" ? Ui.green : modelData[0] === "pri" ? Ui.red : modelData[0] === "rep" ? "#bf5af2" : modelData[0] === "list" ? Ui.blue : Ui.orange
                    anchors.verticalCenter: parent.verticalCenter
                    width: pl.implicitWidth + 16
                    height: 22
                    radius: 11
                    color: Qt.rgba(k.r * .2, k.g * .2, k.b * .2, 1)
                    border.width: 1
                    border.color: Qt.rgba(k.r, k.g, k.b, .4)
                    T { id: pl; anchors.centerIn: parent; text: (modelData[0] === "list" ? "@" : "") + modelData[1]; color: parent.k; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
                    scale: 0
                    Component.onCompleted: scale = 1
                    Behavior on scale { SpringAnimation { spring: 6; damping: .32 } }
                }
            }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            visible: !strip.pv
            Repeater {
                model: [["today", "Today", r.c.today || 0], ["upcoming", "Upcoming", r.c.upcoming || 0], ["all", "All", r.c.all || 0], ["done", "Done", 0]]
                Chip {
                    required property var modelData
                    t: modelData[1] + (modelData[2] ? "  " + modelData[2] : "")
                    height: 26
                    pad: 18
                    fs: 11
                    sel: r.view === modelData[0] && !r.find
                    c: modelData[0] === "today" && (r.c.over || 0) > 0 && !sel ? Ui.red : Ui.fg
                    onTap: { r.view = modelData[0]; r.find = false; r.q = ""; inp.text = "" }
                }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            visible: !strip.pv
            Chip { t: r.lst === "" ? Ui.tr("All lists") : "@" + r.lst; height: 26; pad: 16; fs: 11; c: r.lst ? Ui.blue : Ui.dim; onTap: r.menu = !r.menu }
            Chip { t: r.sorts.filter(x => x[0] === r.sort)[0][1]; height: 26; pad: 16; fs: 11; c: Ui.dim; onTap: { var i = r.sorts.findIndex(x => x[0] === r.sort); r.sort = r.sorts[(i + 1) % r.sorts.length][0] } }
        }
    }

    Item {
        id: head
        y: 76
        width: parent.width
        height: 22
        visible: r.view === "today" && !r.find && (r.c.todaytotal || 0) > 0
        readonly property real f: (r.c.todaytotal || 0) ? (r.c.donetoday || 0) / r.c.todaytotal : 0
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 120; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, .08)
            Rectangle { width: parent.width * head.f; height: parent.height; radius: 2.5; color: head.f >= 1 ? Ui.green : Ui.orange; Behavior on width { SpringAnimation { spring: 3; damping: .3 } } }
        }
        T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: head.f >= 1 ? Ui.tr("All done today") : (r.c.donetoday || 0) + Ui.tr(" of ") + r.c.todaytotal + Ui.tr(" done today"); color: head.f >= 1 ? Ui.green : Ui.dim; font.pixelSize: 11; font.weight: Font.DemiBold }
    }

    ListView {
        id: lv
        y: head.visible ? 100 : 78
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 5
        model: todo.rows
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 400
        section.property: "g"
        section.delegate: T { required property string section; text: Ui.tr(section); visible: section !== ""; height: section !== "" ? 22 : 0; topPadding: 6; color: section === "Overdue" ? Ui.red : Ui.dim; font.pixelSize: 11; font.weight: Font.Bold;  }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .92; to: 1; duration: 260; easing.type: Easing.OutBack } }
        displaced: Transition { NumberAnimation { properties: "y"; duration: 240; easing.type: Easing.OutCubic } }
        delegate: Item {
            id: card
            required property var modelData
            required property int index
            readonly property var d: modelData ? modelData : ({ id: "", t: "", done: false, p: 0, due: 0, tm: false, list: "", tags: [], note: "", subs: [], sd: 0, sn: 0, rep: "", rl: "", dl: "", dc: "", g: "" })
            readonly property bool ex: r.open === d.id
            readonly property bool meta: d.dl !== "" || d.rl !== "" || d.list !== "" || d.tags.length > 0 || d.sn > 0 || d.note !== ""
            property bool fin: d.done
            property real dy: 0
            width: lv.width
            height: (meta ? 48 : 38) + (ex ? ed.height + 8 : 0)
            z: dy !== 0 ? 10 : 0
            transform: Translate { y: card.dy }
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            onDChanged: fin = d.done

            Rectangle {
                anchors.fill: parent
                radius: 12
                color: card.ex ? Ui.hov : hov.hovered ? Qt.lighter(Ui.card, 1.25) : Ui.card
                border.width: card.dy !== 0 ? 1 : 0
                border.color: Ui.orange
                Behavior on color { ColorAnimation { duration: 120 } }
                clip: true
                Rectangle { x: 0; y: 10; width: 3; height: (card.meta ? 48 : 38) - 20; radius: 1.5; color: r.tone(card.d.p); visible: card.d.p > 0 && !card.fin }
            }
            HoverHandler { id: hov }
            MouseArea {
                width: parent.width
                height: card.meta ? 48 : 38
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (e) => { if (e.button === Qt.RightButton) todo.pri(card.d.id, (card.d.p + 1) % 4); else r.open = card.ex ? "" : card.d.id }
            }

            Item {
                id: box
                x: 10
                y: ((card.meta ? 48 : 38) - height) / 2
                width: 24
                height: 24
                Rectangle {
                    id: burst
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: 12
                    color: "transparent"
                    border.width: 2
                    border.color: Ui.green
                    opacity: 0
                }
                Rectangle {
                    id: ring
                    anchors.fill: parent
                    radius: 12
                    color: card.fin ? Ui.green : "transparent"
                    border.width: 2
                    border.color: card.fin ? Ui.green : card.d.p > 0 ? r.tone(card.d.p) : Qt.rgba(1, 1, 1, .32)
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        opacity: card.fin ? 1 : cm.containsMouse ? .45 : 0
                        ShapePath {
                            strokeColor: card.fin ? "#000000" : Ui.fg
                            strokeWidth: 2.4
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathPolyline { path: [Qt.point(7, 12.5), Qt.point(10.5, 16), Qt.point(17, 8.5)] }
                        }
                    }
                }
                SequentialAnimation {
                    id: tick
                    ScriptAction { script: card.fin = !card.fin }
                    ParallelAnimation {
                        SequentialAnimation { NumberAnimation { target: box; property: "scale"; to: .78; duration: 90 } NumberAnimation { target: box; property: "scale"; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 3 } }
                        SequentialAnimation { PropertyAction { target: burst; property: "opacity"; value: card.fin ? .9 : 0 } ParallelAnimation { NumberAnimation { target: burst; property: "scale"; from: 1; to: 2.2; duration: 420; easing.type: Easing.OutCubic } NumberAnimation { target: burst; property: "opacity"; to: 0; duration: 420 } } }
                    }
                    PauseAnimation { duration: 260 }
                    ScriptAction { script: { var i = card.d.id; if (i) r.later(function () { todo.tog(i) }) } }
                }
                MouseArea { id: cm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!tick.running) tick.start() }
            }

            T {
                x: 44
                y: card.meta ? 7 : (38 - height) / 2
                width: parent.width - 44 - (hov.hovered ? 92 : 14)
                text: card.d.t
                color: card.fin ? Ui.dim : Ui.fg
                font.pixelSize: 13
                font.weight: Font.Medium
                font.strikeout: card.fin
            }
            Row {
                x: 44
                y: 27
                spacing: 8
                visible: card.meta
                opacity: card.fin ? .5 : 1
                component M: Row {
                    property string ic
                    property string tx
                    property color k: Ui.dim
                    spacing: 3
                    visible: tx !== ""
                    Ico { anchors.verticalCenter: parent.verticalCenter; n: parent.ic; s: 11; w: 2.2; c: parent.k; visible: parent.ic !== "" }
                    T { text: Ui.tr(parent.tx); color: parent.k; font.pixelSize: 11; font.weight: Font.Medium; elide: Text.ElideNone }
                }
                M { ic: "cal"; tx: card.d.dl; k: r.dtone(card.d.dc) }
                M { ic: "sync"; tx: card.d.rl; k: "#bf5af2" }
                M { ic: "check"; tx: card.d.sn ? card.d.sd + "/" + card.d.sn : ""; k: card.d.sn && card.d.sd === card.d.sn ? Ui.green : Ui.dim }
                M { ic: "notes"; tx: card.d.note !== "" ? " " : "" }
                M { tx: card.d.list ? "@" + card.d.list : ""; k: Ui.blue }
                M { tx: card.d.tags.map(x => "#" + x).join(" "); k: Ui.orange }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 6
                y: ((card.meta ? 48 : 38) - height) / 2
                spacing: 2
                opacity: hov.hovered ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Btn { n: "flag"; s: 26; i: 13; c: card.d.p ? r.tone(card.d.p) : Ui.dim; onTap: todo.pri(card.d.id, (card.d.p + 1) % 4) }
                Btn { n: "trash"; s: 26; i: 13; c: Ui.dim; onTap: { var i = card.d.id; if (r.open === i) r.open = ""; snack.restart(); r.later(function () { todo.rm(i) }) } }
                Item {
                    width: 18
                    height: 26
                    visible: r.sort === "manual"
                    Ico { anchors.centerIn: parent; n: "grip"; s: 14; c: Ui.dim }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeVerCursor
                        property real y0: 0
                        onPressed: (e) => { y0 = mapToItem(lv.contentItem, e.x, e.y).y; root.hold = true }
                        onPositionChanged: (e) => card.dy = mapToItem(lv.contentItem, e.x, e.y).y - y0 + card.dy * 0
                        onReleased: (e) => {
                            var c = card.y + card.height / 2 + card.dy
                            var k = lv.indexAt(20, c)
                            card.dy = 0
                            root.hold = false
                            if (k >= 0 && k !== card.index) todo.place(card.d.id, k)
                        }
                    }
                }
            }

            Column {
                id: ed
                x: 12
                y: (card.meta ? 48 : 38) + 2
                width: parent.width - 24
                spacing: 6
                visible: card.ex
                opacity: card.ex ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                component Fld: Rectangle {
                    id: fd
                    property alias text: ti.text
                    property string hint
                    property string act
                    property alias input: ti
                    signal done(string v)
                    width: parent.width
                    height: 28
                    radius: 8
                    color: Qt.rgba(0, 0, 0, .35)
                    border.width: ti.activeFocus ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, .16)
                    TextInput {
                        id: ti
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: fd.act ? 64 : 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Ui.fg
                        font.pixelSize: 12
                        clip: true
                        selectByMouse: true
                        selectionColor: Ui.blue
                        onActiveFocusChanged: if (activeFocus) root.kb = true
                        onAccepted: { fd.done(text); focus = false }
                        onEditingFinished: fd.done(text)
                        T { anchors.verticalCenter: parent.verticalCenter; visible: !ti.text; text: Ui.tr(fd.hint); color: Ui.dim; font.pixelSize: 12 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; ti.forceActiveFocus(); e.accepted = false } }
                    Chip { visible: fd.act !== "" && ti.text.trim() !== ""; anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; height: 22; pad: 20; fs: 11; t: fd.act; sel: true; c: "#f2f2f4"; onTap: fd.done(ti.text) }
                }
                component Lab: T { width: 58; height: 26; verticalAlignment: Text.AlignVCenter; color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold;  }
                Fld { id: tf; hint: "Title"; text: card.d.t; onDone: (v) => todo.title(card.d.id, v) }
                Row {
                    spacing: 4
                    Lab { text: Ui.cap(Ui.tr("WHEN")) }
                    Fld { id: wf; width: 150; hint: "fri 5pm, in 2h, 3 dec"; onDone: (v) => { if (v.trim() && todo.when(card.d.id, v)) text = "" } }
                    Repeater {
                        model: [["Today", "today"], ["Tomorrow", "tomorrow"], ["Next week", "next week"], ["Clear", "clear"]]
                        Chip { required property var modelData; t: modelData[0]; height: 26; pad: 14; fs: 11; bg: Qt.rgba(0, 0, 0, .35); c: modelData[1] === "clear" ? Ui.dim : Ui.fg; onTap: todo.when(card.d.id, modelData[1]) }
                    }
                }
                Row {
                    spacing: 4
                    Lab { text: Ui.cap(Ui.tr("PRIORITY")) }
                    Repeater {
                        model: [["None", 0], ["Low", 1], ["Medium", 2], ["High", 3]]
                        Chip { required property var modelData; t: modelData[0]; height: 26; pad: 16; fs: 11; bg: Qt.rgba(0, 0, 0, .35); sel: card.d.p === modelData[1]; c: modelData[1] ? r.tone(modelData[1]) : Ui.fg; onTap: todo.pri(card.d.id, modelData[1]) }
                    }
                }
                Row {
                    spacing: 4
                    Lab { text: Ui.cap(Ui.tr("REPEAT")) }
                    Repeater {
                        model: [["Never", ""], ["Daily", "day"], ["Weekdays", "wkd"], ["Weekly", "week"], ["Monthly", "month"]]
                        Chip { required property var modelData; t: modelData[0]; height: 26; pad: 14; fs: 11; bg: Qt.rgba(0, 0, 0, .35); sel: card.d.rep === modelData[1]; c: "#bf5af2"; onTap: todo.rep(card.d.id, modelData[1]) }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    Lab { text: Ui.cap(Ui.tr("LIST")) }
                    Repeater {
                        model: ["Inbox"].concat(todo.lists.map(x => x.n))
                        Chip { required property string modelData; t: modelData; height: 26; pad: 14; fs: 11; bg: Qt.rgba(0, 0, 0, .35); sel: (card.d.list || "Inbox") === modelData; c: Ui.blue; onTap: todo.move(card.d.id, modelData) }
                    }
                }
                Column {
                    width: parent.width
                    spacing: 3
                    Repeater {
                        model: card.d.subs
                        Item {
                            required property var modelData
                            required property int index
                            width: parent.width
                            height: 24
                            Rectangle {
                                x: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                radius: 8
                                color: parent.modelData.d ? Ui.green : "transparent"
                                border.width: 1.6
                                border.color: parent.modelData.d ? Ui.green : Qt.rgba(1, 1, 1, .3)
                                Ico { anchors.centerIn: parent; n: "check"; s: 10; w: 2.6; c: "#000000"; visible: parent.parent.modelData.d }
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: todo.subtog(card.d.id, parent.parent.index) }
                            }
                            T { x: 28; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.t; font.pixelSize: 12; color: parent.modelData.d ? Ui.dim : Ui.fg; font.strikeout: parent.modelData.d }
                            Btn { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 22; i: 10; c: Ui.dim; onTap: todo.subrm(card.d.id, parent.index) }
                        }
                    }
                    Fld { hint: "+ Add a step"; act: "Add"; onDone: (v) => { if (v.trim()) { todo.sub(card.d.id, v); text = "" } } }
                }
                Rectangle {
                    width: parent.width
                    height: Math.max(46, nt.contentHeight + 14)
                    radius: 8
                    color: Qt.rgba(0, 0, 0, .35)
                    border.width: nt.activeFocus ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, .16)
                    TextEdit {
                        id: nt
                        anchors.fill: parent
                        anchors.margins: 7
                        anchors.leftMargin: 10
                        text: card.d.note
                        color: Ui.fg
                        font.pixelSize: 12
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        selectionColor: Ui.blue
                        textFormat: TextEdit.PlainText
                        onActiveFocusChanged: if (activeFocus) root.kb = true; else todo.notes(card.d.id, text)
                        T { visible: !nt.text; text: Ui.tr("Notes"); color: Ui.dim; font.pixelSize: 12 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; nt.forceActiveFocus(); e.accepted = false } }
                }
            }
        }
    }

    Column {
        anchors.centerIn: lv
        spacing: 8
        visible: lv.count === 0
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56
            height: 56
            Ring { anchors.fill: parent; w: 4; c: Ui.green; v: r.view === "today" && (r.c.todaytotal || 0) > 0 ? 1 : 0 }
            Ico { anchors.centerIn: parent; n: r.find ? "search" : r.view === "done" ? "trash" : "check"; s: 24; w: 2.4; c: r.view === "today" && (r.c.todaytotal || 0) > 0 ? Ui.green : Ui.faint }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: r.find ? (r.q ? Ui.tr("Nothing matches") : Ui.tr("Type to search")) : r.view === "today" ? ((r.c.todaytotal || 0) > 0 ? Ui.tr("Today is clear") : Ui.tr("Nothing due today")) : r.view === "done" ? Ui.tr("No finished tasks") : r.view === "upcoming" ? Ui.tr("Nothing coming up") : Ui.tr("No tasks yet"); font.weight: Font.DemiBold }
        T { anchors.horizontalCenter: parent.horizontalCenter; visible: !r.find; text: r.view === "done" ? Ui.tr("Tick a task and it lands here") : Ui.tr("Type above and press +"); color: Ui.dim; font.pixelSize: 11 }
    }

    Chip {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: r.view === "done" && lv.count > 0
        t: "Clear done"
        height: 26
        c: Ui.red
        bg: "#2e0f0d"
        onTap: todo.sweep()
    }

    Rectangle {
        id: sn
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        width: snr.width + 24
        height: 34
        radius: 17
        color: "#26262a"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .12)
        opacity: 0
        visible: opacity > 0
        Row {
            id: snr
            anchors.centerIn: parent
            spacing: 10
            T { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 220); text: Ui.tr("Deleted “") + todo.gone + "”"; font.pixelSize: 12 }
            Chip { t: "Undo"; height: 24; c: Ui.orange; bg: "#2b1d08"; onTap: { todo.undo(); snack.stop(); sn.opacity = 0 } }
        }
        SequentialAnimation {
            id: snack
            NumberAnimation { target: sn; property: "opacity"; to: 1; duration: 160 }
            PauseAnimation { duration: 4500 }
            NumberAnimation { target: sn; property: "opacity"; to: 0; duration: 300 }
            ScriptAction { script: todo.forget() }
        }
    }

    MouseArea { anchors.fill: parent; visible: r.menu; onClicked: r.menu = false }
    Rectangle {
        id: mn
        anchors.right: parent.right
        y: 74
        width: 200
        height: Math.min(parent.height - 80, mc.height + 16)
        radius: 12
        color: "#1e1e21"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .12)
        opacity: r.menu ? 1 : 0
        scale: r.menu ? 1 : .92
        transformOrigin: Item.TopRight
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        Flickable {
            anchors.fill: parent
            anchors.margins: 8
            contentHeight: mc.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: mc
                width: parent.width
                spacing: 2
                component Li: Rectangle {
                    property string n
                    property int k: -1
                    property bool del: false
                    width: mc.width
                    height: 28
                    radius: 8; scale: lm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    color: lm.containsMouse ? Ui.hov : (r.lst === n ? Qt.rgba(1, 1, 1, .06) : "transparent"); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    T { x: 10; anchors.verticalCenter: parent.verticalCenter; text: parent.n === "" ? Ui.tr("All lists") : parent.n; color: r.lst === parent.n ? Ui.blue : Ui.fg; font.pixelSize: 12; font.weight: r.lst === parent.n ? Font.DemiBold : Font.Normal }
                    T { anchors.right: parent.right; anchors.rightMargin: parent.del && lm.containsMouse ? 32 : 10; anchors.verticalCenter: parent.verticalCenter; text: parent.k >= 0 ? parent.k : ""; color: Ui.dim; font.pixelSize: 11 }
                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.lst = parent.n; r.menu = false } }
                    Btn { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: parent.del && lm.containsMouse; n: "x"; s: 22; i: 10; c: Ui.dim; onTap: todo.rmlist(parent.n) }
                }
                Li { n: "" }
                Li { n: "Inbox"; k: r.c.inbox || 0 }
                Repeater { model: todo.lists; Li { required property var modelData; n: modelData.n; k: modelData.c; del: true } }
                Fld2 { }
            }
        }
        component Fld2: Rectangle {
            width: mc.width
            height: 28
            radius: 8
            color: Qt.rgba(0, 0, 0, .35)
            TextInput {
                id: nl
                anchors.fill: parent
                anchors.leftMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Ui.fg
                font.pixelSize: 12
                clip: true
                maximumLength: 24
                onActiveFocusChanged: if (activeFocus) root.kb = true
                onAccepted: { todo.mklist(text); r.lst = text.trim().replace(/^@/, ""); text = ""; r.menu = false }
                T { anchors.verticalCenter: parent.verticalCenter; visible: !nl.text; text: Ui.tr("+ New list"); color: Ui.dim; font.pixelSize: 12 }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; nl.forceActiveFocus(); e.accepted = false } }
        }
    }
}
