import QtQuick
import "."

// Which song is this? One big button on the left, the answer and everything found before on the right.
Item {
    id: r
    anchors.fill: parent
    readonly property bool busy: tune.st === "pc" || tune.st === "mic" || tune.st === "think"
    readonly property bool ok: tune.st === "ok"
    readonly property var g: tune.song
    property bool copied: false
    function when(at) {
        const d = new Date(at * 1000), n = root.now
        return d.toDateString() === n.toDateString() ? Qt.formatTime(d, cfg.h24 === false ? "h:mm ap" : "hh:mm") : Qt.formatDate(d, "d MMM")
    }
    Component.onCompleted: tune.fresh()
    onVisibleChanged: if (visible) tune.fresh()
    Connections { target: tune; function onChg() { r.copied = false } }

    Rectangle {
        id: lf
        width: 256
        height: parent.height
        radius: 20
        color: "#141416"
        clip: true

        // The panel takes on a breath of the colour of what is going on.
        Rectangle {
            anchors.fill: parent
            radius: 20
            opacity: r.busy ? .2 : r.ok ? .13 : tune.st === "no" ? .1 : 0
            Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 500 } }
            gradient: Gradient { GradientStop { position: 0; color: bt.c1 } GradientStop { position: .8; color: Qt.alpha(bt.c1, 0) } }
        }
        Hearing {
            id: bt
            objectName: "songGo"
            anchors.horizontalCenter: parent.horizontalCenter
            y: 40
            width: 116
            height: 116
            act: root.st === "open" && root.page === "song"
            scale: bm.pressed ? .95 : bm.containsMouse && !r.busy ? 1.03 : 1
            Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            activeFocusOnTab: true
            Keys.onSpacePressed: tune.tog()
            Keys.onReturnPressed: tune.tog()
            Rectangle { anchors.fill: parent; anchors.margins: -10; radius: width / 2; color: "transparent"; border.width: 2; border.color: Qt.rgba(1, 1, 1, .5); visible: parent.activeFocus }
            MouseArea { id: bm; objectName: "songTap"; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.ok && r.g.how === "player" ? tune.again() : tune.tog() }
        }
        T {
            y: 188
            width: parent.width - 24
            x: 12
            horizontalAlignment: Text.AlignHCenter
            text: tune.st === "think" ? Ui.tr("Finding the song…") : tune.st === "no" ? Ui.tr("Try again") : tune.st === "mic" ? Ui.tr("Listening to the room…") : tune.st === "pc" ? Ui.tr("Listening to this PC…") : r.ok ? Ui.tr("Listen again") : Ui.tr("Name this song")
            font.pixelSize: 15
            font.weight: Font.Bold
        }
        T {
            y: 210
            width: parent.width - 32
            x: 16
            horizontalAlignment: Text.AlignHCenter
            text: tune.st === "think" ? Ui.tr("Still listening while it looks") : r.busy ? Ui.tr("Click to stop") : Ui.tr("Takes about 15 seconds")
            font.pixelSize: 11
            color: Ui.dim
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            width: sr.width + 6
            height: 32
            radius: 16
            color: "#232327"
            opacity: r.busy ? .4 : 1
            Row {
                id: sr
                x: 3
                y: 3
                Repeater {
                    model: [["Auto", 0], ["This PC", 1], ["Mic", 2]]
                    Rectangle {
                        required property var modelData
                        readonly property bool on: cfg.hearsrc === modelData[1]
                        width: st.implicitWidth + 24
                        height: 26
                        radius: 13
                        color: on ? "#3f3f46" : "transparent"
                        T { id: st; anchors.centerIn: parent; text: Ui.tr(parent.modelData[0]); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.on ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                        MouseArea { anchors.fill: parent; enabled: !r.busy; cursorShape: Qt.PointingHandCursor; onClicked: cfg.hearsrc = parent.modelData[1] }
                    }
                }
            }
        }
    }

    Item {
        id: side
        x: lf.width + 14
        width: parent.width - x
        height: parent.height

        Item {
            id: tp
            width: parent.width
            height: r.ok ? 128 : r.busy ? 96 : tune.st === "no" || tune.st === "key" ? 84 : 0
            Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            visible: height > 0

            Item {
                visible: r.ok
                anchors.fill: parent
                Rectangle {
                    id: art
                    width: 128
                    height: 128
                    radius: 16
                    color: "#26262a"
                    Ico { anchors.centerIn: parent; n: "note"; s: 38; w: 1.6; c: Ui.dim }
                    Pic { anchors.fill: parent; rad: 16; src: r.g.p || "" }
                }
                T { x: 146; y: 2; width: parent.width - x; text: r.g.t || ""; font.pixelSize: 20; font.weight: Font.Bold }
                T { x: 146; y: 30; width: parent.width - x; text: [r.g.a, r.g.al && r.g.al !== r.g.t ? r.g.al : ""].filter(x => x).join("  ·  "); font.pixelSize: 13; color: Ui.dim }
                Row {
                    x: 146
                    y: 54
                    spacing: 6
                    Ico { anchors.verticalCenter: parent.verticalCenter; n: r.g.sure ? "check" : "search"; s: 11; w: 2.4; c: r.g.sure ? Ui.green : Ui.orange }
                    T { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 11; color: r.g.sure ? Ui.green : Ui.orange; elide: Text.ElideNone
                        text: r.g.how === "player" ? Ui.tr("Your player is playing it") : r.g.how === "sound" ? Ui.tr("The sound matches") : r.g.sure ? Ui.tr("The lyrics match") : Ui.tr("Best guess, not confirmed by lyrics") }
                }
                Row {
                    x: 146
                    anchors.bottom: parent.bottom
                    spacing: 6
                    Chip { objectName: "songSpot"; height: 34; pad: 30; t: "Spotify"; sel: true; c: "#1ed760"; onTap: tune.play("spotify", r.g.t, r.g.a) }
                    Chip { height: 34; pad: 30; t: "YouTube"; bg: "#26262a"; onTap: tune.play("youtube", r.g.t, r.g.a) }
                    Chip { height: 34; pad: 30; t: r.copied ? "Copied" : "Copy"; bg: "#26262a"; c: r.copied ? Ui.green : Ui.fg; onTap: { clipb.copy(r.g.t + (r.g.a ? " - " + r.g.a : "")); r.copied = true } }
                }
            }
            Rectangle {
                visible: r.busy
                anchors.fill: parent
                radius: 16
                color: "#141416"
                T { x: 18; y: 16; text: tune.heard ? Ui.tr("Words it heard") : tune.mic ? Ui.tr("From the microphone") : Ui.tr("From this PC"); font.pixelSize: 11; font.weight: Font.DemiBold; color: bt.c2 }
                T {
                    objectName: "songHeard"
                    x: 18; y: 36
                    width: parent.width - 36
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    lineHeight: 1.15
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    color: tune.heard ? Ui.fg : Ui.dim
                    text: tune.heard ? "“" + tune.heard + "”" : tune.st === "think" ? Ui.tr("Writing down the words and comparing them with real songs") : Ui.tr("Keep it playing. A part with singing works best")
                }
            }
            Rectangle {
                visible: !r.ok && !r.busy
                anchors.fill: parent
                radius: 16
                color: "#141416"
                Ico { x: 18; anchors.verticalCenter: parent.verticalCenter; n: tune.st === "key" ? "key" : "note"; s: 20; w: 1.8; c: Ui.dim }
                T { x: 52; y: 0; height: parent.height; verticalAlignment: Text.AlignVCenter; width: parent.width - x - (kb.visible ? kb.width + 26 : 18); wrapMode: Text.WordWrap; maximumLineCount: 3; font.pixelSize: 13; text: tune.st === "key" ? Ui.tr("Naming songs uses your free Gemini key. Add it once") : tune.msg }
                Chip { id: kb; objectName: "songKey"; visible: tune.st === "key"; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; height: 34; pad: 30; sel: true; c: "#f2f2f4"; t: "Add the key"; onTap: hub.act("prefs:ask") }
            }
        }

        T { id: hd; y: tp.height + (tp.visible ? 16 : 2); text: Ui.tr("Found before"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim; visible: ls.count > 0 }
        Chip { visible: ls.count > 0; anchors.right: parent.right; anchors.verticalCenter: hd.verticalCenter; height: 24; pad: 20; fs: 11; bg: "transparent"; c: Ui.dim; t: "Clear"; onTap: tune.clear() }
        ListView {
            id: ls
            y: hd.y + 24
            width: parent.width
            height: parent.height - y - (more.visible ? more.height + 8 : 0)
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: tune.past.filter(x => !(r.ok && x.at === r.g.at))
            delegate: Rectangle {
                id: rw
                required property var modelData
                width: ls.width
                height: 48
                radius: 12
                color: hv.hovered ? "#1e1e21" : "transparent"
                HoverHandler { id: hv }
                Rectangle {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: 8
                    color: "#26262a"
                    Ico { anchors.centerIn: parent; n: "note"; s: 14; w: 2; c: Ui.dim }
                    Pic { anchors.fill: parent; rad: 8; src: rw.modelData.p || "" }
                }
                T { x: 54; y: 7; width: parent.width - x - 116; text: rw.modelData.t; font.pixelSize: 13; font.weight: Font.DemiBold }
                T { x: 54; y: 25; width: parent.width - x - 116; text: rw.modelData.a; font.pixelSize: 11; color: Ui.dim }
                T { visible: !hv.hovered; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: r.when(rw.modelData.at); font.pixelSize: 11; color: Ui.dim; elide: Text.ElideNone }
                Row {
                    visible: hv.hovered
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    Btn { n: "play"; s: 30; i: 12; onTap: tune.play("spotify", rw.modelData.t, rw.modelData.a) }
                    Btn { n: "copy"; s: 30; i: 13; c: Ui.dim; onTap: clipb.copy(rw.modelData.t + " - " + rw.modelData.a) }
                    Btn { n: "x"; s: 30; i: 11; c: Ui.dim; onTap: tune.drop(rw.modelData.at) }
                }
            }
        }
        Column {
            visible: ls.count === 0 && !r.busy
            y: tp.visible ? tp.height + 34 : (parent.height - height) / 2
            width: parent.width - 48
            x: 24
            spacing: 12
            Repeater {
                model: r.ok ? [] : [["screen", "A song in a video, a reel or a game on this PC"], ["mic", "Music in the room, when this PC is silent"], ["search", "The words are checked against real lyrics before a name is shown as certain"]]
                Row {
                    required property var modelData
                    spacing: 14
                    Ico { y: 1; n: parent.modelData[0]; s: 16; w: 1.9; c: Ui.dim }
                    T { width: side.width - 48 - 30; text: Ui.tr(parent.modelData[1]); font.pixelSize: 13; color: Ui.dim; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                }
            }
        }
        Rectangle {
            id: more
            objectName: "songMore"
            property bool typing: false
            visible: !tune.exact && !r.busy
            anchors.bottom: parent.bottom
            width: parent.width
            height: typing ? 92 : 46
            Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            radius: 14
            color: "#141416"
            clip: true
            Ico { x: 16; y: 16; n: "spark"; s: 15; w: 2; c: "#8b6cff" }
            T { x: 42; y: 0; height: 46; verticalAlignment: Text.AlignVCenter; width: parent.width - x - mc.width - 20; text: more.typing ? Ui.tr("Make a free AudioTag account, open API keys there and paste the key here") : Ui.tr("Exact matching by sound is off. It also knows music without words"); font.pixelSize: 11; color: Ui.dim; wrapMode: Text.WordWrap; maximumLineCount: 2 }
            Chip { id: mc; objectName: "songExact"; anchors.right: parent.right; anchors.rightMargin: 10; y: 9; height: 28; pad: 26; fs: 11; sel: !more.typing; bg: "#26262a"; c: "#f2f2f4"; t: more.typing ? "Open AudioTag" : "Turn on, free"; onTap: { if (more.typing) Qt.openUrlExternally("https://user.audiotag.info/"); else { more.typing = true; root.kb = true; ki.forceActiveFocus() } } }
            Rectangle {
                visible: more.typing
                x: 10; y: 50
                width: parent.width - 20 - ks.width - 6
                height: 32
                radius: 10
                color: ki.activeFocus ? "#0d0d0f" : "#26262a"
                TextInput {
                    id: ki
                    objectName: "songKeyInput"
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Ui.fg
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    echoMode: TextInput.Password
                    function save() { if (!text.trim()) return; tune.settag(text); text = ""; more.typing = false }
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    onAccepted: save()
                    Keys.onEscapePressed: { text = ""; more.typing = false }
                    T { anchors.verticalCenter: parent.verticalCenter; visible: !ki.text; text: Ui.tr("Paste the key"); font.pixelSize: 12; color: Ui.dim }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; ki.forceActiveFocus(); e.accepted = false } }
            }
            Chip { id: ks; objectName: "songKeySave"; visible: more.typing; anchors.right: parent.right; anchors.rightMargin: 10; y: 50; height: 32; pad: 30; t: "Save"; sel: ki.text.trim() !== ""; bg: "#26262a"; c: sel ? "#f2f2f4" : Ui.dim; onTap: ki.save() }
        }
    }
}
