import QtQuick

Canvas {
    id: r
    property var d: []
    property real cap: 100
    property color c: "#ffffff"
    onDChanged: requestPaint()
    onCChanged: requestPaint()
    onPaint: {
        var g = getContext("2d")
        g.reset()
        if (!d || d.length < 2) return
        var mx = cap > 0 ? cap : Math.max.apply(null, d) || 1, n = d.length, st = width / (n - 1)
        g.beginPath()
        for (var i = 0; i < n; i++) {
            var y = height - 2 - Math.min(1, d[i] / mx) * (height - 4)
            if (i === 0) g.moveTo(0, y); else g.lineTo(i * st, y)
        }
        g.lineWidth = 1.6
        g.lineJoin = "round"
        g.strokeStyle = c
        g.stroke()
        g.lineTo(width, height)
        g.lineTo(0, height)
        g.closePath()
        var gr = g.createLinearGradient(0, 0, 0, height)
        gr.addColorStop(0, Qt.rgba(c.r, c.g, c.b, .32))
        gr.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0))
        g.fillStyle = gr
        g.fill()
    }
}
