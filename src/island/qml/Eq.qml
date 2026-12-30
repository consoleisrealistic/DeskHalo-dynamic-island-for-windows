import QtQuick

// The five little bars next to a song.
Item {
    id: r
    property color c: "#ffffff"
    property bool run: true
    property real t: 0
    // Moves on the render thread, like the glow. When off, the bars follow t.
    property bool free: false
    property real h: 14
    property real w: 3
    implicitWidth: w * 5 + 8
    implicitHeight: h
    width: implicitWidth
    height: h
    onTChanged: if (!spin.running) fx.t = t % spin.to
    ShaderEffect {
        id: fx
        anchors.fill: parent
        property color c: r.c
        property vector2d size: Qt.vector2d(width, height)
        property real w: r.w
        property real run: r.run ? 1 : 0
        property real t: 0
        fragmentShader: Qt.resolvedUrl("fx/bars.frag.qsb")
    }
    UniformAnimator {
        id: spin
        target: fx
        uniform: "t"
        from: 0
        // After this long all five are back where they began.
        to: 10 * Math.PI
        duration: 10000 * Math.PI
        loops: Animation.Infinite
        running: r.free && r.run && r.visible
    }
}
