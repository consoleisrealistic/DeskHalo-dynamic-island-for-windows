import QtQuick
import QtQuick.Effects
import "."
import "pets.js" as Pets

// The room the pet lives in: it walks, eats, plays and sleeps here, and can be picked up and carried out of the island.
Item {
    id: r
    property bool live: visible
    property real rad: 22
    readonly property real floor: height * .855
    readonly property real box: height * .56
    property real pos: pet.x             // 0..1 across the room
    property real goal: pet.x
    property real pace: .2               // rooms a second
    property int dir: 1
    property real clock: 0
    property real now: Date.now()
    readonly property real hr: { const d = new Date(r.now); return d.getHours() + d.getMinutes() / 60 }
    readonly property real night: Math.max(0, Math.min(1, r.hr > 12 ? (r.hr - 18.6) / 1.0 : (6.6 - r.hr) / 1.0))
    readonly property real dusk: Math.max(0, 1 - Math.min(Math.abs(r.hr - 18.4), Math.abs(r.hr - 6.7)) / 1.1)
    readonly property bool still: pet.out
    readonly property bool playing: pet.act === "play"
    readonly property bool wheeling: pet.act === "wheel" || playing && pet.arg === "wheel"
    readonly property bool inwheel: wheeling && Math.abs(r.pos - .25) < .02
    property real wheel: 0
    property point mouse: Qt.point(-1, -1)
    property bool carried: false
    signal gone()
    clip: true
    Timer { interval: 30000; repeat: true; running: r.live; onTriggered: r.now = Date.now() }

    function headX() { return who.x + who.width / 2 }
    function follow() {
        const a = pet.act
        const g = a === "walk" ? pet.x : a === "sleep" ? .77 : a === "wheel" || a === "play" && pet.arg === "wheel" ? .25 : r.pos
        const d = Math.abs(g - r.pos)
        r.pace = Math.max(.12, a === "walk" ? d / Math.max(.6, pet.long_ - .25) : a === "sleep" ? 9 : .4)
        r.goal = g
        if (a === "sleep" && !r.shown) { r.pos = .77 }
        r.shown = true
        if (a === "eat") { food.pic = parseInt(pet.arg); food.eaten = 0; food.dropk = 0; eat.duration = Math.max(1, pet.long_ - .9) * 1000; eat.restart(); fall.restart() }
        if (a === "play" && pet.arg === "ball") { ball.bx = r.pos < .5 ? .7 : .3; ball.by = .75; ball.vx = 0; ball.vy = 0 }
    }
    property bool shown: false
    Component.onCompleted: { r.pos = pet.x; follow() }
    Connections {
        target: pet
        function onMoved() { r.follow() }
        function onCue(k, v) {
            if (k === "heart") r.puff("heart", r.headX() + (Math.random() - .5) * 70, who.y + who.height * .22)
            else if (k === "dream") r.puff("heart", r.headX() + 30, who.y + who.height * .4)
            else if (k === "level") for (let i = 0; i < 14; i++) r.puff("star", r.headX() + (Math.random() - .5) * 150, who.y + Math.random() * 90)
        }
    }

    Component {
        id: bit
        Item {
            id: b
            property string k
            property real dx: (Math.random() - .5) * 46
            z: 20
            Ico { visible: b.k === "heart" || b.k === "star"; anchors.centerIn: parent; n: b.k === "heart" ? "love" : "bolt"; s: b.k === "heart" ? 20 : 15; c: b.k === "heart" ? "#ff5f86" : ["#ffd23f", "#ff8fc7", "#7fd0ff"][Math.floor(Math.random() * 3)] }
            Text { visible: b.k === "z"; anchors.centerIn: parent; text: "z"; color: "#ffffff"; style: Text.Outline; styleColor: Qt.rgba(.2, .2, .4, .35); font.pixelSize: 22; font.weight: Font.Bold; font.family: Ui.font }
            ParallelAnimation {
                running: true
                onFinished: b.destroy()
                NumberAnimation { target: b; property: "y"; to: b.y - 74; duration: b.k === "z" ? 2600 : 1300; easing.type: Easing.OutCubic }
                NumberAnimation { target: b; property: "x"; to: b.x + b.dx; duration: b.k === "z" ? 2600 : 1300; easing.type: Easing.InOutSine }
                NumberAnimation { target: b; property: "scale"; from: .3; to: 1.1; duration: 420; easing.type: Easing.OutBack }
                SequentialAnimation { PauseAnimation { duration: b.k === "z" ? 1500 : 700 } NumberAnimation { target: b; property: "opacity"; to: 0; duration: b.k === "z" ? 1100 : 600 } }
            }
        }
    }
    function puff(k, x, y) { bit.createObject(r, { k: k, x: x, y: y }) }
    Timer { interval: 1700; repeat: true; running: r.live && pet.act === "sleep" && !r.still; onTriggered: r.puff("z", who.x + who.width * .72, who.y + who.height * .5) }

    FrameAnimation {
        running: r.live && !r.still
        onTriggered: {
            const dt = Math.min(.05, frameTime)
            r.clock += dt
            if (r.inwheel) { r.wheel -= dt * 4.6; den.t = r.clock; kept.scheduleUpdate() }
            if (r.carried) return
            // The ball rolls and bounces on its own
            if (ball.visible) {
                ball.vy -= 2.6 * dt; ball.by += ball.vy * dt; ball.bx += ball.vx * dt
                if (ball.by < 0) { ball.by = 0; ball.vy = Math.abs(ball.vy) > .22 ? -ball.vy * .6 : 0; ball.vx *= .86 }
                if (ball.by === 0) ball.vx *= Math.exp(-dt * .7)
                if (ball.bx < .06) { ball.bx = .06; ball.vx = Math.abs(ball.vx) } else if (ball.bx > .94) { ball.bx = .94; ball.vx = -Math.abs(ball.vx) }
                ball.spin -= ball.vx * dt * r.width / 15
                const d = ball.bx - r.pos
                r.pace = .52
                if (Math.abs(d) > .10) r.goal = ball.bx - Math.sign(d) * .07
                else if (ball.by < .10 && r.clock > ball.hit) { ball.hit = r.clock + .7; ball.vx = (Math.random() < .3 ? -1 : 1) * (r.pos > .75 ? -1 : r.pos < .25 ? 1 : Math.sign(d) || 1) * (.35 + Math.random() * .35); ball.vy = .8 + Math.random() * .55; who.lift = .16; pet.pop() }
            } else if (r.playing && pet.arg === "dig") {
                r.pace = .95
                if (Math.abs(r.goal - r.pos) < .02) r.goal = r.pos > .5 ? .14 : .86
            } else if (r.playing && pet.arg === "roll") {
                r.pace = .30
                if (Math.abs(r.goal - r.pos) < .02) r.goal = r.pos > .5 ? .2 : .8
            } else if (r.playing && pet.arg === "feather") {
                r.pace = .42
                const fx = feather.cx / r.width
                if (Math.abs(fx - r.pos) > .16) r.goal = Math.max(.12, Math.min(.88, fx))
                else if (Math.abs(fx - r.pos) < .05) r.goal = r.pos
            }
            const d = r.goal - r.pos
            if (Math.abs(d) > .004) {
                r.dir = d > 0 ? 1 : -1
                r.pos += r.dir * Math.min(Math.abs(d), r.pace * dt)
                if (Math.abs(r.goal - r.pos) <= .004) { r.pos = r.goal; pet.at(r.pos) }
            }
        }
    }

    // The room changes slowly, so its picture is kept and drawn again only 15 times a second, or with every turn of the wheel.
    ShaderEffectSource {
        id: kept
        anchors.fill: parent
        sourceItem: den
        hideSource: true
        live: false
        textureSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
        Timer { interval: 66; repeat: true; running: r.live && !r.inwheel; onTriggered: { den.t = r.clock; kept.scheduleUpdate() } }
    }
    ShaderEffect {
        id: den
        anchors.fill: parent
        onKindChanged: kept.scheduleUpdate()
        property real kind: pet.kind
        property real px: 1.5 / Math.max(32, height * Screen.devicePixelRatio)
        property real t: 0
        property real night: r.night
        property real dusk: r.dusk
        property real wheel: r.wheel
        property real wide: width / Math.max(1, height)
        property vector4d pe: Qt.vector4d(2 * r.rad / Math.max(1, height), 0, 0, 0)
        fragmentShader: Qt.resolvedUrl("fx/den.frag.qsb")
    }

    // The soft shade under it
    Rectangle {
        visible: !r.still && !r.inwheel
        readonly property real k: Math.max(0, 1 - who.high / 160)
        x: who.x + who.width / 2 - width / 2 + (who.sleepv * -.02 * who.width)
        y: r.floor - height / 2 - 2
        width: r.box * (.52 + .14 * who.sleepv) * (.6 + .4 * k)
        height: 15
        radius: 8
        color: "#20142a"
        opacity: .30 * k
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 16 }
    }

    Treat {
        id: ball
        property real bx: .7
        property real by: 0
        property real vx: 0
        property real vy: 0
        property real hit: 0
        visible: r.playing && pet.arg === "ball" && !r.still
        pic: 13
        cw: "#ff6b7d"
        width: 40; height: 40
        x: bx * r.width - width / 2
        y: r.floor - 17 - height / 2 - by * r.height * .7
        z: 6
    }

    Pet {
        id: who
        objectName: "petWho"
        readonly property real k: r.inwheel ? .60 : 1
        property real high: 0          // held in the air
        property real cx: 0
        width: r.box * k
        height: width
        x: r.carried ? cx : r.pos * r.width - width / 2
        y: (r.inwheel ? r.height * .648 : r.floor) - height * .93 - high
        z: 5
        visible: !r.still
        live: r.live && !r.still
        kind: pet.kind
        colour: pet.colour
        baby: pet.baby
        wear: pet.wear
        dye: Pets.dyes[pet.dye_] || Pets.dyes[0]
        act: r.carried ? "held" : pet.act
        arg: pet.arg
        dir: r.dir
        moving: !r.carried && Math.abs(r.goal - r.pos) > .004 && !(r.playing && pet.arg === "roll")
        speed: Math.min(2.4, r.pace / .2)
        night: r.night
        bowl: food.pic === 0 || food.pic === 3 || food.pic === 12
        seen: hov.hovered && !r.carried
        eye: Qt.point((r.mouse.x - (x + width / 2)) / 110, -(r.mouse.y - (y + height * .4)) / 110)
        rotation: r.playing && pet.arg === "roll" && !r.carried ? (r.pos * 1080) % 360 : 0
        transformOrigin: Item.Center
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        NumberAnimation { id: land; target: who; property: "high"; to: 0; duration: 420; easing.type: Easing.OutBounce }
    }

    Treat {
        id: food
        property real dropk: 0
        readonly property bool held: who.kind >= 2 && !who.bowl
        visible: pet.act === "eat" && !r.still
        z: held ? 7 : 6
        width: held ? (pic === 9 ? 38 : 46) : who.bowl ? 74 : 54
        height: width
        cw: ["#ff8f8f", "#5aa9ff", "#6cc27a", "#b795f2"][pet.kind]
        x: r.pos * r.width - width / 2 + (held ? 0 : r.dir * r.box * .30)
        y: held ? who.y + who.height * .555 - (1 - dropk) * 60 : r.floor - height * (who.bowl ? .80 : .74) - (1 - dropk) * 90 + 6
        opacity: Math.min(1, dropk * 3) * (eaten > .97 && !who.bowl ? 0 : 1)
        NumberAnimation { id: fall; target: food; property: "dropk"; from: 0; to: 1; duration: 520; easing.type: Easing.OutBounce }
        SequentialAnimation { id: eat; property int duration: 5000; PauseAnimation { duration: 650 } NumberAnimation { target: food; property: "eaten"; from: 0; to: 1; duration: eat.duration } }
    }

    Treat {
        id: feather
        readonly property bool mine: hov.hovered
        property real cx: r.width * (.5 + .3 * Math.sin(r.clock * .9))
        property real cy: r.height * (.36 + .10 * Math.sin(r.clock * 2.3))
        Binding on cx { when: feather.mine; value: r.mouse.x }
        Binding on cy { when: feather.mine; value: r.mouse.y }
        visible: r.playing && pet.arg === "feather" && !r.still
        pic: 15
        cw: "#ff7eb0"
        width: 74; height: 74
        x: cx - width / 2
        y: Math.min(r.floor - 60, cy) - height / 2
        rotation: Math.sin(r.clock * 5) * 14
        z: 8
    }

    // What it says
    Rectangle {
        id: bub
        visible: opacity > 0
        opacity: pet.say !== "" && !r.still ? 1 : 0
        scale: opacity > 0 && pet.say !== "" ? 1 : .8
        transformOrigin: Item.Bottom
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        x: Math.max(8, Math.min(r.width - width - 8, who.x + who.width / 2 - width / 2))
        y: Math.max(8, who.y + who.height * .02 - height)
        z: 12
        width: bt.implicitWidth + 24
        height: 30
        radius: 15
        color: "#ffffff"
        Rectangle { width: 10; height: 10; rotation: 45; color: "#ffffff"; radius: 2; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 6 }
        T { id: bt; property string last: ""; Binding on last { when: pet.say !== ""; value: pet.say } anchors.centerIn: parent; text: Ui.tr(last); color: "#26202c"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
    }

    HoverHandler { id: hov; onPointChanged: r.mouse = Qt.point(point.position.x, point.position.y) }
    MouseArea {
        id: hand
        objectName: "petHand"
        anchors.fill: parent
        z: 10
        hoverEnabled: true
        enabled: !r.still
        property real rub: 0
        property point last
        property point from
        property bool out: false
        readonly property bool over: mouseX > who.x + who.width * .16 && mouseX < who.x + who.width * .84 && mouseY > who.y + who.height * .10 && mouseY < who.y + who.height
        cursorShape: r.carried ? Qt.ClosedHandCursor : over ? Qt.OpenHandCursor : Qt.ArrowCursor
        onPressed: (e) => { from = Qt.point(e.x, e.y); last = from; e.accepted = true; out = false; if (!over && r.playing && pet.arg === "ball") { ball.vx = (e.x / r.width - ball.bx) * 1.6; ball.vy = 1.15 } }
        onPositionChanged: (e) => {
            const d = Math.abs(e.x - last.x) + Math.abs(e.y - last.y)
            if (!pressed) {
                // A hand that moves over the coat
                if (over && pet.act !== "eat") { rub += Math.min(30, d); if (rub > 46) { rub = 0; pet.stroke() } }
                last = Qt.point(e.x, e.y)
                return
            }
            if (!r.carried && (Math.abs(e.x - from.x) + Math.abs(e.y - from.y)) > 12 && from.x > who.x && from.x < who.x + who.width && from.y > who.y) {
                r.carried = true
                root.hold = true
                land.stop()
                pet.grabbed()
            }
            if (!r.carried) return
            const g = mapToGlobal(e.x, e.y)
            const inside = e.x > -14 && e.y > -30 && e.x < r.width + 14 && e.y < r.height + 14
            if (out || !inside) { out = true; pet.carry(g.x, g.y) }
            else { who.cx = e.x - who.width / 2; who.high = Math.max(0, r.floor - e.y - who.height * .5) }
        }
        onReleased: (e) => {
            if (!r.carried) { if (over && Math.abs(e.x - from.x) + Math.abs(e.y - from.y) < 12) pet.stroke(); return }
            r.carried = false
            root.hold = false
            const g = mapToGlobal(e.x, e.y)
            if (out) { pet.drop(g.x, g.y); who.high = 0 }
            else { r.pos = Math.max(.1, Math.min(.9, e.x / r.width)); r.goal = r.pos; pet.at(r.pos); land.restart(); pet.freed(); if (pet.asleep) Qt.callLater(r.follow) }
        }
        onCanceled: { r.carried = false; root.hold = false; who.high = 0 }
    }

    // While it is out
    Rectangle {
        anchors.centerIn: parent
        visible: r.still
        width: ot.width + 40
        height: 108
        radius: 22
        color: Qt.rgba(.06, .05, .09, .78)
        Column {
            id: ot
            anchors.centerIn: parent
            spacing: 10
            T { anchors.horizontalCenter: parent.horizontalCenter; text: pet.name + Ui.tr(" is out on your desktop"); font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideNone }
            Chip { objectName: "petBack"; anchors.horizontalCenter: parent.horizontalCenter; height: 34; pad: 34; t: "Call back"; sel: true; c: "#ffffff"; onTap: pet.home() }
        }
    }
}
