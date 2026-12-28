import QtQuick
import QtQuick.Window
import QtQuick.Effects
import "."
import "pets.js" as Pets

// The pet outside the island. Its window is only as big as itself and walks with it.
Item {
    id: r
    width: Math.round(190 * cfg.petsize)
    height: Math.round(236 * cfg.petsize)
    property rect area: Qt.rect(0, 0, 0, 0)
    property bool carried: false
    property bool mine: false        // held by the mouse in this window
    readonly property bool held: carried || mine
    property int dir: 1
    property real togo: 0            // pixels still to walk
    property real vx: 60
    property real vy: 0
    property real clock: 0
    property real fx: 0
    readonly property var win: Window.window
    readonly property bool falling: cfg.petfloor && !held && area.height > 0 && win && win.y + height < area.y + area.height - 1

    // Where the window takes the mouse. Around the pet a click goes to what is behind it: [x, y, width, height, round].
    // While it is held or falls that is all of it.
    signal zone(var parts)
    property int bits: 0
    readonly property var parts: {
        if (held || falling) return []
        const u = width / 190, a = [], add = (x, y, w, h, o) => a.push([x * u, y * u, w * u, h * u, o])
        const top = pet.act === "sleep" ? 94 : pet.wear ? 34 : 60
        add(10, top, 170, 2 * (166 - top), true)
        // Sitting still it is narrow, on the move the tail and the bowl reach out.
        const wide = who.moving || ["walk", "eat", "play"].indexOf(who.act) >= 0
        add(wide ? 2 : 20, 122, wide ? 186 : 150, 114, false)
        if (pet.act === "sleep") add(60, 30, 70, 100, false)
        else if (bits > 0) add(30, 26, 130, 100, false)
        if (bar.visible) a.push([bar.x - 4, 0, bar.width + 8, 130 * u, false])
        if (bub.visible) a.push([bub.x - 1, bub.y - 1, bub.width + 2, bub.height + 2, false])
        return a
    }
    onPartsChanged: zone(parts)

    function follow() {
        const a = pet.act
        r.fx = r.win ? r.win.x : 0
        if (a === "walk") {
            const way = Math.max(60, 420 * Math.abs(pet.x - .5) + 50)
            r.go((pet.x < .5 ? -1 : 1) * way, Math.max(.8, pet.long_ - .2))
        } else if (a === "play") r.go((Math.random() < .5 ? -1 : 1) * 260, 1.4)
        else r.togo = 0
    }
    // A walk that would leave the screen turns round.
    function go(px, secs) {
        if (r.area.width > 0) { const x = r.fx + px; if (x < r.area.x || x > r.area.x + r.area.width - r.width) px = -px }
        r.dir = px < 0 ? -1 : 1
        r.vx = Math.abs(px) / secs
        r.togo = Math.abs(px)
    }
    Component.onCompleted: Qt.callLater(follow)
    Connections {
        target: pet
        function onMoved() { r.follow() }
        function onCue(k, v) { if (k === "heart" || k === "dream") r.puff("heart") ; else if (k === "level") for (let i = 0; i < 10; i++) r.puff("star") }
    }
    Component {
        id: bit
        Item {
            id: b
            property string k
            Component.onCompleted: r.bits++
            Component.onDestruction: r.bits--
            Ico { visible: b.k !== "z"; anchors.centerIn: parent; n: b.k === "heart" ? "love" : "bolt"; s: 18; c: b.k === "heart" ? "#ff5f86" : "#ffd23f" }
            Text { visible: b.k === "z"; anchors.centerIn: parent; text: "z"; color: "#ffffff"; style: Text.Outline; styleColor: "#5a5f8f"; font.pixelSize: 20; font.weight: Font.Bold; font.family: Ui.font }
            ParallelAnimation {
                running: true
                onFinished: b.destroy()
                NumberAnimation { target: b; property: "y"; to: b.y - 52; duration: 1400; easing.type: Easing.OutCubic }
                NumberAnimation { target: b; property: "scale"; from: .3; to: 1; duration: 380; easing.type: Easing.OutBack }
                SequentialAnimation { PauseAnimation { duration: 800 } NumberAnimation { target: b; property: "opacity"; to: 0; duration: 600 } }
            }
        }
    }
    function puff(k) { bit.createObject(r, { k: k, x: r.width / 2 + (Math.random() - .5) * (k === "z" ? 34 : 90) * r.width / 190, y: r.height * .42 }) }
    Timer { interval: 1800; repeat: true; running: r.visible && pet.act === "sleep"; onTriggered: r.puff("z") }

    FrameAnimation {
        running: r.visible && !r.held && (r.togo > 0 || r.falling)
        onTriggered: {
            const dt = Math.min(.05, frameTime)
            if (r.togo > 0) {
                const s = Math.min(r.togo, r.vx * dt)
                r.togo -= s
                r.fx += s * r.dir
                if (r.area.width > 0 && (r.fx < r.area.x || r.fx > r.area.x + r.area.width - r.width)) {
                    r.fx = Math.max(r.area.x, Math.min(r.area.x + r.area.width - r.width, r.fx))
                    r.dir = -r.dir
                }
                r.win.x = Math.round(r.fx)
                if (r.togo <= 0 && pet.act === "play") r.go(-r.dir * (160 + Math.random() * 200), 1.0)
            }
            if (r.falling) {
                r.vy = Math.min(2600, r.vy + 2600 * dt)
                const y = Math.min(r.area.y + r.area.height - r.height, r.win.y + r.vy * dt)
                r.win.y = Math.round(y)
                if (y >= r.area.y + r.area.height - r.height) { r.vy = 0; pet.freed() }
            } else r.vy = 0
        }
    }

    Rectangle {
        visible: !r.held && !r.falling
        anchors.horizontalCenter: parent.horizontalCenter
        y: r.height - 13
        width: who.width * (.5 + .14 * who.sleepv) * (1 - who.lift)
        height: 11
        radius: 6
        color: "#000000"
        opacity: .32
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 12 }
    }
    Pet {
        id: who
        objectName: "petRoamWho"
        width: parent.width
        height: width
        y: parent.height - height * .95
        kind: pet.kind
        colour: pet.colour
        baby: pet.baby
        wear: pet.wear
        dye: Pets.dyes[pet.dye_] || Pets.dyes[0]
        act: r.held || r.falling ? "held" : pet.act
        arg: pet.arg === "ball" ? "" : pet.arg
        dir: r.dir
        moving: r.togo > 0 && !r.held
        speed: Math.min(2.4, r.vx / 75)
        bowl: food.pic === 0 || food.pic === 3 || food.pic === 12
        seen: ma.containsMouse && !r.held
        eye: Qt.point((ma.mouseX - width / 2) / 90, -(ma.mouseY - y - height * .4) / 90)
    }
    Treat {
        id: food
        readonly property bool inhand: who.kind >= 2 && !who.bowl
        visible: pet.act === "eat"
        pic: pet.act === "eat" ? parseInt(pet.arg) || 0 : pic
        width: inhand ? r.width * .24 : r.width * .32
        height: width
        cw: ["#ff8f8f", "#5aa9ff", "#6cc27a", "#b795f2"][pet.kind]
        x: r.width / 2 - width / 2 + (inhand ? 0 : r.dir * r.width * .26)
        y: inhand ? who.y + who.height * .555 : r.height - height * .84
        onVisibleChanged: if (visible) { eaten = 0; ea.duration = Math.max(1, pet.long_ - .4) * 1000; ea.restart() }
        NumberAnimation { id: ea; target: food; property: "eaten"; to: 1 }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: r.mine ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point from
        property point at
        property real rub: 0
        property point last
        onPressed: (e) => { from = Qt.point(e.x, e.y); at = from }
        onPositionChanged: (e) => {
            if (!pressed) {
                rub += Math.min(30, Math.abs(e.x - last.x) + Math.abs(e.y - last.y))
                last = Qt.point(e.x, e.y)
                if (rub > 60) { rub = 0; pet.stroke() }
                return
            }
            if (!r.mine && Math.abs(e.x - from.x) + Math.abs(e.y - from.y) > 8) { r.mine = true; r.togo = 0; pet.grabbed() }
            if (r.mine) { r.win.x += Math.round(e.x - from.x); r.win.y += Math.round(e.y - from.y) }
        }
        onReleased: (e) => {
            if (r.mine) { r.mine = false; r.fx = r.win.x; pet.drop(r.win.x + r.width / 2, r.win.y + r.height * .62) }
            else if (e.button === Qt.LeftButton) pet.stroke()
        }
        onCanceled: r.mine = false
    }

    // Its small menu, only while the pointer is on it
    Rectangle {
        id: bar
        readonly property bool on: (ma.containsMouse || bh.hovered) && !r.held
        anchors.horizontalCenter: parent.horizontalCenter
        y: on ? 2 : 10
        width: br.width + 8
        height: 34
        radius: 17
        color: "#f2161619"
        opacity: on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        HoverHandler { id: bh }
        Row {
            id: br
            x: 4; y: 3
            Btn { objectName: "roamHome"; n: "home"; s: 28; i: 14; onTap: pet.home() }
            Btn { objectName: "roamFeed"; n: "bowl"; s: 28; i: 14; c: "#ffab5c"; dis: pet.asleep; onTap: pet.feed(pet.foods.length ? pet.foods[0].k : "") }
            Btn { objectName: "roamPlay"; n: "toy"; s: 28; i: 14; c: "#4fd8a4"; dis: pet.asleep; onTap: pet.play(pet.toys.length > 1 && pet.toys[1].k !== "wheel" && pet.toys[1].k !== "feather" ? pet.toys[1].k : "ball") }
            Btn { objectName: "roamNap"; n: pet.asleep ? "sun" : "moon"; s: 28; i: 14; c: "#9aa2ff"; onTap: pet.nap() }
        }
    }
    Rectangle {
        id: bub
        opacity: pet.say !== "" && !bar.on ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        x: Math.max(0, Math.min(r.width - width, r.width / 2 - width / 2))
        y: 4
        width: Math.min(r.width, bt.implicitWidth + 22)
        height: 28
        radius: 14
        color: "#ffffff"
        T { id: bt; property string last: ""; Binding on last { when: pet.say !== ""; value: pet.say } anchors.centerIn: parent; width: Math.min(implicitWidth, r.width - 16); text: Ui.tr(last); color: "#26202c"; font.pixelSize: 12; font.weight: Font.DemiBold }
    }
}
