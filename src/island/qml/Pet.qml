import QtQuick
import "pets.js" as Pets

// The animal. What it does comes in as a word; this turns the word into a pose and moves softly from one to the next.
Item {
    id: r
    property int kind: 0
    property int colour: 0
    property real baby: 0
    property int wear: 0
    property color dye: "#ff4f6d"
    property string act: "sit"
    property string arg: ""
    property bool moving: false      // on its way somewhere
    property real speed: 1           // how fast the legs go
    property int dir: 1
    property point eye: Qt.point(0, 0)   // where the pointer is, -1..1 from its face
    property bool seen: false        // it follows the pointer
    property bool live: visible
    property real night: 0
    property real lift: 0            // how high it is off the ground, in its own size
    readonly property var co: Pets.coat(kind, colour)

    property real t: Math.random() * 20
    property real age: 0             // seconds since the act began
    property real turnv: 0
    property real walkv: 0
    property real phase: 0
    property real sleepv: act === "sleep" ? 1 : 0
    property real blinkv: act === "sleep" ? 1 : 0
    property real joyv: 0
    property real mouthv: 0
    property real gx: 0
    property real gy: 0
    property real tiltv: 0
    property real tailv: 0
    property real squashv: 0
    property real cheekv: 0
    property real dipv: 0
    property real reachv: 0
    property real earv: 0
    property real blinkat: 2
    property real glance: 0
    property real glanceat: 1
    onActChanged: age = 0
    onArgChanged: age = 0

    function to(v, goal, k) { return v + (goal - v) * k }
    function step(dt) {
        dt = Math.min(.05, dt)
        t += dt; age += dt
        const a = r.act, A = age, s = Math.sin, k = 1 - Math.exp(-dt * 9), slow = 1 - Math.exp(-dt * 4.5), quick = 1 - Math.exp(-dt * 16)
        const zz = a === "sleep", lying = zz || a === "lie", go = r.moving
        const hands = r.kind >= 2
        let turn = go ? r.dir : 0, happy = 0, mouth = 0, blink = zz ? 1 : 0, tilt = 0, dip = 0, reach = 0, up = 0, sq = 0, tail = s(t * 1.7) * .6, ear = 0, cheek = 0, lx = 0, ly = 0

        // A glance to the side now and then, or at the pointer when it is near
        if (t > glanceat) { glance = Math.random() < .45 ? 0 : Math.random() * 1.6 - .8; glanceat = t + 1.2 + Math.random() * 3 }
        if (r.seen && !zz) { lx = Math.max(-1, Math.min(1, r.eye.x)) * (turn < 0 ? -1 : 1); ly = Math.max(-1, Math.min(1, r.eye.y)) }
        else if (!lying) lx = glance
        if (t > blinkat) { if (t > blinkat + .13) blinkat = t + 1.6 + Math.random() * 3.4; else blink = 1 }

        switch (a) {
        case "greet": case "joy": happy = 1; mouth = a === "greet" ? .5 : .3; tail = s(t * 13); up = Math.abs(s(A * 7.5)) * .15 * Math.max(0, 1 - A / 1.5); sq = -up * 1.2 + (up < .015 && A < 1.5 ? .28 : 0); tilt = s(A * 5) * .3; break
        case "pet": happy = 1; tilt = .45 + s(t * 5) * .14; tail = s(t * 9); sq = .12 + s(t * 7) * .05; ear = .6; break
        case "beg": ly = .9; mouth = Math.max(0, s(A * 4.2)) * .45; tilt = s(A * 1.8) * .5; tail = s(t * 11); reach = hands ? .0 : 0; sq = -Math.max(0, s(A * 4.2)) * .12; break
        case "yawn": { const y = Math.max(0, s(Math.min(1, A / 1.9) * Math.PI)); mouth = y; blink = y > .25 ? 1 : 0; ly = y; tilt = y * .3; sq = -y * .35; break }
        case "groom":
            if (r.kind === 1) { tilt = .7; ear = s(t * 26); happy = .0; blink = .7; sq = s(t * 26) * .03 }
            else { reach = 1; tilt = .35 + s(t * 7) * .22; dip = .22; blink = s(t * 1.4) > -.2 ? 1 : 0; happy = 0 }
            break
        case "hop": up = Math.abs(s(A * 5.4)) * .20 * (A < 1.16 ? 1 : 0); sq = up > .02 ? -.4 : .35 * (A < 1.4 ? 1 : 0); tail = s(t * 10); happy = .0; mouth = .2; break
        case "look": lx = s(A * 1.9) * 1; ly = .3; tilt = s(A * 1.9 + .5) * .5; ear = Math.max(0, s(t * 9)) * .8; break
        case "no": lx = s(A * 11) * Math.max(0, 1.2 - A * .7); blink = .6; tilt = -.15; break
        case "stretch": { const y = Math.max(0, s(Math.min(1, A / 1.8) * Math.PI)); sq = y * .55 - Math.max(0, s(Math.min(1, Math.max(0, A - .9) / 1.1) * Math.PI)) * .7; blink = y > .3 ? 1 : 0; mouth = y * .4; break }
        case "pant": mouth = .38 + s(t * 17) * .12; sq = s(t * 17) * .06; tail = s(t * 8); happy = r.kind === 1 ? 0 : .4; break
        case "eat":
            mouth = .22 + .30 * Math.abs(s(t * 11)); cheek = r.kind === 3 ? Math.min(1, A / 3) : .25 * Math.abs(s(t * 11)); blink = 0; tail = s(t * 6)
            if (hands && !r.bowl) { reach = 1; dip = .06 + s(t * 11) * .03; ly = -.5 } else { dip = .86 + s(t * 11) * .09; turn = r.dir * .55; ly = -.9 }
            break
        case "held": up = 0; sq = -.55; mouth = .25; lx = s(t * 6) * .5; tilt = s(t * 3) * .4; tail = s(t * 12); ear = .7; break
        case "wheel": turn = 1; mouth = .15; break
        case "play":
            mouth = .35; tail = s(t * 13); happy = 0
            if (r.arg === "feather" && !go) { ly = .8; reach = s(A * 3.1) > .2 ? 1 : 0; up = Math.max(0, s(A * 3.1)) * .20; sq = up > .02 ? -.45 : .3; lx = s(t * 2.3) }
            if (r.arg === "wheel" && !go) turn = 1
            break
        case "lie": ly = -.1; tail = s(t * 1.2) * .8; blink = Math.max(blink, .15); break
        case "sit": if (r.seen) tail = s(t * 3); break
        }
        const run = go || a === "wheel" || a === "play" && r.arg === "wheel" ? 1 : 0
        walkv = to(walkv, run, k)
        phase = (phase + dt * (1.55 * r.speed + .15) * run) % 1
        turnv = to(turnv, turn, k)
        sleepv = to(sleepv, lying ? 1 : 0, slow)
        blinkv = to(blinkv, blink, zz ? slow : 1 - Math.exp(-dt * 34))
        joyv = to(joyv, happy, quick); mouthv = to(mouthv, mouth, 1 - Math.exp(-dt * 24))
        gx = to(gx, lx, k); gy = to(gy, ly, k); tiltv = to(tiltv, tilt, k)
        tailv = to(tailv, tail, 1 - Math.exp(-dt * 20)); squashv = to(squashv, sq, 1 - Math.exp(-dt * 18))
        cheekv = to(cheekv, cheek, slow); dipv = to(dipv, dip, k); reachv = to(reachv, reach, k); earv = to(earv, ear, 1 - Math.exp(-dt * 30))
        lift = to(lift, up, 1 - Math.exp(-dt * 26))
    }
    property bool bowl: false
    // calm: 60 pictures a second are enough, for a page with several of them on a fast screen
    property bool calm: false
    property real owed: 0
    FrameAnimation { running: r.live && r.visible; onTriggered: { r.owed += frameTime; if (!r.calm || r.owed > 1 / 68) { r.step(r.owed); r.owed = 0 } } }
    Component.onCompleted: step(.05)

    ShaderEffect {
        width: parent.width
        height: parent.height
        y: -r.lift * r.height
        property real kind: r.kind
        property real px: 1.5 / Math.max(16, width * Screen.devicePixelRatio)
        property real t: r.t
        property vector4d pa: Qt.vector4d(r.turnv, r.baby, r.phase, r.walkv)
        property vector4d pb: Qt.vector4d(r.sleepv, r.blinkv, r.joyv, r.mouthv)
        property vector4d pc: Qt.vector4d(r.gx, r.gy, r.tiltv, Math.sin(r.t * (r.sleepv > .5 ? 1.5 : 2.6)))
        property vector4d pd: Qt.vector4d(r.tailv, r.squashv, r.wear, r.cheekv)
        property vector4d pe: Qt.vector4d(r.dipv, r.reachv, r.earv, r.night)
        property color c1: r.co[1]
        property color c2: r.co[2]
        property color c3: r.co[3]
        property color cw: r.dye
        property vector4d mk: Qt.vector4d(r.co[4], r.co[5], r.co[6], 0)
        fragmentShader: Qt.resolvedUrl("fx/pet.frag.qsb")
    }
}
