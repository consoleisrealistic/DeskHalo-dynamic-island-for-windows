import QtQuick

// Smooth wheel for a Flickable: the page follows the wheel at screen speed instead of jumping from notch to notch.
WheelHandler {
    id: w
    required property Flickable on
    property real goal: 0
    property bool busy: false
    readonly property real far: Math.max(0, on.contentHeight - on.height)
    function stop() { busy = false }
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null
    onWheel: (e) => {
        const d = e.pixelDelta.y || e.angleDelta.y * .9
        if (!d || far <= 0) { e.accepted = false; return }
        on.cancelFlick()
        goal = Math.max(0, Math.min(far, (busy ? goal : on.contentY) - d))
        if (cfg.anim) busy = true
        else on.contentY = goal
    }
    property FrameAnimation run: FrameAnimation {
        running: w.busy && w.on.visible
        onTriggered: {
            const t = Math.min(w.goal, w.far), left = t - w.on.contentY
            if (Math.abs(left) < .4) { w.on.contentY = t; w.busy = false }
            else w.on.contentY += left * (1 - Math.exp(-Math.min(.05, frameTime) * 17))
        }
    }
}
