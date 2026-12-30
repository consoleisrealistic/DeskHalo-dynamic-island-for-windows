import QtQuick
import "."

Item {
    id: r
    property string kind: "sum"
    readonly property bool sum: kind === "sum"
    readonly property var o: asker.out
    readonly property bool mine: o.kind === kind
    readonly property bool busy: mine && !!o.busy
    readonly property string src: cfg.sumsrc || "text"
    readonly property string tone: cfg.wtone || "improve"
    readonly property color acc: Ui.fg
    property string flash: ""
    readonly property var tones: [["grammar", "Fix grammar"], ["improve", "Improve"], ["professional", "Professional"], ["casual", "Casual"], ["friendly", "Friendly"], ["formal", "Formal"],
        ["shorten", "Shorten"], ["expand", "Expand"], ["simplify", "Simplify"], ["persuasive", "Persuasive"], ["creative", "Creative"], ["confident", "Confident"], ["humanize", "Humanize"], ["custom", "Custom…"]]
    readonly property var lens: [["brief", "Brief"], ["points", "Points"], ["detailed", "Detailed"]]
    readonly property string input: sum && src === "web" ? url.text : ed.text
    readonly property bool ready: sum ? (src === "doc" ? !!asker.doc.path : input.trim().length > 0) : ed.text.trim().length > 0 && (tone !== "custom" || cus.text.trim().length > 0)
    function go() {
        if (r.busy) { asker.ohalt(); return }
        if (!r.ready) return
        if (r.sum) asker.summarize(r.src, r.input, cfg.sumlen || "points")
        else asker.rewrite(r.tone, ed.text, cus.text)
    }
    property bool grabbing: false
    function grab() { grabbing = true; asker.selection() }
    Connections { target: asker; function onPicked(t) { if (r.grabbing) { r.grabbing = false; r.take(t) } } }
    function take(t) {
        if (t) { if (r.sum && r.src === "web" && /^\s*https?:\/\//.test(t)) url.text = t.trim(); else { if (r.sum) cfg.sumsrc = "text"; ed.text = t } say("Selection added") }
        else say("Select text in any app first")
    }
    function say(t) { r.flash = t; ft.restart() }
    Timer { id: ft; interval: 1800; onTriggered: r.flash = "" }

    component Pill: Rectangle {
        id: pl
        property string t
        property string n
        property bool on: false
        property color tint: r.acc
        signal tap()
        width: pr.implicitWidth + 20
        height: 28
        radius: 14; scale: pm.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        color: on ? "#f2f2f4" : pm.containsMouse ? "#1e1e21" : "#161618"
        border.width: 1
        border.color: on ? "#f2f2f4" : Qt.rgba(1, 1, 1, .05)
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: pr
            anchors.centerIn: parent
            spacing: 5
            Ico { visible: !!pl.n; n: pl.n || "plus"; s: 12; w: 2; c: pl.on ? "#0d0d0f" : Ui.dim; anchors.verticalCenter: parent.verticalCenter }
            T { text: Ui.tr(pl.t); font.pixelSize: 12; font.weight: Font.DemiBold; color: pl.on ? "#0d0d0f" : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.tap() }
    }

    Item {
        id: lc
        width: Math.round(parent.width * .535) - 5
        height: parent.height

        Rectangle {
            id: inp
            width: parent.width
            height: parent.height - ctl.height - 10
            radius: 16
            color: "#161618"
            border.width: ed.activeFocus || url.activeFocus ? 1 : 0
            border.color: Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .5)

            Row {
                id: srow
                x: 10
                y: 10
                spacing: 4
                visible: r.sum
                Repeater {
                    model: [["text", "Text", "text"], ["web", "Webpage", "globe"], ["doc", "PDF", "file"]]
                    Pill { required property var modelData; t: modelData[1]; n: modelData[2]; on: r.src === modelData[0]; height: 26; onTap: cfg.sumsrc = modelData[0] }
                }
            }
            T { visible: !r.sum; x: 16; y: 15; text: Ui.cap(Ui.tr("YOUR TEXT")); font.pixelSize: 11; font.weight: Font.DemiBold;  color: Ui.faint }

            Item {
                id: body
                x: 14
                y: r.sum ? 46 : 36
                width: parent.width - 28
                height: parent.height - y - 44

                Flickable {
                    id: ef
                    anchors.fill: parent
                    visible: !r.sum || r.src === "text"
                    contentHeight: ed.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    TextEdit {
                        id: ed
                        width: ef.width
                        wrapMode: TextEdit.Wrap
                        color: Ui.fg
                        font.pixelSize: 13
                        selectByMouse: true
                        selectionColor: Ui.blue
                        onActiveFocusChanged: if (activeFocus) root.kb = true
                        onCursorRectangleChanged: if (cursorRectangle.y + cursorRectangle.height > ef.contentY + ef.height) ef.contentY = cursorRectangle.y + cursorRectangle.height - ef.height
                        Keys.onPressed: (e) => { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) { r.go(); e.accepted = true } }
                        T { visible: !ed.text; width: ef.width; wrapMode: Text.Wrap; text: r.sum ? Ui.tr("Paste an article, notes or any long text") : Ui.tr("Type or paste text, or grab what you selected in any app"); color: Ui.faint; font.pixelSize: 13 }
                    }
                }
                MouseArea { anchors.fill: ef; visible: ef.visible; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; ed.forceActiveFocus(); e.accepted = false } }

                Column {
                    visible: r.sum && r.src === "web"
                    width: parent.width
                    spacing: 10
                    Rectangle {
                        width: parent.width
                        height: 40
                        radius: 12
                        color: "#0d0d0f"
                        border.width: 1
                        border.color: url.activeFocus ? Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .5) : Qt.rgba(1, 1, 1, .06)
                        Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: "link"; s: 14; c: Ui.faint }
                        TextInput {
                            id: url
                            x: 34
                            width: parent.width - 46
                            anchors.verticalCenter: parent.verticalCenter
                            color: Ui.fg
                            font.pixelSize: 13
                            clip: true
                            selectByMouse: true
                            selectionColor: Ui.blue
                            onActiveFocusChanged: if (activeFocus) root.kb = true
                            onAccepted: r.go()
                            T { visible: !url.text; text: "https://…"; color: Ui.faint; font.pixelSize: 13 }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; url.forceActiveFocus(); e.accepted = false } }
                    }
                    T { width: parent.width; wrapMode: Text.Wrap; text: Ui.tr("Articles, blogs, docs and PDF links. DeskHalo reads the page on this PC and sends only its text to Gemini."); color: Ui.faint; font.pixelSize: 11; lineHeight: 1.15 }
                }

                Rectangle {
                    id: dz
                    visible: r.sum && r.src === "doc"
                    anchors.fill: parent
                    radius: 12
                    color: dd.containsDrag ? Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .08) : "#0d0d0f"
                    border.width: 1
                    border.color: dd.containsDrag ? Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .6) : Qt.rgba(1, 1, 1, .06)
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        spacing: 6
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 42
                            height: 42
                            radius: 12
                            color: Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .12)
                            Ico { anchors.centerIn: parent; n: asker.doc.path ? "check" : "file"; s: 18; w: 2; c: r.acc }
                        }
                        T { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, parent.width); horizontalAlignment: Text.AlignHCenter; text: asker.doc.name || Ui.tr("Drop a PDF here"); font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideMiddle }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: asker.doc.name ? asker.doc.size + Ui.tr(" · click to change") : Ui.tr("or click to choose · PDF, TXT, MD"); font.pixelSize: 11; color: Ui.faint }
                    }
                    Btn { visible: !!asker.doc.path; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4; n: "x"; s: 24; i: 10; c: Ui.dim; z: 2; onTap: asker.nodoc() }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: asker.pdf() }
                    DropArea { id: dd; anchors.fill: parent; onDropped: (d) => { if (d.hasUrls && d.urls.length) { asker.usedoc(String(d.urls[0])); d.acceptProposedAction() } } }
                }
            }

            Row {
                x: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 9
                spacing: 4
                visible: !r.sum || r.src !== "doc"
                Pill { t: "Use selection"; n: "scan"; height: 26; onTap: r.grab() }
                Pill { t: "Paste"; n: "paste"; height: 26; onTap: { const t = asker.pasted(); if (r.sum && r.src === "web") url.text = t.trim(); else ed.text = t } }
                Btn { visible: !!r.input; n: "x"; s: 26; i: 10; c: Ui.dim; onTap: { ed.text = ""; url.text = "" } }
            }
            T { visible: !r.sum || r.src === "text"; anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 15; text: r.flash || (ed.length ? ed.length.toLocaleString() + Ui.tr(" chars") : ""); color: r.flash ? r.acc : Ui.faint; font.pixelSize: 11 }
        }

        Item {
            id: ctl
            anchors.bottom: parent.bottom
            width: parent.width
            height: r.sum ? 40 : tf.height + (cus.parent.visible ? 40 : 0) + 46

            Row {
                visible: r.sum
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: r.lens
                    Pill { required property var modelData; t: modelData[1]; on: (cfg.sumlen || "points") === modelData[0]; onTap: cfg.sumlen = modelData[0] }
                }
            }

            Flow {
                id: tf
                visible: !r.sum
                width: parent.width
                spacing: 5
                Repeater {
                    model: r.tones
                    Pill {
                        required property var modelData
                        t: modelData[1]
                        on: r.tone === modelData[0]
                        height: 26
                        onTap: { cfg.wtone = modelData[0]; if (modelData[0] === "custom") { root.kb = true; Qt.callLater(() => cus.forceActiveFocus()) } else if (ed.text.trim()) Qt.callLater(r.go) }
                    }
                }
            }
            Rectangle {
                visible: !r.sum && r.tone === "custom"
                y: tf.height + 6
                width: parent.width
                height: 34
                radius: 10
                color: "#161618"
                border.width: 1
                border.color: cus.activeFocus ? Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .5) : Qt.rgba(1, 1, 1, .06)
                TextInput {
                    id: cus
                    x: 12
                    width: parent.width - 24
                    anchors.verticalCenter: parent.verticalCenter
                    color: Ui.fg
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    text: cfg.wcustom || ""
                    onTextEdited: cfg.wcustom = text
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    onAccepted: r.go()
                    T { visible: !cus.text; text: Ui.tr("e.g. make it a tweet under 280 characters"); color: Ui.faint; font.pixelSize: 12 }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; cus.forceActiveFocus(); e.accepted = false } }
            }

            Rectangle {
                id: gob
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: gol.implicitWidth + 34
                height: 36
                radius: 18
                opacity: r.ready || r.busy ? 1 : .4
                color: "#f2f2f4"
                Row {
                    id: gol
                    anchors.centerIn: parent
                    spacing: 6
                    Ico { n: r.busy ? "stop" : r.sum ? "sum" : "wand"; s: r.busy ? 11 : 14; w: 2.2; c: "#0d0d0f"; anchors.verticalCenter: parent.verticalCenter }
                    T { text: r.busy ? Ui.tr("Stop") : r.sum ? Ui.tr("Summarize") : Ui.tr("Rewrite"); font.pixelSize: 13; font.weight: Font.Bold; color: "#0d0d0f"; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.go() }
            }
        }
    }

    Rectangle {
        id: oc
        x: lc.width + 10
        width: parent.width - x
        height: parent.height
        radius: 16
        color: "#0d0d0f"
        border.width: 1
        border.color: r.busy ? Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .35) : Qt.rgba(1, 1, 1, .05)
        clip: true

        Rectangle {
            visible: r.busy
            width: parent.width * .55
            height: parent.height
            opacity: .45
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: .5; color: Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .12) } GradientStop { position: 1; color: "transparent" } }
            NumberAnimation on x { from: -oc.width * .55; to: oc.width; duration: 1200; loops: Animation.Infinite; running: r.busy && r.visible }
        }

        Row {
            x: 16
            y: 14
            spacing: 6
            Ico { n: r.sum ? "sum" : "wand"; s: 12; w: 2; c: r.acc; anchors.verticalCenter: parent.verticalCenter }
            T {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, oc.width - 130)
                text: !r.mine || (!r.o.text && !r.busy) ? (r.sum ? Ui.cap(Ui.tr("SUMMARY")) : Ui.cap(Ui.tr("REWRITE"))) : r.sum ? (Ui.cap(Ui.tr("SUMMARY")) + (r.o.title ? " · " + r.o.title : "")) : (r.tones.find(x => x[0] === r.o.title) || ["", Ui.cap(Ui.tr("REWRITE"))])[1].replace("…", "")
                font.pixelSize: 11
                font.weight: Font.DemiBold
                
                color: Ui.faint
            }
        }

        Flickable {
            id: of
            x: 16
            y: 38
            width: parent.width - 32
            height: parent.height - y - 52
            contentHeight: ot.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            visible: r.mine && !!r.o.text
            TextEdit {
                id: ot
                width: of.width
                readOnly: true
                selectByMouse: true
                textFormat: r.sum ? TextEdit.MarkdownText : TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                text: (r.mine ? r.o.text : "") + (r.busy ? " ▍" : "")
                color: "#ececf1"
                selectionColor: Ui.blue
                font.pixelSize: 13
                font.family: Ui.font
                onTextChanged: if (r.busy) of.contentY = Math.max(0, of.contentHeight - of.height)
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 8
            visible: !r.mine || (!r.o.text && !r.busy)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 46
                height: 46
                radius: 16
                color: Qt.rgba(r.acc.r, r.acc.g, r.acc.b, .1)
                Ico { anchors.centerIn: parent; n: r.mine && r.o.err ? "x" : r.sum ? "sum" : "wand"; s: 20; w: 1.8; c: r.mine && r.o.err ? "#ff8a80" : r.acc }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: r.mine && r.o.err ? Ui.tr("Couldn't finish") : r.sum ? Ui.tr("Get the gist in seconds") : Ui.tr("Say it better in one click"); font.pixelSize: 14; font.weight: Font.Bold }
            T {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: r.mine && r.o.err ? r.o.err : !asker.keyok ? Ui.tr("Connect Gemini in the Ask tab to start") : r.sum ? Ui.tr("Paste text, drop in a webpage link or a PDF, then pick how long you want it") : Ui.tr("Grab selected text from any app, pick a style, and copy or replace it right where it was")
                color: r.mine && r.o.err ? "#ff8a80" : Ui.faint
                font.pixelSize: 11
                lineHeight: 1.15
            }
        }

        Row {
            visible: r.mine && !!r.o.text && !r.busy
            x: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            spacing: 4
            Pill { t: "Copy"; n: "copy"; onTap: { asker.clip(r.o.text); r.say("Copied") } }
            Pill { visible: !r.sum; t: "Replace"; n: "check"; tint: Ui.green; onTap: { if (!asker.putback(r.o.text)) r.say("Couldn't reach the app, copied instead"); else r.say("Replaced") } }
            Pill { visible: !r.sum; t: "Use as input"; n: "undo"; onTap: ed.text = r.o.text }
            Btn { n: "sync"; s: 28; i: 13; c: Ui.dim; onTap: r.go() }
        }
        T { visible: r.mine && !!r.o.text; anchors.right: parent.right; anchors.rightMargin: 16; y: 14; text: r.flash || (r.o.text.split(/\s+/).filter(x => x).length + Ui.tr(" words")); color: r.flash ? r.acc : Ui.faint; font.pixelSize: 11 }
    }
}
