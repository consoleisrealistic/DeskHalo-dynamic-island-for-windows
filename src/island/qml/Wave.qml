import QtQuick
import QtQuick.Effects
import "."

// A cover that fills any space: sharp in the middle, and past its edges it goes on as its own soft mirror image.
// A new song dissolves in over the old one.
Item {
    id: wv
    property string src
    // Where the sharp cover is, and how big.
    property real cx: width / 2
    property real cy: height / 2
    property real side: height
    property real t: 0
    property real beat: 0
    property real px: 0
    property real py: 0
    property int hq: 1600
    property bool one: true
    readonly property var now: one ? la : lb
    onSrcChanged: next()
    Component.onCompleted: { la.src = src; la.opacity = 1 }
    function next() {
        if (now.src === src) return
        const o = one ? lb : la
        o.src = src
        o.z = 2
        now.z = 1
        one = !one
        // Without a picture there is nothing to wait for.
        if (src === "" || o.ready) o.come()
    }
    component Lay: Item {
        id: ly
        property string src
        readonly property bool ready: im.status === Image.Ready
        readonly property bool mine: wv.now === ly
        anchors.fill: parent
        opacity: 0
        visible: opacity > 0
        function come() { if (!mine) return; if (!cfg.anim) { opacity = 1; other(); return } inn.restart() }
        function other() { const o = ly === la ? lb : la; o.opacity = 0; o.src = "" }
        onReadyChanged: if (ready && mine && opacity < 1) come()
        ParallelAnimation {
            id: inn
            NumberAnimation { target: ly; property: "opacity"; to: 1; duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { target: zoom; property: "scale"; from: 1.12; to: 1; duration: 1700; easing.type: Easing.OutQuint }
            onFinished: if (ly.mine) ly.other()
        }
        Item {
            id: zoom
            anchors.fill: parent
            transformOrigin: Item.Center
            // Mirrored neighbours, small and very soft.
            Item {
                id: soft
                readonly property real q: 8
                width: Math.ceil(wv.width / q)
                height: Math.ceil(wv.height / q)
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; color: "#101013" }
                Repeater {
                    model: 5
                    Image {
                        required property int index
                        readonly property real sd: wv.side / soft.q
                        x: wv.cx / soft.q - sd / 2 + (index - 2) * sd * .985
                        y: wv.cy / soft.q - sd / 2
                        width: sd; height: sd
                        source: ly.src
                        sourceSize.width: 256
                        mirror: index % 2 === 1
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }
            MultiEffect { source: soft; width: soft.width; height: soft.height; scale: soft.q; transformOrigin: Item.TopLeft; blurEnabled: true; blur: 1; blurMax: 26; saturation: .15; brightness: -.05; autoPaddingEnabled: false }
            Item {
                id: sharp
                width: wv.side; height: wv.side
                x: wv.cx - wv.side / 2 - wv.px * 14; y: wv.cy - wv.side / 2 - wv.py * 10
                scale: 1.035 + Math.sin(wv.t * .16) * .022 + wv.beat * .008
                Image { id: im; anchors.fill: parent; source: ly.src; sourceSize.width: wv.hq; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; smooth: true; visible: false }
                // The left and right edge melt into the soft copy.
                ShaderEffect { anchors.fill: parent; visible: ly.ready; property variant source: im; property real edge: .3; property real down: 0; fragmentShader: Qt.resolvedUrl("fx/melt.frag.qsb") }
            }
        }
    }
    Rectangle { anchors.fill: parent; color: "#101013" }
    Lay { id: la; z: 1 }
    Lay { id: lb }
}
