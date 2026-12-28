import QtQuick

// A field of dots with the first few lit: days of the year, percent, and so on.
Canvas {
    id: r
    property int total: 100
    property int lit: 0
    property int columns: 10
    property real dot: 6
    property real gap: 4
    property color on: "#ffffff"
    property color now: on
    property color off: Qt.rgba(1, 1, 1, .13)
    width: columns * (dot + gap) - gap
    height: Math.ceil(total / columns) * (dot + gap) - gap
    onLitChanged: requestPaint()
    onTotalChanged: requestPaint()
    onOnChanged: requestPaint()
    onNowChanged: requestPaint()
    onPaint: {
        const g = getContext("2d")
        g.reset()
        for (let i = 0; i < total; i++) {
            g.fillStyle = i < lit - 1 ? r.on : i === lit - 1 ? r.now : r.off
            g.beginPath()
            g.arc((i % columns) * (dot + gap) + dot / 2, Math.floor(i / columns) * (dot + gap) + dot / 2, dot / 2, 0, Math.PI * 2)
            g.fill()
        }
    }
}
