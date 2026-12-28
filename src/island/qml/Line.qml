import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "."
import "pets.js" as Pets

// Screenshots on a cotton line under the island. A new one drops out of the island, hangs in front for a moment
// and takes its place at the left. They swing when they land, when they move and when the pointer brushes past.
Item {
    id: r
    signal gone()
    signal area(var parts)
    signal all()

    property real k: 1                          // the size of the island
    property rect isle: Qt.rect(250, 8, 210, 34)     // the island in this window, before scaling
    property bool up: false                     // the island is at the bottom, so the line hangs above it
    property real mid: w / 2                    // the middle of the line
    property bool lively: cfg.anim
    onMidChanged: seat()
    readonly property real w: width / k
    readonly property real h: height / k

    readonly property real half: 322
    readonly property real peg: up ? isle.y - 196 : isle.y + isle.height + 44
    readonly property real isleSide: up ? isle.y + 3 : isle.y + isle.height - 3
    readonly property int most: 6
    property var shots: []
    property int first: 0
    property real open: 0
    property real dip: 0                        // the weight of a new one pulls the line down, it springs back
    property real dipv: 0
    property bool leaving: false
    property bool wait: false                   // the picture of the new one is still loading
    property real t: 0
    property real quietfor: 0
    property var over: null                     // the photo under the pointer
    property bool dragging: false
    readonly property bool held: hov.hovered || dragging
    readonly property real sag: 13 + Math.min(most, ph.count) * 2.6 + dip

    // The height of the line at x, where the photos hang.
    function rope(x) { const u = Math.max(-1, Math.min(1, (x - mid) / (half * Math.max(.05, open)))); return peg + sag * (1 - u * u) }

    // list: newest first. fresh: the first one has just been taken.
    function hang(list, fresh) {
        leaving = false
        shots = list
        first = 0
        let hero = null
        if (fresh && list.length) {
            for (let i = ph.count - 1; i >= 0; i--) if (ph.get(i).p === list[0].p) ph.remove(i)
            ph.insert(0, { p: list[0].p, u: list[0].u, n: list[0].n, big: lively })
            wait = lively
            if (lively) ready.restart()
        }
        fill()
        out.stop()
        if (lively) { grow.from = open; grow.restart() } else open = 1
        quietfor = 0
        wake()
        parts()
    }
    // Brings the row in step with the list and keeps every photo that stays.
    function fill() {
        const want = shots.slice(first, first + most), keys = want.map(x => x.p)
        for (let i = ph.count - 1; i >= 0; i--) if (keys.indexOf(ph.get(i).p) < 0) ph.remove(i)
        for (let i = 0; i < want.length; i++) {
            let at = -1
            for (let j = 0; j < ph.count; j++) if (ph.get(j).p === want[i].p) { at = j; break }
            if (at < 0) ph.insert(i, { p: want[i].p, u: want[i].u, n: want[i].n, big: false })
            else if (at !== i) ph.move(at, i, 1)
        }
        seat()
    }
    // Where each one belongs. The big one does not take a place until it comes down.
    function seat() {
        let sum = 0, a = []
        for (let i = 0; i < rp.count; i++) { const c = rp.itemAt(i); if (c && !c.big) { a.push(c); sum += c.pw } }
        const space = a.length > 1 ? Math.min(12, (half * 2 - 62 - sum) / (a.length - 1)) : 0
        let x = mid - (sum + space * (a.length - 1)) / 2
        for (const c of a) { c.goal = x + c.pw / 2; if (c.show < .1) { c.px = c.goal; c.vx = 0 } x += c.pw + space }
        wake()
    }
    function drop(p) {
        shots = shots.filter(x => x.p !== p)
        first = Math.max(0, Math.min(first, shots.length - 1))
        over = null
        fill()
        if (!shots.length) leave()
    }
    function page(d) { first = Math.max(0, Math.min(shots.length - 1, first + d * most)); over = null; fill(); quietfor = 0; for (let i = 0; i < rp.count; i++) rp.itemAt(i).av += d * 1.2; Qt.callLater(parts) }
    function leave() {
        if (leaving) return
        leaving = true
        over = null
        if (lively) { grow.stop(); out.restart() } else { open = 0; gone() }
    }
    function wake() { still = false }
    property bool still: false

    // The window lets clicks through everywhere else.
    function parts() {
        const a = [], q = (x, y, ww, hh) => a.push([x * k, y * k, ww * k, hh * k])
        let l = mid - 30, e = mid + 30, big = false, low = peg + sag
        for (let i = 0; i < rp.count; i++) {
            const c = rp.itemAt(i)
            if (!c) continue
            if (c.big || c.flying) big = true
            l = Math.min(l, c.goal - c.pw / 2); e = Math.max(e, c.goal + c.pw / 2)
            low = Math.max(low, rope(c.goal) + c.phh)
        }
        if (open < 1 || big || leaving) { area([]); return }
        q(l - 22, peg - 34, e - l + 44, low - peg + 74)
        q(mid - half - 8, peg - 8, half * 2 + 16, sag + 16)
        const y0 = Math.min(isleSide, peg) - 4, y1 = Math.max(isleSide, peg) + 4
        // The threads, in short steps so that little is covered.
        for (const s of [-1, 1]) for (let i = 0; i < 8; i++) {
            const x0 = s < 0 ? isle.x + 14 : isle.x + isle.width - 14, x1 = mid + s * half
            const ax = x0 + (x1 - x0) * i / 8, bx = x0 + (x1 - x0) * (i + 1) / 8
            q(Math.min(ax, bx) - 3, y0, Math.abs(bx - ax) + 6, y1 - y0)
        }
        if (more.visible) q(more.x - 6, more.y - 6, more.width + 12, more.height + 12)
        if (prev.visible) q(prev.x - 4, prev.y - 4, prev.width + 8, prev.height + 8)
        if (next.visible) q(next.x - 4, next.y - 4, next.width + 8, next.height + 8)
        area(a)
    }

    ListModel { id: ph }
    NumberAnimation { id: grow; target: r; property: "open"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: .7; onFinished: r.parts() }
    SequentialAnimation {
        id: out
        ScriptAction { script: r.parts() }
        NumberAnimation { target: r; property: "open"; to: 0; duration: 300; easing.type: Easing.InCubic }
        ScriptAction { script: r.gone() }
    }
    Timer { id: ready; interval: 700; onTriggered: r.wait = false }
    Timer {
        interval: 200
        repeat: true
        running: r.visible && !r.leaving && r.open >= 1
        onTriggered: { if (r.held) { r.quietfor = 0; return } r.quietfor += .2; if (r.quietfor >= Math.max(2, cfg.linefor)) r.leave() }
    }

    FrameAnimation {
        running: r.visible && !r.still
        onTriggered: {
            const dt = Math.min(.033, frameTime)
            r.t += dt
            let live = r.open < 1 || r.leaving || r.wait
            r.dipv += (-r.dip * 190 - r.dipv * 11) * dt
            r.dip += r.dipv * dt
            if (Math.abs(r.dip) + Math.abs(r.dipv) > .06) live = true
            for (let i = 0; i < rp.count; i++) { const c = rp.itemAt(i); if (c && c.step(dt)) live = true }
            if (sit.item && sit.item.step(dt)) live = true
            if (!live) r.still = true
        }
    }

    Item {
        id: stage
        width: r.w
        height: r.h
        scale: r.k
        transformOrigin: Item.TopLeft
        opacity: Math.min(1, r.open * 2.2)

        HoverHandler {
            id: hov
            property point last
            onPointChanged: {
                const p = point.position, dx = p.x - last.x
                last = p
                if (!hovered || Math.abs(dx) > 80 || r.dragging) return
                let hit = null
                for (let i = 0; i < rp.count; i++) {
                    const c = rp.itemAt(i)
                    if (!c || c.big || c.flying) continue
                    const y = r.rope(c.px)
                    if (Math.abs(p.x - c.px) < c.pw / 2 + 2 && p.y > y - 10 && p.y < y + c.phh + (c === r.over ? 46 : 4)) hit = c
                }
                if (hit && r.lively && p.y < r.rope(hit.px) + hit.phh && Math.abs(dx) > .5) { hit.av = Math.max(-2.4, Math.min(2.4, hit.av - dx * .09)); r.wake() }
                if (hit !== r.over && !(bar.hot && hit === null)) r.over = hit
            }
            onHoveredChanged: if (!hovered) r.over = null
        }

        // Two threads from the island to the pins
        Shape {
            preferredRendererType: Shape.CurveRenderer
            anchors.fill: parent
            component Thread: ShapePath {
                id: th
                property int s: -1
                readonly property real ex: r.mid + s * r.half * r.open
                strokeColor: "#c8dccfb2"
                strokeWidth: 1.1
                fillColor: "transparent"
                startX: s < 0 ? r.isle.x + Math.min(18, r.isle.width / 4) : r.isle.x + r.isle.width - Math.min(18, r.isle.width / 4)
                startY: r.isleSide
                PathQuad { x: th.ex; y: r.peg; controlX: (th.startX + th.ex) / 2 + th.s * 8; controlY: (r.isleSide + r.peg) / 2 + 7 }
            }
            Thread { s: -1 }
            Thread { s: 1 }
        }
        // The line: a soft shadow, the cotton, and its twist
        Shape {
            preferredRendererType: Shape.CurveRenderer
            anchors.fill: parent
            component Rope: ShapePath {
                id: ro
                property real lower: 0
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: r.mid - r.half * r.open
                startY: r.peg + lower
                PathQuad { x: r.mid + r.half * r.open; y: r.peg + ro.lower; controlX: r.mid; controlY: r.peg + ro.lower + r.sag * 2 }
            }
            Rope { lower: 2; strokeColor: "#50000000"; strokeWidth: 3.4 }
            Rope { strokeColor: "#b89f72"; strokeWidth: 3 }
            Rope { strokeColor: "#f1e6cc"; strokeWidth: 2.1 }
            Rope { strokeColor: "#a08a72"; strokeWidth: 2.1; strokeStyle: ShapePath.DashLine; dashPattern: [.45, 1.9]; capStyle: ShapePath.FlatCap }
        }
        Repeater {
            model: 2
            Rectangle {
                required property int index
                x: r.mid + (index ? 1 : -1) * r.half * r.open - 4
                y: r.peg - 4
                width: 8
                height: 8
                radius: 4
                gradient: Gradient { GradientStop { position: 0; color: "#ffe3a3" } GradientStop { position: .55; color: "#d9a441" } GradientStop { position: 1; color: "#8f6420" } }
                border.width: .6
                border.color: "#7a5519"
            }
        }

        Repeater {
            id: rp
            model: ph
            onItemRemoved: Qt.callLater(r.seat)
            Item {
                id: c
                required property string p
                required property string u
                required property string n
                required property bool big
                required property int index
                property real ratio: im.status === Image.Ready && im.implicitHeight > 0 ? im.implicitWidth / im.implicitHeight : 1.6
                readonly property real iw: Math.max(40, Math.min(90, 54 * ratio))
                readonly property real ih: Math.max(34, Math.min(66, iw / ratio))
                readonly property real pw: iw + 8
                readonly property real phh: ih + 21
                property real goal: r.mid
                property real px: r.mid
                property real vx: 0
                property real a: 0          // swing, in radians
                property real av: 0
                property real life: 0       // how long the big one has been there
                property real f: big ? 0 : 1    // 0 hangs big in front, 1 is in its place
                property bool flying: false
                property real show: 0
                readonly property bool lit: r.over === c && !r.dragging
                onIwChanged: { r.seat(); Qt.callLater(r.parts) }

                function step(dt) {
                    let live = false
                    if (big) {
                        if (r.wait && im.status === Image.Ready) r.wait = false
                        if (r.wait) return true
                        life += dt
                        if (life - dt < .34 && life >= .34) { r.dipv += 120; av += .9; for (let i = 0; i < rp.count; i++) if (i !== index) rp.itemAt(i).av += (rp.itemAt(i).px < r.mid ? 1 : -1) * .55 }
                        if (life > 1.35) { flying = true; ph.setProperty(index, "big", false); f = 0; show = 1; px = r.mid; r.seat() }
                        live = true
                    }
                    if (flying) {
                        f = Math.min(1, f + dt / .62)
                        if (f >= 1) { flying = false; av += .7; r.dipv += 45; Qt.callLater(r.parts) }
                        live = true
                    }
                    if (!big && show < 1) { show = Math.min(1, show + dt * 5); live = true }
                    if (!big) {
                        const acc = (goal - px) * 130 - vx * 21
                        vx += acc * dt
                        px += vx * dt
                        av += Math.max(-9, Math.min(9, acc * .004)) * dt
                        if (Math.abs(goal - px) + Math.abs(vx) > .08) live = true; else { px = goal; vx = 0 }
                    }
                    av += (-Math.sin(a) * 72 - av * (big ? 3.4 : 2.7)) * dt
                    a += av * dt
                    if (Math.abs(a) + Math.abs(av) > .004) live = true; else { a = 0; av = 0 }
                    return live
                }
                // It falls out of the island, then rests in front of the others.
                readonly property real fall: Math.min(1, life / .42)
                readonly property real drop: 1 - Math.pow(1 - fall, 3) * Math.cos(fall * 5)
                readonly property real ease: f < .5 ? 4 * f * f * f : 1 - Math.pow(-2 * f + 2, 3) / 2
                readonly property real bx: r.mid
                readonly property real bs: 1 + 1.15 * (1 - ease)
                readonly property real from: r.isleSide - 20
                readonly property real rest: r.up ? r.peg + r.sag - 34 : r.peg + r.sag + 22
                x: (big || flying ? bx + (px - bx) * ease : r.mid + (px - r.mid) * Math.min(1, r.open)) - pw / 2
                y: big ? from + (rest - from) * drop : flying ? rest + (r.rope(px) - rest) * ease : r.rope(r.mid + (px - r.mid) * Math.min(1, r.open))
                z: big || flying ? 20 : lit ? 10 : 0
                width: pw
                height: phh
                opacity: big ? (r.wait ? 0 : Math.min(1, life * 6)) : show
                transform: [
                    Scale { origin.x: c.pw / 2; origin.y: 0; xScale: c.big ? c.bs * (.3 + .7 * Math.min(1, c.drop)) : c.flying ? c.bs : .75 + .25 * c.show; yScale: xScale },
                    Rotation { origin.x: c.pw / 2; origin.y: 0; angle: c.a * 57.3 }
                ]

                RectangularShadow { x: 0; y: 9; width: c.pw; height: c.ih + 13; radius: 3; blur: 12; offset.y: 4; color: "#000000"; opacity: .42 }
                Rectangle {
                    id: card
                    y: 8
                    width: c.pw
                    height: c.ih + 13
                    radius: 2.5
                    antialiasing: true
                    gradient: Gradient { GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: "#efe9dc" } }
                    scale: c.lit ? 1.07 : 1
                    transformOrigin: Item.Top
                    Behavior on scale { enabled: r.lively; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Rectangle { x: 4; y: 4; width: c.iw; height: c.ih; color: "#1a1a1d" }
                    Image {
                        id: im
                        x: 4
                        y: 4
                        width: c.iw
                        height: c.ih
                        source: c.u
                        asynchronous: true
                        cache: false
                        autoTransform: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(520, 520)
                        antialiasing: true
                        mipmap: true
                        // A file that is not there any more leaves the line.
                        onStatusChanged: if (status === Image.Error) { snap.lost(c.p); Qt.callLater(r.drop, c.p) }
                    }
                    Drag.active: dh.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.mimeData: ({ "text/uri-list": c.u })
                    DragHandler { id: dh; target: null; enabled: !c.big && !c.flying; onActiveChanged: r.dragging = active }
                    TapHandler { enabled: !c.big && !c.flying; onTapped: { snap.reopen(c.p); r.leave() } }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                // The wooden peg
                Item {
                    x: c.pw / 2 - 5
                    y: -6
                    width: 10
                    height: 23
                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            x: index * 5.2
                            width: 4.8
                            height: 23
                            radius: 1.6
                            antialiasing: true
                            rotation: index ? 1.6 : -1.6
                            gradient: Gradient { GradientStop { position: 0; color: "#efc592" } GradientStop { position: .5; color: "#d6a067" } GradientStop { position: 1; color: "#b47c46" } }
                            border.width: .5
                            border.color: "#8d5f33"
                        }
                    }
                    Rectangle { x: -1; y: 8.5; width: 12; height: 4.6; radius: 1.6; antialiasing: true; gradient: Gradient { GradientStop { position: 0; color: "#f2f3f5" } GradientStop { position: .5; color: "#9ea3aa" } GradientStop { position: 1; color: "#6c7178" } } }
                }
            }
        }

        // Your pet comes down to look
        Loader {
            id: sit
            active: cfg.wpet && pet.has && !pet.out && !r.up
            z: 12
            sourceComponent: Item {
                id: s
                property real life: 0
                readonly property real at: r.mid + 58
                readonly property real g: Math.max(0, Math.min(1, (life - .7) / .5))
                readonly property real b: g < 1 ? g * g : 1
                function step(dt) { if (life > 1.6) return false; const o = life; life += dt; if (o < 1.2 && life >= 1.2) { r.dipv += 70; for (let i = 0; i < rp.count; i++) { const c = rp.itemAt(i); c.av += c.px < at ? .35 : -.35 } } return true }
                x: at - 24
                y: r.isleSide - 40 + (r.rope(at) - 43 - r.isleSide + 40) * b
                width: 48
                height: 48
                opacity: Math.min(1, g * 5)
                Pet { anchors.fill: parent; kind: pet.kind; colour: pet.colour; baby: pet.baby; wear: pet.wear; dye: Pets.dyes[pet.dye_] || Pets.dyes[0]; act: s.g < 1 ? "held" : "sit"; seen: hov.hovered; eye: Qt.point((hov.point.position.x - s.at) / 90, -(hov.point.position.y - s.y - 20) / 90); live: r.visible && s.g > 0 }
            }
        }

        // What to do with the one under the pointer
        Rectangle {
            id: bar
            readonly property bool hot: bh.hovered
            property var of: null
            property real cx: 0
            property real cy: 0
            Connections { target: r; function onOverChanged() { if (r.over) { bar.of = r.over; bar.cx = r.over.goal; bar.cy = r.rope(r.over.goal) + r.over.phh + 7 } } }
            z: 30
            x: Math.max(4, Math.min(r.w - width - 4, cx - width / 2))
            y: cy + (r.over ? 0 : -5)
            width: brow.width + 6
            height: 30
            radius: 15
            color: "#f0141416"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .12)
            opacity: r.over && !r.dragging ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { enabled: r.lively; NumberAnimation { duration: 130 } }
            Behavior on y { enabled: r.lively && bar.visible; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            HoverHandler { id: bh }
            Row {
                id: brow
                x: 3
                y: 3
                spacing: 1
                Btn { objectName: "lineCopy"; n: did ? "check" : "copy"; property bool did: false; s: 24; i: 12; c: did ? Ui.green : Ui.fg; onTap: if (bar.of) { snap.lift(bar.of.p); did = true; tick.restart() } Timer { id: tick; interval: 1200; onTriggered: parent.did = false } }
                Btn { objectName: "lineEdit"; n: "pen"; s: 24; i: 12; onTap: if (bar.of) { snap.reopen(bar.of.p); r.leave() } }
                Btn { objectName: "lineShow"; n: "folder"; s: 24; i: 12; onTap: if (bar.of) { snap.show(bar.of.p); r.leave() } }
                Btn { objectName: "lineBin"; n: "trash"; s: 24; i: 12; c: "#ff6961"; onTap: if (bar.of) { const p = bar.of.p; snap.trash(p); r.drop(p) } }
            }
        }

        component Pill: Rectangle {
            id: pl
            property string t
            property string n
            signal tap()
            width: t ? lt.implicitWidth + 24 : 26
            height: 26
            radius: 13
            z: 5
            color: pm.containsMouse ? "#f02a2a2e" : "#e0141416"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .14)
            Behavior on color { enabled: r.lively; ColorAnimation { duration: 120 } }
            T { id: lt; visible: !!pl.t; anchors.centerIn: parent; text: pl.t; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
            Ico { visible: !!pl.n; anchors.centerIn: parent; n: pl.n; s: 12; w: 2.2; c: Ui.fg }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pl.tap() }
        }
        Pill { id: more; objectName: "lineAll"; t: Ui.tr("See all"); x: r.mid + r.half - width; y: r.up ? r.peg - 40 : r.peg + 108; opacity: Math.max(0, Math.min(1, (r.t - 1.2) * 3)); visible: r.shots.length > 0; onTap: { r.all(); r.leave() } }
        Pill { id: next; objectName: "lineNext"; n: "right"; x: r.mid + r.half + 10; y: r.peg + 10; visible: r.shots.length > r.first + r.most; onTap: r.page(1) }
        Pill { id: prev; objectName: "linePrev"; n: "left"; x: r.mid - r.half - 10 - width; y: r.peg + 10; visible: r.first > 0; onTap: r.page(-1) }
    }
}
