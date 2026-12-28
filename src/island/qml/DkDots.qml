import QtQuick

// Text made of dots, on a 5 by 7 grid.
Canvas {
    id: r
    property string text: ""
    property real dot: 6
    property real gap: 2
    property color on: "#ffffff"
    property color off: Qt.rgba(1, 1, 1, .07)
    property bool ghost: true
    readonly property var f: ({
        "0": "3E5149453E", "1": "00427F4000", "2": "4261514946", "3": "2141454B31", "4": "1814127F10", "5": "2745454539", "6": "3C4A494930", "7": "0171090503", "8": "3649494936", "9": "064949291E",
        "A": "7E1111117E", "B": "7F49494936", "C": "3E41414122", "D": "7F4141221C", "E": "7F49494941", "F": "7F09090901", "G": "3E4149497A", "H": "7F0808087F", "I": "00417F4100", "J": "2040413F01",
        "K": "7F08142241", "L": "7F40404040", "M": "7F020C027F", "N": "7F0408107F", "O": "3E4141413E", "P": "7F09090906", "Q": "3E4151215E", "R": "7F09192946", "S": "4649494931", "T": "01017F0101",
        "U": "3F4040403F", "V": "1F2040201F", "W": "3F4038403F", "X": "6314081463", "Y": "0708700807", "Z": "6151494543",
        ":": "24", ".": "40", "-": "080808", "°": "070507", "%": "2313086462", "/": "2010080402", "+": "08083E0808", " ": "0000"
    })
    readonly property var cols: {
        const out = []
        const t = String(text).toUpperCase()
        for (let i = 0; i < t.length; i++) {
            const h = f[t[i]] === undefined ? "0000" : f[t[i]]
            for (let k = 0; k < h.length; k += 2) out.push(parseInt(h.substr(k, 2), 16))
            if (i < t.length - 1) out.push(0)
        }
        return out
    }
    width: Math.max(1, cols.length * (dot + gap) - gap)
    height: 7 * (dot + gap) - gap
    onColsChanged: requestPaint()
    onOnChanged: requestPaint()
    onDotChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
        const g = getContext("2d")
        g.reset()
        const s = dot + gap
        for (let pass = ghost ? 0 : 1; pass < 2; pass++) {
            g.fillStyle = pass ? r.on : r.off
            g.beginPath()
            for (let c = 0; c < cols.length; c++)
                for (let y = 0; y < 7; y++)
                    if (((cols[c] >> y) & 1) === pass) { const cx = c * s + dot / 2, cy = y * s + dot / 2; g.moveTo(cx + dot / 2, cy); g.arc(cx, cy, dot / 2, 0, Math.PI * 2) }
            g.fill()
        }
    }
}
