import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property string mode: asker.mode
    readonly property string sd: asker.seed
    onModeChanged: Qt.callLater(go)
    onSdChanged: Qt.callLater(eat)
    readonly property var calc: { asker.chg; apps.rev; return asker.calc(qi.text) }
    readonly property bool hascalc: !!calc.text && calc.kind !== "wait"
    property string pick: ""
    property string pq: ""
    property var rec: (cfg.trrec || "").split(",").filter(x => x)
    readonly property var all: asker.langs
    function lname(c) { return c === "auto" ? Ui.tr("Detect") : asker.lname(c) }
    function seed(v) {
        if (asker.mode === "translate") { src.text = v; tr.restart() }
        else { qi.text = ""; qi.forceActiveFocus() }
    }
    function remember(c) { if (c === "auto") return; var l = [c].concat(rec.filter(x => x !== c)).slice(0, 8); cfg.trrec = l.join(",") }
    function go() { root.kb = true; if (r.mode === "ask") qi.forceActiveFocus(); else if (r.mode === "translate") src.forceActiveFocus() }
    function sendq() {
        var q = qi.text.trim()
        if (!q) return
        asker.send(q)
        qi.text = ""
    }
    function eat() { if (asker.seed) { src.text = asker.seed; asker.seed = ""; tr.stop(); asker.translate(cfg.trsrc, cfg.trdst, src.text) } }
    Component.onCompleted: { Qt.callLater(go); Qt.callLater(eat) }
    onVisibleChanged: if (visible) Qt.callLater(go)
    Connections {
        target: asker
        function onChg() { if (asker.busy) Qt.callLater(() => fl.contentY = Math.max(0, fl.contentHeight - fl.height)) }
        function onCalced() { Qt.callLater(() => fl.contentY = Math.max(0, fl.contentHeight - fl.height)) }
    }

    component Seg: Item {
        id: sg
        property string k
        property string t
        property string n
        width: sr.implicitWidth + 26
        height: 32
        Row { id: sr; anchors.centerIn: parent; spacing: 6; Ico { anchors.verticalCenter: parent.verticalCenter; n: sg.n; s: 14; c: r.mode === sg.k ? "#0d0d0f" : Ui.dim } T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(sg.t); font.pixelSize: 12; font.weight: Font.DemiBold; color: r.mode === sg.k ? "#0d0d0f" : Ui.dim; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } } elide: Text.ElideNone } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: asker.mode = sg.k }
    }
    component Orb: Item {
        id: ob
        property real d: 28
        property bool live: false
        property real t: 0
        readonly property bool go: ob.visible && r.visible
        width: d
        height: d
        NumberAnimation on t { from: 0; to: 1; duration: ob.live ? 1600 : 7000; loops: Animation.Infinite; running: ob.go }
        Image {
            asynchronous: true
            anchors.centerIn: parent
            width: ob.d * 2.1
            height: width
            source: "ask/glow.png"
            sourceSize: Qt.size(128, 128)
            smooth: true
            rotation: ob.t * 360
            opacity: (ob.live ? .75 : .42) + .12 * Math.sin(ob.t * Math.PI * 4)
            scale: .9 + .08 * Math.sin(ob.t * Math.PI * 2)
            Behavior on opacity { enabled: false }
        }
        Image {
            asynchronous: true
            id: star
            anchors.centerIn: parent
            width: ob.d * .9
            height: width
            source: "ask/gemini.png"
            sourceSize: Qt.size(ob.d > 30 ? 192 : 96, ob.d > 30 ? 192 : 96)
            smooth: true
            mipmap: true
            rotation: ob.live ? ob.t * 360 : 10 * Math.sin(ob.t * Math.PI * 2)
            scale: ob.live ? .86 + .14 * Math.abs(Math.sin(ob.t * Math.PI * 4)) : .94 + .06 * Math.sin(ob.t * Math.PI * 2 + 1)
        }
        Rectangle {
            anchors.centerIn: star
            width: ob.d * .16
            height: width
            radius: width / 2
            color: "#ffffff"
            opacity: Math.max(0, Math.sin(ob.t * Math.PI * 2 - .6)) * (ob.live ? .9 : .55)
            scale: 1 + opacity
        }
    }

    Rectangle {
        id: segs
        width: sgr.width + 8
        height: 40
        radius: 20
        color: "#161618"
        Rectangle {
            id: hl
            readonly property var it: r.mode === "ask" ? s1 : r.mode === "sum" ? s4 : r.mode === "write" ? s5 : r.mode === "translate" ? s2 : s3
            x: 4 + it.x
            y: 4
            width: it.width
            height: 32
            radius: 16
            color: "#f2f2f4"
            Behavior on x { SpringAnimation { spring: 4; damping: .32 } }
            Behavior on width { SpringAnimation { spring: 4; damping: .32 } }
        }
        Row { id: sgr; x: 4; y: 4; Seg { id: s1; k: "ask"; t: "Ask"; n: "spark" } Seg { id: s4; k: "sum"; t: "Summarize"; n: "sum" } Seg { id: s5; k: "write"; t: "Rewrite"; n: "wand" } Seg { id: s2; k: "translate"; t: "Translate"; n: "lang" } Seg { id: s3; k: "scan"; t: "Copy text"; n: "scan" } }
    }
    Row {
        anchors.right: parent.right
        y: 4
        spacing: 2
        Btn { visible: r.mode === "ask" && asker.chat.length > 0; n: "plus"; s: 32; i: 15; c: Ui.dim; onTap: asker.clear() }
        Btn { n: "set"; s: 32; i: 15; c: Ui.dim; onTap: hub.act("prefs:ask") }
    }

    Item {
        id: pa
        y: 50
        width: parent.width
        height: parent.height - 50
        visible: r.mode === "ask"

        Flickable {
            id: fl
            width: parent.width
            height: parent.height - bar.height - (cx.visible ? 34 : 0) - 10
            contentHeight: cc.height + 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: cc
                width: fl.width
                spacing: 12
                Repeater {
                    model: asker.chat
                    Item {
                        id: m
                        required property var modelData
                        required property int index
                        readonly property var d: modelData
                        width: cc.width
                        height: d.role === "user" ? ub.height : d.role === "calc" ? kc.height : mc.height
                        opacity: 0
                        Component.onCompleted: opacity = 1
                        Behavior on opacity { NumberAnimation { duration: 260 } }
                        Rectangle {
                            id: ub
                            visible: m.d.role === "user"
                            anchors.right: parent.right
                            width: Math.min(m.width * .78, ut.implicitWidth + 28)
                            height: ut.implicitHeight + 18
                            radius: 16
                            color: "#26262a"
                            T { id: ut; x: 14; y: 9; width: Math.min(m.width * .78 - 28, implicitWidth); text: m.d.text; wrapMode: Text.Wrap; font.pixelSize: 13; elide: Text.ElideNone; maximumLineCount: 20 }
                        }
                        Rectangle {
                            id: kc
                            visible: m.d.role === "calc"
                            width: parent.width
                            height: kcol.height + 24
                            radius: 16
                            color: "#0d0d0f"
                            border.width: 1
                            border.color: Qt.rgba(.6, .4, 1, .25)
                            Column {
                                id: kcol
                                x: 16
                                y: 12
                                width: parent.width - 32 - 80
                                spacing: 2
                                T { width: parent.width; text: (m.d.text || "") + " ="; color: Ui.dim; font.pixelSize: 12 }
                                T { width: parent.width; text: m.d.ans || ""; font.pixelSize: 24; font.weight: Font.Bold; elide: Text.ElideNone; wrapMode: Text.WrapAnywhere; font.features: { "tnum": 1 } }
                                T { width: parent.width; visible: !!(m.d.rate || m.d.src); text: [m.d.rate, m.d.src].filter(x => x).join("  ·  "); color: Ui.faint; font.pixelSize: 11 }
                            }
                            Chip { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; t: "Copied"; height: 26; pad: 16; fs: 11; bg: Qt.rgba(1, 1, 1, .08); onTap: { asker.copy(m.index); t = "Copied" } }
                        }
                        Item {
                            id: mc
                            visible: m.d.role === "model"
                            width: parent.width
                            height: Math.max(30, mcol.height)
                            Orb { d: 24; live: !!m.d.live; y: 2 }
                            Column {
                                id: mcol
                                x: 36
                                width: parent.width - 36
                                spacing: 8
                                Item {
                                    width: parent.width
                                    height: m.d.text ? mt.implicitHeight : m.d.err ? ec.height : 22
                                    Row {
                                        visible: !m.d.text && !m.d.err
                                        y: 6
                                        spacing: 5
                                        T { text: m.d.note || (m.d.web ? Ui.tr("Searching and thinking") : Ui.tr("Thinking")); color: m.d.note ? "#ffb340" : Ui.dim; font.pixelSize: 12; elide: Text.ElideNone }
                                        Repeater { model: 3; Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; radius: 2; color: Ui.dim; SequentialAnimation on opacity { loops: Animation.Infinite; PauseAnimation { duration: index * 150 } NumberAnimation { from: .2; to: 1; duration: 300 } NumberAnimation { from: 1; to: .2; duration: 300 } PauseAnimation { duration: (2 - index) * 150 } } } }
                                    }
                                    Rectangle {
                                        id: ec
                                        visible: !!m.d.err && !m.d.text
                                        width: parent.width
                                        height: ect.implicitHeight + 50
                                        radius: 12
                                        color: Qt.rgba(1, .27, .23, .1)
                                        border.width: 1
                                        border.color: Qt.rgba(1, .27, .23, .3)
                                        T { id: ect; x: 14; y: 11; width: parent.width - 28; text: Ui.tr(m.d.err || ""); color: "#ff8a80"; font.pixelSize: 12; wrapMode: Text.Wrap; elide: Text.ElideNone }
                                        Row {
                                            x: 14
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 9
                                            spacing: 6
                                            Chip { visible: m.index === asker.chat.length - 1; t: "Try again"; height: 24; pad: 16; fs: 11; sel: true; c: "#ff8a80"; onTap: asker.retry() }
                                            Chip { t: "Model settings"; height: 24; pad: 16; fs: 11; bg: Qt.rgba(1, 1, 1, .08); onTap: hub.act("prefs:ask") }
                                        }
                                    }
                                    TextEdit {
                                        id: mt
                                        visible: !!m.d.text
                                        width: parent.width
                                        readOnly: true
                                        selectByMouse: true
                                        textFormat: TextEdit.MarkdownText
                                        wrapMode: TextEdit.Wrap
                                        text: m.d.text + (m.d.live ? " ▍" : "")
                                        color: "#ececf1"
                                        selectionColor: Ui.blue
                                        font.pixelSize: 13
                                        font.family: Ui.font
                                        onLinkActivated: (u) => asker.web(u)
                                        HoverHandler { cursorShape: mt.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                                    }
                                }
                                Flow {
                                    width: parent.width
                                    spacing: 5
                                    visible: m.d.role === "model" && Array.isArray(m.d.src) && m.d.src.length > 0
                                    Repeater {
                                        model: m.d.role === "model" && Array.isArray(m.d.src) ? m.d.src : []
                                        Rectangle {
                                            required property var modelData
                                            required property int index
                                            width: Math.min(200, sl.implicitWidth + 30)
                                            height: 22
                                            radius: 11; scale: sm.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                            color: sm.containsMouse ? Ui.hov : "#1e1e21"
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; radius: 7.5; color: "#303035"; T { anchors.centerIn: parent; text: parent.parent.index + 1; font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone } }
                                            T { id: sl; x: 23; width: Math.min(implicitWidth, 170); anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.t; color: Ui.dim; font.pixelSize: 11; font.weight: Font.DemiBold }
                                            MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: asker.web(parent.modelData.u) }
                                        }
                                    }
                                }
                                Row {
                                    visible: !m.d.live && !!m.d.text
                                    spacing: 2
                                    Btn { n: "copy"; s: 26; i: 13; c: Ui.dim; onTap: asker.copy(m.index) }
                                    Btn { visible: m.index === asker.chat.length - 1; n: "sync"; s: 26; i: 13; c: Ui.dim; onTap: asker.retry() }
                                    Btn { objectName: "askReport"; n: "flag"; s: 26; i: 12; c: Ui.faint; onTap: asker.web("https://deskhalo.online/support") }
                                    T { anchors.verticalCenter: parent.verticalCenter; text: "  " + (m.d.model || "Gemini") + (m.d.web && (m.d.src || []).length ? Ui.tr(" with Google Search") : ""); color: Ui.faint; font.pixelSize: 11; elide: Text.ElideNone }
                                }
                            }
                        }
                    }
                }
                T { width: parent.width; visible: !!asker.err; text: Ui.tr(asker.err); color: "#ff6961"; font.pixelSize: 12; wrapMode: Text.Wrap }
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(0, (fl.height - height) / 2 - 6)
            width: parent.width - 20
            spacing: 12
            visible: asker.chat.length === 0
            Orb { anchors.horizontalCenter: parent.horizontalCenter; d: 46 }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Ask anything"); font.pixelSize: 19; font.weight: Font.Bold; elide: Text.ElideNone }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Questions go to Gemini. Sums and money end with = and work offline."); color: Ui.dim; font.pixelSize: 12; elide: Text.ElideNone }
            Flow {
                width: parent.width
                spacing: 6
                visible: asker.keyok
                Repeater {
                    model: ["1.500.000 × 12% =", "100 usd to inr =", "2.5 lakh / 12 =", "What's new in tech this week?", "Explain DNS simply", "18k + 24k + 15k ="]
                    Chip { required property string modelData; t: modelData; height: 28; pad: 20; fs: 11; bg: "#1e1e21"; c: Qt.rgba(1, 1, 1, .8); onTap: { qi.text = modelData; qi.forceActiveFocus() } }
                }
            }
            Rectangle {
                visible: !asker.keyok
                width: parent.width
                height: kcc.height + 26
                radius: 16
                color: "#161618"
                border.width: 1
                border.color: Qt.rgba(.6, .4, 1, .3)
                Column {
                    id: kcc
                    x: 16
                    y: 13
                    width: parent.width - 32
                    spacing: 8
                    Row { spacing: 8; Ico { n: "key"; s: 16; c: Ui.fg } T { text: Ui.tr("Connect Gemini to ask and translate"); font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideNone } }
                    T { width: parent.width; wrapMode: Text.Wrap; text: Ui.tr("Paste a free API key from Google AI Studio. It is stored encrypted on this PC and only sent to Google."); color: Ui.dim; font.pixelSize: 11 }
                    Row {
                        spacing: 6
                        Rectangle {
                            width: kcc.width - 6 - sv.width - 6 - gk.width
                            height: 32
                            radius: 10
                            color: "#0d0d0f"
                            border.width: ki.activeFocus ? 1 : 0
                            border.color: "#4a4a50"
                            TextInput { id: ki; x: 10; width: parent.width - 20; anchors.verticalCenter: parent.verticalCenter; color: Ui.fg; font.pixelSize: 12; echoMode: TextInput.Password; clip: true; onActiveFocusChanged: if (activeFocus) root.kb = true; onAccepted: asker.setkey(text) }
                            T { x: 10; anchors.verticalCenter: parent.verticalCenter; visible: !ki.text; text: "AIza…"; color: Ui.faint; font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; ki.forceActiveFocus(); e.accepted = false } }
                        }
                        Chip { id: sv; t: "Save"; height: 32; pad: 22; sel: true; c: Ui.fg; onTap: asker.setkey(ki.text) }
                        Chip { id: gk; t: "Get a key"; height: 32; pad: 20; bg: Qt.rgba(1, 1, 1, .08); onTap: asker.getkey() }
                    }
                    T { width: parent.width; visible: !!asker.keymsg; text: Ui.tr(asker.keymsg); color: asker.keymsg.indexOf("Connected") === 0 ? Ui.green : asker.keymsg.indexOf("Checking") === 0 ? Ui.dim : "#ff6961"; font.pixelSize: 11; wrapMode: Text.Wrap }
                }
            }
        }

        Rectangle {
            id: cx
            visible: !!asker.ctx
            anchors.bottom: bar.top
            anchors.bottomMargin: 6
            x: 6
            width: Math.min(parent.width - 12, cxr.implicitWidth + 40)
            height: 28
            radius: 14
            color: "#1d2a3a"
            Row { id: cxr; x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6; Ico { anchors.verticalCenter: parent.verticalCenter; n: "scan"; s: 12; c: Ui.blue } T { text: Ui.tr("Asking about the copied text: ") + asker.ctx.split("\n")[0]; width: Math.min(implicitWidth, pa.width - 90); color: "#a8cfff"; font.pixelSize: 11 } }
            Btn { anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 22; i: 9; c: Ui.dim; onTap: asker.attach("") }
        }

        Item {
            id: bar
            anchors.bottom: parent.bottom
            width: parent.width
            height: 54
            property real ph: 0
            NumberAnimation on ph { from: 0; to: 1; duration: asker.busy ? 1200 : 5000; loops: Animation.Infinite; running: r.visible && r.mode === "ask" && (asker.busy || qi.activeFocus) }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                radius: height / 2
                opacity: qi.activeFocus || asker.busy ? 1 : .55
                Behavior on opacity { NumberAnimation { duration: 250 } }
                color: qi.activeFocus || asker.busy ? "#4a4a50" : "#26262a"
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: height / 2
                color: "#0d0d0f"
                Orb { x: 12; anchors.verticalCenter: parent.verticalCenter; d: 26; live: asker.busy }
                TextInput {
                    id: qi
                    x: 48
                    width: parent.width - 48 - rb.width - (r.hascalc ? cres.width + 10 : 0) - 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: Ui.fg
                    font.pixelSize: 14
                    clip: true
                    selectByMouse: true
                    selectionColor: Ui.blue
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    onAccepted: r.sendq()
                    Keys.onEscapePressed: { if (text) text = ""; else root.shut() }
                    T { anchors.verticalCenter: parent.verticalCenter; visible: !qi.text; text: asker.keyok ? Ui.tr("Ask anything, or 100 usd to inr =") : Ui.tr("Try 15% of 2400 = or connect Gemini below"); color: Ui.faint; font.pixelSize: 14 }
                }
                MouseArea { x: qi.x; width: qi.width; height: parent.height; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; qi.forceActiveFocus(); e.accepted = false } }
                Rectangle {
                    id: cres
                    visible: r.hascalc
                    x: qi.x + Math.min(qi.contentWidth + 8, qi.width + 8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: crr.implicitWidth + 16
                    height: 34
                    radius: 17
                    color: cm.containsMouse ? "#303035" : "#26262a"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    scale: visible ? 1 : .6
                    Behavior on scale { SpringAnimation { spring: 5; damping: .3 } }
                    Row {
                        id: crr
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        T { anchors.verticalCenter: parent.verticalCenter; text: "="; color: Ui.dim; font.pixelSize: 14; elide: Text.ElideNone }
                        T { anchors.verticalCenter: parent.verticalCenter; text: r.calc.text || ""; font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone; width: Math.min(implicitWidth, 200) }
                        Ico { anchors.verticalCenter: parent.verticalCenter; n: "copy"; s: 13; c: Ui.dim }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { asker.clip(r.calc.copy || ""); r.sendq() } }
                }
                Row {
                    id: rb
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    T { anchors.verticalCenter: parent.verticalCenter; visible: r.hascalc && !!r.calc.src; text: r.calc.src || ""; color: Ui.faint; font.pixelSize: 11; elide: Text.ElideNone }
                    Btn { visible: !r.hascalc; n: "globe"; s: 34; i: 15; c: cfg.askweb ? "#64d2ff" : Ui.faint; sel: false; bg: cfg.askweb ? Qt.rgba(.39, .82, 1, .12) : "transparent"; onTap: cfg.askweb = !cfg.askweb }
                    Rectangle {
                        width: 36
                        height: 36
                        radius: 18
                        opacity: asker.busy || qi.text.trim() ? 1 : .35
                        color: "#f2f2f4"
                        Ico { anchors.centerIn: parent; n: asker.busy ? "stop" : r.hascalc ? "copy" : "up"; s: asker.busy ? 12 : 16; w: 2.4; c: "#0d0d0f" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: asker.busy ? asker.halt() : r.sendq() }
                    }
                }
            }
        }
    }

    Tools {
        y: 50
        width: parent.width
        height: parent.height - 50
        visible: r.mode === "sum" || r.mode === "write"
        kind: r.mode === "write" ? "write" : "sum"
    }

    Item {
        id: pt
        y: 50
        width: parent.width
        height: parent.height - 50
        visible: r.mode === "translate"
        Timer { id: tr; interval: 1200; onTriggered: asker.translate(cfg.trsrc, cfg.trdst, src.text) }
        component Lang: Rectangle {
            id: lg
            property string side
            readonly property string code: side === "src" ? cfg.trsrc : cfg.trdst
            height: 36
            radius: 18
            color: lm.containsMouse ? Ui.hov : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
            border.width: r.pick === side ? 1.5 : 0
            border.color: "#4a4a50"
            Btn { x: 4; anchors.verticalCenter: parent.verticalCenter; n: "left"; s: 28; i: 12; c: Ui.dim; onTap: lg.cycle(-1) }
            T {
                anchors.centerIn: parent
                width: parent.width - 76
                horizontalAlignment: Text.AlignHCenter
                text: lg.code === "auto" ? (asker.trans.det ? "Detect · <b>" + asker.trans.det + "</b>" : Ui.tr("Detect language")) : "<b>" + r.lname(lg.code) + "</b>"
                textFormat: Text.StyledText
                font.pixelSize: 12
                color: Ui.fg
            }
            Btn { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; n: "right"; s: 28; i: 12; c: Ui.dim; onTap: lg.cycle(1) }
            MouseArea { id: lm; x: 34; width: parent.width - 68; height: parent.height; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.pick = r.pick === lg.side ? "" : lg.side; r.pq = ""; Qt.callLater(() => pqi.forceActiveFocus()) } }
            function cycle(d) {
                var l = (side === "src" ? ["auto"] : []).concat(r.rec.length ? r.rec : ["en", "hi", "es", "ja", "fr", "de", "ar", "zh-CN"])
                if (l.indexOf(code) < 0) l = [code].concat(l)
                var n = l[(l.indexOf(code) + d + l.length) % l.length]
                if (side === "src") cfg.trsrc = n; else cfg.trdst = n
                r.remember(n)
                if (src.text.trim()) tr.restart()
            }
        }
        Row {
            width: parent.width
            spacing: 8
            Lang { side: "src"; width: (parent.width - 8 * 2 - 36) / 2 }
            Btn {
                n: "swap"; s: 36; i: 15; bg: "#161618"
                dis: cfg.trsrc === "auto" && !asker.trans.det
                onTap: {
                    var d = cfg.trdst
                    var det = cfg.trsrc === "auto" ? (r.all.filter(x => x.n === asker.trans.det)[0] || {}).c : cfg.trsrc
                    if (!det) return
                    cfg.trsrc = d; cfg.trdst = det
                    if (asker.trans.text) src.text = asker.trans.text
                    tr.restart()
                }
            }
            Lang { side: "dst"; width: (parent.width - 8 * 2 - 36) / 2 }
        }
        Row {
            y: 46
            width: parent.width
            height: parent.height - 46 - 22
            spacing: 10
            Rectangle {
                width: (parent.width - 10) / 2
                height: parent.height
                radius: 16
                color: "#161618"
                border.width: src.activeFocus ? 1 : 0
                border.color: Qt.rgba(.37, .55, 1, .5)
                Flickable {
                    id: sf
                    x: 14; y: 12
                    width: parent.width - 28
                    height: parent.height - 40
                    contentHeight: src.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    TextEdit {
                        id: src
                        width: sf.width
                        wrapMode: TextEdit.Wrap
                        color: Ui.fg
                        font.pixelSize: 14
                        selectByMouse: true
                        selectionColor: Ui.blue
                        onActiveFocusChanged: if (activeFocus) root.kb = true
                        onTextChanged: { if (length > 5000) remove(5000, length); tr.restart() }
                        Keys.onPressed: (e) => { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) { tr.stop(); asker.translate(cfg.trsrc, cfg.trdst, text); e.accepted = true } }
                        T { visible: !src.text; text: Ui.tr("Type or paste text"); color: Ui.faint; font.pixelSize: 14 }
                    }
                }
                MouseArea { anchors.fill: sf; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; src.forceActiveFocus(); e.accepted = false } }
                T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: src.length + "/5000"; color: Ui.faint; font.pixelSize: 11; elide: Text.ElideNone }
                Btn { x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; visible: !!src.text; n: "x"; s: 24; i: 10; c: Ui.dim; onTap: src.text = "" }
            }
            Rectangle {
                width: (parent.width - 10) / 2
                height: parent.height
                radius: 16
                color: "#161618"
                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    visible: !!asker.trans.busy
                    color: "transparent"
                    clip: true
                    Rectangle {
                        width: parent.width * .6
                        height: parent.height
                        opacity: .5
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: .5; color: Qt.rgba(.55, .45, 1, .14) } GradientStop { position: 1; color: "transparent" } }
                        NumberAnimation on x { from: -parent.width * .6; to: parent.width; duration: 1100; loops: Animation.Infinite; running: !!asker.trans.busy }
                    }
                }
                Flickable {
                    id: df
                    x: 14; y: 12
                    width: parent.width - 28
                    height: parent.height - 52
                    contentHeight: dcol.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: dcol
                        width: df.width
                        spacing: 6
                        TextEdit { width: parent.width; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; text: asker.trans.text || ""; color: asker.trans.busy ? Ui.dim : Ui.fg; font.pixelSize: 14; selectionColor: Ui.blue; Behavior on color { ColorAnimation { duration: 200 } } }
                        T { width: parent.width; visible: !!asker.trans.pron; text: asker.trans.pron || ""; color: Ui.dim; font.pixelSize: 12; font.italic: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                        T { width: parent.width; visible: !!asker.trans.err; text: Ui.tr(asker.trans.err || ""); color: "#ff6961"; font.pixelSize: 12; wrapMode: Text.Wrap }
                        T { visible: !asker.trans.text && !asker.trans.err && !asker.trans.busy; text: Ui.tr("Translation"); color: Ui.faint; font.pixelSize: 14 }
                    }
                }
                Chip { anchors.right: parent.right; anchors.rightMargin: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; visible: !!asker.trans.text; t: ccp.on ? Ui.tr("Copied") : Ui.tr("Copy"); height: 28; pad: 22; fs: 11; bg: Qt.rgba(1, 1, 1, .1); onTap: { asker.clip(asker.trans.text); ccp.on = true; ccp.restart() } }
                Timer { id: ccp; property bool on: false; interval: 1400; onTriggered: on = false }
            }
        }
        T { anchors.bottom: parent.bottom; text: asker.keyok ? Ui.tr("Translated by Gemini  ·  ") + r.all.length + Ui.tr(" languages  ·  Ctrl + Enter translates now") : Ui.tr("Connect Gemini in the Ask tab or Settings to translate"); color: Ui.faint; font.pixelSize: 11; elide: Text.ElideNone }

        Rectangle {
            visible: r.pick !== ""
            anchors.fill: parent
            anchors.topMargin: 42
            radius: 16
            color: "#161618"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .08)
            z: 10
            MouseArea { anchors.fill: parent }
            Rectangle {
                x: 10; y: 10
                width: parent.width - 20 - 34
                height: 32
                radius: 16
                color: "#0d0d0f"
                Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 13; c: Ui.dim }
                TextInput {
                    id: pqi
                    x: 30
                    width: parent.width - 40
                    anchors.verticalCenter: parent.verticalCenter
                    color: Ui.fg
                    font.pixelSize: 13
                    onTextChanged: r.pq = text.toLowerCase()
                    onActiveFocusChanged: if (activeFocus) root.kb = true
                    Keys.onEscapePressed: r.pick = ""
                    onAccepted: { var f = pl.model; if (f.length) pl.choose(f[0].c) }
                    T { anchors.verticalCenter: parent.verticalCenter; visible: !pqi.text; text: Ui.tr("Search ") + r.all.length + Ui.tr(" languages"); color: Ui.faint; font.pixelSize: 13 }
                }
            }
            Btn { anchors.right: parent.right; anchors.rightMargin: 8; y: 10; n: "x"; s: 32; i: 12; c: Ui.dim; onTap: r.pick = "" }
            GridView {
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 } NumberAnimation { property: "scale"; from: .94; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } NumberAnimation { property: "scale"; to: .94; duration: 160 } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
                id: pl
                x: 10; y: 50
                width: parent.width - 20
                height: parent.height - 58
                cellWidth: width / 3
                cellHeight: 40
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                function choose(c) { if (r.pick === "src") cfg.trsrc = c; else cfg.trdst = c; r.remember(c); r.pick = ""; pqi.text = ""; if (src.text.trim()) tr.restart() }
                model: {
                    var base = r.pick === "src" ? [{ c: "auto", n: Ui.tr("Detect language"), x: Ui.tr("Auto") }] : []
                    var rc = r.rec.map(c => r.all.filter(x => x.c === c)[0]).filter(x => x)
                    var rest = r.all.filter(x => r.rec.indexOf(x.c) < 0)
                    var l = base.concat(rc).concat(rest)
                    return r.pq ? l.filter(x => x.n.toLowerCase().indexOf(r.pq) >= 0 || x.x.toLowerCase().indexOf(r.pq) >= 0 || x.c.toLowerCase() === r.pq) : l
                }
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool on: (r.pick === "src" ? cfg.trsrc : cfg.trdst) === modelData.c
                    width: pl.cellWidth - 4
                    height: 36
                    radius: 10; scale: lam.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    color: on ? Qt.rgba(.37, .55, 1, .22) : lam.containsMouse ? Ui.hov : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Column { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20; T { width: parent.width; text: Ui.tr(parent.parent.modelData.n); font.pixelSize: 12; font.weight: parent.parent.on ? Font.Bold : Font.DemiBold } T { width: parent.width; visible: parent.parent.modelData.x !== parent.parent.modelData.n; text: parent.parent.modelData.x; color: Ui.dim; font.pixelSize: 11 } }
                    MouseArea { id: lam; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.choose(parent.modelData.c) }
                }
            }
        }
    }

    Item {
        id: ps
        y: 50
        width: parent.width
        height: parent.height - 50
        visible: r.mode === "scan"
        readonly property var res: lens.res
        Rectangle {
            id: big
            width: parent.width
            height: ps.res.text || ps.res.busy || ps.res.err ? 70 : 150
            radius: 20
            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            color: bm.containsMouse ? "#1e1e21" : "#161618"
            border.width: 1
            border.color: bm.containsMouse ? "#4a4a50" : "#26262a"
            scale: bm.pressed ? .98 : 1
            Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
            Item {
                id: corners
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: big.height > 100 ? 0 : -(parent.width / 2 - 44)
                width: big.height > 100 ? 54 : 36
                height: width
                Ico { anchors.fill: parent; n: "scan"; s: parent.width; c: Ui.dim; w: 1.6 }
                Rectangle { width: parent.width * .8; height: 2; radius: 1; x: parent.width * .1; color: "#64d2ff"; opacity: .9; SequentialAnimation on y { loops: Animation.Infinite; NumberAnimation { from: corners.height * .2; to: corners.height * .78; duration: 1100; easing.type: Easing.InOutSine } NumberAnimation { from: corners.height * .78; to: corners.height * .2; duration: 1100; easing.type: Easing.InOutSine } } }
            }
            Column {
                visible: big.height > 100
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 2
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Select text on screen"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Drag over any area and the text is copied  ·  Ctrl + Alt + T"); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
            }
            Column {
                visible: big.height <= 100
                x: 80
                anchors.verticalCenter: parent.verticalCenter
                T { text: Ui.tr("Select another area"); font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone }
                T { text: Ui.tr("Ctrl + Alt + T from anywhere"); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
            }
            MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.shut(); lens.scan() } }
        }
        Row {
            y: big.height + 10
            spacing: 6
            visible: !(ps.res.text || ps.res.busy || ps.res.err)
            Chip { t: (cfg.ocrai ? "✓ " : "") + Ui.tr("Smart OCR with Gemini"); height: 28; pad: 20; fs: 11; sel: cfg.ocrai; c: Ui.fg; bg: "#1e1e21"; onTap: cfg.ocrai = !cfg.ocrai }
            Chip { t: (cfg.ocrcopy ? "✓ " : "") + Ui.tr("Copy automatically"); height: 28; pad: 20; fs: 11; sel: cfg.ocrcopy; c: Ui.green; bg: "#1e1e21"; onTap: cfg.ocrcopy = !cfg.ocrcopy }
        }
        T {
            y: big.height + 48
            width: parent.width
            visible: !(ps.res.text || ps.res.busy || ps.res.err)
            wrapMode: Text.Wrap
            color: Ui.faint
            font.pixelSize: 11
            text: Ui.tr("Offline OCR uses the recognizer built into Windows, so nothing leaves your PC. Smart OCR sends the selected area to Gemini for tables, handwriting and messy layouts.")
        }
        Rectangle {
            y: big.height + 10
            width: parent.width
            height: parent.height - y
            visible: !!(ps.res.text || ps.res.busy || ps.res.err)
            radius: 16
            color: "#0d0d0f"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .07)
            Flickable {
                id: of
                x: 16; y: 14
                width: parent.width - 32
                height: parent.height - 64
                contentHeight: ot.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit { id: ot; width: of.width; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; text: ps.res.busy ? "" : (ps.res.text || ""); color: Ui.fg; font.pixelSize: 14; selectionColor: Ui.blue }
            }
            Column {
                visible: !!ps.res.busy
                x: 16; y: 16
                spacing: 10
                Repeater { model: 3; Rectangle { required property int index; width: [300, 240, 270][index]; height: 12; radius: 6; color: "#1e1e21"; SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { from: .4; to: 1; duration: 600 } NumberAnimation { from: 1; to: .4; duration: 600 } } } }
            }
            T { x: 16; y: 16; width: parent.width - 32; visible: !!ps.res.err && !ps.res.busy; text: Ui.tr(ps.res.err || ""); color: "#ff6961"; font.pixelSize: 13; wrapMode: Text.Wrap }
            T { x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 16; text: ps.res.busy ? Ui.tr("Reading…") : [ps.res.how, ps.res.copied ? Ui.tr("Copied to clipboard") : ""].filter(x => x).join("  ·  "); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                spacing: 5
                visible: !ps.res.busy
                Chip { visible: !ps.res.ai; t: "✦ Smart"; height: 28; pad: 18; fs: 11; c: Ui.fg; bg: "#26262a"; onTap: lens.smart() }
                Chip { visible: !!ps.res.text; t: Ui.tr("Translate"); height: 28; pad: 18; fs: 11; bg: Qt.rgba(1, 1, 1, .08); onTap: { asker.mode = "translate"; src.text = ps.res.text; tr.restart() } }
                Chip { visible: !!ps.res.text; t: Ui.tr("Ask"); height: 28; pad: 18; fs: 11; bg: Qt.rgba(1, 1, 1, .08); onTap: { asker.attach(ps.res.text); asker.mode = "ask" } }
                Chip { visible: !!ps.res.text; t: Ui.tr("Copy"); height: 28; pad: 18; fs: 11; sel: true; c: Ui.fg; onTap: lens.copy() }
                Btn { n: "x"; s: 28; i: 11; c: Ui.dim; onTap: lens.forget() }
            }
        }
    }
}
