import QtQuick
import "."

// The teleprompter page: your scripts on the left, the one you read and how it runs on the right.
Item {
    id: r
    anchors.fill: parent
    readonly property real mins: prompt.count / Math.max(1, cfg.pspeed)
    readonly property color mauve: "#a78bff"
    function secs(n) { return Math.round(n / Math.max(1, cfg.pspeed) * 60) }
    function say(s) { return s < 60 ? s + "s" : Math.floor(s / 60) + "m" + (s % 60 ? " " + s % 60 + "s" : "") }
    // A length you want is a speed.
    function fit(d) { const s = Math.max(5, (Math.round(r.mins * 60 / 5) + d) * 5); cfg.pspeed = Math.max(60, Math.min(260, Math.round(prompt.count / (s / 60)))) }

    component Seg: Rectangle {
        id: sg
        property var opts: []
        property var v
        signal pick(var v)
        width: sr.width + 6
        height: 30
        radius: 15
        color: "#1c1c1f"
        Row {
            id: sr
            x: 3; y: 3
            Repeater {
                model: sg.opts
                Rectangle {
                    required property var modelData
                    readonly property bool on: sg.v === modelData[1]
                    width: sl.implicitWidth + 20
                    height: 24
                    radius: 12
                    color: on ? "#45454c" : sm.containsMouse ? "#2a2a2f" : "transparent"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    T { id: sl; anchors.centerIn: parent; text: parent.modelData[0]; font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.on ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sg.pick(parent.modelData[1]) }
                }
            }
        }
    }

    // Scripts
    Rectangle {
        id: add
        objectName: "scriptNew"
        width: 184
        height: 40
        radius: 14
        color: nm.containsMouse ? "#222226" : "#141416"
        scale: nm.pressed ? .98 : 1
        Behavior on color { ColorAnimation { duration: 140 } }
        Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10; Ico { anchors.verticalCenter: parent.verticalCenter; n: "plus"; s: 13; w: 2.2; c: Ui.fg } T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("New script"); font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideNone } }
        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { prompt.new(); root.kb = true; ed.forceActiveFocus() } }
    }
    ListView {
        id: sl_
        y: 48
        width: 184
        height: parent.height - y
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: prompt.scripts
        delegate: Rectangle {
            id: sc
            required property var modelData
            readonly property bool on: modelData.id === prompt.script
            objectName: "script_" + modelData.id
            width: 184
            height: 50
            radius: 14
            color: on ? "#26262b" : sm_.containsMouse ? "#18181b" : "transparent"
            Behavior on color { ColorAnimation { duration: 140 } }
            MouseArea { id: sm_; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: prompt.pick(sc.modelData.id) }
            Ico { x: 14; anchors.verticalCenter: parent.verticalCenter; n: "prompt"; s: 16; w: 1.8; c: sc.on ? r.mauve : Ui.dim }
            T { x: 40; y: 9; width: parent.width - (bin.visible ? 72 : 50); text: Ui.tr(sc.modelData.t); font.pixelSize: 13; font.weight: Font.DemiBold; color: sc.on ? Ui.fg : "#d4d4da" }
            T { x: 40; y: 27; width: parent.width - 50; text: sc.modelData.n ? r.say(r.secs(sc.modelData.n)) : Ui.tr("Empty"); font.pixelSize: 11; color: Ui.faint }
            Btn { id: bin; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; visible: sm_.containsMouse || hot; property bool hot: bh.hovered; HoverHandler { id: bh } n: "trash"; s: 26; i: 12; c: Ui.dim; onTap: prompt.rm(sc.modelData.id) }
        }
    }

    Item {
        id: main
        x: 200
        width: parent.width - x
        height: parent.height

        TextInput {
            id: ti
            objectName: "scriptTitle"
            x: 2
            width: parent.width - 130
            height: 30
            verticalAlignment: TextInput.AlignVCenter
            text: Ui.tr(prompt.title)
            color: Ui.fg
            font.pixelSize: 17
            font.weight: Font.Bold
            clip: true
            selectByMouse: true
            maximumLength: 80
            onActiveFocusChanged: { if (activeFocus) root.kb = true; else { if (text !== Ui.tr(prompt.title)) prompt.rename(text); text = Qt.binding(() => Ui.tr(prompt.title)) } }
            onAccepted: focus = false
            HoverHandler { cursorShape: Qt.IBeamCursor }
        }
        Row {
            anchors.right: parent.right
            Chip { t: "Paste"; height: 28; pad: 22; fs: 11; bg: "transparent"; c: Ui.dim; onTap: { ed.forceActiveFocus(); ed.selectAll(); ed.paste() } }
            Chip { t: "Clear"; height: 28; pad: 22; fs: 11; bg: "transparent"; c: Ui.dim; onTap: { ed.forceActiveFocus(); ed.clear() } }
        }

        Rectangle {
            id: box
            y: 36
            width: parent.width
            height: parent.height - 36 - 148
            radius: 18
            color: "#0f0f11"
            border.width: 1
            border.color: ed.activeFocus ? "#3f3f46" : "#1e1e21"
            Flickable {
                id: fl
                x: 16
                y: 12
                width: parent.width - 26
                height: parent.height - 24
                contentHeight: ed.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                function follow(c) { if (c.y < contentY) contentY = c.y; else if (c.y + c.height > contentY + height) contentY = c.y + c.height - height }
                TextEdit {
                    id: ed
                    objectName: "scriptEdit"
                    property string of: ""
                    width: fl.width - 14
                    height: Math.max(fl.height, implicitHeight)
                    color: "#ececf0"
                    font.pixelSize: 14
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    selectionColor: Ui.blue
                    function load() { if (of !== prompt.script) { of = ""; text = prompt.text; of = prompt.script; fl.contentY = 0 } }
                    Component.onCompleted: load()
                    Connections { target: prompt; function onChg() { ed.load() } }
                    onTextChanged: if (of !== "") prompt.write(text)
                    onCursorRectangleChanged: if (activeFocus) fl.follow(cursorRectangle)
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                }
            }
            Rectangle { visible: fl.contentHeight > fl.height + 2; anchors.right: parent.right; anchors.rightMargin: 6; y: 12 + (fl.height - height) * (fl.contentY / Math.max(1, fl.contentHeight - fl.height)); width: 4; height: Math.max(24, fl.height * fl.height / Math.max(1, fl.contentHeight)); radius: 2; color: "#45454c" }
            T { x: 16; y: 12; visible: ed.text === ""; text: Ui.tr("Paste or write your script here"); color: Ui.faint; font.pixelSize: 14 }
        }

        // Speed, length and size
        Item {
            y: parent.height - 140
            width: parent.width
            height: 30
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Speed"); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                Seg { objectName: "speedSeg"; opts: [["110", 110], ["150", 150], ["190", 190]]; v: cfg.pspeed; onPick: (v) => cfg.pspeed = v }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    Btn { objectName: "slower"; n: "minus"; s: 26; i: 10; c: Ui.dim; onTap: cfg.pspeed = Math.max(60, cfg.pspeed - 10) }
                    T { anchors.verticalCenter: parent.verticalCenter; width: 26; horizontalAlignment: Text.AlignHCenter; text: cfg.pspeed; font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone }
                    Btn { objectName: "faster"; n: "plus"; s: 26; i: 10; c: Ui.dim; onTap: cfg.pspeed = Math.min(260, cfg.pspeed + 10) }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Size"); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                Seg { opts: [["S", 20], ["M", 26], ["L", 34]]; v: cfg.psize; onPick: (v) => cfg.psize = v }
            }
        }

        // Follow my voice
        Rectangle {
            y: parent.height - 100
            width: parent.width
            height: 52
            radius: 18
            color: "#141416"
            Rectangle { x: 10; y: 9; width: 34; height: 34; radius: 12; color: cfg.pvoice ? Qt.rgba(.65, .55, 1, .20) : "#232327"; Behavior on color { ColorAnimation { duration: 200 } } Ico { anchors.centerIn: parent; n: "mic"; s: 17; w: 1.9; c: cfg.pvoice ? r.mauve : Ui.dim } }
            T { x: 56; y: 9; text: Ui.tr("Follow my voice"); font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideNone }
            T { x: 56; y: 27; width: parent.width - 130; text: Ui.tr("Moves while you speak and waits when you stop"); font.pixelSize: 11; color: Ui.dim }
            Tog { objectName: "voiceTog"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; v: cfg.pvoice; onFlip: (v) => cfg.pvoice = v }
        }

        // The small switches and Start
        Row {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            spacing: 5
            component Flip: Rectangle {
                id: fp
                property string n
                property string tip
                property string key
                readonly property bool on: cfg[key]
                width: 38; height: 38; radius: 14
                color: on ? "#34343a" : fm.containsMouse ? "#1e1e21" : "#141416"
                Behavior on color { ColorAnimation { duration: 140 } }
                Ico { anchors.centerIn: parent; n: fp.n; s: 16; w: 1.9; c: fp.on ? Ui.fg : Ui.faint }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfg[fp.key] = !cfg[fp.key]; onContainsMouseChanged: main.hint = containsMouse ? fp.tip : "" }
            }
            Flip { objectName: "pf_hide"; n: "unseen"; key: "phide"; tip: cfg.phide ? "Hidden from screen sharing" : "Visible in screen sharing" }
            Flip { n: "timer"; key: "pwait"; tip: cfg.pwait ? "Counts down 3, 2, 1" : "Starts at once" }
            Flip { n: "swap"; key: "pmirror"; tip: cfg.pmirror ? "Text is mirrored" : "Mirror the text" }
            Flip { n: "lines"; key: "pleft"; tip: cfg.pleft ? "Lines start on the left" : "Lines are centred" }
        }
        T { x: 180; anchors.bottom: parent.bottom; anchors.bottomMargin: 21; width: 160; text: main.hint ? Ui.tr(main.hint) : prompt.count + Ui.tr(" words") + "  ·  " + r.say(Math.round(r.mins * 60)); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim }
        Row {
            x: 176
            visible: !main.hint && prompt.count > 0
            anchors.bottom: parent.bottom
            T { height: 20; x: 4; leftPadding: 4; verticalAlignment: Text.AlignVCenter; text: Ui.tr("Length"); font.pixelSize: 11; color: Ui.faint; elide: Text.ElideNone }
            Btn { objectName: "shorter"; n: "minus"; s: 20; i: 9; c: Ui.dim; onTap: r.fit(-1) }
            Btn { objectName: "longer"; n: "plus"; s: 20; i: 9; c: Ui.dim; onTap: r.fit(1) }
        }
        T { visible: !!main.hint; x: 180; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; text: hub.shortcutLabel("kprompt") + Ui.tr(" from any app"); font.pixelSize: 11; color: Ui.faint; elide: Text.ElideNone }
        property string hint: ""
        Rectangle {
            objectName: "scriptStart"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 124
            height: 42
            radius: 21
            color: gm.containsMouse ? "#ffffff" : "#f2f2f4"
            opacity: prompt.count > 0 ? 1 : .4
            scale: gm.pressed ? .97 : 1
            Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Row {
                anchors.centerIn: parent
                spacing: 8
                Ico { anchors.verticalCenter: parent.verticalCenter; n: "play"; s: 15; c: "#0d0d0f" }
                T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Start"); color: "#0d0d0f"; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone }
            }
            MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { prompt.write(ed.text); root.pkb = true; prompt.go() } }
        }
    }
}
