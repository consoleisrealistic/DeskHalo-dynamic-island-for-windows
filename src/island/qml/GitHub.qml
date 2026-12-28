import QtQuick
import "."

// GitHub: sections down the side, one page beside them. Colours follow the island theme.
Item {
    id: gp
    anchors.fill: parent
    readonly property bool themed: cfg.theme >= 6
    readonly property color tint: themed ? root.accent : "#4ce77d"
    readonly property color surf: Qt.rgba(1, 1, 1, .055)
    readonly property color high: Qt.rgba(1, 1, 1, .11)
    readonly property color ink: "#0d0d0f"
    readonly property bool motion: cfg.anim
    readonly property bool shown: visible && root.st === "open"
    readonly property var sections: [["overview", "Activity", "stats"], ["repos", "Repos", "folder"], ["pulls", "Pull requests", "github"], ["issues", "Issues", "flag"], ["actions", "Actions", "bolt"], ["releases", "Releases", "zip"], ["commits", "Commits", "lines"], ["work", "My work", "todo"], ["starred", "Starred", "star"], ["inbox", "Inbox", "bell"]]
    readonly property int at: Math.max(0, sections.findIndex(x => x[0] === github.tab))
    readonly property bool home: github.tab === "overview"
    readonly property var act: github.overview
    readonly property bool have: !!act.account
    readonly property var days: act.days || []
    readonly property var next: todo.rows.filter(t => !t.done).slice(0, 2)
    readonly property bool needsRepo: !home && !["inbox", "work", "starred"].includes(github.tab)
    property real wave: 1
    function shade(l) { return l === 0 ? Qt.rgba(1, 1, 1, .07) : Qt.tint("#0d0d0f", Qt.alpha(tint, [0, .28, .5, .74, 1][l])) }
    function enter() { if (motion && have && home && shown) sweep.restart(); else if (!sweep.running) wave = 1 }
    NumberAnimation { id: sweep; target: gp; property: "wave"; from: 0; to: 1; duration: 950; easing.type: Easing.OutCubic }
    // Asked for a moment later: loading answers at once, and that would change this page while it is being set up.
    function load() { if (shown) { github.select(github.tab); enter() } }
    onShownChanged: Qt.callLater(load)
    Component.onCompleted: Qt.callLater(load)
    onHaveChanged: Qt.callLater(enter)
    onHomeChanged: Qt.callLater(enter)
    // Typing breaks the field's link to the saved repository, so a repository picked elsewhere is written back here.
    readonly property string saved: github.repository
    onSavedChanged: repo.text = saved
    Timer { running: gp.shown; repeat: true; interval: 300000; onTriggered: github.refresh() }

    component Input: Rectangle {
        id: fd
        property string hint
        property string ico: ""
        property alias text: fi.text
        signal done()
        height: 32
        radius: 10
        color: fi.activeFocus ? gp.high : gp.surf
        border.width: 1
        border.color: fi.activeFocus ? Qt.alpha(gp.tint, .7) : "transparent"
        Behavior on color { enabled: gp.motion; ColorAnimation { duration: 160 } }
        Behavior on border.color { enabled: gp.motion; ColorAnimation { duration: 160 } }
        Ico { visible: fd.ico !== ""; x: 10; anchors.verticalCenter: parent.verticalCenter; n: fd.ico || "search"; s: 14; w: 1.9; c: fi.activeFocus ? gp.tint : Ui.dim }
        TextInput {
            id: fi
            x: fd.ico ? 32 : 12
            width: parent.width - x - 10
            anchors.verticalCenter: parent.verticalCenter
            color: Ui.fg
            font.pixelSize: 12
            clip: true
            selectByMouse: true
            selectionColor: Ui.blue
            onActiveFocusChanged: if (activeFocus) root.kb = true
            onAccepted: fd.done()
            T { visible: !fi.text; width: fi.width; text: Ui.tr(fd.hint); font.pixelSize: 12; color: Ui.dim }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; fi.forceActiveFocus(); e.accepted = false } }
    }
    // A number that counts to its value.
    component Count: T {
        id: co
        property real v: 0
        property real sh: 0
        Behavior on sh { enabled: gp.motion; NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        onVChanged: sh = v
        Component.onCompleted: sh = v
        text: Math.round(sh).toLocaleString(Qt.locale(), "f", 0)
        font.weight: Font.Bold
        elide: Text.ElideNone
    }

    // Sections
    Item {
        id: rail
        width: 148
        height: parent.height
        Rectangle { y: gp.at * 33; width: parent.width; height: 31; radius: 10; color: gp.high; Behavior on y { enabled: gp.motion; NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
            Rectangle { x: 0; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 16; radius: 1.5; color: gp.tint } }
        Column {
            spacing: 2
            Repeater {
                model: gp.sections
                Item {
                    id: se
                    required property var modelData
                    required property int index
                    readonly property bool on: gp.at === index
                    objectName: "gh_" + modelData[0]
                    width: rail.width
                    height: 31
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: Ui.tr(modelData[1])
                    Accessible.checked: on
                    Accessible.onPressAction: github.select(modelData[0])
                    Keys.onReturnPressed: github.select(modelData[0])
                    Keys.onSpacePressed: github.select(modelData[0])
                    Rectangle { anchors.fill: parent; radius: 10; color: !se.on && (sm.containsMouse || se.activeFocus) ? gp.surf : "transparent"; Behavior on color { enabled: gp.motion; ColorAnimation { duration: 140 } } }
                    Ico { x: 13; anchors.verticalCenter: parent.verticalCenter; n: se.modelData[2]; s: 15; w: 1.8; c: se.on ? gp.tint : Ui.dim }
                    T { x: 38; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(se.modelData[1]); font.pixelSize: 12; font.weight: se.on ? Font.DemiBold : Font.Medium; color: se.on || sm.containsMouse ? Ui.fg : Ui.dim }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: github.select(se.modelData[0]) }
                }
            }
        }
    }

    Item {
        id: page
        x: rail.width + 18
        width: parent.width - x
        height: parent.height

        Item {
            id: head
            width: parent.width
            height: 34
            Rectangle {
                id: face
                visible: gp.home && gp.have
                width: 34; height: 34; radius: 17
                color: gp.surf
                DkClip { anchors.fill: parent; radius: 17; Image { id: av; anchors.fill: parent; source: gp.have ? "https://github.com/" + encodeURIComponent(gp.act.account) + ".png?size=80" : ""; sourceSize.width: 80; asynchronous: true; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { enabled: gp.motion; NumberAnimation { duration: 260 } } } }
                T { visible: av.status !== Image.Ready; anchors.centerIn: parent; text: String(gp.act.account || "?").slice(0, 1).toUpperCase(); font.pixelSize: 15; font.weight: Font.Bold; color: gp.tint; elide: Text.ElideNone }
            }
            T { visible: gp.home; x: face.visible ? 46 : 0; width: tools.x - x - 10; anchors.verticalCenter: parent.verticalCenter; text: gp.have ? gp.act.account : "GitHub"; font.pixelSize: 17; font.weight: Font.Bold }
            Input { id: find; visible: github.tab === "repos"; width: tools.x - 10; y: 1; ico: "search"; hint: "Search GitHub repositories"; onDone: github.search(text) }
            Input { id: repo; visible: gp.needsRepo && github.tab !== "repos"; width: tools.x - 10; y: 1; ico: "folder"; hint: "Repository owner/name"; text: github.repository; onDone: github.setRepo(text) }
            T { visible: !gp.home && !gp.needsRepo; anchors.verticalCenter: parent.verticalCenter; width: tools.x - 10; text: Ui.tr(gp.sections[gp.at][1]); font.pixelSize: 17; font.weight: Font.Bold }
            Row {
                id: tools
                anchors.right: parent.right
                height: parent.height
                spacing: 6
                Chip { visible: github.tab === "repos"; anchors.verticalCenter: parent.verticalCenter; t: "Search"; height: 30; bg: gp.surf; onTap: github.search(find.text) }
                Chip { visible: gp.needsRepo && github.tab !== "repos"; anchors.verticalCenter: parent.verticalCenter; t: "Set repo"; height: 30; bg: gp.surf; onTap: github.setRepo(repo.text) }
                Chip { visible: !github.connected; anchors.verticalCenter: parent.verticalCenter; t: "Connect"; height: 30; sel: true; c: gp.tint; onTap: hub.act("prefs:link") }
                Chip { visible: gp.home ? gp.have : !!github.repository && gp.needsRepo; anchors.verticalCenter: parent.verticalCenter; t: "Open"; height: 30; bg: gp.surf; onTap: github.open("https://github.com/" + (gp.home ? gp.act.account : github.repository)) }
                Btn {
                    id: syn
                    anchors.verticalCenter: parent.verticalCenter
                    n: "sync"; s: 30; i: 15; c: github.busy ? gp.tint : Ui.dim
                    dis: github.busy
                    Accessible.role: Accessible.Button
                    Accessible.name: Ui.tr("Refresh GitHub")
                    onTap: github.refresh()
                    RotationAnimation on rotation { running: github.busy && gp.motion && gp.shown; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onRunningChanged: if (!running) syn.rotation = 0 }
                }
            }
        }

        T { id: note; y: 42; width: parent.width; visible: text !== ""; text: Ui.tr(github.status); font.pixelSize: 12; color: Ui.orange; wrapMode: Text.Wrap; maximumLineCount: 2 }

        // Activity
        Item {
            y: note.visible ? 78 : 46
            width: parent.width
            height: parent.height - y
            opacity: gp.home ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { enabled: gp.motion; NumberAnimation { duration: gp.home ? 260 : 100 } }

            Rectangle {
                id: chart
                width: parent.width
                height: 172
                radius: 18
                color: gp.surf
                property int hot: -1
                readonly property int step: Math.floor((width - 32 + 3) / 26)
                readonly property real left0: (width - (step * 26 - 3)) / 2
                Repeater {
                    model: 26
                    T {
                        required property int index
                        readonly property string d: gp.days[index * 7] ? gp.days[index * 7].date : ""
                        visible: d !== "" && Number(d.slice(8)) <= 7 && index < 25
                        x: chart.left0 + index * chart.step
                        y: 9
                        text: d ? Ui.fd(new Date(d + "T12:00:00"), "MMM") : ""
                        font.pixelSize: 11
                        color: Ui.dim
                        elide: Text.ElideNone
                    }
                }
                Repeater {
                    model: gp.days
                    Rectangle {
                        id: sq
                        required property int index
                        required property var modelData
                        readonly property int col: Math.floor(index / 7)
                        readonly property real come: Math.max(0, Math.min(1, (gp.wave * 1.5 - (col + index % 7) / 32) * 2.4))
                        readonly property bool hov: chart.hot === index
                        x: chart.left0 + col * chart.step
                        y: 28 + index % 7 * (chart.step)
                        width: chart.step - 3
                        height: width
                        radius: 4
                        visible: !modelData.future
                        color: gp.shade(modelData.level)
                        opacity: come
                        scale: hov ? 1.3 : .4 + .6 * come
                        z: hov ? 2 : 0
                        border.width: hov ? 1.5 : 0
                        border.color: "#ffffff"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onPositionChanged: (e) => { const c = Math.floor((e.x - chart.left0) / chart.step), w = Math.floor((e.y - 28) / chart.step); const i = c * 7 + w; chart.hot = c >= 0 && c < 26 && w >= 0 && w < 7 && gp.days[i] && !gp.days[i].future ? i : -1 }
                    onExited: chart.hot = -1
                }
                Rectangle {
                    readonly property var d: chart.hot >= 0 ? gp.days[chart.hot] : null
                    visible: !!d
                    z: 5
                    width: tip.implicitWidth + 20; height: 26; radius: 13
                    color: "#f2f2f4"
                    x: Math.max(6, Math.min(chart.width - width - 6, chart.left0 + Math.floor(chart.hot / 7) * chart.step + 7 - width / 2))
                    y: { const top = 28 + chart.hot % 7 * chart.step; return top > 60 ? top - 34 : top + 26 }
                    T { id: tip; anchors.centerIn: parent; text: parent.d ? Ui.fd(new Date(parent.d.date + "T12:00:00"), "ddd d MMM") + "  ·  " + parent.d.count + (parent.d.count === 1 ? Ui.tr(" contribution") : Ui.tr(" contributions")) : ""; font.pixelSize: 11; font.weight: Font.DemiBold; color: gp.ink; elide: Text.ElideNone }
                }
                Column {
                    anchors.centerIn: parent
                    visible: !gp.have
                    spacing: 6
                    Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "github"; s: 30; w: 1.5; c: gp.tint; SequentialAnimation on opacity { running: github.busy && gp.motion; loops: Animation.Infinite; NumberAnimation { to: .3; duration: 600 } NumberAnimation { to: 1; duration: 600 } } }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: github.busy ? Ui.tr("Loading activity…") : github.connected ? Ui.tr("Activity unavailable") : Ui.tr("Connect to see your contribution grid"); font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideNone }
                    Item { width: 1; height: 2 }
                    Chip { anchors.horizontalCenter: parent.horizontalCenter; t: "Explore public repos"; height: 30; bg: gp.surf; onTap: github.select("repos") }
                }
            }

            Row {
                y: chart.height + 10
                visible: gp.have
                spacing: 10
                Rectangle {
                    id: stk
                    width: 188
                    height: 92
                    radius: 18
                    color: Qt.tint("#101012", Qt.alpha(gp.tint, .2))
                    Count { id: sn; x: 18; y: 12; v: gp.act.streak || 0; font.pixelSize: 38; color: gp.tint }
                    T { x: 19; y: 60; width: 150; text: Ui.tr("day streak"); font.pixelSize: 13; font.weight: Font.DemiBold }
                    T { anchors.right: parent.right; anchors.rightMargin: 16; y: 26; text: Ui.tr("best ") + (gp.act.best || 0); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                }
                Rectangle {
                    width: 130; height: 92; radius: 18
                    color: gp.surf
                    Count { x: 16; y: 14; v: gp.act.total || 0; font.pixelSize: 24 }
                    T { x: 16; y: 44; width: 104; text: Ui.tr("past year"); font.pixelSize: 12; color: Ui.dim }
                    T { x: 16; y: 63; width: 104; text: "+" + (gp.act.today || 0) + Ui.tr(" today"); font.pixelSize: 13; font.weight: Font.DemiBold; color: gp.tint }
                }
                Item {
                    width: page.width - 188 - 130 - 20
                    height: 92
                    Input { id: quick; width: parent.width; ico: "plus"; hint: "Add a task…"; onDone: if (todo.add(text)) text = "" }
                    T { visible: !gp.next.length; x: 12; y: 48; width: parent.width - 12; text: Ui.tr("No open tasks"); font.pixelSize: 12; color: Ui.dim }
                    Column { y: 38; Repeater { model: gp.next; Item { id: tk; required property var modelData; width: quick.width; height: 27
                        Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; radius: 7.5; color: tm.containsMouse ? gp.tint : "transparent"; border.width: 1.5; border.color: tm.containsMouse ? gp.tint : Ui.dim; Behavior on color { enabled: gp.motion; ColorAnimation { duration: 140 } } }
                        T { x: 34; width: parent.width - 36; anchors.verticalCenter: parent.verticalCenter; text: tk.modelData.t || ""; font.pixelSize: 12 }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: todo.tog(tk.modelData.id) } } } }
                }
            }
        }

        // Every other section
        ListView {
            id: list
            y: note.visible ? 78 : 46
            width: parent.width
            height: parent.height - y
            visible: !gp.home
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: github.rows
            onModelChanged: positionViewAtBeginning()
            delegate: Rectangle {
                id: ro
                required property var modelData
                required property int index
                readonly property string st: String(modelData.state || "").toLowerCase()
                readonly property color hue: /fail|error|cancel|timed/.test(st) ? Ui.red : /merged/.test(st) ? "#a78bfa" : /closed/.test(st) ? Ui.dim : /success|open|latest/.test(st) ? Ui.green : /progress|queue|pending|wait/.test(st) ? Ui.orange : gp.tint
                width: list.width
                height: 54
                radius: 14
                color: hit.containsMouse ? gp.high : gp.surf
                scale: hit.pressed ? .985 : 1
                Behavior on color { enabled: gp.motion; ColorAnimation { duration: 160 } }
                Behavior on scale { enabled: gp.motion; NumberAnimation { duration: 120 } }
                opacity: 0
                transform: Translate { id: sl; y: 14 }
                Component.onCompleted: if (gp.motion) come.start(); else { opacity = 1; sl.y = 0 }
                SequentialAnimation {
                    id: come
                    PauseAnimation { duration: Math.min(6, ro.index) * 45 }
                    ParallelAnimation { NumberAnimation { target: ro; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic } NumberAnimation { target: sl; property: "y"; to: 0; duration: 360; easing.type: Easing.OutQuint } }
                }
                Rectangle { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 10; color: Qt.alpha(ro.hue, .16); Ico { anchors.centerIn: parent; n: gp.sections[gp.at][2]; s: 16; w: 1.8; c: ro.hue } }
                T { x: 56; y: 10; width: ro.width - 56 - sta.width - 46; text: ro.modelData.title || ""; font.pixelSize: 13; font.weight: Font.DemiBold }
                T { x: 56; y: 29; width: ro.width - 56 - sta.width - 46; text: ro.modelData.detail || ""; font.pixelSize: 11; color: Ui.dim }
                T { id: sta; anchors.right: parent.right; anchors.rightMargin: 34; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 130); text: ro.modelData.state || ""; font.pixelSize: 12; font.weight: Font.DemiBold; color: ro.hue }
                Ico { anchors.right: parent.right; anchors.rightMargin: hit.containsMouse ? 10 : 13; anchors.verticalCenter: parent.verticalCenter; n: "right"; s: 12; c: Ui.dim; Behavior on anchors.rightMargin { enabled: gp.motion; NumberAnimation { duration: 160 } } }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (ro.modelData.repo) github.setRepo(ro.modelData.repo, true); else github.open(ro.modelData.url) }
                }
            }
        }
        // While a list loads, its shape is already there.
        Column {
            y: list.y
            spacing: 6
            visible: !gp.home && github.busy && !list.count
            Repeater { model: 4; Rectangle { id: sk; required property int index; width: page.width; height: 54; radius: 14; color: gp.surf
                Rectangle { x: 12; y: 11; width: 32; height: 32; radius: 10; color: gp.surf } Rectangle { x: 56; y: 14; width: 210 - sk.index * 26; height: 10; radius: 5; color: gp.surf } Rectangle { x: 56; y: 32; width: 130 + sk.index * 18; height: 8; radius: 4; color: gp.surf }
                SequentialAnimation on opacity { running: gp.motion && sk.visible; loops: Animation.Infinite; PauseAnimation { duration: sk.index * 110 } NumberAnimation { to: .45; duration: 520 } NumberAnimation { to: 1; duration: 520 } PauseAnimation { duration: (3 - sk.index) * 110 } } } }
        }
        Column {
            anchors.centerIn: parent
            visible: !gp.home && !github.busy && !list.count && !github.status
            spacing: 8
            Ico { anchors.horizontalCenter: parent.horizontalCenter; n: gp.sections[gp.at][2]; s: 30; w: 1.4; c: Ui.faint }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Nothing to show"); font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideNone }
        }
    }
}
