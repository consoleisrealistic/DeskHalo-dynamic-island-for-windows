import QtQuick
import "."

// Newer widgets: world clocks, focus timer, water, photo, quick launch, coming up, score, GitHub, visualizer, daily line.
Item {
    id: q
    property string what
    property int sty: 0
    readonly property color tint: root.tint
    readonly property var now: root.now
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    readonly property var all: ({ world: [worldA, worldB], focus: [focusA, focusB], water: [waterA, waterB], photo: [photoA, photoB, photoC], dock: [dockA, dockB], next: [nextA, nextB], score: [scoreA, scoreB], git: [gitA, gitB], vis: [visA, visB, visC], quote: [quoteA, quoteB] })
    Loader { id: ld; sourceComponent: (q.all[q.what] || [])[q.sty] || (q.all[q.what] || [null])[0] }

    // World clocks. Click a city for the next one, right-click for the one before.
    readonly property var cities: String(root.d.txt || "New York|London|Tokyo").split("|")
    readonly property var zones: what === "world" ? desk.zones() : []
    function turn(i, by) {
        const c = cities.slice(), at = zones.indexOf(c[i])
        c[i] = zones[(at + by + zones.length) % zones.length]
        desk.set(root.d.id, "txt", c.join("|"))
    }
    function there(city) { now.getMinutes(); return new Date(now.getTime() + (desk.offset(city) + now.getTimezoneOffset() * 60) * 1000) }
    Component {
        id: worldA
        DkGlass {
            width: 32 + q.cities.length * 122; height: 168
            Row { x: 16; y: 16; Repeater { model: q.cities; Item {
                id: wa
                required property int index
                required property string modelData
                readonly property var t: q.there(modelData)
                readonly property bool light: t.getHours() >= 6 && t.getHours() < 18
                width: 122; height: 136
                Rectangle { x: 16; width: 90; height: 90; radius: 45; color: wa.light ? "#f2f2f4" : "#26262a"
                    Repeater { model: 12; Rectangle { required property int index; x: 44; y: 5; width: 2; height: index % 3 ? 4 : 8; radius: 1; color: wa.light ? "#8a8a92" : "#6a6a72"; transform: Rotation { origin.x: 1; origin.y: 40; angle: index * 30 } } }
                    Rectangle { x: 43; y: 21; width: 4; height: 26; radius: 2; color: wa.light ? "#0b0b0c" : "#ffffff"; transform: Rotation { origin.x: 2; origin.y: 24; angle: (wa.t.getHours() % 12 + wa.t.getMinutes() / 60) * 30 } }
                    Rectangle { x: 43.5; y: 11; width: 3; height: 36; radius: 1.5; color: wa.light ? "#0b0b0c" : "#ffffff"; transform: Rotation { origin.x: 1.5; origin.y: 34; angle: wa.t.getMinutes() * 6 } }
                    Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: q.tint } }
                T { width: 122; y: 98; horizontalAlignment: Text.AlignHCenter; text: wa.modelData; font.pixelSize: 13; font.weight: Font.DemiBold }
                T { width: 122; y: 116; horizontalAlignment: Text.AlignHCenter; text: root.time(wa.t); font.pixelSize: 12; color: Ui.dim }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: (e) => q.turn(wa.index, e.button === Qt.RightButton ? -1 : 1) }
            } } }
        }
    }
    Component {
        id: worldB
        Item {
            width: 330; height: wc.height + 10
            layer.enabled: true; layer.effect: DkShade {}
            Column { id: wc; width: 320; spacing: 12; Repeater { model: q.cities; Item {
                id: wb
                required property int index
                required property string modelData
                readonly property var t: q.there(modelData)
                width: 320; height: 40
                T { width: 176; text: wb.modelData; font.pixelSize: 21; font.weight: Font.Bold }
                T { y: 25; width: 176; text: Ui.fd(wb.t, "ddd d MMM"); font.pixelSize: 13; color: q.tint }
                T { anchors.right: parent.right; y: -4; text: root.time(wb.t); font.pixelSize: 32; font.weight: Font.Light; elide: Text.ElideNone }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: (e) => q.turn(wb.index, e.button === Qt.RightButton ? -1 : 1) }
            } } }
        }
    }

    readonly property var fc: live.focus
    readonly property int fl: fc.on ? Math.max(0, fc.left) : cfg.pfocus * 60
    readonly property string ft: Math.floor(fl / 60) + ":" + String(Math.floor(fl % 60)).padStart(2, "0")
    readonly property real fp: fc.on && fc.total > 0 ? 1 - fc.left / fc.total : 0
    readonly property string fn: Ui.tr(!fc.on ? "Focus" : fc.paused ? "Paused" : fc.ph === "focus" ? "Focus" : "Break")
    function press() { live.pomotog() }
    Component {
        id: focusA
        DkGlass {
            width: 210; height: 210
            Ring { anchors.centerIn: parent; width: 176; height: 176; w: 10; v: q.fc.on ? 1 - q.fp : 1; c: q.fc.ph === "focus" ? q.tint : Ui.green; bg: Qt.rgba(1, 1, 1, .08) }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 60; text: q.ft; font.pixelSize: 40; font.weight: Font.DemiBold; elide: Text.ElideNone }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 48; text: q.fn; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
            Row { anchors.horizontalCenter: parent.horizontalCenter; y: 116; spacing: 4; Btn { n: q.fc.on && !q.fc.paused ? "pause" : "play"; s: 40; i: 19; onTap: q.press() } Btn { visible: q.fc.on; n: "x"; s: 40; i: 14; c: Ui.dim; onTap: live.focusoff() } }
        }
    }
    Component {
        id: focusB
        Item {
            width: 350; height: 130
            layer.enabled: true; layer.effect: DkShade {}
            T { text: q.fn; font.pixelSize: 17; font.weight: Font.DemiBold; color: q.tint; elide: Text.ElideNone }
            T { id: fbt; y: 96 - baselineOffset; text: q.ft; font.pixelSize: 80; font.weight: Font.Black; font.letterSpacing: -3; elide: Text.ElideNone }
            Btn { x: 296; y: 42; n: q.fc.on && !q.fc.paused ? "pause" : "play"; s: 46; i: 22; onTap: q.press() }
            Rectangle { y: 114; width: 342; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, .28); Rectangle { height: 6; radius: 3; width: Math.max(6, parent.width * q.fp); color: q.tint; Behavior on width { NumberAnimation { duration: 900 } } } }
        }
    }

    readonly property real wp: Math.min(1, water.ml / Math.max(1, cfg.wgoal))
    Component {
        id: waterA
        DkGlass {
            width: 260; height: 120
            Item { x: 18; y: 16; width: 58; height: 88
                Rectangle { anchors.fill: parent; radius: 14; color: Qt.rgba(1, 1, 1, .08) }
                Rectangle { anchors.bottom: parent.bottom; width: 58; radius: 14; height: Math.max(q.wp > 0 ? 24 : 0, 88 * q.wp); color: "#38bdf8"; Behavior on height { NumberAnimation { duration: 800; easing.type: Easing.OutCubic } } }
                Ico { anchors.centerIn: parent; n: "drop"; s: 24; w: 1.6; c: "#ffffff" } }
            T { x: 92; y: 18; text: water.ml + " ml"; font.pixelSize: 25; font.weight: Font.Bold; elide: Text.ElideNone }
            T { x: 92; y: 49; text: Ui.tr("of ") + cfg.wgoal + " ml"; font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone }
            Chip { x: 92; y: 74; height: 30; t: "+" + cfg.wcup + " ml"; bg: "#26262a"; onTap: water.add(cfg.wcup) }
        }
    }
    Component {
        id: waterB
        DkGlass {
            id: wg
            readonly property int n: Math.max(1, Math.min(16, Math.round(cfg.wgoal / Math.max(50, cfg.wcup))))
            readonly property int full: Math.floor(water.ml / Math.max(50, cfg.wcup))
            width: Math.min(8, n) * 34 + 40; height: 62 + Math.ceil(n / 8) * 44
            T { x: 20; y: 14; text: water.ml + " / " + cfg.wgoal + " ml"; font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
            Grid { x: 20; y: 46; columns: 8; Repeater { model: wg.n; Item { id: gl; required property int index; width: 34; height: 44; Rectangle { x: 3; width: 26; height: 36; topLeftRadius: 4; topRightRadius: 4; bottomLeftRadius: 9; bottomRightRadius: 9; color: Qt.rgba(1, 1, 1, gm.containsMouse ? .2 : .1); Rectangle { anchors.bottom: parent.bottom; width: 26; height: gl.index < wg.full ? 30 : 0; bottomLeftRadius: 9; bottomRightRadius: 9; topLeftRadius: 3; topRightRadius: 3; color: "#38bdf8"; Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } } } } MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gl.index < wg.full ? water.undo() : water.add(cfg.wcup) } } } }
        }
    }

    // Photos. Click to choose; several pictures change every half minute.
    readonly property var pics: { try { const a = JSON.parse(root.d.txt || "[]"); return Array.isArray(a) ? a : [] } catch (_) { return [] } }
    property int pat: 0
    Timer { interval: 30000; repeat: true; running: q.what === "photo" && q.pics.length > 1; onTriggered: q.pat = (q.pat + 1) % q.pics.length }
    component Shot: Item {
        id: sh
        readonly property string want: q.pics.length ? q.pics[q.pat % q.pics.length] : ""
        Rectangle { anchors.fill: parent; color: "#1e1e21" }
        Image { id: i1; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 900; source: sh.want; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { enabled: cfg.anim; NumberAnimation { duration: 600 } } }
        Column { anchors.centerIn: parent; spacing: 8; visible: sh.want === "" || i1.status === Image.Error; Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "image"; s: 34; w: 1.3; c: Ui.dim } T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Click to choose photos"); font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: desk.photo(root.d.id) }
    }
    Component { id: photoA; DkClip { width: 300; height: 220; radius: 28; Shot { anchors.fill: parent } } }
    Component { id: photoB; DkClip { width: 230; height: 230; radius: 115; Shot { anchors.fill: parent } } }
    Component {
        id: photoC
        Item { width: 260; height: 306
            Rectangle { x: 14; y: 12; width: 226; height: 276; rotation: 3; radius: 4; color: "#f7f5f0"; antialiasing: true; layer.enabled: true; layer.smooth: true; layer.effect: DkShade {}
                Shot { x: 14; y: 14; width: 198; height: 206; clip: true }
                T { width: 226; y: 234; horizontalAlignment: Text.AlignHCenter; text: Ui.fd(q.now, "d MMMM yyyy"); font.pixelSize: 14; color: "#55534c" } } }
    }

    readonly property var pins: (apps.pins.length ? apps.pins : apps.recent).slice(0, 8)
    component Icon: Item {
        id: ic
        property var m
        property int d: 44
        width: d; height: d
        scale: im.pressed ? .9 : im.containsMouse ? 1.08 : 1
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; radius: 12; color: "#26262a"; visible: !ic.m.i; T { anchors.centerIn: parent; text: (ic.m.n || "?").slice(0, 1).toUpperCase(); font.pixelSize: 19; font.weight: Font.Bold } }
        Image { anchors.fill: parent; source: ic.m.i || ""; asynchronous: true; mipmap: true }
        MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: apps.run(ic.m.p) }
    }
    Component {
        id: dockA
        DkGlass {
            width: Math.max(260, q.pins.length * 58 + 26); height: 76
            T { visible: !q.pins.length; anchors.centerIn: parent; text: Ui.tr("Pin apps on the Apps page"); color: Ui.dim; elide: Text.ElideNone }
            Row { anchors.centerIn: parent; spacing: 14; Repeater { model: q.pins; Icon { required property var modelData; m: modelData } } }
        }
    }
    Component {
        id: dockB
        DkGlass {
            width: 260; height: Math.max(90, Math.ceil(q.pins.length / 4) * 74 + 22)
            T { visible: !q.pins.length; anchors.centerIn: parent; text: Ui.tr("Pin apps on the Apps page"); color: Ui.dim; elide: Text.ElideNone }
            Grid { x: 16; y: 16; columns: 4; Repeater { model: q.pins; Item { id: di; required property var modelData; width: 57; height: 74; Icon { x: 8; d: 40; m: di.modelData } T { y: 46; width: 57; horizontalAlignment: Text.AlignHCenter; text: di.modelData.n; font.pixelSize: 11; color: Ui.dim } } } }
        }
    }

    readonly property var soon: {
        const n = now.getTime() / 1000, o = []
        meet.items.forEach(x => { if (x.e > n) o.push({ t: x.t, at: x.s, i: "meet" }) })
        rem.items.forEach(x => { if (!x.done && x.at > n) o.push({ t: x.t, at: x.at, i: "bell" }) })
        live.cds.forEach(x => { if (x.t > n) o.push({ t: x.n, at: x.t, i: "cal" }) })
        return o.sort((a, b) => a.at - b.at).slice(0, 4)
    }
    function when(at) { const s = at - now.getTime() / 1000; return s <= 0 ? Ui.tr("Now") : s < 86400 ? root.span(s).trim() : Math.round(s / 86400) + (Math.round(s / 86400) === 1 ? Ui.tr(" day") : Ui.tr(" days")) }
    Component {
        id: nextA
        DkGlass {
            width: 320; height: 58 + Math.max(1, q.soon.length) * 42
            T { x: 20; y: 16; text: Ui.tr("Coming up"); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
            T { visible: !q.soon.length; x: 20; y: 50; text: Ui.tr("Nothing coming up"); color: Ui.dim; elide: Text.ElideNone }
            Column { x: 20; y: 46; Repeater { model: q.soon; Item { id: so; required property int index; required property var modelData; width: 280; height: 42; Rectangle { y: 5; width: 32; height: 32; radius: 10; color: so.index ? Qt.rgba(1, 1, 1, .08) : q.tint; Ico { anchors.centerIn: parent; n: so.modelData.i; s: 16; c: so.index ? Ui.fg : "#0b0b0c" } } T { x: 44; width: 144; anchors.verticalCenter: parent.verticalCenter; text: so.modelData.t; font.pixelSize: 14; font.weight: Font.DemiBold } T { anchors.right: parent.right; width: 88; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: q.when(so.modelData.at); font.pixelSize: 12; color: so.index ? Ui.dim : q.tint } } } }
        }
    }
    Component {
        id: nextB
        Item {
            width: 380; height: 116
            layer.enabled: true; layer.effect: DkShade {}
            T { text: q.soon.length ? Ui.tr("Next in ") + q.when(q.soon[0].at) : Ui.tr("Coming up"); font.pixelSize: 18; font.weight: Font.DemiBold; color: q.tint; width: 370 }
            T { y: 26; width: 370; text: q.soon.length ? q.soon[0].t : Ui.tr("Nothing coming up"); font.pixelSize: 38; font.weight: Font.Bold }
            T { y: 80; width: 370; visible: q.soon.length > 1; text: q.soon.length > 1 ? Ui.tr("Then ") + q.soon[1].t + "  ·  " + q.when(q.soon[1].at) : ""; font.pixelSize: 16; color: Qt.rgba(1, 1, 1, .8) }
        }
    }

    readonly property var sm: live.pinned && live.pinned.id ? live.pinned : live.scores.find(x => x.st === "in") || live.scores[0] || null
    component Crest: Badge { property string k; u: q.sm ? q.sm["l" + k] || "" : ""; bg: q.sm ? q.sm["g" + k] || "" : ""; t: q.sm ? q.sm[k] || "" : ""; d: 44 }
    readonly property string sw: !sm ? "" : sm.st === "pre" ? new Date(sm.t).toLocaleString(Ui.loc, cfg.h24 ? "ddd d MMM, HH:mm" : "ddd d MMM, h:mm ap") : sm.d || sm.lg
    Component {
        id: scoreA
        DkGlass {
            width: 330; height: 148
            T { visible: !q.sm; anchors.centerIn: parent; text: Ui.tr("No matches right now"); color: Ui.dim; elide: Text.ElideNone }
            Item {
                anchors.fill: parent; visible: !!q.sm
                Row { anchors.horizontalCenter: parent.horizontalCenter; y: 12; spacing: 6; Rectangle { visible: !!q.sm && q.sm.st === "in"; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: Ui.red; SequentialAnimation on opacity { running: root.lively; loops: Animation.Infinite; NumberAnimation { to: .3; duration: 800 } NumberAnimation { to: 1; duration: 800 } } } T { text: q.sm ? q.sm.lg : ""; font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim; elide: Text.ElideNone } }
                Repeater { model: ["a", "b"]; Item { id: sa; required property int index; required property string modelData; x: index ? 174 : 16; y: 36; width: 140; height: 76; Crest { x: sa.index ? 96 : 0; k: sa.modelData } T { x: sa.index ? 96 : 0; y: 50; width: 44; horizontalAlignment: Text.AlignHCenter; text: q.sm ? q.sm[sa.modelData] : ""; font.pixelSize: 13; font.weight: Font.Bold } T { x: sa.index ? 0 : 50; y: 8; width: 90; horizontalAlignment: sa.index ? Text.AlignRight : Text.AlignLeft; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12; text: q.sm ? q.sm["s" + sa.modelData] || "–" : ""; font.pixelSize: 27; font.weight: Font.Bold } } }
                T { x: 16; y: 118; width: 298; horizontalAlignment: Text.AlignHCenter; text: q.sw; font.pixelSize: 13; color: q.tint }
            }
        }
    }
    Component {
        id: scoreB
        Item {
            width: 350; height: 118
            layer.enabled: true; layer.effect: DkShade {}
            T { visible: !q.sm; text: Ui.tr("No matches right now"); font.pixelSize: 20; elide: Text.ElideNone }
            Column { visible: !!q.sm; width: 340; spacing: 2; Repeater { model: ["a", "b"]; Item { id: sb; required property string modelData; width: 340; height: 40; Crest { y: 5; d: 30; k: sb.modelData } T { x: 42; width: 176; anchors.verticalCenter: parent.verticalCenter; text: q.sm ? q.sm[sb.modelData + "n"] || q.sm[sb.modelData] : ""; font.pixelSize: 20; font.weight: Font.Bold } T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: q.sm ? q.sm["s" + sb.modelData] || "–" : ""; font.pixelSize: 25; font.weight: Font.Black; elide: Text.ElideNone } } } T { width: 340; text: q.sw; font.pixelSize: 15; color: q.tint } }
        }
    }

    readonly property var gh: github.overview
    readonly property var days: gh.days || []
    readonly property var greens: ["#1f1f23", "#0e4a25", "#17803b", "#2bb356", "#4ce77d"]
    Component {
        id: gitA
        DkGlass {
            width: 26 * 13 + 38; height: 156
            T { x: 20; y: 14; text: q.gh.account ? "@" + q.gh.account : "GitHub"; font.pixelSize: 15; font.weight: Font.Bold; width: 200 }
            T { anchors.right: parent.right; anchors.rightMargin: 20; y: 16; text: q.gh.account ? (q.gh.streak || 0) + Ui.tr(" day streak") : ""; font.pixelSize: 13; font.weight: Font.DemiBold; color: "#4ce77d"; elide: Text.ElideNone }
            T { visible: !q.days.length; anchors.centerIn: parent; text: Ui.tr("Connect GitHub in Settings › Connect"); color: Ui.dim; elide: Text.ElideNone }
            Grid { x: 20; y: 46; rows: 7; flow: Grid.TopToBottom; spacing: 3; Repeater { model: q.days; Rectangle { required property var modelData; width: 10; height: 10; radius: 3; color: q.greens[modelData.level]; opacity: modelData.future ? 0 : 1 } } }
        }
    }
    Component {
        id: gitB
        Item {
            width: 330; height: 124
            layer.enabled: true; layer.effect: DkShade {}
            T { id: gbn; y: 86 - baselineOffset; text: q.gh.streak || 0; font.pixelSize: 104; font.weight: Font.Black; font.letterSpacing: -5; color: "#4ce77d"; elide: Text.ElideNone }
            T { x: gbn.width + 14; y: 22; text: Ui.tr("day streak"); font.pixelSize: 24; font.weight: Font.Bold; elide: Text.ElideNone }
            T { x: gbn.width + 14; y: 54; text: "+" + (q.gh.today || 0) + Ui.tr(" today"); font.pixelSize: 16; elide: Text.ElideNone }
            Row { y: 106; spacing: 4; Repeater { model: q.days.filter(d => !d.future).slice(-22); Rectangle { required property var modelData; width: 11; height: 11; radius: 3; color: q.greens[modelData.level] } } }
        }
    }

    property real t: 0
    Timer { interval: 50; repeat: true; running: q.what === "vis" && media.play && root.lively; onTriggered: q.t += .05 }
    function amp(i, n) { return media.play ? .12 + .88 * Math.abs(Math.sin(q.t * (2 + i % 5 * .6) + i * .9) * Math.cos(q.t * 1.2 + i * .31)) * (.45 + .55 * Math.sin(Math.PI * (i + .5) / n)) : .04 }
    readonly property color vc: media.has ? Qt.lighter(media.accent, 1.15) : q.tint
    Component { id: visA; Row { spacing: 6; height: 130; Repeater { model: 48; Item { id: va; required property int index; width: 8; height: 130; Rectangle { anchors.bottom: parent.bottom; width: 8; radius: 4; height: Math.max(8, 130 * q.amp(va.index, 48)); color: q.vc; Behavior on height { NumberAnimation { duration: 90 } } } } } } }
    Component { id: visB; Item { width: 260; height: 260
        Rectangle { anchors.centerIn: parent; width: 126; height: 126; radius: 63; color: Qt.rgba(.04, .04, .05, .6) }
        DkClip { anchors.centerIn: parent; width: 112; height: 112; radius: 56; Image { asynchronous: true; anchors.fill: parent; source: media.has ? media.art : ""; fillMode: Image.PreserveAspectCrop } }
        Repeater { model: 60; Item { id: vb; required property int index; x: 130; y: 130; rotation: index * 6; Rectangle { x: -2; width: 4; radius: 2; height: 5 + 50 * q.amp(vb.index % 30 < 15 ? vb.index % 15 : 14 - vb.index % 15, 15); y: -70 - height; color: q.vc; Behavior on height { NumberAnimation { duration: 90 } } } } } } }
    Component { id: visC; Grid { columns: 24; spacing: 5; Repeater { model: 24 * 9; Rectangle { required property int index; readonly property bool lit: 9 - Math.floor(index / 24) <= Math.round(9 * q.amp(index % 24, 24)); width: 11; height: 11; radius: 5.5; color: lit ? q.vc : Qt.rgba(1, 1, 1, .1); Behavior on color { ColorAnimation { duration: 120 } } } } } }

    // Old sayings, a new one each day. Click for another.
    property int skip: 0
    readonly property var says: ["Well begun is half done.", "Slow and steady wins the race.", "Fortune favours the bold.", "Little strokes fell great oaks.", "A smooth sea never made a skilled sailor.", "Practice makes progress.", "Many hands make light work.", "Actions speak louder than words.", "Measure twice, cut once.", "Where there is a will, there is a way.", "The early bird catches the worm.", "Rome was not built in a day.", "Still waters run deep.", "Fall seven times, stand up eight.", "The best time to plant a tree was twenty years ago. The second best is now.", "Drop by drop, the pot fills.", "A journey of a thousand miles begins with a single step.", "No rain, no flowers.", "One thing at a time.", "Rest is part of the work.", "Done is better than perfect.", "Better late than never.", "Every cloud has a silver lining.", "You reap what you sow.", "Strike while the iron is hot.", "Patience is bitter, but its fruit is sweet.", "Turn your face to the sun and the shadows fall behind you.", "Empty vessels make the most noise.", "What is learned young is carved in stone.", "The night is darkest just before dawn."]
    readonly property string say: Ui.tr(says[(Math.floor((now.getTime() / 1000 - now.getTimezoneOffset() * 60) / 86400) + skip) % says.length])
    Component { id: quoteA; Item { width: 440; height: qa.height + 14; layer.enabled: true; layer.effect: DkShade {}
        T { id: qa; width: 430; text: q.say; font.family: Qt.platform.os === "windows" ? "Georgia" : "DejaVu Serif"; font.pixelSize: 32; wrapMode: Text.Wrap; maximumLineCount: 4 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: q.skip++ } } }
    Component { id: quoteB; Rectangle { width: 280; height: qb.height + 60; radius: 26; color: q.tint
        T { id: qb; x: 24; y: 28; width: 232; text: q.say; font.pixelSize: 23; font.weight: Font.Bold; color: "#0b0b0c"; wrapMode: Text.Wrap; maximumLineCount: 6; lineHeight: 1.02 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: q.skip++ } } }
}
