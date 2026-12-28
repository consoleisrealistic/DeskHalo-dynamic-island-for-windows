import QtQuick
import "."

// Water and breaks: what you drank on the left, what reminds you on the right.
Item {
    id: r
    anchors.fill: parent
    readonly property color blue: "#4db2ff"
    readonly property real goal: Math.max(100, cfg.wgoal)
    readonly property int count: Math.max(4, Math.min(16, Math.round(goal / Math.max(50, cfg.wcup))))
    readonly property real unit: goal / count
    readonly property bool full: water.ml >= goal
    property real num: water.ml
    property real t: 0
    property real slosh: 0
    property bool wake: true
    property bool hist: false
    property var form: null          // the reminder being made or changed
    Behavior on num { enabled: cfg.anim; NumberAnimation { duration: 800; easing.type: Easing.OutCubic } }
    FrameAnimation { running: r.visible && (r.wake || r.slosh > 0 || gh.hovered); onTriggered: { r.t += frameTime; r.slosh = Math.max(0, r.slosh - frameTime * .8) } }
    Timer { id: rest; interval: 4000; running: r.wake; onTriggered: r.wake = false }
    Component.onCompleted: water.fresh()
    Connections { target: water; function onSplash(v) { r.slosh = 1; r.wake = true; rest.restart() } }
    function lit(v) { return v >= 1000 ? (v / 1000).toFixed(v % 1000 ? (v % 100 ? 2 : 1) : 0) + " L" : v + Ui.tr(" ml") }
    function span(s) { return s < 60 ? Ui.tr("under a minute") : s < 3600 ? Math.round(s / 60) + Ui.tr(" min") : Math.floor(s / 3600) + " h" + (Math.round(s % 3600 / 60) ? " " + Math.round(s % 3600 / 60) + Ui.tr(" min") : "") }
    function clock(h, m) { return Qt.formatTime(new Date(2000, 0, 1, h, m), cfg.h24 ? "HH:mm" : "h:mm AP") }
    readonly property var dayn: [1, 2, 3, 4, 5, 6, 0].map(d => new Date(2023, 0, 1 + d).toLocaleString(Ui.loc, "ddd").slice(0, 2))

    component Seg: Rectangle {
        id: sg
        property var opts: []
        property var v
        signal pick(var v)
        width: sr.width + 6
        height: 28
        radius: 14
        color: "#232327"
        Row {
            id: sr
            x: 3; y: 3
            Repeater {
                model: sg.opts
                Rectangle {
                    required property var modelData
                    readonly property bool on: sg.v === modelData[1]
                    width: sl.implicitWidth + 16
                    height: 22
                    radius: 11
                    color: on ? "#45454c" : sm.containsMouse ? "#2e2e33" : "transparent"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    T { id: sl; anchors.centerIn: parent; text: Ui.tr(parent.modelData[0]); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.on ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sg.pick(parent.modelData[1]) }
                }
            }
        }
    }

    // Left: the glasses
    Rectangle {
        id: card
        width: 218
        height: 214
        radius: 20
        color: "#141416"
        Ico { x: 14; y: 14; n: "glass"; s: 16; w: 1.9; c: r.blue }
        T { x: 37; y: 13; text: r.full ? Ui.tr("Goal reached") : Ui.tr("Water today"); font.pixelSize: 13; font.weight: Font.Bold; color: r.full ? "#4fe08a" : Ui.fg }
        T { anchors.right: parent.right; anchors.rightMargin: 14; y: 13; text: r.lit(Math.round(r.num)); font.pixelSize: 13; font.weight: Font.Bold; color: r.full ? "#4fe08a" : Ui.dim }
        Item {
            x: 14; y: 42
            width: parent.width - 28
            height: 52
            HoverHandler { id: gh }
            Grid {
                id: gg
                readonly property int cols: r.count > 10 ? Math.ceil(r.count / 2) : r.count
                readonly property real gw: Math.min(30, (parent.width - (cols - 1) * 4) / cols)
                readonly property real gt: r.count > 10 ? 24 : 40
                anchors.centerIn: parent
                columns: cols
                columnSpacing: 4
                rowSpacing: 4
                Repeater {
                    model: r.count
                    ShaderEffect {
                        id: gl
                        required property int index
                        objectName: "glass" + index
                        width: r.count > 10 ? Math.min(20, gg.gw) : gg.gw
                        height: gg.gt
                        property real goal: Math.max(0, Math.min(1, water.ml / r.unit - index))
                        property real level: goal
                        Behavior on level { enabled: cfg.anim; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        property real t: r.t + index * .7
                        property real slosh: r.slosh
                        property vector2d size: Qt.vector2d(width, height)
                        property real hot: gm.containsMouse ? 1 : 0
                        fragmentShader: Qt.resolvedUrl("fx/glass.frag.qsb")
                        scale: gm.pressed ? .92 : 1
                        Behavior on scale { NumberAnimation { duration: 110 } }
                        MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gl.goal >= 1 && gl.index === Math.ceil(water.ml / r.unit) - 1 ? water.undo() : water.add(cfg.wcup) }
                    }
                }
            }
        }
        Row {
            x: 14; y: 104
            spacing: 6
            Rectangle {
                objectName: "addGlass"
                width: 146; height: 38; radius: 19
                color: am.containsMouse ? "#72c3ff" : r.blue
                scale: am.pressed ? .97 : 1
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 120 } }
                Row { anchors.centerIn: parent; spacing: 7; Ico { anchors.verticalCenter: parent.verticalCenter; n: "plus"; s: 13; w: 2.6; c: "#06243c" } T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Add a glass"); font.pixelSize: 13; font.weight: Font.Bold; color: "#06243c"; elide: Text.ElideNone } }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: water.add(cfg.wcup) }
            }
            Btn { n: "minus"; s: 38; i: 14; bg: "#232327"; c: Ui.dim; dis: water.n === 0; onTap: water.undo() }
        }
        Seg { x: 14; y: 150; opts: [["150", 150], ["250", 250], ["350", 350], ["500", 500]]; v: cfg.wcup; onPick: (v) => cfg.wcup = v }
        T { anchors.right: parent.right; anchors.rightMargin: 14; y: 157; text: Ui.tr("ml"); font.pixelSize: 11; color: Ui.faint }
        T { x: 14; y: 189; width: 100; text: r.full ? water.n + Ui.tr(" glasses") : r.lit(Math.max(0, r.goal - water.ml)) + Ui.tr(" to go"); font.pixelSize: 11; color: Ui.dim }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 8; y: 183
            Btn { n: "minus"; s: 24; i: 10; c: Ui.dim; onTap: cfg.wgoal = Math.max(250, cfg.wgoal - 250) }
            T { width: 46; height: 24; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter; text: r.lit(cfg.wgoal); font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
            Btn { n: "plus"; s: 24; i: 10; c: Ui.dim; onTap: cfg.wgoal = Math.min(8000, cfg.wgoal + 250) }
        }
    }

    // The last seven days, or the hours of today
    Rectangle {
        y: 222
        width: 218
        height: parent.height - y
        radius: 20
        color: "#141416"
        T { x: 14; y: 11; text: r.hist ? Ui.tr("Today by hour") : Ui.tr("Last 7 days"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim }
        T { visible: water.streak > 1; anchors.right: parent.right; anchors.rightMargin: 14; y: 11; text: water.streak + Ui.tr(" day streak"); font.pixelSize: 11; font.weight: Font.DemiBold; color: "#ffb13d" }
        Row {
            id: wk
            visible: !r.hist
            x: 14; y: 32
            spacing: 6
            Repeater {
                model: water.week
                Item {
                    required property var modelData
                    required property int index
                    readonly property real f: Math.min(1, modelData.ml / r.goal)
                    width: (190 - 36) / 7
                    height: 68
                    Rectangle { width: parent.width; height: 48; radius: 7; color: "#232327"
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.parent.f > 0 ? Math.max(8, parent.height * parent.parent.f) : 0; radius: 7; color: parent.parent.f >= 1 ? "#36d399" : r.blue; opacity: parent.parent.index === 6 ? 1 : .7; Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } } }
                    }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 52; text: r.dayn[parent.modelData.wd]; font.pixelSize: 11; color: parent.index === 6 ? Ui.fg : Ui.faint; elide: Text.ElideNone }
                }
            }
        }
        Row {
            visible: r.hist
            x: 14; y: 32
            spacing: 2
            readonly property real peak: Math.max(250, Math.max.apply(null, water.hours))
            id: hr
            Repeater { model: 24; Item { required property int index; readonly property int v: water.hours[index] || 0; width: (190 - 46) / 24; height: 48; Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.v > 0 ? Math.max(6, 48 * parent.v / hr.peak) : 3; radius: 2; color: parent.v > 0 ? r.blue : index >= cfg.wfrom && index < cfg.wto ? "#3a3a40" : "#232327" } } }
        }
        Repeater { model: r.hist ? [0, 6, 12, 18] : []; T { required property int modelData; x: 14 + modelData * 192 / 24; y: 84; text: modelData === 0 ? "12a" : modelData === 12 ? "12p" : modelData < 12 ? modelData + "a" : (modelData - 12) + "p"; font.pixelSize: 11; color: Ui.faint } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.hist = !r.hist }
    }

    // Right: everything that reminds you
    Flickable {
        id: fl
        x: 226
        width: parent.width - x
        height: parent.height
        contentHeight: col.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width
            spacing: 8

            component Card: Rectangle {
                id: cd
                property string n
                property color k
                property string t
                property string d
                property bool on: false
                property var opts: []
                property var v
                signal flip(bool v)
                signal pick(var v)
                width: col.width
                height: on ? 92 : 56
                radius: 18
                color: "#141416"
                clip: true
                Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Rectangle { x: 12; y: 11; width: 34; height: 34; radius: 12; color: Qt.rgba(cd.k.r, cd.k.g, cd.k.b, .18); Ico { anchors.centerIn: parent; n: cd.n; s: 17; w: 1.9; c: cd.k } }
                T { x: 56; y: 11; width: parent.width - 116; text: Ui.tr(cd.t); font.pixelSize: 13; font.weight: Font.Bold }
                T { x: 56; y: 29; width: parent.width - 116; text: cd.d; font.pixelSize: 11; color: Ui.dim }
                Tog { objectName: "tog_" + cd.n; anchors.right: parent.right; anchors.rightMargin: 12; y: 15; v: cd.on; onFlip: (v) => cd.flip(v) }
                Seg { x: 12; y: 54; opacity: cd.on ? 1 : 0; visible: opacity > 0; opts: cd.opts; v: cd.v; onPick: (v) => cd.pick(v) }
            }
            Card {
                n: "drop"; k: r.blue; t: "Drink water"
                d: !cfg.twater ? Ui.tr("Off") : r.full ? Ui.tr("Rests until tomorrow") : water.pend ? Ui.tr("Time for a glass") : water.nextin < 0 ? Ui.tr("No more today") : Ui.tr("Next in ") + r.span(water.nextin)
                on: cfg.twater; onFlip: (v) => cfg.twater = v
                opts: [["30m", 1800], ["45m", 2700], ["1h", 3600], ["90m", 5400], ["2h", 7200]]; v: cfg.wsec; onPick: (v) => cfg.wsec = v
            }
            Card {
                n: "awake"; k: "#a78bff"; t: "Rest your eyes"
                d: !cfg.weyes ? Ui.tr("Look away for 20 s") : well.paused ? Ui.tr("Paused during the call") : Ui.tr("Next in ") + r.span(well.eyesin)
                on: cfg.weyes; onFlip: (v) => cfg.weyes = v
                opts: [["15m", 15], ["20m", 20], ["30m", 30], ["45m", 45]]; v: cfg.weyesm; onPick: (v) => cfg.weyesm = v
            }
            Card {
                n: "steps"; k: "#36d399"; t: "Stretch"
                d: !cfg.wstretch ? Ui.tr("Stand up and move") : well.paused ? Ui.tr("Paused during the call") : Ui.tr("Next in ") + r.span(well.stretchin)
                on: cfg.wstretch; onFlip: (v) => cfg.wstretch = v
                opts: [["30m", 30], ["45m", 45], ["50m", 50], ["1h", 60], ["90m", 90]]; v: cfg.wstretchm; onPick: (v) => cfg.wstretchm = v
            }
            Item {
                width: parent.width
                height: 28
                T { x: 4; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Your reminders"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
                Chip { objectName: "wellAdd"; anchors.right: parent.right; visible: !r.form; height: 28; pad: 24; fs: 11; t: "Add"; sel: true; c: "#f2f2f4"; onTap: { r.form = { id: "", t: "", ic: "pill", c: "#ff8fd0", mode: "at", h: 9, m: 0, days: [0, 1, 2, 3, 4], every: 60 }; bring.restart() } }
            }
            Timer { id: bring; interval: 60; onTriggered: { sc.to = Math.max(0, Math.min(fl.contentHeight - fl.height, fm.y - 8)); sc.restart() } }
            NumberAnimation { id: sc; target: fl; property: "contentY"; duration: 260; easing.type: Easing.OutCubic }
            Rectangle {
                id: fm
                visible: !!r.form
                width: parent.width
                height: 206
                radius: 18
                color: "#1a1a1d"
                readonly property var f: r.form || ({ id: "", t: "", ic: "pill", c: "#ff8fd0", mode: "at", h: 9, m: 0, days: [], every: 60 })
                function set(k, v) { r.form = Object.assign({}, r.form, { [k]: v }) }
                onVisibleChanged: if (visible) { wi.text = f.t; root.kb = true; wi.forceActiveFocus() }
                function save() { if (!wi.text.trim()) return; well.put(f.id, wi.text, f.ic, f.c, f.mode, f.h, f.m, f.days, f.every); r.form = null }
                Rectangle {
                    x: 10; y: 10; width: parent.width - 20; height: 34; radius: 12; color: "#0d0d0f"
                    TextInput {
                        id: wi
                        objectName: "wellText"
                        x: 12; width: parent.width - 24; height: parent.height
                        verticalAlignment: TextInput.AlignVCenter; color: Ui.fg; font.pixelSize: 13; clip: true; selectByMouse: true; maximumLength: 80
                        onActiveFocusChanged: if (activeFocus) root.kb = true
                        onAccepted: fm.save()
                        Keys.onEscapePressed: r.form = null
                        T { anchors.verticalCenter: parent.verticalCenter; visible: !wi.text; text: Ui.tr("Remind me to… take vitamins"); font.pixelSize: 12; color: Ui.faint }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; wi.forceActiveFocus(); e.accepted = false } }
                }
                Row {
                    x: 8; y: 50
                    Repeater {
                        model: ["pill", "cup", "call", "heart", "book", "sun", "moon", "pet"]
                        Rectangle { required property string modelData; width: 27; height: 26; radius: 9; color: fm.f.ic === modelData ? "#34343a" : "transparent"; Ico { anchors.centerIn: parent; n: parent.modelData; s: 14; w: 1.9; c: fm.f.ic === parent.modelData ? fm.f.c : Ui.dim } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fm.set("ic", parent.modelData) } }
                    }
                }
                Row {
                    x: 14; y: 82; spacing: 9
                    Repeater { model: ["#ff8fd0", "#ffb13d", "#36d399", "#4aa8ff", "#a78bff", "#ff6b81"]; Rectangle { required property string modelData; width: 18; height: 18; radius: 9; color: modelData; border.width: fm.f.c === modelData ? 2 : 0; border.color: "#ffffff"; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: fm.set("c", parent.modelData) } } }
                }
                Seg { x: 10; y: 108; opts: [["At", "at"], ["Every", "every"]]; v: fm.f.mode; onPick: (v) => fm.set("mode", v) }
                Row {
                    x: 116; y: 108
                    visible: fm.f.mode === "at"
                    Btn { n: "minus"; s: 28; i: 10; c: Ui.dim; onTap: { const a = (fm.f.h * 60 + fm.f.m + 1425) % 1440; r.form = Object.assign({}, r.form, { h: Math.floor(a / 60), m: a % 60 }) } }
                    T { width: 58; height: 28; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: r.clock(fm.f.h, fm.f.m); font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone
                        MouseArea { anchors.fill: parent; onWheel: (e) => { const a = (fm.f.h * 60 + fm.f.m + (e.angleDelta.y > 0 ? 5 : 1435)) % 1440; r.form = Object.assign({}, r.form, { h: Math.floor(a / 60), m: a % 60 }) } } }
                    Btn { n: "plus"; s: 28; i: 10; c: Ui.dim; onTap: { const a = (fm.f.h * 60 + fm.f.m + 15) % 1440; r.form = Object.assign({}, r.form, { h: Math.floor(a / 60), m: a % 60 }) } }
                }
                Row {
                    x: 116; y: 108
                    visible: fm.f.mode === "every"
                    Btn { n: "minus"; s: 28; i: 10; c: Ui.dim; onTap: fm.set("every", Math.max(5, fm.f.every - (fm.f.every > 60 ? 30 : 5))) }
                    T { width: 58; height: 28; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: r.span(fm.f.every * 60); font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone }
                    Btn { n: "plus"; s: 28; i: 10; c: Ui.dim; onTap: fm.set("every", Math.min(720, fm.f.every + (fm.f.every >= 60 ? 30 : 5))) }
                }
                Row {
                    x: 10; y: 142; spacing: 3
                    visible: fm.f.mode === "at"
                    Repeater { model: 7; Rectangle { required property int index; readonly property bool on: fm.f.days.includes(index); width: 28; height: 24; radius: 12; color: on ? fm.f.c : "#232327"; T { anchors.centerIn: parent; text: r.dayn[parent.index]; font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.on ? "#16161a" : Ui.dim; elide: Text.ElideNone } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fm.set("days", parent.on ? fm.f.days.filter(x => x !== parent.index) : fm.f.days.concat([parent.index])) } } }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 10; y: 170; spacing: 4
                    Chip { visible: fm.f.id !== ""; t: "Delete"; height: 28; pad: 20; fs: 11; bg: "transparent"; c: "#ff8a99"; onTap: { well.rm(fm.f.id); r.form = null } }
                    Chip { t: "Cancel"; height: 28; pad: 20; fs: 11; bg: "transparent"; c: Ui.dim; onTap: r.form = null }
                    Chip { objectName: "wellSave"; t: "Save"; height: 28; pad: 26; fs: 11; sel: true; c: wi.text.trim() ? "#f2f2f4" : "#7a7a82"; onTap: fm.save() }
                }
            }
            Repeater {
                model: well.items
                Rectangle {
                    id: rw
                    required property var modelData
                    readonly property color k: modelData.c
                    visible: !r.form || r.form.id !== modelData.id
                    width: col.width
                    height: 52
                    radius: 18
                    color: rh.containsMouse ? "#1c1c1f" : "#141416"
                    MouseArea { id: rh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { const m = rw.modelData; r.form = { id: m.id, t: m.t, ic: m.ic, c: m.c, mode: m.mode, h: m.h, m: m.m, days: m.days.slice(), every: m.every }; bring.restart() } }
                    Rectangle { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 11; color: Qt.rgba(rw.k.r, rw.k.g, rw.k.b, .18); Ico { anchors.centerIn: parent; n: rw.modelData.ic; s: 16; w: 1.9; c: rw.k } }
                    T { x: 54; y: 9; width: parent.width - 114; text: rw.modelData.t; font.pixelSize: 13; font.weight: Font.DemiBold; opacity: rw.modelData.on ? 1 : .5 }
                    T { x: 54; y: 27; width: parent.width - 114; font.pixelSize: 11; color: Ui.dim; text: !rw.modelData.on ? Ui.tr("Off") : rw.modelData.mode === "every" ? Ui.tr("Every ") + r.span(rw.modelData.every * 60) : r.clock(rw.modelData.h, rw.modelData.m) + "  ·  " + (rw.modelData.days.length === 0 || rw.modelData.days.length === 7 ? Ui.tr("every day") : rw.modelData.days.map(d => r.dayn[d]).join(" ")) }
                    Tog { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; v: rw.modelData.on; onFlip: (v) => well.turn(rw.modelData.id, v) }
                }
            }
            Rectangle {
                width: parent.width
                height: 134
                radius: 18
                color: "#141416"
                T { x: 14; y: 14; text: Ui.tr("Pause during calls"); font.pixelSize: 12; font.weight: Font.Medium }
                Tog { anchors.right: parent.right; anchors.rightMargin: 12; y: 9; v: cfg.wellcall; onFlip: (v) => cfg.wellcall = v }
                T { x: 14; y: 53; text: Ui.tr("Water from"); font.pixelSize: 12; font.weight: Font.Medium }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 6; y: 47
                    component Hr: T { width: 44; height: 28; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.pixelSize: 11; font.weight: Font.Bold; elide: Text.ElideNone; property string key; signal turn(int d); MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: (e) => parent.turn(e.button === Qt.RightButton ? -1 : 1); onWheel: (e) => parent.turn(e.angleDelta.y > 0 ? 1 : -1) } }
                    Hr { text: r.clock(cfg.wfrom, 0).replace(":00", ""); onTurn: (d) => cfg.wfrom = (cfg.wfrom + d + cfg.wto) % cfg.wto }
                    T { height: 28; verticalAlignment: Text.AlignVCenter; text: "–"; color: Ui.faint }
                    Hr { text: r.clock(cfg.wto % 24, 0).replace(":00", ""); onTurn: (d) => { const n = cfg.wto + d; cfg.wto = n > 24 ? cfg.wfrom + 1 : n <= cfg.wfrom ? 24 : n } }
                }
                T { x: 14; y: 78; text: Ui.tr("Ring again if you miss it"); font.pixelSize: 11; color: Ui.dim }
                Seg { x: 10; y: 98; opts: [["No", 0], ["1m", 60], ["2m", 120], ["5m", 300], ["10m", 600]]; v: cfg.wnag; onPick: (v) => cfg.wnag = v }
            }
            Row {
                spacing: 6
                Chip { objectName: "wellTest"; t: "Preview"; height: 30; pad: 26; fs: 11; onTap: { root.shut(); cfg.weyes || cfg.wstretch ? well.test(cfg.weyes ? "eyes" : "stretch") : water.test() } }
                Chip { visible: water.pend; t: "Snooze 10 min"; height: 30; pad: 22; fs: 11; c: r.blue; bg: "#0f2536"; onTap: water.snooze(600) }
            }
            T { width: parent.width; text: Ui.tr("Five minutes away from the PC counts as a break. The breaks then start over."); font.pixelSize: 11; color: Ui.faint; wrapMode: Text.WordWrap; maximumLineCount: 3; bottomPadding: 6 }
        }
    }
}
