import QtQuick
import "."

// Birthdays, the next one first, with a wish ready for each.
Item {
    id: r
    // "", "edit" or "wish"
    property string mode: bday.pick && bday.rows.some(x => x.id === bday.pick) ? "wish" : ""
    property var it: ({})
    readonly property var who: bday.rows.find(x => x.id === bday.pick) || ({})
    function when(x) { return x.left === 0 ? Ui.tr("Today") : x.left === 1 ? Ui.tr("Tomorrow") : x.left < 60 ? x.left + Ui.tr(" days") : Math.round(x.left / 30.4) + Ui.tr(" months") }
    function add() { it = {}; mode = "edit"; ed.fill() }
    function back() { bday.choose(""); mode = Qt.binding(() => bday.pick && bday.rows.some(x => x.id === bday.pick) ? "wish" : "") }

    component Box: Rectangle {
        id: bx
        property alias text: bi.text
        property string hint
        property int most: 60
        property bool num: false
        signal done()
        height: 32; radius: 10
        color: bi.activeFocus ? "#000000" : "#1a1a1d"
        border.width: 1; border.color: bi.activeFocus ? "#5e7bff" : "transparent"
        TextInput {
            id: bi
            anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 11
            verticalAlignment: TextInput.AlignVCenter
            color: Ui.fg; font.pixelSize: 12; clip: true; selectByMouse: true; selectionColor: Ui.blue; maximumLength: bx.most
            inputMethodHints: bx.num ? Qt.ImhDigitsOnly : Qt.ImhNone
            onActiveFocusChanged: if (activeFocus) root.kb = true
            onAccepted: bx.done()
            Keys.onEscapePressed: r.back()
            T { visible: !bi.text; anchors.verticalCenter: parent.verticalCenter; width: parent.width; text: Ui.tr(bx.hint); color: Ui.faint; font.pixelSize: 12 }
        }
    }

    // List
    ListView {
        id: lv
        visible: r.mode === "" && count > 0
        anchors.fill: parent
        clip: true; spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: bday.rows
        delegate: Rectangle {
            id: b
            required property var modelData
            readonly property bool now: modelData.left === 0
            width: lv.width; height: 46; radius: 13
            color: now ? Qt.alpha(modelData.col, .18) : bh.hovered ? "#161618" : "transparent"
            HoverHandler { id: bh }
            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: Qt.alpha(b.modelData.col, .3); T { visible: !b.now; anchors.centerIn: parent; text: b.modelData.n.slice(0, 1).toUpperCase(); font.pixelSize: 14; font.weight: Font.Bold; color: Qt.tint(b.modelData.col, Qt.rgba(1, 1, 1, .4)); elide: Text.ElideNone } Ico { visible: b.now; anchors.centerIn: parent; n: "cake"; s: 17; c: "#ffffff" } }
            T { x: 50; y: 6; width: parent.width - x - 170; text: b.modelData.n; font.pixelSize: 13; font.weight: Font.DemiBold }
            T { x: 50; y: 25; width: parent.width - x - 170; text: Ui.fd(new Date(b.modelData.at * 1000), "d MMMM") + (b.modelData.age ? Ui.tr("  ·  turns ") + b.modelData.age : "") + (b.modelData.rel ? "  ·  " + b.modelData.rel : ""); font.pixelSize: 11; color: Ui.dim }
            T { visible: !bh.hovered && !b.now; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: r.when(b.modelData); font.pixelSize: 12; font.weight: Font.DemiBold; color: b.modelData.left <= 7 ? Ui.orange : Ui.dim; elide: Text.ElideNone }
            Row {
                visible: bh.hovered || b.now
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Chip { objectName: "bdayWish"; height: 28; pad: 24; t: "Wish"; sel: b.now; bg: "#26262a"; c: b.now ? "#ffffff" : Ui.fg; onTap: bday.choose(b.modelData.id) }
                Btn { objectName: "bdayEdit"; n: "pen"; s: 28; i: 13; c: Ui.dim; onTap: { r.it = b.modelData; r.mode = "edit"; ed.fill() } }
            }
        }
    }
    Column {
        visible: r.mode === "" && !bday.rows.length
        anchors.centerIn: parent
        spacing: 7
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "cake"; s: 32; w: 1.5; c: "#ff9d7a" }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Never miss a birthday"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("DeskHalo reminds you and has a wish ready"); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
        Chip { objectName: "bdayFirst"; anchors.horizontalCenter: parent.horizontalCenter; height: 32; pad: 32; sel: true; c: "#f2f2f4"; t: "Add a birthday"; onTap: r.add() }
    }

    // Add or change one
    Item {
        id: ed
        visible: r.mode === "edit"
        anchors.fill: parent
        property int mo: 1
        property string err: ""
        property bool sure: false
        function fill() { const x = r.it; en.text = x.n || ""; dd.text = x.d ? String(x.d) : ""; mo = x.m || new Date().getMonth() + 1; yy.text = x.y ? String(x.y) : ""; rl.text = x.rel || ""; tl.text = x.tel || ""; nt.text = x.note || ""; err = ""; sure = false }
        function save() { err = bday.put({ id: r.it.id || "", n: en.text, d: parseInt(dd.text) || 0, m: mo, y: parseInt(yy.text) || 0, rel: rl.text, tel: tl.text, note: nt.text }); if (!err) r.back() }
        Column {
            width: parent.width; spacing: 6
            Box { id: en; objectName: "bdName"; width: parent.width; hint: "Name"; onDone: ed.save() }
            Row {
                width: parent.width; spacing: 6
                Box { id: dd; objectName: "bdDay"; width: 58; hint: "Day"; num: true; most: 2; onDone: ed.save() }
                Rectangle {
                    width: parent.width - 58 - 84 - 12; height: 32; radius: 10; color: "#1a1a1d"
                    Btn { objectName: "bdPrev"; n: "left"; s: 32; i: 11; onTap: ed.mo = ed.mo === 1 ? 12 : ed.mo - 1 }
                    T { anchors.centerIn: parent; text: Ui.fd(new Date(2001, ed.mo - 1, 1), "MMMM"); font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
                    Btn { anchors.right: parent.right; objectName: "bdNext"; n: "right"; s: 32; i: 11; onTap: ed.mo = ed.mo === 12 ? 1 : ed.mo + 1 }
                    MouseArea { anchors.fill: parent; anchors.leftMargin: 34; anchors.rightMargin: 34; onWheel: (e) => { ed.mo = (ed.mo - 1 + (e.angleDelta.y < 0 ? 1 : 11)) % 12 + 1 } }
                }
                Box { id: yy; width: 84; hint: "Year, if known"; num: true; most: 4; onDone: ed.save() }
            }
            Row {
                width: parent.width; spacing: 6
                Box { id: rl; width: (parent.width - 6) / 2; hint: "Friend, sister, boss…"; most: 30; onDone: ed.save() }
                Box { id: tl; width: (parent.width - 6) / 2; hint: "WhatsApp number"; most: 20; onDone: ed.save() }
            }
            Box { id: nt; width: parent.width; hint: "What they like, for gifts and wishes"; most: 200; onDone: ed.save() }
        }
        T { anchors.bottom: parent.bottom; anchors.bottomMargin: 40; width: parent.width; text: ed.err; color: Ui.orange; font.pixelSize: 11 }
        Row {
            anchors.bottom: parent.bottom; spacing: 6
            Chip { height: 32; bg: "#1e1e21"; t: "Back"; onTap: r.back() }
            Chip { visible: !!r.it.id; objectName: "bdDel"; height: 32; bg: "#2a1717"; c: "#ff8a80"; sel: ed.sure; t: ed.sure ? "Delete for good?" : "Delete"; onTap: { if (!ed.sure) { ed.sure = true; return } bday.rm(r.it.id); r.back() } }
        }
        Chip { anchors.bottom: parent.bottom; anchors.right: parent.right; objectName: "bdSave"; height: 32; pad: 34; sel: true; c: "#f2f2f4"; t: "Save"; onTap: ed.save() }
    }

    // A wish
    Item {
        id: ws
        visible: r.mode === "wish"
        anchors.fill: parent
        property string lg: ({ hi: "hi" })[hub.lcode] || (hub.holcountry() === "IN" ? "hinglish" : "en")
        property string tone: "warm"
        property int k: 0
        readonly property string made: r.who.id ? bday.wish(r.who.id, lg, tone, k) : ""
        onMadeChanged: wt.text = made
        onVisibleChanged: if (visible) { done.stop(); cp.ok = false }
        Connections { target: bday; function onChg() { if (bday.ai) wt.text = bday.ai } }
        Row {
            id: wh
            width: parent.width
            Btn { objectName: "bdBack"; n: "left"; s: 28; i: 11; onTap: r.back() }
            T { height: 28; verticalAlignment: Text.AlignVCenter; leftPadding: 4; width: 150; text: r.who.n || ""; font.pixelSize: 13; font.weight: Font.Bold }
        }
        Row {
            anchors.right: parent.right; spacing: 4
            Repeater { model: [["English", "en"], ["Hinglish", "hinglish"], ["हिन्दी", "hi"]]; Chip { required property var modelData; height: 26; pad: 18; fs: 11; t: modelData[0]; bg: "#1a1a1d"; c: "#f2f2f4"; sel: ws.lg === modelData[1]; onTap: ws.lg = modelData[1] } }
        }
        Rectangle {
            y: 36; width: parent.width; height: parent.height - 36 - 78; radius: 14; color: "#1a1a1d"
            Flickable {
                anchors.fill: parent; anchors.margins: 12; contentHeight: wt.height; clip: true
                TextEdit { id: wt; objectName: "wishText"; width: parent.width; text: ""; color: Ui.fg; font.family: Ui.font; font.pixelSize: 14; wrapMode: TextEdit.Wrap; selectByMouse: true; selectionColor: Ui.blue; opacity: bday.busy ? .4 : 1; onActiveFocusChanged: if (activeFocus) root.kb = true }
            }
        }
        Row {
            anchors.bottom: parent.bottom; anchors.bottomMargin: 38; spacing: 4
            Repeater { model: [["Warm", "warm"], ["Funny", "fun"], ["Short", "short"]]; Chip { required property var modelData; height: 28; pad: 20; fs: 11; t: modelData[0]; bg: "#1a1a1d"; c: "#f2f2f4"; sel: ws.tone === modelData[1]; onTap: ws.tone = modelData[1] } }
            Btn { objectName: "wishNext"; n: "sync"; s: 28; i: 12; onTap: ws.k++ }
        }
        Chip { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.bottomMargin: 38; height: 28; pad: 22; fs: 11; bg: "#1a1a1d"; t: bday.busy ? "Writing…" : "Write with AI"; onTap: bday.write(r.who.id, ws.lg, ws.tone) }
        Row {
            anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 6
            Chip { id: cp; property bool ok: false; objectName: "wishCopy"; height: 32; pad: 28; bg: "#1e1e21"; c: ok ? Ui.green : Ui.fg; t: ok ? "Copied" : "Copy"; onTap: { clipb.copy(wt.text); ok = true; done.restart() } Timer { id: done; interval: 1600; onTriggered: cp.ok = false } }
            Chip { objectName: "wishSend"; height: 32; pad: 30; sel: true; c: "#5ee08a"; t: "Open in WhatsApp"; onTap: bday.send(r.who.id, wt.text) }
        }
    }
}
