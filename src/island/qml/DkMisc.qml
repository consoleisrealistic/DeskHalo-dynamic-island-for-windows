import QtQuick
import QtQuick.Shapes
import "."

// More looks for the smaller widgets. what is the widget, sty the look, both set by Desk.qml.
Item {
    id: q
    property string what
    property int sty: 0
    readonly property color tint: root.tint
    readonly property var now: root.now
    readonly property real dayp: (now.getHours() * 3600 + now.getMinutes() * 60 + now.getSeconds()) / 86400
    readonly property bool ac: mon.bat < 0
    readonly property int pc: ac ? 100 : mon.bat
    readonly property color bc: !ac && mon.bat <= 20 && !mon.plug ? Ui.red : mon.plug || ac ? Ui.green : tint
    readonly property string bt: ac ? Ui.tr("Plugged in") : mon.left || (mon.plug ? Ui.tr("Charging") : Ui.tr("On battery"))
    readonly property var nx: { const n = now.getTime() / 1000; return live.cds.filter(c => c.t > n).sort((a, b) => a.t - b.t)[0] || null }
    readonly property int dleft: nx ? Math.round((new Date(nx.t * 1000).setHours(0, 0, 0, 0) - new Date(now.getTime()).setHours(0, 0, 0, 0)) / 864e5) : 0
    readonly property var open: todo.rows.filter(x => !x.done)
    property var use: ({})
    function dur(x) { const m = Math.round(x / 60); return m >= 60 ? Math.floor(m / 60) + "h " + (m % 60) + "m" : m + "m" }
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    Component.onCompleted: if (what === "stime") use = usage.stats("")
    Connections { target: usage; enabled: q.what === "stime"; function onChg() { q.use = usage.stats("") } }
    readonly property var all: ({ stime: [useRing, useBig], greet: [hiSerif, hiLine], bat: [batDots, batWave, batBig], disk: [diskRing, diskText], net: [netBig, netTwo], todo: [todoText, todoNext], tick: [tickBig, tickText],
                                  cd: [cdCard, cdDots, cdBig], prog: [progRing, progYear, progLine], moon: [moonWeek] })
    Loader { id: ld; sourceComponent: (q.all[q.what] || [])[q.sty] || (q.all[q.what] || [null])[0] }

    Component {
        id: useRing
        DkGlass {
            width: 330; height: 158
            Item {
                x: 20; y: 20; width: 118; height: 118
                Repeater {
                    model: (q.use.apps || []).slice(0, 3)
                    Ring { required property int index; required property var modelData; anchors.centerIn: parent; width: 118 - index * 26; height: width; w: 9; v: modelData.t / Math.max(1, q.use.tot || 1); c: modelData.col; bg: Qt.rgba(1, 1, 1, .08) }
                }
            }
            T { x: 158; y: 20; text: q.dur(q.use.tot || 0); font.pixelSize: 26; font.weight: Font.Bold; elide: Text.ElideNone }
            Column { x: 158; y: 62; spacing: 8; Repeater { model: (q.use.apps || []).slice(0, 3); Row { id: ur; required property var modelData; spacing: 8; Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: ur.modelData.col } T { width: 88; text: ur.modelData.name; font.pixelSize: 12 } T { text: q.dur(ur.modelData.t); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone } } } }
        }
    }
    Component {
        id: useBig
        Item {
            width: 340; height: 130
            layer.enabled: true; layer.effect: DkShade {}
            T { y: 0; text: Ui.tr("Screen time today"); font.pixelSize: 16; font.weight: Font.DemiBold; color: q.tint; width: 330 }
            T { y: 82 - baselineOffset; text: q.dur(q.use.tot || 0); font.pixelSize: 68; font.weight: Font.Black; font.letterSpacing: -2; elide: Text.ElideNone }
            T { y: 98; width: 330; text: (q.use.apps || []).slice(0, 2).map(a => a.name + " " + q.dur(a.t)).join("  ·  "); font.pixelSize: 15; color: Qt.rgba(1, 1, 1, .8) }
        }
    }
    readonly property string hi: { const h = now.getHours(); return Ui.tr(h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : h < 21 ? "Good evening" : "Good night") }
    Component {
        id: hiSerif
        Item {
            width: Math.max(hs.width, hd.width) + 12; height: 118
            layer.enabled: true; layer.effect: DkShade {}
            T { id: hs; text: q.hi + (desk.who ? ", " + desk.who : ""); font.family: Qt.platform.os === "windows" ? "Georgia" : "DejaVu Serif"; font.pixelSize: 54; elide: Text.ElideNone }
            T { id: hd; x: 3; y: 76; text: Ui.fd(q.now, "dddd, d MMMM"); font.family: hs.font.family; font.pixelSize: 21; color: q.tint; elide: Text.ElideNone }
        }
    }
    Component {
        id: hiLine
        DkGlass {
            width: 360; height: 92; radius: 46
            Rectangle { x: 14; y: 14; width: 64; height: 64; radius: 32; color: q.tint; Ico { anchors.centerIn: parent; n: q.now.getHours() >= 6 && q.now.getHours() < 18 ? "sun" : "moon"; s: 30; w: 1.7; c: "#0b0b0c" } }
            T { x: 94; y: 22; width: 246; text: q.hi + (desk.who ? ", " + desk.who : ""); font.pixelSize: 19; font.weight: Font.Bold }
            T { x: 94; y: 49; width: 246; text: q.open.length ? q.open.length + (q.open.length === 1 ? Ui.tr(" open task") : Ui.tr(" open tasks")) : Ui.fd(q.now, "dddd, d MMMM"); font.pixelSize: 14; color: Ui.dim }
        }
    }
    Component {
        id: batDots
        DkGlass {
            width: bg.width + 44; height: bg.height + 74
            T { x: 22; y: 14; text: q.ac ? "AC" : q.pc + "%"; font.pixelSize: 24; font.weight: Font.Bold; elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 22; y: 21; width: 74; horizontalAlignment: Text.AlignRight; text: q.bt; font.pixelSize: 11; color: Ui.dim }
            DkGrid { id: bg; x: 22; y: 54; total: 100; columns: 10; dot: 11; gap: 5; lit: q.pc; on: q.bc }
        }
    }
    Component {
        id: batWave
        DkClip {
            id: bw
            width: 160; height: 160; radius: 80
            property real ph: 0
            property real lv: q.pc / 100
            Behavior on lv { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
            NumberAnimation on ph { running: root.lively; from: 0; to: Math.PI * 2; duration: 5200; loops: Animation.Infinite }
            Rectangle { anchors.fill: parent; color: "#101114" }
            Repeater {
                model: 2
                Shape {
                    id: wv
                    required property int index
                    width: 160; height: 160
                    preferredRendererType: Shape.CurveRenderer
                    opacity: index ? 1 : .45
                    readonly property real lvl: 160 * (1 - bw.lv)
                    readonly property real a: Math.sin(bw.ph + index * 1.9) * 9
                    ShapePath { fillColor: q.bc; strokeWidth: -1; startX: 0; startY: wv.lvl; PathCubic { x: 160; y: wv.lvl; control1X: 54; control1Y: wv.lvl - 12 - wv.a; control2X: 106; control2Y: wv.lvl + 12 + wv.a } PathLine { x: 160; y: 160 } PathLine { x: 0; y: 160 } PathLine { x: 0; y: wv.lvl } }
                }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 52; text: q.ac ? "AC" : q.pc + "%"; font.pixelSize: 38; font.weight: Font.Bold; elide: Text.ElideNone; style: Text.Raised; styleColor: "#40000000" }
            Ico { anchors.horizontalCenter: parent.horizontalCenter; y: 104; visible: mon.plug || q.ac; n: "bolt"; s: 18; w: 2; c: "#ffffff" }
        }
    }
    Component {
        id: batBig
        Item {
            width: 330; height: 116
            layer.enabled: true; layer.effect: DkShade {}
            Rectangle { width: 330; height: 72; radius: 24; color: Qt.rgba(0, 0, 0, .55); border.width: 1; border.color: Qt.rgba(1, 1, 1, .16)
                Rectangle { x: 6; y: 6; height: 60; radius: 18; width: Math.max(40, 318 * q.pc / 100); color: q.bc; Behavior on width { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } } }
                T { x: 24; anchors.verticalCenter: parent.verticalCenter; text: q.ac ? "AC" : q.pc; font.pixelSize: 36; font.weight: Font.Black; color: "#0b0b0c"; elide: Text.ElideNone } }
            T { x: 8; y: 82; width: 314; text: q.bt; font.pixelSize: 16; font.weight: Font.DemiBold }
        }
    }
    Component {
        id: diskRing
        DkGlass {
            width: 40 + Math.max(1, Math.min(4, mon.drives.length)) * 104; height: 150
            T { visible: !mon.drives.length; anchors.centerIn: parent; text: Ui.tr("Reading your drives…"); color: Ui.dim; elide: Text.ElideNone; font.pixelSize: 11 }
            Row { x: 20; y: 20; Repeater { model: mon.drives.slice(0, 4); Item { id: dd; required property var modelData; width: 104; height: 112; Ring { x: 10; width: 84; height: 84; w: 8; v: dd.modelData.p / 100; c: dd.modelData.p > 90 ? Ui.red : q.tint; bg: Qt.rgba(1, 1, 1, .1) } T { anchors.horizontalCenter: parent.horizontalCenter; y: 28; text: dd.modelData.n.slice(0, 2); font.pixelSize: 19; font.weight: Font.Bold; elide: Text.ElideNone } T { anchors.horizontalCenter: parent.horizontalCenter; y: 94; text: dd.modelData.f.toFixed(0) + Ui.tr(" GB free"); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone } } } }
        }
    }
    Component {
        id: diskText
        Item {
            width: 320; height: dt.height + 10
            layer.enabled: true; layer.effect: DkShade {}
            Column { id: dt; width: 310; spacing: 10; Repeater { model: mon.drives.slice(0, 4); Item { id: d2; required property var modelData; width: 310; height: 44; T { text: d2.modelData.n; font.pixelSize: 22; font.weight: Font.Bold; elide: Text.ElideNone } T { anchors.right: parent.right; y: 5; text: d2.modelData.f.toFixed(0) + Ui.tr(" GB free"); font.pixelSize: 15; elide: Text.ElideNone } Row { y: 33; spacing: 3; Repeater { model: 39; Rectangle { required property int index; width: 5; height: 8; radius: 1; color: index < d2.modelData.p / 100 * 39 ? q.tint : Qt.rgba(1, 1, 1, .28) } } } } } }
        }
    }
    Component {
        id: netBig
        Item {
            width: 340; height: 124
            layer.enabled: true; layer.effect: DkShade {}
            T { text: mon.online ? (mon.ssid || Ui.tr("Online")) : Ui.tr("Offline"); font.pixelSize: 16; font.weight: Font.DemiBold; color: mon.online ? q.tint : Ui.red; width: 330 }
            T { y: 76 - baselineOffset; text: Ui.rate(mon.down); font.pixelSize: 56; font.weight: Font.Black; font.letterSpacing: -2; elide: Text.ElideNone }
            T { y: 92; text: "↑ " + Ui.rate(mon.up) + (mon.ping > 0 ? "   ·   " + Math.round(mon.ping) + Ui.tr(" ms") : ""); font.pixelSize: 16; color: Qt.rgba(1, 1, 1, .85); elide: Text.ElideNone }
        }
    }
    Component {
        id: netTwo
        DkGlass {
            id: n2
            width: 340; height: 150
            property var a: []
            property var b: []
            Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: { n2.a = n2.a.concat([mon.down]).slice(-42); n2.b = n2.b.concat([mon.up]).slice(-42) } }
            readonly property real peak: Math.max(20000, Math.max.apply(null, a.concat(b).concat([1])))
            T { x: 20; y: 14; text: "↓ " + Ui.rate(mon.down); font.pixelSize: 15; font.weight: Font.Bold; color: q.tint; elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 20; y: 14; text: "↑ " + Ui.rate(mon.up); font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
            Row { x: 20; y: 44; spacing: 3; Repeater { model: 42; Item { id: nb; required property int index; readonly property real d: n2.a[index - 42 + n2.a.length] || 0; readonly property real u: n2.b[index - 42 + n2.b.length] || 0; width: 4; height: 88
                Rectangle { width: 4; radius: 2; anchors.bottom: parent.verticalCenter; anchors.bottomMargin: 1; height: Math.max(2, 42 * nb.d / n2.peak); color: q.tint } Rectangle { width: 4; radius: 2; anchors.top: parent.verticalCenter; anchors.topMargin: 1; height: Math.max(2, 42 * nb.u / n2.peak); color: Qt.rgba(1, 1, 1, .6) } } } }
        }
    }
    Component {
        id: todoText
        Item {
            width: 330; height: tcol.height + 12
            layer.enabled: true; layer.effect: DkShade {}
            Column {
                id: tcol
                width: 320; spacing: 10
                T { text: Ui.tr("Today"); font.pixelSize: 30; font.weight: Font.Black; color: q.tint; elide: Text.ElideNone }
                T { visible: !q.open.length; text: Ui.tr("All done. Nice."); font.pixelSize: 18; font.weight: Font.DemiBold; elide: Text.ElideNone }
                Repeater { model: q.open.slice(0, 6); Item { id: ti; required property var modelData; width: 320; height: 26; Rectangle { y: 4; width: 18; height: 18; radius: 5; color: tma.containsMouse ? q.tint : "transparent"; border.width: 2; border.color: "#ffffff" } T { x: 30; width: 288; anchors.verticalCenter: parent.verticalCenter; text: ti.modelData.t; font.pixelSize: 18; font.weight: Font.DemiBold } MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: todo.tog(ti.modelData.id) } } }
            }
        }
    }
    Component {
        id: todoNext
        DkGlass {
            width: 320; height: 116
            readonly property int all: todo.rows.length
            readonly property int fin: all - q.open.length
            Ring { x: 18; y: 18; width: 80; height: 80; w: 8; v: parent.all ? parent.fin / parent.all : 0; c: q.tint; bg: Qt.rgba(1, 1, 1, .1) }
            T { x: 18; y: 44; width: 80; horizontalAlignment: Text.AlignHCenter; text: parent.fin + "/" + parent.all; font.pixelSize: 19; font.weight: Font.Bold }
            T { x: 116; y: 26; width: 186; text: Ui.tr("Next up"); font.pixelSize: 13; color: q.tint; font.weight: Font.DemiBold }
            T { x: 116; y: 45; width: 186; text: q.open.length ? q.open[0].t : Ui.tr("All done. Nice."); font.pixelSize: 17; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 2 }
        }
    }
    readonly property var tk: live.ticks
    Component {
        id: tickBig
        DkGlass {
            id: tb
            width: 300; height: 170
            property int at: 0
            readonly property var m: q.tk[at % Math.max(1, q.tk.length)] || null
            readonly property color col: m && m.c >= 0 ? Ui.green : Ui.red
            Timer { interval: 7000; running: q.tk.length > 1; repeat: true; onTriggered: if (cfg.anim) sw.restart(); else tb.at++ }
            SequentialAnimation { id: sw; NumberAnimation { target: tc; property: "opacity"; to: 0; duration: 220 } ScriptAction { script: tb.at++ } NumberAnimation { target: tc; property: "opacity"; to: 1; duration: 320 } }
            T { visible: !tb.m; x: 22; y: 20; width: 256; wrapMode: Text.Wrap; text: Ui.tr("Add stocks or crypto in the island's Live page"); color: Ui.dim }
            Item {
                id: tc
                anchors.fill: parent
                visible: !!tb.m
                Badge { x: 22; y: 15; d: 26; u: (tb.m || {}).ic || ""; bg: (tb.m || {}).bg || ""; t: (tb.m || {}).sy || (tb.m || {}).n || ""; c: (tb.m || {}).co || "#3a3a40" }
                T { x: 56; y: 18; width: 140; text: tb.m ? tb.m.n : ""; font.pixelSize: 15; font.weight: Font.DemiBold; color: Ui.dim }
                T { x: 21; y: 38; width: 258; text: tb.m ? tb.m.ps : ""; font.pixelSize: 34; font.weight: Font.Bold }
                T { anchors.right: parent.right; anchors.rightMargin: 22; y: 18; text: tb.m ? (tb.m.c >= 0 ? "+" : "−") + Math.abs(tb.m.c).toFixed(2) + "%" : ""; font.pixelSize: 15; font.weight: Font.Bold; color: tb.col; elide: Text.ElideNone }
                Spark { x: 0; y: 88; width: 300; height: 70; cap: 0; c: tb.col; readonly property var p: tb.m && tb.m.pts ? tb.m.pts : []; readonly property real lo: p.length ? Math.min.apply(null, p) : 0; readonly property real hi: p.length ? Math.max.apply(null, p) : 1; d: p.map(v => .08 + (v - lo) / ((hi - lo) || 1)) }
            }
        }
    }
    Component {
        id: tickText
        Item {
            width: 330; height: Math.max(40, tl.height + 8)
            layer.enabled: true; layer.effect: DkShade {}
            T { visible: !q.tk.length; width: 320; wrapMode: Text.Wrap; text: Ui.tr("Add stocks or crypto in the island's Live page"); font.pixelSize: 15 }
            Column { id: tl; width: 320; spacing: 6; Repeater { model: q.tk.slice(0, 6); Item { id: tr; required property var modelData; width: 320; height: 28; Badge { anchors.verticalCenter: parent.verticalCenter; d: 24; u: tr.modelData.ic || ""; bg: tr.modelData.bg || ""; t: tr.modelData.sy || tr.modelData.n || ""; c: tr.modelData.co || "#3a3a40" } T { x: 32; width: 96; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 11; anchors.verticalCenter: parent.verticalCenter; text: tr.modelData.n; font.pixelSize: 18; font.weight: Font.Black } T { x: 124; width: 110; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: tr.modelData.ps; font.pixelSize: 17 } T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: (tr.modelData.c >= 0 ? "+" : "−") + Math.abs(tr.modelData.c).toFixed(2) + "%"; font.pixelSize: 16; font.weight: Font.Bold; color: tr.modelData.c >= 0 ? Ui.green : Ui.red; elide: Text.ElideNone } } } }
        }
    }
    readonly property string cdn: nx ? nx.n : Ui.tr("No countdown")
    Component {
        id: cdCard
        DkGlass {
            width: 210; height: 210
            Ring { anchors.centerIn: parent; width: 178; height: 178; w: 10; v: q.nx ? Math.max(.02, 1 - Math.min(1, q.dleft / 100)) : 0; c: q.tint; bg: Qt.rgba(1, 1, 1, .08) }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 62; text: q.nx ? q.dleft : "–"; font.pixelSize: 58; font.weight: Font.Bold; elide: Text.ElideNone }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 126; width: 130; horizontalAlignment: Text.AlignHCenter; text: q.cdn; font.pixelSize: 14; font.weight: Font.DemiBold; color: Ui.dim }
        }
    }
    Component {
        id: cdDots
        DkGlass {
            width: Math.max(210, cdt.width + 48); height: 154; color: Qt.rgba(.03, .03, .035, .92)
            DkDots { id: cdt; x: 24; y: 24; text: q.nx ? String(q.dleft).padStart(3, "0") : "---"; dot: 9; gap: 2.6; on: q.tint }
            T { x: 24; y: 116; width: parent.width - 48; text: (q.nx ? (q.dleft === 1 ? Ui.tr("day until") : Ui.tr("days until")) + " " : "") + q.cdn; font.pixelSize: 13; font.weight: Font.DemiBold }
        }
    }
    Component {
        id: cdBig
        Item {
            width: 380; height: 138
            layer.enabled: true; layer.effect: DkShade {}
            T { id: cbn; y: 104 - baselineOffset; text: q.nx ? q.dleft : "–"; font.pixelSize: 124; font.weight: Font.Black; font.letterSpacing: -6; color: q.tint; elide: Text.ElideNone }
            T { x: cbn.width + 16; y: 26; text: q.dleft === 1 ? Ui.tr("day until") : Ui.tr("days until"); font.pixelSize: 19; color: Qt.rgba(1, 1, 1, .8); elide: Text.ElideNone }
            T { x: cbn.width + 16; y: 50; width: 380 - x; text: q.cdn; font.pixelSize: 28; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: .92 }
        }
    }
    readonly property real weekp: (((now.getDay() + 6) % 7) + dayp) / 7
    readonly property real monthp: (now.getDate() - 1 + dayp) / new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
    readonly property real yearp: (now - new Date(now.getFullYear(), 0, 1)) / (new Date(now.getFullYear() + 1, 0, 1) - new Date(now.getFullYear(), 0, 1))
    Component {
        id: progRing
        DkGlass {
            width: 340; height: 118
            Row { x: 14; y: 16; Repeater { model: [["Day", q.dayp], ["Week", q.weekp], ["Month", q.monthp], ["Year", q.yearp]]; Item { id: pr; required property var modelData; width: 78; height: 90; Ring { x: 9; width: 60; height: 60; w: 6; v: pr.modelData[1]; c: q.tint; bg: Qt.rgba(1, 1, 1, .1) } T { x: 9; width: 60; y: 20; horizontalAlignment: Text.AlignHCenter; text: Math.floor(pr.modelData[1] * 100); font.pixelSize: 17; font.weight: Font.Bold } T { width: 78; y: 69; horizontalAlignment: Text.AlignHCenter; text: Ui.tr(pr.modelData[0]); font.pixelSize: 12; color: Ui.dim } } } }
        }
    }
    Component {
        id: progYear
        Item {
            width: 390; height: 126
            layer.enabled: true; layer.effect: DkShade {}
            T { y: 54 - baselineOffset; text: (q.yearp * 100).toFixed(1) + "%"; font.pixelSize: 64; font.weight: Font.Black; font.letterSpacing: -2; elide: Text.ElideNone }
            T { x: 2; y: 68; text: Ui.tr("of ") + q.now.getFullYear() + Ui.tr(" is gone"); font.pixelSize: 17; font.weight: Font.DemiBold; elide: Text.ElideNone }
            Row { y: 102; spacing: 3; Repeater { model: 49; Rectangle { required property int index; width: 5; height: 16; radius: 1.5; color: index / 49 < q.yearp ? q.tint : Qt.rgba(1, 1, 1, .3) } } }
        }
    }
    Component {
        id: progLine
        DkGlass {
            width: 380; height: 62; radius: 31
            Rectangle { x: 8; y: 8; height: 46; radius: 23; width: Math.max(46, 364 * q.dayp); color: q.tint; Behavior on width { NumberAnimation { duration: 700 } } }
            T { x: 28; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Day"); font.pixelSize: 17; font.weight: Font.Bold; color: q.dayp > .2 ? "#0b0b0c" : "#ffffff"; elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 26; anchors.verticalCenter: parent.verticalCenter; text: Math.floor(q.dayp * 100) + "%"; font.pixelSize: 17; font.weight: Font.Bold; color: q.dayp > .94 ? "#0b0b0c" : "#ffffff"; elide: Text.ElideNone }
        }
    }
    Component {
        id: moonWeek
        DkGlass {
            width: 372; height: 104
            Row {
                x: 18; y: 16
                Repeater {
                    model: 7
                    Item {
                        id: mw
                        required property int index
                        readonly property var dd: new Date(q.now.getFullYear(), q.now.getMonth(), q.now.getDate() + index)
                        readonly property real age: { const lp = 2551442.8, nm = Date.UTC(2000, 0, 6, 18, 14) / 1000; return (((dd.getTime() / 1000 + 43200 - nm) % lp) + lp) % lp / lp }
                        width: 48; height: 74
                        Rectangle { x: 6; width: 36; height: 36; radius: 18; color: "#23262f" }
                        Shape { x: 6; width: 36; height: 36; preferredRendererType: Shape.CurveRenderer
                            ShapePath { id: mp; readonly property bool wax: mw.age < .5; readonly property real a: (wax ? 18 : -18) * Math.cos(mw.age * 2 * Math.PI); fillColor: "#eef1ff"; strokeWidth: -1; startX: 18; startY: 0
                                PathArc { x: 18; y: 36; radiusX: 18; radiusY: 18; direction: mp.wax ? PathArc.Clockwise : PathArc.Counterclockwise }
                                PathCubic { x: 18; y: 0; control1X: 18 + mp.a * 1.333; control1Y: 36; control2X: 18 + mp.a * 1.333; control2Y: 0 } } }
                        T { width: 48; y: 48; horizontalAlignment: Text.AlignHCenter; text: mw.index ? Ui.fd(mw.dd, "ddd") : Ui.tr("Now"); font.pixelSize: 12; font.weight: Font.DemiBold; color: mw.index ? Ui.dim : q.tint }
                    }
                }
            }
        }
    }
}
