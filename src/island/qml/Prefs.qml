import QtQuick
import QtQuick.Window
import QtQuick.Effects
import "."

Item {
    id: root
    signal quit()
    signal minimizeRequested()
    focus: true
    property string sec: "general"
    property bool kb: false
    property bool off: false
    property real k: 0
    property string transitionKind: ""
    property bool minimized: false
    readonly property bool exiting: transitionKind === "close" || transitionKind === "minimize"
    readonly property bool towardBottom: transitionKind === "minimize" || transitionKind === "restore"
    property bool presented: false
    // From the first time Settings was opened. What was built then stays: building it again every time cost memory that never came back.
    property bool opened: false
    property bool tryNotification: false
    readonly property real fw: Math.min(width - 80, 1120)
    readonly property real fh: Math.min(height - 100, 790)
    readonly property real topMargin: 60
    readonly property real round: 16
    readonly property var secs: [
        ["general", "General", "set", Ui.dim, "Start-up, behaviour and shortcuts"],
        ["shortcuts", "Shortcuts", "keyboard", "#9fb9ff", "Change global keyboard shortcuts"],
        ["look", "Appearance", "moon", "#5e5ce6", "Themes, size and shape of DeskHalo"],
        ["idleLayout", "Idle bar", "time", "#9fb9ff", "Choose what the Island shows when collapsed"],
        ["homeLayout", "Home layout", "home", "#6adac1", "Arrange cards and add app shortcuts"],
        ["tabOrder", "Tab order", "sort", "#91a9f8", "Arrange the tabs across the Island"],
        ["widgets", "Widgets", "apps", "#0a84ff", "Choose what lives in DeskHalo"],
        ["desk", "Desktop widgets", "grid", "#30d158", "Clock, weather, music and pages on your desktop"],
        ["ask", "Ask & Translate", "spark", "#5e5ce6", "Gemini key, web answers, translation and OCR"],
        ["voice", "Voice & text", "mic", "#ff375f", "Voice typing and text shortcuts for every app"],
        ["agents", "AI Agents", "bot", "#bf5af2", "Claude Code, Codex, Cursor and other coding agents"],
        ["cursors", "Cursors", "cursor", "#ff375f", "Change the mouse pointer to a themed pack"],
        ["shots", "Screenshots", "shot", "#0a84ff", "Capture, save, export and the screenshot shortcut"],
        ["live", "Live", "live", "#ff375f", "Privacy dots, scores, downloads, smart clipboard and more"],
        ["phone", "Phone link", "phone", "#30d158", "Control DeskHalo and swap files from your phone"],
        ["time", "Screen Time", "time", "#5e5ce6", "See where your day goes, app by app"],
        ["alerts", "Notifications", "bell", "#ff607b", "Pop-up duration, sound, and alert modules"],
        ["game", "Gaming", "game", "#30d158", "Game detection and the in-game HUD"],
        ["glow", "Glow", "spot", "#bf5af2", "The animated light around DeskHalo"],
        ["link", "Connect", "wifi", "#64d2ff", "GitHub, weather, calendar and meetings"],
        ["updates", "Updates", "sync", "#ff9f0a", "Version and new releases"],
        ["give", "Donate", "heart", "#ff375f", "Support DeskHalo with a tip in crypto"]
    ]
    readonly property var cur: secs.filter(x => x[0] === sec)[0] || secs[0]
    readonly property var groups: [["DESKHALO", ["general", "shortcuts", "look", "idleLayout", "homeLayout", "tabOrder", "widgets", "desk"]], ["FEATURES", ["ask", "voice", "agents", "shots", "live", "phone", "time", "cursors", "game", "glow"]], ["SYSTEM", ["alerts", "link", "updates", "give"]]]
    property string q: ""
    readonly property var flat: {
        var out = []
        for (var g = 0; g < groups.length; g++) {
            var items = groups[g][1].map(k => secs.filter(x => x[0] === k)[0]).filter(x => x && !(hub.pkg && x[0] === "give") && (!q || (x[1] + " " + x[4]).toLowerCase().indexOf(q) >= 0))
            if (!items.length) continue
            out.push(["#", groups[g][0]])
            out = out.concat(items)
        }
        return out
    }
    onPresentedChanged: { if (presented) opened = true;
        if (presented) {
            off = false
            qi.text = ""
            body.resetScroll()
            hub.pane = sec
            forceActiveFocus()
            // Drawing the panel for the first time takes a moment, so the movement starts once that frame is on the screen.
            if (cfg.anim) { k = .01; first = true; late.restart() } else animate("open", 1, 0, Easing.Linear)
        } else {
            lifecycle.stop()
            first = false
            transitionKind = ""
            k = 0
            kb = false
        }
    }
    onMinimizedChanged: {
        lifecycle.stop()
        if (minimized) {
            transitionKind = ""
            k = 0
        } else if (presented) {
            animate("restore", 1, 245, Easing.OutCubic)
        }
    }
    onSecChanged: if (presented && !minimized) hub.pane = sec
    onOffChanged: if (off) { hub.act("hide"); shut() }

    // Closing the window from outside, with Alt + F4 for example, plays the same animation.
    Connections { target: root.Window.window; function onClosing(e) { if (hub.going() || !root.presented || !root.Window.window.visible) return; e.accepted = false; root.shut() } }
    property bool first: false
    function begin() { if (!first) return; first = false; late.stop(); animate("open", 1, 205, Easing.OutCubic) }
    Connections { target: root.Window.window; enabled: root.first; function onFrameSwapped() { root.begin() } }
    Timer { id: late; interval: 400; onTriggered: root.begin() }

    function complete() {
        const finished = transitionKind
        transitionKind = ""
        if (finished === "close") quit()
        else if (finished === "minimize") minimizeRequested()
    }
    function animate(kind, target, duration, curve) {
        lifecycle.stop()
        transitionKind = kind
        if (!cfg.anim || k === target) {
            k = target
            complete()
            return
        }
        lifecycle.to = target
        lifecycle.duration = duration
        lifecycle.easing.type = curve
        lifecycle.start()
    }
    function shut() {
        if (!presented || transitionKind === "close") return
        animate("close", 0, 165, Easing.InCubic)
    }
    function minimize() {
        if (!presented || minimized || exiting) return
        animate("minimize", 0, 230, Easing.InCubic)
    }
    function reactivate() {
        if (!exiting) return
        tryNotification = false
        animate(towardBottom ? "restore" : "open", 1, 200, Easing.OutCubic)
    }

    Keys.onEscapePressed: shut()
    Keys.onPressed: (e) => {
        if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) {
            var i = secs.findIndex(x => x[0] === sec)
            sec = secs[(i + (e.key === Qt.Key_Down ? 1 : secs.length - 1)) % secs.length][0]
            e.accepted = true
        }
    }

    NumberAnimation {
        id: lifecycle
        target: root
        property: "k"
        onFinished: root.complete()
    }

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: .55 * Math.min(1, root.k) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: (m) => { if (m.y < shell.y || m.y > shell.y + shell.height || m.x < shell.x || m.x > shell.x + shell.width) root.shut() } }

    Item {
        id: shell
        width: root.fw
        height: root.fh
        x: (root.width - width) / 2
        y: root.topMargin
        opacity: root.k
        visible: root.presented && !root.minimized
        enabled: !root.exiting
        transform: [
            Scale {
                origin.x: shell.width / 2
                origin.y: root.towardBottom ? shell.height : shell.height * .12
                xScale: 1 - (1 - root.k) * (root.towardBottom ? .32 : .025)
                yScale: 1 - (1 - root.k) * (root.towardBottom ? .42 : .025)
            },
            Translate { y: (1 - root.k) * (root.towardBottom ? root.height * .19 : -10) }
        ]
        RectangularShadow { anchors.fill: parent; radius: root.round; blur: 60; spread: 4; color: "#000000"; opacity: .8 }
        Item {
            anchors.fill: parent
            // One picture only while the window opens or closes. Open, everything is drawn straight to the screen.
            layer.enabled: shell.visible && root.k < 1
            layer.smooth: true
            Rectangle { anchors.fill: parent; radius: root.round; color: "#0d0d0f" }
            Rectangle { anchors.fill: parent; radius: root.round; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .035) } GradientStop { position: .35; color: "transparent" } } }
            Item {
                anchors.fill: parent

                Rectangle {
                    id: side
                    width: 252
                    height: parent.height
                    topLeftRadius: root.round
                    bottomLeftRadius: root.round
                    color: "#0d0d0f"
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, .06) }
                    Row {
                        x: 20
                        y: 54
                        spacing: 12
                        Rectangle {
                            width: 42
                            height: 42
                            radius: 12
                            gradient: Gradient { GradientStop { position: 0; color: "#303035" } GradientStop { position: 1; color: "#0d0d0f" } }
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, .12)
                            Rectangle {
                                anchors.centerIn: parent
                                width: 24
                                height: 9
                                radius: 4.5
                                color: "#000000"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, .3)
                                Rectangle { x: 15; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; radius: 2; color: Ui.green }
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            T { text: "DeskHalo"; font.pixelSize: 16; font.weight: Font.Bold; elide: Text.ElideNone }
                            T { text: Ui.tr("Settings"); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
                        }
                    }
                    Rectangle {
                        x: 14
                        y: 112
                        width: parent.width - 28
                        height: 34
                        radius: 10
                        color: qi.activeFocus ? "#0d0d0f" : Qt.rgba(1, 1, 1, .06); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        border.width: qi.activeFocus ? 1 : 0
                        border.color: Qt.rgba(.37, .55, 1, .6)
                        Ico { x: 11; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 13; c: Ui.dim }
                        TextInput {
                            id: qi
                            x: 32
                            width: parent.width - 42
                            anchors.verticalCenter: parent.verticalCenter
                            color: Ui.fg
                            font.pixelSize: 12
                            clip: true
                            onTextChanged: { root.q = text.trim().toLowerCase(); var f = root.flat.filter(x => x[0] !== "#"); if (root.q && f.length && !f.some(x => x[0] === root.sec)) root.sec = f[0][0] }
                            onActiveFocusChanged: if (activeFocus) root.kb = true
                            Keys.onEscapePressed: { if (text) text = ""; else root.shut() }
                            T { anchors.verticalCenter: parent.verticalCenter; visible: !qi.text; text: Ui.tr("Search"); color: Ui.faint; font.pixelSize: 12 }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { qi.forceActiveFocus(); e.accepted = false } }
                    }
                    Flickable {
                        id: nf
                        objectName: "setsnav"
                        acceptedButtons: Qt.NoButton
                        flickableDirection: Flickable.VerticalFlick
                        onVisibleChanged: if (visible) contentY = 0
                        x: 12
                        y: 156
                        width: parent.width - 24
                        height: parent.height - y - 46
                        // The last rows can scroll clear of the fade above the footer.
                        contentHeight: nv.height + 34
                        function reveal() { const it = hl.it; if (!it) return; if (it.y < contentY + 8) contentY = Math.max(0, it.y - 34); else if (it.y + it.height > contentY + height - 40) contentY = Math.min(Math.max(0, contentHeight - height), it.y + it.height + 40 - height) }
                        Connections { target: root; function onSecChanged() { Qt.callLater(nf.reveal) } }
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Glide { on: nf }
                        Rectangle {
                            id: hl
                            readonly property var it: { var c = nv.children; for (var i = 0; i < c.length; i++) if (c[i].key === root.sec) return c[i]; return null }
                            visible: !!it
                            x: 0
                            y: it ? it.y : 0
                            width: nv.width
                            height: 36
                            radius: 10
                            color: Qt.rgba(1, 1, 1, .075)
                            Behavior on y { enabled: cfg.anim && root.presented && !root.minimized; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        }
                        Column {
                            id: nv
                            width: parent.width
                            Repeater {
                                model: root.flat
                                Item {
                                    id: nd
                                    required property var modelData
                                    readonly property bool head: modelData[0] === "#"
                                    readonly property string key: head ? "" : modelData[0]
                                    readonly property bool on: root.sec === key
                                    width: nv.width
                                    height: head ? 34 : 36
                                    T { visible: parent.head; x: 12; y: 15; text: Ui.cap(Ui.tr(parent.modelData[1])); color: Ui.faint; font.pixelSize: 11; font.weight: Font.DemiBold;  elide: Text.ElideNone }
                                    Rectangle {
                                        visible: !parent.head
                                        anchors.fill: parent
                                        radius: 10
                                        color: sm.containsMouse && !parent.on ? Qt.rgba(1, 1, 1, .04) : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    }
                                    Rectangle {
                                        visible: !parent.head
                                        x: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 24
                                        height: 24
                                        radius: 6
                                        color: parent.on ? "#f2f2f4" : Qt.rgba(1, 1, 1, sm.containsMouse ? .1 : .06); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                        Ico { anchors.centerIn: parent; n: nd.modelData[2] || ""; s: 13; w: 1.9; c: nd.on ? "#0d0d0f" : sm.containsMouse ? Ui.fg : Qt.rgba(1, 1, 1, .7); }
                                    }
                                    T { visible: !parent.head; x: 44; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(parent.modelData[1]); font.pixelSize: 13; font.weight: parent.on ? Font.DemiBold : Font.Normal; color: parent.on ? Ui.fg : sm.containsMouse ? Qt.rgba(1, 1, 1, .9) : Qt.rgba(1, 1, 1, .66); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } }
                                    MouseArea { id: sm; visible: !parent.head; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.sec = parent.key }
                                }
                            }
                        }
                    }
                    Rectangle { x: 12; y: parent.height - 46 - 28; width: parent.width - 24; height: 28; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#0d0d0f" } } }
                    T {
                        x: 20
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 18
                        text: Ui.tr("Esc to close  ·  ↑ ↓ to switch")
                        color: Ui.faint
                        font.pixelSize: 11
                    }
                }

                Item {
                    id: pane
                    x: side.width
                    width: parent.width - side.width
                    height: parent.height
                    readonly property real cw: Math.min(width - 72, 780)
                    readonly property real cx: (width - cw) / 2
                    Item {
                        id: hd
                        x: pane.cx
                        y: 24
                        width: pane.cw
                        height: 50
                        Rectangle {
                            id: ht
                            width: 44
                            height: 44
                            radius: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#1e1e21"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, .08)
                            Ico { id: hi; anchors.centerIn: parent; n: root.cur[2]; s: 20; w: 1.8; c: Ui.fg }
                        }
                        Connections {
                            target: root
                            function onSecChanged() { if (cfg.anim && root.presented && !root.minimized) headIn.restart() }
                        }
                        ParallelAnimation {
                            id: headIn
                            NumberAnimation { target: htx; property: "opacity"; from: 0; to: 1; duration: 130; easing.type: Easing.OutCubic }
                            NumberAnimation { target: htx; property: "x"; from: 66; to: 60; duration: 190; easing.type: Easing.OutCubic }
                            NumberAnimation { target: ht; property: "scale"; from: .9; to: 1; duration: 230; easing.type: Easing.OutBack }
                        }
                        Column {
                            id: htx
                            x: 60
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            T { text: Ui.tr(root.cur[1]); font.pixelSize: 22; font.weight: Font.Bold; font.letterSpacing: -.3; elide: Text.ElideNone }
                            T { text: Ui.tr(root.cur[4]); color: Ui.dim; font.pixelSize: 12; elide: Text.ElideNone }
                        }
                    }
                    Rectangle { x: pane.cx; y: 90; width: pane.cw; height: 1; color: Qt.rgba(1, 1, 1, .06) }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 20
                        y: 20
                        spacing: 6
                        Btn {
                            objectName: "settingsClose"
                            n: "x"; s: 32; i: 13; bg: Qt.rgba(1, 1, 1, .06); c: Ui.dim
                            Accessible.role: Accessible.Button
                            Accessible.name: "Close settings"
                            Accessible.onPressAction: root.shut()
                            activeFocusOnTab: true
                            Keys.onReturnPressed: root.shut()
                            Keys.onSpacePressed: root.shut()
                            onTap: root.shut()
                        }
                    }
                    Sets {
                        id: body
                        anchors.fill: undefined
                        x: pane.cx
                        y: 108
                        width: pane.cw
                        height: parent.height - 108 - 8
                    }
                }
            }
        }
        Rectangle { anchors.fill: parent; radius: root.round; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .1) }
    }
}
