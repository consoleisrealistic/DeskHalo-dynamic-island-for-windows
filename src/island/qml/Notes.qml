import QtQuick
import "."

Item {
    id: r
    objectName: "notespage"
    anchors.fill: parent
    property string cur: ""
    property var it: ({})
    property string q: ""
    property string msg: ""
    property string path: ""
    property string pop: ""
    property var fs: ({})
    property bool loading: false
    readonly property var tones: ["#1e1e21", "#77172e", "#692b17", "#7c4a03", "#264d3b", "#0c625d", "#256377", "#284255", "#472e5b", "#6c394f", "#4b443a", "#26262a"]
    readonly property var faces: [["Default", ""], ["Serif", "Georgia"], ["Mono", "Cascadia Mono"], ["Hand", "Segoe Print"], ["Ink", "Ink Free"]]
    readonly property var inks: ["", "#ff6b6b", "#ffa94d", "#ffd43b", "#69db7c", "#4dabf7", "#b197fc", "#f783ac", "#ced4da"]
    readonly property var marks: ["", "#665c00", "#7a3e00", "#1e5631", "#164a64", "#4c2a7a", "#7a1f4a"]
    readonly property var shown: { var o = [], k = q.toLowerCase(); for (var i = 0; i < notes.items.length; i++) { var n = notes.items[i]; if (!k || n.title.toLowerCase().indexOf(k) >= 0 || n.body.toLowerCase().indexOf(k) >= 0) o.push(n) } return o }
    readonly property color tone: tones[it.tone || 0] || tones[0]

    Connections { target: notes; function onOut(p) { r.say(p ? "Saved " + p.split(/[\\/]/).pop() : "Could not save", p) } }
    function say(m, p) { msg = m; path = p || ""; mt.restart() }
    function open(i, nofocus) {
        if (cur && cur !== i) push()
        loading = true
        cur = i
        it = notes.get(i)
        tt.text = it.title || ""
        ed.text = it.html || ""
        loading = false
        pop = ""
        if (!nofocus) Qt.callLater(() => { if (!tt.text && !ed.length) tt.forceActiveFocus(); else { ed.forceActiveFocus(); ed.cursorPosition = ed.length } })
    }
    function fresh() { open(notes.make()) }
    function shut() { push(); cur = ""; pop = "" }
    function push() { if (cur && !loading) { sv.stop(); notes.put(cur, tt.text, ed.text) } }
    function setp(k, v) { notes.prop(cur, k, v); it = notes.get(cur) }
    function f(op, v) { notes.fmt(ed.textDocument, ed.selectionStart, ed.selectionEnd, op, v || ""); ed.forceActiveFocus(); look(); dirty() }
    function look() { if (cur) fs = notes.state(ed.textDocument, ed.selectionStart, ed.selectionEnd) }
    function dirty() { if (!loading) sv.restart() }

    Timer { id: mt; interval: 4000; onTriggered: r.msg = "" }
    onVisibleChanged: if (!visible && sv.running) push()
    Connections { target: notes; function onSaveRequested() { if (sv.running) r.push() } }
    Component.onCompleted: if (!cur && shown.length) open(shown[0].id, true)
    Connections { target: notes; function onChg() { if (r.cur && !ed.activeFocus && !tt.activeFocus && !sv.running && notes.items.some(x => x.id === r.cur)) { const c = r.cur; r.cur = ""; r.open(c, true) } else if (r.cur && !notes.items.some(x => x.id === r.cur)) { r.cur = ""; if (r.shown.length) r.open(r.shown[0].id, true) } else if (!r.cur && r.shown.length) r.open(r.shown[0].id, true) } }
    Timer { id: sv; interval: 450; onTriggered: r.push() }
    Connections { target: root; function onWantkbChanged() { if (root.wantkb && root.page === "notes" && r.cur) ed.forceActiveFocus() } }

    component Fb: Rectangle {
        id: fb
        property string n
        property string t
        property bool on: false
        property string tip
        signal tap
        width: t ? Math.max(30, ftx.implicitWidth + 16) : 30
        height: 30
        radius: 8; scale: fm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: on ? Qt.rgba(1, 1, 1, .16) : fm.containsMouse ? Qt.rgba(1, 1, 1, .08) : "transparent"
        Behavior on color { ColorAnimation { duration: 100 } }
        Ico { visible: !!fb.n; anchors.centerIn: parent; n: fb.n; s: 15; w: 2; c: fb.on ? "#ffffff" : Ui.fg }
        T { id: ftx; visible: !!fb.t; anchors.centerIn: parent; text: Ui.tr(fb.t); font.pixelSize: 12; font.weight: Font.Bold; color: fb.on ? "#ffffff" : Ui.fg ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }}
        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fb.tap() }
    }
    component Sep: Rectangle { width: 1; height: 18; anchors.verticalCenter: parent ? parent.verticalCenter : undefined; color: Qt.rgba(1, 1, 1, .1) }

    Item {
        id: list
        width: 214
        height: parent.height

        Row {
            id: top
            height: 28
            spacing: 8
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Notes"); font.pixelSize: 15; font.weight: Font.Bold }
            T { anchors.verticalCenter: parent.verticalCenter; text: notes.items.length; color: Ui.faint; font.pixelSize: 11 }
        }
        Btn { anchors.right: parent.right; y: -1; n: "plus"; s: 30; i: 14; c: Ui.fg; bg: "#1e1e21"; onTap: r.fresh() }
        Rectangle {
            y: 36
            width: parent.width
            height: 30
            radius: 8
            color: "#0d0d0f"
            border.width: 1
            border.color: sq.activeFocus ? "#3a3a40" : "#1e1e21"
            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 12; w: 2; c: Ui.faint }
            TextInput {
                id: sq
                x: 28
                width: parent.width - 36
                anchors.verticalCenter: parent.verticalCenter
                color: Ui.fg
                font.pixelSize: 12
                clip: true
                onTextChanged: r.q = text
                onActiveFocusChanged: if (activeFocus) root.kb = true
                T { visible: !sq.text; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Search"); color: Ui.faint; font.pixelSize: 12 }
            }
        }

        ListView {
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
            id: gv
            y: 76
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: 2
            model: r.shown
            boundsBehavior: Flickable.StopAtBounds
            section.property: "pin"
            section.delegate: Item {
                required property bool section
                width: gv.width
                height: 22
                T { y: 4; x: 6; text: parent.section ? Ui.tr("Pinned") : Ui.tr("Notes"); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint }
            }
            delegate: Rectangle {
                id: cd
                required property var modelData
                required property int index
                readonly property bool on: r.cur === modelData.id
                width: gv.width
                height: 52
                radius: 10; scale: cm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: on ? "#1e1e21" : cm.containsMouse ? "#161618" : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Rectangle { visible: cd.on; x: 0; y: 12; width: 3; height: parent.height - 24; radius: 1.5; color: (cd.modelData.ti || 0) ? r.tones[cd.modelData.ti] : "#ffb340" }
                Rectangle { x: 10; y: 12; width: 8; height: 8; radius: 4; color: r.tones[cd.modelData.ti] || r.tones[0]; border.width: 1; border.color: "#33ffffff" }
                Column {
                    x: 26
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 34
                    spacing: 2
                    T { width: parent.width; text: cd.modelData.title || (cd.modelData.body || Ui.tr("New note")).split("\n")[0]; font.pixelSize: 12; font.weight: Font.DemiBold; font.family: cd.modelData.face || Ui.font; elide: Text.ElideRight }
                    T { width: parent.width; text: cd.modelData.when + (cd.modelData.body ? " · " + cd.modelData.body.replace(/\s+/g, " ") : ""); color: Ui.faint; font.pixelSize: 11; elide: Text.ElideRight }
                }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.open(cd.modelData.id) }
            }
        }
        T { anchors.centerIn: gv; visible: !r.shown.length; text: r.q ? Ui.tr("No notes match") : Ui.tr("No notes yet"); color: Ui.faint; font.pixelSize: 12 }
    }

    Rectangle { x: list.width + 12; width: 1; height: parent.height; color: "#1e1e21" }

    Column {
        x: list.width + 25
        width: parent.width - x
        anchors.verticalCenter: parent.verticalCenter
        visible: !r.cur
        spacing: 10
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 50
            height: 50
            radius: 16
            color: "#161618"
            border.width: 1
            border.color: "#1e1e21"
            Ico { anchors.centerIn: parent; n: "pen"; s: 22; w: 1.8; c: "#ffb340" }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Write something down"); font.pixelSize: 14; font.weight: Font.Bold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Lists, checklists, colours — saved as you type"); color: Ui.faint; font.pixelSize: 11 }
        Chip { anchors.horizontalCenter: parent.horizontalCenter; t: "New note"; sel: true; height: 32; onTap: r.fresh() }
    }

    Item {
        id: page
        x: list.width + 25
        width: parent.width - x
        height: parent.height
        visible: opacity > 0
        opacity: r.cur ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }

        Rectangle {
            anchors.fill: parent
            radius: 20
            // A plain note sits straight on the island; only a note you gave a colour has a sheet.
            color: (r.it.tone || 0) === 0 ? "transparent" : r.tone
            Behavior on color { ColorAnimation { duration: 250 } }
        }

        Row {
            id: hd
            x: 8
            y: 6
            spacing: 4
            TextInput {
                id: tt
                width: page.width - 190
                anchors.verticalCenter: parent.verticalCenter
                color: Ui.fg
                font.pixelSize: 19
                font.weight: Font.Bold
                font.family: r.faces[r.it.face || 0][1] || Ui.font
                clip: true
                selectByMouse: true
                onTextChanged: r.dirty()
                onActiveFocusChanged: if (activeFocus) root.kb = true
                Keys.onReturnPressed: ed.forceActiveFocus()
                T { visible: !tt.text; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Title"); color: Qt.rgba(1, 1, 1, .35); font.pixelSize: 19; font.weight: Font.Bold }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 6
            spacing: 2
            Fb { n: "pin"; on: !!r.it.pin; onTap: r.setp("pin", !r.it.pin) }
            Fb { n: "spark"; on: r.pop === "style"; onTap: r.pop = r.pop === "style" ? "" : "style" }
            Fb { n: "save"; on: r.pop === "save"; onTap: r.pop = r.pop === "save" ? "" : "save" }
            Fb { n: "copy"; onTap: { r.push(); clipb.copy(notes.plaintext(r.cur)); r.say("Copied") } }
            Fb { n: "trash"; onTap: { var i = r.cur; r.cur = ""; notes.drop(i); r.say("Note deleted", "undo") } }
        }

        Flickable {
            id: tb
            x: 8
            y: 42
            width: parent.width - 16
            height: 32
            contentWidth: tr.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: tr
                spacing: 2
                Fb { n: "undo"; onTap: { ed.undo(); r.dirty() } }
                Fb { n: "redo"; onTap: { ed.redo(); r.dirty() } }
                Sep {}
                Fb { n: "bold"; on: !!r.fs.b; onTap: r.f("b") }
                Fb { n: "italic"; on: !!r.fs.i; onTap: r.f("i") }
                Fb { n: "under"; on: !!r.fs.u; onTap: r.f("u") }
                Fb { t: "S"; on: !!r.fs.s; onTap: r.f("s"); Rectangle { anchors.centerIn: parent; width: 12; height: 1.6; color: parent.on ? "#ffffff" : Ui.fg ; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }} }
                Sep {}
                Fb { t: "H1"; on: r.fs.h === 1; onTap: r.f("h", "1") }
                Fb { t: "H2"; on: r.fs.h === 2; onTap: r.f("h", "2") }
                Fb { t: "H3"; on: r.fs.h === 3; onTap: r.f("h", "3") }
                Sep {}
                Fb { n: "ul"; on: !!r.fs.ul && !r.fs.ck; onTap: r.f("ul") }
                Fb { n: "ol"; on: !!r.fs.ol; onTap: r.f("ol") }
                Fb { n: "check"; on: !!r.fs.ck; onTap: r.f("ck") }
                Sep {}
                Fb {
                    t: "A"
                    on: r.pop === "ink"
                    onTap: r.pop = r.pop === "ink" ? "" : "ink"
                    Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 5; anchors.horizontalCenter: parent.horizontalCenter; width: 14; height: 3; radius: 1.5; color: r.fs.col || "#ff6b6b" }
                }
                Fb { n: "hl"; on: r.pop === "mark"; onTap: r.pop = r.pop === "mark" ? "" : "mark" }
                Sep {}
                Fb { n: "lines"; on: r.fs.al === 1 || !r.fs.al; onTap: r.f("al", "l") }
                Fb { t: "≡"; on: r.fs.al === 4; onTap: r.f("al", "c") }
                Fb { n: "x"; onTap: r.f("clear") }
            }
        }

        Rectangle {
            x: 10
            y: 78
            width: parent.width - 20
            height: parent.height - 78 - 26
            radius: 12
            color: "transparent"
            Flickable {
                id: fl
                anchors.fill: parent
                anchors.margins: 12
                contentHeight: ed.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                function see(c) { if (contentY > c.y) contentY = c.y; else if (contentY + height < c.y + c.height) contentY = c.y + c.height - height }
                TextEdit {
                    id: ed
                    width: fl.width
                    height: Math.max(fl.height, implicitHeight)
                    color: Ui.fg
                    font.pixelSize: 14
                    font.family: r.faces[r.it.face || 0][1] || Ui.font
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    persistentSelection: true
                    selectionColor: "#3d6dff"
                    textFormat: TextEdit.RichText
                    onTextChanged: r.dirty()
                    onCursorRectangleChanged: fl.see(cursorRectangle)
                    onCursorPositionChanged: r.look()
                    onSelectionEndChanged: r.look()
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    Keys.onPressed: (e) => {
                        if (e.modifiers & Qt.ControlModifier) {
                            var k = { [Qt.Key_B]: "b", [Qt.Key_I]: "i", [Qt.Key_U]: "u" }[e.key]
                            if (k) { r.f(k); e.accepted = true; return }
                            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (notes.tick(ed.textDocument, ed.cursorPosition)) r.dirty(); e.accepted = true; return }
                            if (e.key === Qt.Key_S) { r.push(); r.say("Saved"); e.accepted = true; return }
                        }
                        if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) {
                            if (notes.enter(ed.textDocument, ed.cursorPosition)) { e.accepted = true; r.dirty(); r.look() }
                        }
                    }
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        grabPermissions: PointerHandler.ApprovesTakeOverByAnything
                        onTapped: (ep) => {
                            var p = ed.positionAt(ep.position.x, ep.position.y)
                            var st = notes.state(ed.textDocument, p, p)
                            if (st.ck && ep.position.x < ed.positionToRectangle(notes.bstart(ed.textDocument, p)).x) { if (notes.tick(ed.textDocument, p)) r.dirty() }
                        }
                    }
                    T { visible: !ed.length && !ed.preeditText; text: Ui.tr("Start writing…"); color: Qt.rgba(1, 1, 1, .35); font.pixelSize: 14; font.family: ed.font.family }
                }
            }
        }

        T {
            x: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: (r.it.id ? (notes.items.filter(x => x.id === r.cur)[0] || {}).when || "" : "") + " · " + (ed.length ? ed.getText(0, ed.length).trim().split(/\s+/).filter(x => x).length : 0) + Ui.tr(" words")
            color: Qt.rgba(1, 1, 1, .45)
            font.pixelSize: 11
        }

        Rectangle {
            id: pp
            visible: opacity > 0
            opacity: r.pop ? 1 : 0
            scale: r.pop ? 1 : .94
            transformOrigin: Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            anchors.right: parent.right
            anchors.rightMargin: 10
            y: r.pop === "ink" || r.pop === "mark" ? 76 : 40
            width: pc.width + 24
            height: pc.height + 20
            radius: 12
            color: "#161618"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .1)
            z: 5
            MouseArea { anchors.fill: parent }
            Column {
                id: pc
                x: 12
                y: 10
                spacing: 8
                T { visible: r.pop === "style"; text: Ui.tr("Colour"); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold }
                Row {
                    visible: r.pop === "style"
                    spacing: 6
                    Repeater {
                        model: r.tones.length
                        Rectangle {
                            required property int index
                            width: 24
                            height: 24
                            radius: 12
                            color: r.tones[index]
                            border.width: (r.it.tone || 0) === index ? 2 : 1
                            border.color: (r.it.tone || 0) === index ? "#ffffff" : Qt.rgba(1, 1, 1, .15)
                            Ico { visible: (r.it.tone || 0) === index; anchors.centerIn: parent; n: "check"; s: 11; w: 2.4 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.setp("tone", parent.index) }
                        }
                    }
                }
                T { visible: r.pop === "style"; text: Ui.tr("Font"); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold }
                Row {
                    visible: r.pop === "style"
                    spacing: 4
                    Repeater {
                        model: r.faces
                        Chip { required property var modelData; required property int index; t: modelData[0]; height: 28; bg: "#26262a"; sel: (r.it.face || 0) === index; onTap: r.setp("face", index) }
                    }
                }
                Row {
                    visible: r.pop === "ink" || r.pop === "mark"
                    spacing: 6
                    Repeater {
                        model: r.pop === "mark" ? r.marks : r.inks
                        Rectangle {
                            required property string modelData
                            width: 24
                            height: 24
                            radius: 12
                            color: modelData || "transparent"
                            border.width: 1.5
                            border.color: modelData ? Qt.rgba(1, 1, 1, .2) : Qt.rgba(1, 1, 1, .4)
                            Rectangle { visible: !parent.modelData; anchors.centerIn: parent; width: 16; height: 1.6; rotation: -45; color: Qt.rgba(1, 1, 1, .6) }
                            T { visible: r.pop === "mark" && !!parent.modelData; anchors.centerIn: parent; text: "A"; font.pixelSize: 11; font.weight: Font.Bold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { r.f(r.pop === "mark" ? "mark" : "col", parent.modelData); r.pop = "" } }
                        }
                    }
                }
                T { visible: r.pop === "save"; text: Ui.tr("Save to Documents › Notes as"); color: Ui.dim; font.pixelSize: 11; font.weight: Font.Bold }
                Row {
                    visible: r.pop === "save"
                    spacing: 4
                    Repeater {
                        model: [["PDF", "pdf"], ["Word-friendly HTML", "html"], ["Markdown", "md"], ["Text", "txt"]]
                        Chip {
                            required property var modelData
                            t: modelData[0]
                            height: 28
                            bg: "#26262a"
                            c: Ui.blue
                            onTap: { r.push(); notes.export(r.cur, modelData[1]); r.pop = "" }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: tm.implicitWidth + (r.path ? 90 : 28)
        height: 28
        radius: 14
        color: "#26262a"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .1)
        visible: opacity > 0
        opacity: r.msg ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        z: 9
        T { id: tm; x: 14; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(r.msg); font.pixelSize: 11; font.weight: Font.DemiBold }
        T {
            visible: !!r.path
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: r.path === "undo" ? Ui.tr("Undo") : Ui.tr("Show")
            color: Ui.blue
            font.pixelSize: 11
            font.weight: Font.Bold
            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: { if (r.path === "undo") notes.undrop(); else shelf.show(r.path); r.msg = "" } }
        }
    }
}
