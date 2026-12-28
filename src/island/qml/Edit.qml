import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."

Rectangle {
    id: e
    signal quit()
    color: "#0d0d0f"
    focus: true

    readonly property int iw: Math.max(1, snap.iw)
    readonly property int ih: Math.max(1, snap.ih)
    property rect crop: Qt.rect(0, 0, iw, ih)
    property rect pend: crop
    readonly property rect vc: tool === "crop" ? Qt.rect(0, 0, iw, ih) : crop
    property string tool: "arrow"
    property color col: "#ff3b30"
    property real szk: 1
    property bool fill: false
    property int tsty: 1
    property var ops: []
    property var hist: [[]]
    property int hi: 0
    property int sel: -1
    property var draft: null
    property point dp: Qt.point(0, 0)
    property bool txt: false
    property point tp: Qt.point(0, 0)
    property string note: ""
    property bool busy: false

    readonly property real base: Math.max(2, Math.round(Math.max(iw, ih) / 380))
    readonly property real sz: base * szk
    readonly property real fs: Math.max(14, Math.round(Math.max(iw, ih) / 55)) * szk
    readonly property var cols: ["#ff3b30", "#ff9f0a", "#ffd60a", "#30d158", "#0a84ff", "#bf5af2", "#ffffff", "#111114"]
    readonly property var grads: [["#ff5f6d", "#ffc371"], ["#4facfe", "#00f2fe"], ["#a18cd1", "#fbc2eb"], ["#43e97b", "#38f9d7"], ["#fa709a", "#fee140"], ["#30cfd0", "#330867"], ["#0f2027", "#2c5364"], ["#ee9ca7", "#ffdde1"], ["#8360c3", "#2ebf91"], ["#f12711", "#f5af19"]]
    readonly property var tools: [["move", "move", "V", "Select and move"], ["crop", "crop", "C", "Crop"], ["pen", "pen", "P", "Pen"], ["hl", "hl", "H", "Highlighter"], ["arrow", "arrow", "A", "Arrow"], ["line", "line", "L", "Line"], ["rect", "rect", "R", "Rectangle"], ["oval", "oval", "O", "Ellipse"], ["text", "text", "T", "Text"], ["num", "num", "N", "Counter"], ["blur", "fog", "B", "Blur"], ["pixel", "blur", "X", "Pixelate"], ["spot", "spot", "S", "Spotlight"]]

    readonly property bool framed: cfg.shotbg >= 0 && tool !== "crop"
    readonly property int chh: cfg.shotchrome && tool !== "crop" ? Math.round(Math.max(26, vc.width * .026)) : 0
    readonly property real cw: vc.width
    readonly property real ch: vc.height + chh
    readonly property real pad: framed ? Math.round(Math.max(cw, ch) * cfg.shotpad) : 0
    readonly property real asp: [0, 16 / 9, 4 / 3, 1, 9 / 16][cfg.shotasp] || 0
    readonly property real w0: cw + pad * 2
    readonly property real h0: ch + pad * 2
    readonly property real pw: framed && asp > 0 && w0 / h0 < asp ? h0 * asp : w0
    readonly property real ph: framed && asp > 0 && w0 / h0 > asp ? w0 / asp : h0
    readonly property real sx: (pw - cw) / 2
    readonly property real sy: (ph - ch) / 2
    readonly property real rad: framed ? Math.min(cw, ch) * cfg.shotrad : 0
    readonly property real fit: Math.min((stage.width - 48) / pw, (stage.height - 48) / ph, 1.6)

    function push(n) { hist = hist.slice(0, hi + 1).concat([n]); hi = hist.length - 1; ops = n }
    function undo() { if (txt) { txt = false; return } if (hi > 0) { hi--; ops = hist[hi]; sel = -1 } }
    function redo() { if (hi < hist.length - 1) { hi++; ops = hist[hi]; sel = -1 } }
    function lum(c) { return .299 * c.r + .587 * c.g + .114 * c.b }
    function img(mx, my) { var p = paper.mapFromItem(cv, mx, my); return Qt.point(p.x - sx + vc.x, p.y - sy - chh + vc.y) }
    function nextn() { var n = 0; for (var i = 0; i < ops.length; i++) if (ops[i].k === "num") n = Math.max(n, ops[i].n); return n + 1 }
    function bb(o) {
        if (o.pts) { var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9; for (var i = 0; i < o.pts.length; i++) { x0 = Math.min(x0, o.pts[i][0]); y0 = Math.min(y0, o.pts[i][1]); x1 = Math.max(x1, o.pts[i][0]); y1 = Math.max(y1, o.pts[i][1]) } var m = o.sz * (o.k === "hl" ? 2.5 : 1); return Qt.rect(x0 - m, y0 - m, x1 - x0 + 2 * m, y1 - y0 + 2 * m) }
        if (o.k === "num") return Qt.rect(o.x - o.sz * 4, o.y - o.sz * 4, o.sz * 8, o.sz * 8)
        if (o.k === "text") return Qt.rect(o.x, o.y, o.tw || o.fs * o.s.length * .6, o.th || o.fs * 1.4)
        return Qt.rect(Math.min(o.x, o.x + o.w), Math.min(o.y, o.y + o.h), Math.abs(o.w), Math.abs(o.h))
    }
    function norm(o) { if (o.w !== undefined && !o.pts) { if (o.w < 0) { o.x += o.w; o.w = -o.w } if (o.h < 0) { o.y += o.h; o.h = -o.h } } return o }
    function shift(o, dx, dy) {
        var n = JSON.parse(JSON.stringify(o))
        if (n.pts) n.pts = n.pts.map(p => [p[0] + dx, p[1] + dy])
        else { n.x += dx; n.y += dy }
        return n
    }
    function hit(p) {
        for (var i = ops.length - 1; i >= 0; i--) { var r = bb(ops[i]), m = base * 3; if (p.x >= r.x - m && p.x <= r.x + r.width + m && p.y >= r.y - m && p.y <= r.y + r.height + m) return i }
        return -1
    }
    function drop() { if (sel >= 0) { var n = ops.slice(); n.splice(sel, 1); sel = -1; push(n) } }
    function commit() {
        if (!txt) return
        txt = false
        var s = ti.text.trim()
        if (s) push(ops.concat([{ k: "text", x: tp.x, y: tp.y, s: s, c: col.toString(), fs: fs, st: tsty, tw: tm.width, th: tm.height }]))
        ti.text = ""
    }
    function stamp() {
        var d = new Date(snap.when * 1000), a = []
        if (cfg.wmname) a.push(cfg.wmname)
        if (cfg.wmday) a.push(Ui.fd(d, "dddd"))
        if (cfg.wmdate) a.push(Ui.fd(d, "d MMMM yyyy"))
        if (cfg.wmtime) a.push(Qt.formatTime(d, "h:mm AP"))
        return a.join("   ·   ")
    }
    function render(cb) {
        commit()
        sel = -1
        busy = true
        Qt.callLater(() => paper.grabToImage((r) => { busy = false; cb(r) }, Qt.size(Math.round(pw), Math.round(ph))))
    }
    function ext() { return ["png", "jpg", "webp", "bmp"][cfg.shotfmt] || "png" }
    function say(s) { note = s; ping.restart() }
    function save(p, auto) {
        if (p) render((r) => snap.keep(r.image, p, cfg.shotcopy, !!auto))
    }
    Connections { target: snap; function onWrote(ok, copied) { e.say(ok ? (copied ? "Saved and copied" : "Saved") : "Could not save there") } }
    function copy() { render((r) => { snap.copy(r.image); say("Copied to clipboard") }) }
    function setTool(t) { commit(); if (tool === "crop" && t !== "crop") pend = crop; tool = t; sel = -1; if (t === "crop") pend = crop }
    function apply() { crop = Qt.rect(Math.round(pend.x), Math.round(pend.y), Math.max(8, Math.round(pend.width)), Math.max(8, Math.round(pend.height))); tool = "move" }

    Keys.onPressed: (k) => {
        if (txt) return
        var c = k.modifiers & Qt.ControlModifier
        if (c && k.key === Qt.Key_Z) { k.modifiers & Qt.ShiftModifier ? redo() : undo(); k.accepted = true }
        else if (c && k.key === Qt.Key_Y) { redo(); k.accepted = true }
        else if (c && k.key === Qt.Key_C) { copy(); k.accepted = true }
        else if (c && k.key === Qt.Key_S) { k.modifiers & Qt.ShiftModifier ? save(snap.ask(ext())) : save(snap.target(ext()), true); k.accepted = true }
        else if (k.key === Qt.Key_Delete || k.key === Qt.Key_Backspace) { drop(); k.accepted = true }
        else if (k.key === Qt.Key_Escape) { if (tool === "crop") { pend = crop; tool = "move" } else if (sel >= 0) sel = -1; else e.quit(); k.accepted = true }
        else if ((k.key === Qt.Key_Return || k.key === Qt.Key_Enter) && tool === "crop") { apply(); k.accepted = true }
        else if (!c) {
            var s = k.text.toUpperCase()
            for (var i = 0; i < tools.length; i++) if (tools[i][2] === s) { setTool(tools[i][0]); k.accepted = true }
        }
    }
    Component.onCompleted: forceActiveFocus()

    component Pill: Rectangle {
        color: "#17171a"
        radius: height / 2
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .07)
    }
    component Tb: Item {
        id: tb
        property string n
        property string tip
        property bool on: false
        property color hi: "#ffffff"
        signal tap()
        width: 36
        height: 36
        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 10; color: tb.on ? tb.hi : tm2.containsMouse ? Qt.rgba(1, 1, 1, .08) : "transparent"; Behavior on color { ColorAnimation { duration: 120 } } }
        Ico { anchors.centerIn: parent; n: tb.n; s: 17; w: 1.9; c: tb.on ? "#000000" : Ui.fg }
        scale: tm2.pressed ? .88 : 1
        Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
        MouseArea { id: tm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tb.tap() }
        Rectangle {
            visible: tm2.containsMouse && tb.tip !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + 6
            z: 50
            width: tl.implicitWidth + 16
            height: 24
            radius: 7
            color: "#2a2a2e"
            T { id: tl; anchors.centerIn: parent; text: Ui.tr(tb.tip); font.pixelSize: 11; elide: Text.ElideNone }
        }
    }
    component Sl: Item {
        id: sl
        property string t
        property real v
        property real lo: 0
        property real hi: 1
        property string u
        signal moved(real v)
        width: parent.width
        height: 34
        T { y: 2; text: Ui.tr(sl.t); color: Ui.dim; font.pixelSize: 11 }
        T { anchors.right: parent.right; y: 2; text: sl.u; color: Ui.dim; font.pixelSize: 11 }
        Bar { y: 22; width: parent.width; h: 5; v: (sl.v - sl.lo) / (sl.hi - sl.lo); onMoved: (x) => sl.moved(sl.lo + x * (sl.hi - sl.lo)) }
    }
    component Hd: T { color: Ui.dim; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2; topPadding: 6 }
    component Op: Item {
        id: op
        property var o
        property bool ghost: false
        x: 0
        y: 0
        readonly property string k: o ? o.k : ""
        Shape {
            visible: op.k === "pen" || op.k === "hl" || op.k === "line" || op.k === "arrow"
            preferredRendererType: Shape.CurveRenderer
            opacity: op.k === "hl" ? .42 : 1
            ShapePath {
                strokeColor: op.o ? op.o.c : "transparent"
                strokeWidth: op.o && op.o.sz ? (op.k === "hl" ? op.o.sz * 4 : op.o.sz) : 1
                fillColor: "transparent"
                capStyle: op.k === "hl" ? ShapePath.FlatCap : ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathPolyline { path: !op.o ? [] : op.o.pts ? op.o.pts.map(p => Qt.point(p[0], p[1])) : (op.k === "line" || op.k === "arrow") ? [Qt.point(op.o.x, op.o.y), Qt.point(op.o.x + op.o.w - (op.k === "arrow" ? Math.cos(Math.atan2(op.o.h, op.o.w)) * op.o.sz * 2.4 : 0), op.o.y + op.o.h - (op.k === "arrow" ? Math.sin(Math.atan2(op.o.h, op.o.w)) * op.o.sz * 2.4 : 0))] : [] }
            }
            ShapePath {
                id: ah
                readonly property real a: op.o && op.k === "arrow" ? Math.atan2(op.o.h, op.o.w) : 0
                readonly property real ln: op.o ? op.o.sz * 4.6 : 0
                readonly property real wd: op.o ? op.o.sz * 2.8 : 0
                readonly property real bx: op.o && op.k === "arrow" ? op.o.x + op.o.w : 0
                readonly property real by: op.o && op.k === "arrow" ? op.o.y + op.o.h : 0
                strokeColor: op.k === "arrow" ? (op.o ? op.o.c : "transparent") : "transparent"
                strokeWidth: op.o ? op.o.sz * .6 : 1
                joinStyle: ShapePath.RoundJoin
                fillColor: op.k === "arrow" && op.o ? op.o.c : "transparent"
                startX: bx
                startY: by
                PathLine { x: ah.bx - Math.cos(ah.a) * ah.ln + Math.sin(ah.a) * ah.wd; y: ah.by - Math.sin(ah.a) * ah.ln - Math.cos(ah.a) * ah.wd }
                PathLine { x: ah.bx - Math.cos(ah.a) * ah.ln * .78; y: ah.by - Math.sin(ah.a) * ah.ln * .78 }
                PathLine { x: ah.bx - Math.cos(ah.a) * ah.ln - Math.sin(ah.a) * ah.wd; y: ah.by - Math.sin(ah.a) * ah.ln + Math.cos(ah.a) * ah.wd }
                PathLine { x: ah.bx; y: ah.by }
            }
        }
        Rectangle {
            visible: op.k === "rect"
            readonly property var r: op.o && op.k === "rect" ? e.bb(op.o) : Qt.rect(0, 0, 0, 0)
            x: r.x
            y: r.y
            width: r.width
            height: r.height
            radius: op.o ? op.o.sz * 1.4 : 0
            color: op.o && op.o.f ? Qt.rgba(Qt.color(op.o.c).r, Qt.color(op.o.c).g, Qt.color(op.o.c).b, .22) : "transparent"
            border.width: op.o && op.o.sz ? op.o.sz : 0
            border.color: op.o ? op.o.c : "transparent"
        }
        Shape {
            id: ov
            visible: op.k === "oval"
            readonly property var r: op.o && op.k === "oval" ? e.bb(op.o) : Qt.rect(0, 0, 0, 0)
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: op.o ? op.o.c : "transparent"
                strokeWidth: op.o && op.o.sz ? op.o.sz : 1
                fillColor: op.o && op.o.f ? Qt.rgba(Qt.color(op.o.c).r, Qt.color(op.o.c).g, Qt.color(op.o.c).b, .22) : "transparent"
                PathAngleArc { centerX: ov.r.x + ov.r.width / 2; centerY: ov.r.y + ov.r.height / 2; radiusX: Math.max(1, ov.r.width / 2); radiusY: Math.max(1, ov.r.height / 2); startAngle: 0; sweepAngle: 360 }
            }
        }
        Item {
            visible: op.k === "blur" || op.k === "pixel"
            readonly property var r: op.o && (op.k === "blur" || op.k === "pixel") ? e.bb(op.o) : Qt.rect(0, 0, 0, 0)
            x: r.x
            y: r.y
            width: Math.max(1, r.width)
            height: Math.max(1, r.height)
            clip: true
            readonly property real blk: Math.max(10, e.base * 5)
            ShaderEffectSource {
                id: bs
                anchors.fill: parent
                sourceItem: pic
                sourceRect: parent.r
                smooth: true
                textureSize: Qt.size(Math.max(1, Math.round(parent.width / 3)), Math.max(1, Math.round(parent.height / 3)))
                visible: false
            }
            MultiEffect { id: bm2; anchors.fill: parent; source: bs; visible: op.k === "blur" || op.k === "pixel"; blurEnabled: true; blur: op.k === "pixel" ? .45 : 1; blurMax: op.k === "pixel" ? 32 : 64; autoPaddingEnabled: false }
            ShaderEffectSource {
                anchors.fill: parent
                visible: op.k === "pixel"
                sourceItem: op.k === "pixel" ? bm2 : null
                hideSource: true
                smooth: false
                textureSize: Qt.size(Math.max(1, Math.round(parent.width / parent.blk)), Math.max(1, Math.round(parent.height / parent.blk)))
            }
        }
        Item {
            visible: op.k === "spot"
            readonly property var r: op.o && op.k === "spot" ? e.bb(op.o) : Qt.rect(0, 0, 0, 0)
            Rectangle { x: 0; y: 0; width: e.iw; height: parent.r.y; color: "#000000"; opacity: .58 }
            Rectangle { x: 0; y: parent.r.y + parent.r.height; width: e.iw; height: e.ih - y; color: "#000000"; opacity: .58 }
            Rectangle { x: 0; y: parent.r.y; width: parent.r.x; height: parent.r.height; color: "#000000"; opacity: .58 }
            Rectangle { x: parent.r.x + parent.r.width; y: parent.r.y; width: e.iw - x; height: parent.r.height; color: "#000000"; opacity: .58 }
        }
        Item {
            visible: op.k === "num"
            x: op.o && op.k === "num" ? op.o.x : 0
            y: op.o && op.k === "num" ? op.o.y : 0
            Rectangle {
                readonly property real d: op.o && op.o.sz ? op.o.sz * 7.5 : 0
                x: -d / 2
                y: -d / 2
                width: d
                height: d
                radius: d / 2
                color: op.o ? op.o.c : "transparent"
                border.width: op.o ? op.o.sz * .5 : 0
                border.color: "#ffffff"
                Text { anchors.centerIn: parent; text: op.o && op.k === "num" ? op.o.n : ""; color: op.o && e.lum(Qt.color(op.o.c)) > .62 ? "#000000" : "#ffffff"; font.family: Ui.font; font.pixelSize: Math.max(1, Math.round(parent.d * .5)); font.weight: Font.Bold }
            }
        }
        Rectangle {
            visible: op.k === "text"
            x: op.o && op.k === "text" ? op.o.x : 0
            y: op.o && op.k === "text" ? op.o.y : 0
            readonly property bool tag: op.o && op.o.st === 1
            width: tx.implicitWidth + (tag ? tx.font.pixelSize * .9 : 0)
            height: tx.implicitHeight + (tag ? tx.font.pixelSize * .45 : 0)
            radius: height * .28
            color: tag && op.o ? op.o.c : "transparent"
            Text {
                id: tx
                anchors.centerIn: parent
                text: op.o && op.k === "text" ? op.o.s : ""
                color: !op.o ? "transparent" : parent.tag ? (e.lum(Qt.color(op.o.c)) > .62 ? "#000000" : "#ffffff") : op.o.c
                font.family: Ui.font
                font.pixelSize: op.o && op.o.fs ? op.o.fs : 20
                font.weight: Font.Bold
                style: parent.tag ? Text.Normal : Text.Outline
                styleColor: op.o && e.lum(Qt.color(op.o.c)) > .5 ? Qt.rgba(0, 0, 0, .55) : Qt.rgba(1, 1, 1, .5)
            }
        }
    }

    Item {
        id: top
        width: parent.width
        height: 64
        Row {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                radius: 11
                gradient: Gradient { GradientStop { position: 0; color: "#2b2b31" } GradientStop { position: 1; color: "#18181b" } }
                Ico { anchors.centerIn: parent; n: "shot"; s: 17; c: "#ffffff" }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                T { text: snap.app !== "" ? snap.app : Ui.tr("Screenshot"); width: Math.min(implicitWidth, 200); font.pixelSize: 13; font.weight: Font.DemiBold }
                T { text: Math.round(e.vc.width) + " × " + Math.round(e.vc.height) + (e.framed ? "  →  " + Math.round(e.pw) + " × " + Math.round(e.ph) : ""); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideNone }
            }
        }
        Pill {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -60
            width: tr.width + 12
            height: 46
            Row {
                id: tr
                anchors.centerIn: parent
                spacing: 1
                Repeater {
                    model: e.tools
                    Tb { required property var modelData; n: modelData[1]; tip: modelData[3] + "   " + modelData[2]; on: e.tool === modelData[0]; onTap: e.setTool(modelData[0]) }
                }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Tb { n: "undo"; tip: "Undo   Ctrl+Z"; opacity: e.hi > 0 ? 1 : .35; onTap: e.undo() }
            Tb { n: "redo"; tip: "Redo   Ctrl+Y"; opacity: e.hi < e.hist.length - 1 ? 1 : .35; onTap: e.redo() }
            Item { width: 6; height: 1 }
            Chip { anchors.verticalCenter: parent.verticalCenter; t: "Cancel"; height: 34; pad: 26; bg: "#1d1d21"; c: Ui.dim; onTap: e.quit() }
            Chip { anchors.verticalCenter: parent.verticalCenter; t: "Copy"; height: 34; pad: 26; bg: "#1d1d21"; onTap: e.copy() }
            Chip { anchors.verticalCenter: parent.verticalCenter; t: "Save as"; height: 34; pad: 26; bg: "#1d1d21"; onTap: e.save(snap.ask(e.ext())) }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: sv.implicitWidth + 40
                height: 34
                radius: 17
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#0a84ff" } GradientStop { position: 1; color: "#5e5ce6" } }
                scale: svm.pressed ? .94 : 1
                Behavior on scale { SpringAnimation { spring: 6; damping: .35 } }
                RectangularShadow { anchors.fill: parent; radius: 17; blur: 18; color: "#0a84ff"; opacity: svm.containsMouse ? .55 : .25; z: -1 }
                Row { id: sv; anchors.centerIn: parent; spacing: 6; Ico { anchors.verticalCenter: parent.verticalCenter; n: "save"; s: 15; w: 2.2; c: "#ffffff" } T { text: Ui.tr("Save"); font.weight: Font.Bold; elide: Text.ElideNone } }
                MouseArea { id: svm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: e.save(snap.target(e.ext()), true) }
            }
        }
    }

    Item {
        id: sub
        y: 64
        width: parent.width - side.width
        height: 44
        Row {
            anchors.centerIn: parent
            spacing: 14
            visible: e.tool !== "crop"
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Repeater {
                    model: e.cols
                    Rectangle {
                        required property string modelData
                        width: 22
                        height: 22
                        radius: 11
                        color: modelData
                        border.width: Qt.colorEqual(e.col, modelData) ? 2 : 1
                        border.color: Qt.colorEqual(e.col, modelData) ? "#ffffff" : Qt.rgba(1, 1, 1, .2)
                        scale: Qt.colorEqual(e.col, modelData) ? 1.18 : 1
                        Behavior on scale { SpringAnimation { spring: 6; damping: .32 } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { e.col = modelData; if (e.sel >= 0) { var n = e.ops.slice(); n[e.sel] = Object.assign({}, n[e.sel], { c: modelData }); e.push(n) } } }
                    }
                }
            }
            Rectangle { width: 1; height: 22; color: Qt.rgba(1, 1, 1, .1); anchors.verticalCenter: parent.verticalCenter }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: [["S", .6], ["M", 1], ["L", 1.7], ["XL", 2.6]]
                    Chip { required property var modelData; t: modelData[0]; height: 26; pad: 18; fs: 11; bg: "#1d1d21"; sel: Math.abs(e.szk - modelData[1]) < .01; onTap: e.szk = modelData[1] }
                }
            }
            Rectangle { width: 1; height: 22; color: Qt.rgba(1, 1, 1, .1); anchors.verticalCenter: parent.verticalCenter; visible: e.tool === "rect" || e.tool === "oval" || e.tool === "text" }
            Chip { anchors.verticalCenter: parent.verticalCenter; visible: e.tool === "rect" || e.tool === "oval"; t: e.fill ? Ui.tr("Filled") : Ui.tr("Outline"); height: 26; bg: "#1d1d21"; onTap: e.fill = !e.fill }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                visible: e.tool === "text"
                Chip { t: "Outline"; height: 26; bg: "#1d1d21"; sel: e.tsty === 0; onTap: e.tsty = 0 }
                Chip { t: "Tag"; height: 26; bg: "#1d1d21"; sel: e.tsty === 1; onTap: e.tsty = 1 }
            }
            Chip { anchors.verticalCenter: parent.verticalCenter; visible: e.sel >= 0; t: "Delete"; height: 26; c: Ui.red; bg: "#2e0f0d"; onTap: e.drop() }
        }
        Row {
            anchors.centerIn: parent
            spacing: 6
            visible: e.tool === "crop"
            T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Drag on the image to crop"); color: Ui.dim; font.pixelSize: 12 }
            Item { width: 8; height: 1 }
            Repeater {
                model: [["Free", 0], ["16:9", 16 / 9], ["4:3", 4 / 3], ["1:1", 1], ["9:16", 9 / 16]]
                Chip {
                    required property var modelData
                    t: modelData[0]
                    height: 26
                    bg: "#1d1d21"
                    onTap: {
                        if (!modelData[1]) return
                        var w = e.pend.width, h = e.pend.height, a = modelData[1]
                        if (w / h > a) w = h * a; else h = w / a
                        e.pend = Qt.rect(e.pend.x + (e.pend.width - w) / 2, e.pend.y + (e.pend.height - h) / 2, w, h)
                    }
                }
            }
            Chip { t: "Reset"; height: 26; bg: "#1d1d21"; c: Ui.dim; onTap: e.pend = Qt.rect(0, 0, e.iw, e.ih) }
            Chip { t: "Apply"; height: 26; sel: true; c: Ui.green; onTap: e.apply() }
        }
    }

    Item {
        id: stage
        y: 108
        width: parent.width - side.width
        height: parent.height - y
        clip: true
        Rectangle {
            anchors.fill: parent
            anchors.margins: 10
            radius: 18
            color: "#08080a"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .04)
        }
        Item {
            id: hold
            width: e.pw * e.fit
            height: e.ph * e.fit
            x: (stage.width - width) / 2
            y: (stage.height - height) / 2
            Item {
                id: paper
                width: e.pw
                height: e.ph
                scale: e.fit
                transformOrigin: Item.TopLeft
                Shape {
                    anchors.fill: parent
                    visible: e.framed && cfg.shotbg < e.grads.length
                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: LinearGradient {
                            x1: 0; y1: 0; x2: paper.width; y2: paper.height
                            GradientStop { position: 0; color: e.framed && cfg.shotbg < e.grads.length ? e.grads[Math.max(0, cfg.shotbg)][0] : "#000000" }
                            GradientStop { position: 1; color: e.framed && cfg.shotbg < e.grads.length ? e.grads[Math.max(0, cfg.shotbg)][1] : "#000000" }
                        }
                        PathRectangle { x: 0; y: 0; width: paper.width; height: paper.height }
                    }
                }
                Item {
                    anchors.fill: parent
                    visible: e.framed && cfg.shotbg === e.grads.length
                    clip: true
                    Image { id: wall; anchors.fill: parent; source: snap.src; fillMode: Image.PreserveAspectCrop; visible: false; cache: false; sourceSize.width: 640 }
                    MultiEffect { anchors.fill: parent; source: wall; blurEnabled: true; blur: 1; blurMax: 64; brightness: -.12; saturation: .35; autoPaddingEnabled: false }
                }
                Rectangle { anchors.fill: parent; visible: e.framed && cfg.shotbg === e.grads.length + 1; color: "#111114" }
                Rectangle { anchors.fill: parent; visible: e.framed && cfg.shotbg === e.grads.length + 2; color: "#f2f2f5" }

                RectangularShadow {
                    visible: e.framed && cfg.shotsh > 0
                    x: e.sx
                    y: e.sy + Math.max(e.cw, e.ch) * .012 * cfg.shotsh
                    width: e.cw
                    height: e.ch
                    radius: e.rad
                    blur: Math.max(e.cw, e.ch) * .05 * cfg.shotsh
                    spread: 0
                    color: Qt.rgba(0, 0, 0, .25 + .4 * cfg.shotsh)
                }
                Item {
                    id: card
                    x: e.sx
                    y: e.sy
                    width: e.cw
                    height: e.ch
                    layer.enabled: e.rad > 0.5
                    layer.smooth: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: cmask; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                    Rectangle {
                        visible: e.chh > 0
                        width: parent.width
                        height: e.chh
                        color: "#1e1e22"
                        Row { anchors.right: parent.right; anchors.rightMargin: e.chh * .34; anchors.verticalCenter: parent.verticalCenter; spacing: e.chh * .34*2; Rectangle { width: e.chh * .34; height: Math.max(1, e.chh * .34 / 10); color: Qt.rgba(1, 1, 1, .6); anchors.verticalCenter: parent.verticalCenter } Rectangle { width: e.chh * .34; height: width; color: "transparent"; border.width: Math.max(1, e.chh * .34 / 10); border.color: Qt.rgba(1, 1, 1, .6); anchors.verticalCenter: parent.verticalCenter } Ico { n: "x"; s: e.chh * .34; c: Qt.rgba(1, 1, 1, .6); anchors.verticalCenter: parent.verticalCenter } }
                        Text { anchors.centerIn: parent; width: parent.width * .6; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: snap.app; color: Qt.rgba(1, 1, 1, .55); font.family: Ui.font; font.pixelSize: e.chh * .42; font.weight: Font.DemiBold }
                    }
                    Item {
                        id: view
                        y: e.chh
                        width: e.cw
                        height: e.vc.height
                        clip: true
                        Item {
                            id: layer
                            x: -e.vc.x
                            y: -e.vc.y
                            width: e.iw
                            height: e.ih
                            Image { id: pic; width: e.iw; height: e.ih; source: snap.src; cache: false; smooth: true; mipmap: e.fit < .6 }
                            Repeater {
                                model: e.ops
                                Op { required property var modelData; required property int index; o: modelData; opacity: e.sel === index && dragging.on ? .35 : 1 }
                            }
                            Op { o: e.draft }
                            Rectangle {
                                visible: e.sel >= 0 && e.sel < e.ops.length
                                readonly property var r: visible ? e.bb(e.ops[e.sel]) : Qt.rect(0, 0, 0, 0)
                                x: r.x - e.base * 2 + (dragging.on ? dragging.dx : 0)
                                y: r.y - e.base * 2 + (dragging.on ? dragging.dy : 0)
                                width: r.width + e.base * 4
                                height: r.height + e.base * 4
                                color: "transparent"
                                border.width: Math.max(1.5, 1.5 / e.fit)
                                border.color: "#0a84ff"
                                radius: e.base * 2
                            }
                            Op { visible: dragging.on && e.sel >= 0; o: dragging.on && e.sel >= 0 && e.sel < e.ops.length ? e.shift(e.ops[e.sel], dragging.dx, dragging.dy) : null }
                            Text { id: tm; visible: false; text: ti.text; font.family: Ui.font; font.pixelSize: e.fs; font.weight: Font.Bold }
                        }
                    }
                    Item {
                        id: wmk
                        visible: cfg.wmon && e.stamp() !== "" && e.tool !== "crop"
                        readonly property bool onf: cfg.wmframe && e.framed && e.pad > wm.height * 1.6
                        readonly property real m: Math.max(10, Math.min(e.cw, e.ch) * .028)
                        parent: onf ? paper : card
                        x: onf ? (cfg.wmpos % 2 ? e.sx + e.cw - wm.width : e.sx) : (cfg.wmpos % 2 ? card.width - wm.width - m : m)
                        y: onf ? (cfg.wmpos > 1 ? e.sy + e.ch + (e.ph - e.sy - e.ch - wm.height) / 2 : (e.sy - wm.height) / 2) : (cfg.wmpos > 1 ? card.height - wm.height - m : e.chh + m)
                        width: wm.width
                        height: wm.height
                        opacity: cfg.wmo
                        Rectangle {
                            id: wm
                            readonly property real f: Math.max(12, Math.min(44, Math.min(e.cw, e.ch) * .026))
                            width: wr.implicitWidth + (cfg.wmstyle === 1 ? 0 : f * 1.5)
                            height: f * (cfg.wmstyle === 1 ? 1.5 : 2.2)
                            radius: height / 2
                            color: cfg.wmstyle === 0 ? Qt.rgba(0, 0, 0, .46) : cfg.wmstyle === 2 ? Qt.rgba(1, 1, 1, .92) : "transparent"
                            border.width: cfg.wmstyle === 0 ? Math.max(1, f * .06) : 0
                            border.color: Qt.rgba(1, 1, 1, .22)
                            Row {
                                id: wr
                                anchors.centerIn: parent
                                spacing: wm.f * .5
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; visible: cfg.wmstyle !== 1; width: wm.f * .5; height: width; radius: width / 2; gradient: Gradient { GradientStop { position: 0; color: "#0a84ff" } GradientStop { position: 1; color: "#bf5af2" } } }
                                Text {
                                    text: cfg.wmstyle === 2 ? e.stamp().toUpperCase() : e.stamp()
                                    color: cfg.wmstyle === 2 ? "#111114" : "#ffffff"
                                    font.family: Ui.font
                                    font.pixelSize: wm.f * (cfg.wmstyle === 2 ? .82 : 1)
                                    font.weight: cfg.wmstyle === 2 ? Font.Black : Font.DemiBold
                                    font.letterSpacing: cfg.wmstyle === 2 ? wm.f * .12 : 0
                                    style: cfg.wmstyle === 1 ? Text.Raised : Text.Normal
                                    styleColor: Qt.rgba(0, 0, 0, .55)
                                }
                            }
                        }
                    }
                }
                Rectangle { id: cmask; width: e.cw; height: e.ch; radius: e.rad; visible: false; layer.enabled: true; layer.smooth: true }
                Item {
                    visible: e.tool === "crop"
                    x: e.sx
                    y: e.sy
                    width: e.cw
                    height: e.ch
                    readonly property rect p: e.pend
                    Rectangle { x: 0; y: 0; width: parent.width; height: parent.p.y; color: "#000000"; opacity: .6 }
                    Rectangle { x: 0; y: parent.p.y + parent.p.height; width: parent.width; height: parent.height - y; color: "#000000"; opacity: .6 }
                    Rectangle { x: 0; y: parent.p.y; width: parent.p.x; height: parent.p.height; color: "#000000"; opacity: .6 }
                    Rectangle { x: parent.p.x + parent.p.width; y: parent.p.y; width: parent.width - x; height: parent.p.height; color: "#000000"; opacity: .6 }
                    Rectangle {
                        x: parent.p.x
                        y: parent.p.y
                        width: parent.p.width
                        height: parent.p.height
                        color: "transparent"
                        border.width: 2 / e.fit
                        border.color: "#ffffff"
                        Repeater {
                            model: 2
                            Rectangle { required property int index; x: parent.width * (index + 1) / 3; width: 1 / e.fit; height: parent.height; color: "#ffffff"; opacity: .4 }
                        }
                        Repeater {
                            model: 2
                            Rectangle { required property int index; y: parent.height * (index + 1) / 3; height: 1 / e.fit; width: parent.width; color: "#ffffff"; opacity: .4 }
                        }
                        Repeater {
                            model: 4
                            Rectangle { required property int index; width: 14 / e.fit; height: 14 / e.fit; radius: 3 / e.fit; color: "#ffffff"; x: (index % 2 ? parent.width : 0) - width / 2; y: (index > 1 ? parent.height : 0) - height / 2 }
                        }
                    }
                }
            }
        }

        TextInput {
            id: ti
            visible: e.txt
            readonly property point q: paper.mapToItem(stage, e.tp.x - e.vc.x + e.sx, e.tp.y - e.vc.y + e.sy + e.chh)
            x: q.x
            y: q.y
            width: Math.max(80, contentWidth + 20)
            color: e.col
            font.family: Ui.font
            font.pixelSize: e.fs * e.fit
            font.weight: Font.Bold
            selectionColor: Ui.blue
            cursorVisible: true
            onAccepted: e.commit()
            Keys.onEscapePressed: { text = ""; e.txt = false; e.forceActiveFocus() }
            Rectangle { anchors.fill: parent; anchors.margins: -6; color: "transparent"; border.width: 1.5; border.color: "#0a84ff"; radius: 6; z: -1 }
        }

        MouseArea {
            id: cv
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: e.tool === "move" ? (e.hit(e.img(mouseX, mouseY)) >= 0 ? Qt.SizeAllCursor : Qt.ArrowCursor) : e.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
            property point a
            onPressed: (m) => {
                var p = e.img(m.x, m.y)
                a = p
                if (e.txt) { e.commit(); if (e.tool === "text") return }
                e.forceActiveFocus()
                if (e.tool === "move") { e.sel = e.hit(p); if (e.sel >= 0) { dragging.on = true; dragging.dx = 0; dragging.dy = 0 } return }
                if (e.tool === "crop") { e.pend = Qt.rect(Math.max(0, Math.min(e.iw, p.x)), Math.max(0, Math.min(e.ih, p.y)), 0, 0); return }
                if (e.tool === "text") { e.tp = p; e.txt = true; ti.text = ""; ti.forceActiveFocus(); return }
                if (e.tool === "num") { e.push(e.ops.concat([{ k: "num", x: p.x, y: p.y, n: e.nextn(), c: e.col.toString(), sz: e.sz }])); return }
                if (e.tool === "pen" || e.tool === "hl") e.draft = { k: e.tool, pts: [[p.x, p.y]], c: (e.tool === "hl" && Qt.colorEqual(e.col, "#ff3b30") ? "#ffd60a" : e.col.toString()), sz: e.sz }
                else e.draft = { k: e.tool, x: p.x, y: p.y, w: 0, h: 0, c: e.col.toString(), sz: e.sz, f: e.fill }
            }
            onPositionChanged: (m) => {
                if (!pressed) return
                var p = e.img(m.x, m.y)
                if (dragging.on) { dragging.dx = p.x - a.x; dragging.dy = p.y - a.y; return }
                if (e.tool === "crop") {
                    var x0 = Math.max(0, Math.min(a.x, p.x)), y0 = Math.max(0, Math.min(a.y, p.y))
                    e.pend = Qt.rect(x0, y0, Math.min(e.iw, Math.max(a.x, p.x)) - x0, Math.min(e.ih, Math.max(a.y, p.y)) - y0)
                    return
                }
                if (!e.draft) return
                var d = Object.assign({}, e.draft)
                if (d.pts) {
                    var l = d.pts[d.pts.length - 1]
                    if (Math.hypot(p.x - l[0], p.y - l[1]) < Math.max(1, 1.5 / e.fit)) return
                    d.pts = d.pts.concat([[p.x, p.y]])
                } else {
                    d.w = p.x - d.x
                    d.h = p.y - d.y
                    if (m.modifiers & Qt.ShiftModifier) {
                        if (d.k === "line" || d.k === "arrow") { var ang = Math.round(Math.atan2(d.h, d.w) / (Math.PI / 4)) * Math.PI / 4, len = Math.hypot(d.w, d.h); d.w = Math.cos(ang) * len; d.h = Math.sin(ang) * len }
                        else { var s2 = Math.max(Math.abs(d.w), Math.abs(d.h)); d.w = s2 * Math.sign(d.w || 1); d.h = s2 * Math.sign(d.h || 1) }
                    }
                }
                e.draft = d
            }
            onReleased: {
                if (dragging.on) {
                    if (Math.abs(dragging.dx) + Math.abs(dragging.dy) > .5) { var n = e.ops.slice(); n[e.sel] = e.shift(n[e.sel], dragging.dx, dragging.dy); e.push(n) }
                    dragging.on = false
                    return
                }
                if (e.tool === "crop") { if (e.pend.width < 8 || e.pend.height < 8) e.pend = e.crop; return }
                var d = e.draft
                e.draft = null
                if (!d) return
                if (d.pts ? d.pts.length > 1 : Math.hypot(d.w, d.h) > 4) e.push(e.ops.concat([d.pts || d.k === "line" || d.k === "arrow" ? d : e.norm(d)]))
            }
        }
        QtObject { id: dragging; property bool on: false; property real dx: 0; property real dy: 0 }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22
            width: nl.implicitWidth + 32
            height: 36
            radius: 18
            color: "#1f1f23"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .12)
            opacity: 0
            visible: opacity > 0
            Row { id: nl; anchors.centerIn: parent; spacing: 8; Ico { anchors.verticalCenter: parent.verticalCenter; n: "check"; s: 15; w: 2.4; c: Ui.green } T { text: Ui.tr(e.note); font.weight: Font.DemiBold; elide: Text.ElideNone } }
            SequentialAnimation on opacity { id: ping; running: false; NumberAnimation { to: 1; duration: 140 } PauseAnimation { duration: 1600 } NumberAnimation { to: 0; duration: 400 } }
        }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: e.busy ? .25 : 0; Behavior on opacity { NumberAnimation { duration: 100 } } }
    }

    Rectangle {
        id: side
        anchors.right: parent.right
        y: 64
        width: 300
        height: parent.height - 64
        color: "#121215"
        Rectangle { width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, .06) }
        Flickable {
            anchors.fill: parent
            anchors.margins: 18
            anchors.topMargin: 12
            contentHeight: pc.height + 20
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: pc
                width: parent.width
                spacing: 10
                Hd { text: Ui.tr("BACKGROUND") }
                Grid {
                    columns: 7
                    spacing: 7
                    Rectangle {
                        width: 31
                        height: 31
                        radius: 9
                        color: "#1d1d21"
                        border.width: cfg.shotbg < 0 ? 2 : 1
                        border.color: cfg.shotbg < 0 ? "#ffffff" : Qt.rgba(1, 1, 1, .12)
                        Ico { anchors.centerIn: parent; n: "x"; s: 13; c: Ui.dim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.shotbg = -1 }
                    }
                    Repeater {
                        model: e.grads.length + 3
                        Rectangle {
                            required property int index
                            width: 31
                            height: 31
                            radius: 9
                            border.width: cfg.shotbg === index ? 2 : 1
                            border.color: cfg.shotbg === index ? "#ffffff" : Qt.rgba(1, 1, 1, .12)
                            color: index === e.grads.length + 1 ? "#111114" : index === e.grads.length + 2 ? "#f2f2f5" : "#2a2a2e"
                            clip: true
                            Shape {
                                anchors.fill: parent
                                anchors.margins: parent.border.width
                                visible: index < e.grads.length
                                ShapePath {
                                    strokeColor: "transparent"
                                    fillGradient: LinearGradient { x1: 0; y1: 0; x2: 31; y2: 31; GradientStop { position: 0; color: index < e.grads.length ? e.grads[index][0] : "#000" } GradientStop { position: 1; color: index < e.grads.length ? e.grads[index][1] : "#000" } }
                                    PathRectangle { x: 0; y: 0; width: 31; height: 31; radius: 8 }
                                }
                            }
                            Ico { anchors.centerIn: parent; visible: index === e.grads.length; n: "img"; s: 14; c: "#ffffff" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.shotbg = index }
                        }
                    }
                }
                Sl { t: "Padding"; u: Math.round(cfg.shotpad * 100) + "%"; v: cfg.shotpad; hi: .25; onMoved: (x) => cfg.shotpad = Math.round(x * 100) / 100; opacity: cfg.shotbg >= 0 ? 1 : .35; enabled: cfg.shotbg >= 0 }
                Sl { t: "Corners"; u: Math.round(cfg.shotrad * 1000) / 10 + "%"; v: cfg.shotrad; hi: .06; onMoved: (x) => cfg.shotrad = Math.round(x * 1000) / 1000; opacity: cfg.shotbg >= 0 ? 1 : .35; enabled: cfg.shotbg >= 0 }
                Sl { t: "Shadow"; u: Math.round(cfg.shotsh * 100) + "%"; v: cfg.shotsh; onMoved: (x) => cfg.shotsh = Math.round(x * 100) / 100; opacity: cfg.shotbg >= 0 ? 1 : .35; enabled: cfg.shotbg >= 0 }
                Row {
                    spacing: 4
                    opacity: cfg.shotbg >= 0 ? 1 : .35
                    enabled: cfg.shotbg >= 0
                    Repeater {
                        model: ["Auto", "16:9", "4:3", "1:1", "9:16"]
                        Chip { required property string modelData; required property int index; t: modelData; height: 26; pad: 14; fs: 11; bg: "#1d1d21"; sel: cfg.shotasp === index; onTap: cfg.shotasp = index }
                    }
                }
                Item {
                    width: parent.width
                    height: 28
                    T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Window frame"); font.pixelSize: 12 }
                    Tog { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; v: cfg.shotchrome; onFlip: (v) => cfg.shotchrome = v }
                }

                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .06) }
                Item {
                    width: parent.width
                    height: 26
                    Hd { anchors.verticalCenter: parent.verticalCenter; topPadding: 0; text: Ui.tr("WATERMARK") }
                    Tog { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; v: cfg.wmon; onFlip: (v) => cfg.wmon = v }
                }
                Column {
                    width: parent.width
                    spacing: 9
                    opacity: cfg.wmon ? 1 : .35
                    enabled: cfg.wmon
                    Rectangle {
                        width: parent.width
                        height: 32
                        radius: 10
                        color: "#1d1d21"
                        border.width: wn.activeFocus ? 1 : 0
                        border.color: "#0a84ff"
                        TextInput {
                            id: wn
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Ui.fg
                            font.pixelSize: 12
                            clip: true
                            selectByMouse: true
                            maximumLength: 60
                            text: cfg.wmname
                            onTextEdited: cfg.wmname = text
                            T { anchors.verticalCenter: parent.verticalCenter; visible: !wn.text; text: Ui.tr("Your name or handle"); color: Ui.dim; font.pixelSize: 12 }
                        }
                    }
                    Row {
                        spacing: 4
                        Chip { t: "Day"; height: 26; pad: 16; fs: 11; bg: "#1d1d21"; sel: cfg.wmday; onTap: cfg.wmday = !cfg.wmday }
                        Chip { t: "Date"; height: 26; pad: 16; fs: 11; bg: "#1d1d21"; sel: cfg.wmdate; onTap: cfg.wmdate = !cfg.wmdate }
                        Chip { t: "Time"; height: 26; pad: 16; fs: 11; bg: "#1d1d21"; sel: cfg.wmtime; onTap: cfg.wmtime = !cfg.wmtime }
                    }
                    Row {
                        spacing: 10
                        Grid {
                            columns: 2
                            spacing: 4
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    width: 34
                                    height: 24
                                    radius: 6
                                    color: cfg.wmpos === index ? "#0a84ff" : "#1d1d21"
                                    Rectangle { width: 10; height: 4; radius: 2; color: "#ffffff"; opacity: cfg.wmpos === index ? 1 : .5; x: index % 2 ? parent.width - width - 5 : 5; y: index > 1 ? parent.height - height - 5 : 5 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.wmpos = index }
                                }
                            }
                        }
                        Column {
                            spacing: 4
                            Row {
                                spacing: 4
                                Chip { t: "Glass"; height: 24; pad: 14; fs: 11; bg: "#1d1d21"; sel: cfg.wmstyle === 0; onTap: cfg.wmstyle = 0 }
                                Chip { t: "Clean"; height: 24; pad: 14; fs: 11; bg: "#1d1d21"; sel: cfg.wmstyle === 1; onTap: cfg.wmstyle = 1 }
                                Chip { t: "Bold"; height: 24; pad: 14; fs: 11; bg: "#1d1d21"; sel: cfg.wmstyle === 2; onTap: cfg.wmstyle = 2 }
                            }
                            Chip { t: cfg.wmframe ? Ui.tr("On the frame") : Ui.tr("On the image"); height: 24; pad: 14; fs: 11; bg: "#1d1d21"; onTap: cfg.wmframe = !cfg.wmframe }
                        }
                    }
                    Sl { t: "Opacity"; u: Math.round(cfg.wmo * 100) + "%"; v: cfg.wmo; lo: .2; onMoved: (x) => cfg.wmo = Math.round(x * 100) / 100 }
                }

                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, .06) }
                Hd { text: Ui.tr("EXPORT") }
                Row {
                    spacing: 4
                    Repeater {
                        model: ["PNG", "JPG", "WebP", "BMP"]
                        Chip { required property string modelData; required property int index; t: modelData; height: 26; pad: 16; fs: 11; bg: "#1d1d21"; sel: cfg.shotfmt === index; onTap: cfg.shotfmt = index }
                    }
                }
                Sl { visible: cfg.shotfmt === 1 || cfg.shotfmt === 2; t: "Quality"; u: cfg.shotq + "%"; v: cfg.shotq; lo: 40; hi: 100; onMoved: (x) => cfg.shotq = Math.round(x) }
                Row {
                    spacing: 4
                    T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Size"); color: Ui.dim; font.pixelSize: 11; rightPadding: 4 }
                    Repeater {
                        model: [["100%", 1.0], ["75%", .75], ["50%", .5], ["25%", .25]]
                        Chip { required property var modelData; t: modelData[0]; height: 26; pad: 14; fs: 11; bg: "#1d1d21"; sel: Math.abs(cfg.shotscale - modelData[1]) < .01; onTap: cfg.shotscale = modelData[1] }
                    }
                }
                Row {
                    spacing: 4
                    Chip { t: cfg.shotcopy ? Ui.tr("Also copy") : Ui.tr("Don't copy"); height: 26; pad: 16; fs: 11; bg: "#1d1d21"; sel: cfg.shotcopy; c: Ui.green; onTap: cfg.shotcopy = !cfg.shotcopy }
                    Chip { visible: cfg.shotfmt === 0; t: "Smaller PNG"; height: 26; pad: 16; fs: 11; bg: "#1d1d21"; sel: cfg.shotsmall; c: Ui.blue; onTap: cfg.shotsmall = !cfg.shotsmall }
                }
                Rectangle {
                    width: parent.width
                    height: 52
                    radius: 12
                    color: "#1d1d21"
                    Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: "folder"; s: 18; c: Ui.blue }
                    Column {
                        x: 40
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 40 - 70
                        T { text: Ui.tr("Save to"); color: Ui.dim; font.pixelSize: 10 }
                        T { width: parent.width; text: snap.dir; font.pixelSize: 12; elide: Text.ElideMiddle }
                    }
                    Chip { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; t: "Change"; height: 26; pad: 16; fs: 11; bg: "#2a2a2e"; onTap: snap.choose() }
                }
                T { width: parent.width; text: Ui.tr("Shortcuts: V move, C crop, P pen, H highlight, A arrow, L line, R box, O ellipse, T text, N counter, B blur, X pixelate, S spotlight. Hold Shift for straight lines and squares."); color: Ui.faint; font.pixelSize: 10; wrapMode: Text.Wrap; maximumLineCount: 6; elide: Text.ElideNone }
            }
        }
    }
}
