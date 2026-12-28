import QtQuick
import "."

Item {
    id: r
    property real rad: 17
    property color c: "#ffffff"
    property bool run: false
    property bool fast: false
    property real t: 0
    // Moves on the render thread, so nothing the app is busy with can make it stutter. When off, the light follows t.
    property bool free: false
    property real mode: cfg.ledm
    property real shape: 0
    property vector2d ear: Qt.vector2d(0, 0)
    property real glow: cfg.ledg
    property real thick: cfg.ledw
    property real speed: cfg.leds
    property real bright: cfg.ledb
    property real lv: 0
    readonly property real pad: 14 + glow * (mode === 8 ? 2.4 : 1) + ear.x
    onTChanged: { if (mode === 8 || cfg.ledbeat) lv += ((media.play ? vol.lvl() : 0) - lv) * .3; if (!spin.running) step() }
    // The shader turns with several speeds at once. They all line up again after 20 rounds, so the start over cannot be seen.
    function step() { if (mode !== 5 || fast) fx.phase = (t * (fast ? 1.4 : speed / 6)) % 20 }
    UniformAnimator {
        id: spin
        target: fx
        uniform: "phase"
        from: 0
        to: 20
        duration: Math.max(200, 20000 / (r.fast ? 1.4 : Math.max(.02, r.speed) / 6))
        loops: Animation.Infinite
        running: r.free && r.visible && (r.mode !== 5 || r.fast)
    }
    // A new speed only counts once the round starts again.
    Timer { id: again; interval: 160; onTriggered: if (spin.running) spin.restart() }
    onSpeedChanged: again.restart()
    onFastChanged: again.restart()
    readonly property var sets: [
        [c, Qt.hsva((c.hsvHue + .12) % 1, Math.max(.5, c.hsvSaturation), 1, 1), Qt.hsva((c.hsvHue + .88) % 1, Math.max(.5, c.hsvSaturation), 1, 1)],
        ["#ff2d95", "#22d3ee", "#a855f7"],
        ["#ff3b30", "#ff9f0a", "#ffd60a"],
        ["#0a84ff", "#30d5c8", "#30d158"],
        ["#34d399", "#60a5fa", "#c084fc"],
        ["#ffffff", "#d8e4ff", "#ffffff"],
        [Qt.hsva(cfg.led1, .85, 1, 1), Qt.hsva(cfg.led2, .85, 1, 1), Qt.hsva(cfg.led3, .85, 1, 1)]
    ]
    readonly property var cols: fast ? [Ui.orange, "#ffd60a", Ui.orange] : sets[Math.max(0, Math.min(6, cfg.ledc))]
    opacity: run ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: r.fast ? 150 : 500 } }

    ShaderEffect {
        id: fx
        x: -r.pad
        y: -r.pad
        width: r.width + r.pad * 2
        height: r.height + r.pad * 2
        blending: true
        property vector2d size: Qt.vector2d(width, height)
        property vector2d body: Qt.vector2d(r.width, r.height)
        property real rad: r.rad
        property real phase: 0
        property real mode: r.fast ? 4 : r.mode
        property real bands: cfg.ledn
        property real glow: r.glow
        property real thick: r.thick
        property real level: r.bright
        property real shape: r.shape
        property vector2d ear: r.ear
        property real lvl: r.mode === 8 || cfg.ledbeat ? r.lv : 0
        property real beat: cfg.ledbeat && r.mode !== 8 ? 1 : 0
        property real below: cfg.ledlow ? 1 : 0
        property color c1: r.cols[0]
        property color c2: r.cols[1]
        property color c3: r.cols[2]
        fragmentShader: Qt.resolvedUrl("fx/led.frag.qsb")
        Behavior on c1 { ColorAnimation { duration: 600 } }
        Behavior on c2 { ColorAnimation { duration: 600 } }
        Behavior on c3 { ColorAnimation { duration: 600 } }
    }
}
