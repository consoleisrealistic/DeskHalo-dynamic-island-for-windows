import QtQuick
import "."

// One price drawn large with a readable graph, the rest in a list beside it.
Item {
    id: r
    property string sel: ""
    readonly property var rows: live.ticks
    readonly property var m: rows.find(x => x.s === sel) || rows[0] || null
    readonly property var syms: String(cfg.ticksyms || "").split(",").map(x => x.trim().toUpperCase()).filter(x => x)
    readonly property var quick: [["NIFTY", "Nifty 50"], ["SENSEX", "Sensex"], ["BTC", "Bitcoin"], ["ETH", "Ethereum"], ["GOLD", "Gold"], ["USDINR", "USD/INR"], ["AAPL", "Apple"]].filter(x => syms.indexOf(x[0]) < 0)
    function add(x) {
        const more = String(x || "").toUpperCase().split(/[,\s]+/).filter(v => v && syms.indexOf(v) < 0)
        if (!more.length) return
        cfg.ticksyms = syms.concat(more).join(", ")
        tf.text = ""
        live.tickpoke()
    }
    function drop(x) { cfg.ticksyms = syms.filter(v => v !== String(x).toUpperCase()).join(", "); live.tickrm(x) }
    function pct(c) { return (c >= 0 ? "+" : "−") + Math.abs(c).toFixed(2) + "%" }
    function col(c) { return c >= 0 ? Ui.green : Ui.red }

    LiveField { id: tf; objectName: "tickField"; width: parent.width - sv.width - 8; hint: "Add a stock, index or coin · RELIANCE, TCS, BTC, NIFTY, AAPL"; onDone: r.add(text) }
    LiveGo { id: sv; anchors.right: parent.right; t: live.tickbusy ? "Adding…" : "Add"; onTap: r.add(tf.text) }
    Flow {
        id: qk
        y: 46
        width: parent.width
        height: 28
        clip: true
        spacing: 6
        T { height: 28; verticalAlignment: Text.AlignVCenter; text: live.tickbad.length ? Ui.tr("Couldn't find ") + live.tickbad.join(", ") : Ui.tr("Quick add"); font.pixelSize: 12; color: live.tickbad.length ? Ui.orange : Ui.dim; elide: Text.ElideNone }
        Repeater { model: r.quick; Rectangle { id: qb; required property var modelData; width: qbt.implicitWidth + 22; height: 28; radius: 14; color: qbm.containsMouse ? li.high : li.surf; scale: qbm.pressed ? .95 : 1; Behavior on color { enabled: li.motion; ColorAnimation { duration: 140 } } Behavior on scale { enabled: li.motion; NumberAnimation { duration: 120 } } T { id: qbt; anchors.centerIn: parent; text: "+ " + qb.modelData[1]; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone } MouseArea { id: qbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.add(qb.modelData[0]) } } }
    }

    Rectangle {
        id: big
        visible: !!r.m
        y: 86
        width: 400
        height: parent.height - y
        radius: 20
        color: li.surf
        readonly property color c: r.m ? r.col(r.m.c) : Ui.green
        readonly property var pts: r.m && r.m.pts ? r.m.pts : []
        readonly property real pc: r.m && r.m.pc ? r.m.pc : 0
        readonly property real lo: pts.length ? Math.min.apply(null, pc ? pts.concat([pc]) : pts) : 0
        readonly property real hi: pts.length ? Math.max.apply(null, pc ? pts.concat([pc]) : pts) : 1
        readonly property string key: r.m ? r.m.s : ""
        property real draw: 1
        onKeyChanged: if (li.motion) reveal.restart()
        Component.onCompleted: if (li.motion) reveal.restart()
        NumberAnimation { id: reveal; target: big; property: "draw"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutCubic }
        Badge { visible: !!r.m; x: 18; y: 18; d: 44; u: (r.m || {}).ic || ""; bg: (r.m || {}).bg || ""; t: (r.m || {}).sy || (r.m || {}).n || ""; c: (r.m || {}).co || "#3a3a40" }
        T { x: 74; y: 14; width: 180; text: r.m ? r.m.n : ""; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.dim }
        T { x: 73; y: 31; width: 220; text: r.m ? r.m.ps : ""; font.pixelSize: 28; font.weight: Font.Bold }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 16; y: 18; width: chg.implicitWidth + 20; height: 26; radius: 13; color: Qt.alpha(big.c, .16); T { id: chg; anchors.centerIn: parent; text: r.m ? r.pct(r.m.c) : ""; font.pixelSize: 13; font.weight: Font.Bold; color: big.c; elide: Text.ElideNone } }
        Item {
            id: plot
            x: 0; y: 74
            width: parent.width
            height: parent.height - y - 12
            function px(i) { return 16 + i / Math.max(1, big.pts.length - 1) * (width - 44) }
            function py(v) { return 6 + (1 - (v - big.lo) / ((big.hi - big.lo) || 1)) * (height - 14) }
            Canvas { width: parent.width; height: 1; y: plot.py(big.pc); visible: big.pc > 0; onPaint: { const g = getContext("2d"); g.reset(); g.fillStyle = "rgba(255,255,255,.22)"; for (let x = 16; x < width - 28; x += 7) g.fillRect(x, 0, 3, 1) } }
            Item {
                width: (plot.width - 28) * big.draw + 4
                height: parent.height
                clip: true
                Canvas {
                    id: cv
                    width: plot.width; height: plot.height
                    readonly property var pts: big.pts
                    readonly property color c: big.c
                    onPtsChanged: requestPaint()
                    onCChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const g = getContext("2d"); g.reset()
                        if (pts.length < 2) return
                        const line = () => { g.beginPath(); g.moveTo(plot.px(0), plot.py(pts[0])); for (let i = 1; i < pts.length; i++) g.lineTo(plot.px(i), plot.py(pts[i])) }
                        line(); g.lineTo(plot.px(pts.length - 1), height); g.lineTo(plot.px(0), height); g.closePath()
                        const f = g.createLinearGradient(0, 0, 0, height); f.addColorStop(0, Qt.rgba(c.r, c.g, c.b, .26)); f.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0)); g.fillStyle = f; g.fill()
                        line(); g.lineWidth = 2; g.lineJoin = "round"; g.strokeStyle = c; g.stroke()
                    }
                }
            }
            Item { visible: big.pts.length > 1 && big.draw === 1; x: plot.px(big.pts.length - 1); y: plot.py(big.pts[big.pts.length - 1] || 0)
                Rectangle { id: dt; x: -5; y: -5; width: 10; height: 10; radius: 5; color: big.c; ParallelAnimation { running: li.motion && dt.visible; loops: Animation.Infinite; NumberAnimation { target: dt; property: "scale"; from: .8; to: 2.4; duration: 1700; easing.type: Easing.OutCubic } NumberAnimation { target: dt; property: "opacity"; from: .6; to: 0; duration: 1700 } } }
                Rectangle { x: -4; y: -4; width: 8; height: 8; radius: 4; color: big.c } }
            // Point at the graph to read a price
            Item {
                visible: hov.containsMouse && big.pts.length > 1
                readonly property int i: Math.max(0, Math.min(big.pts.length - 1, Math.round((hov.mouseX - 16) / (plot.width - 44) * (big.pts.length - 1))))
                readonly property real v: big.pts[i] || 0
                x: plot.px(i)
                Rectangle { width: 1; height: plot.height; color: Qt.rgba(1, 1, 1, .35) }
                Rectangle { x: -4; y: plot.py(parent.v) - 4; width: 9; height: 9; radius: 4.5; color: "#ffffff" }
                Rectangle { x: Math.max(8 - parent.x, Math.min(plot.width - width - 8 - parent.x, -width / 2)); y: -14; width: hv.implicitWidth + 16; height: 22; radius: 11; color: "#f2f2f4"; T { id: hv; anchors.centerIn: parent; text: Number(parent.parent.v).toLocaleString(Qt.locale(), "f", Math.abs(parent.parent.v) < 10 ? 4 : 2); font.pixelSize: 11; font.weight: Font.DemiBold; color: li.ink; elide: Text.ElideNone } }
            }
            MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
        }
    }
    ListView {
        id: ls
        x: big.width + 16
        y: 86
        width: parent.width - x
        height: parent.height - y
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: r.rows
        delegate: Rectangle {
            id: tk
            required property var modelData
            readonly property bool on: !!r.m && r.m.s === modelData.s
            width: ls.width
            height: 54
            radius: 14
            color: on ? li.high : tkm.containsMouse || rmv.hov ? Qt.rgba(1, 1, 1, .08) : li.surf
            scale: tkm.pressed ? .98 : 1
            Behavior on color { enabled: li.motion; ColorAnimation { duration: 160 } }
            Behavior on scale { enabled: li.motion; NumberAnimation { duration: 120 } }
            HoverHandler { id: thh }
            Badge { x: 10; y: 12; d: 30; u: tk.modelData.ic || ""; bg: tk.modelData.bg || ""; t: tk.modelData.sy || tk.modelData.n || ""; c: tk.modelData.co || "#3a3a40" }
            T { x: 50; y: 9; width: 76; text: tk.modelData.n; font.pixelSize: 13; font.weight: Font.DemiBold }
            T { x: 50; y: 28; width: 76; text: r.pct(tk.modelData.c); font.pixelSize: 12; color: r.col(tk.modelData.c) }
            Spark { x: 128; y: 12; width: 40; height: 30; cap: 0; c: r.col(tk.modelData.c); readonly property var p: tk.modelData.pts || []; readonly property real lo: p.length ? Math.min.apply(null, p) : 0; readonly property real hi: p.length ? Math.max.apply(null, p) : 1; d: p.map(v => .06 + (v - lo) / ((hi - lo) || 1)) }
            T { x: 172; width: parent.width - x - 12; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 10; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: tk.modelData.ps; font.pixelSize: 13; font.weight: Font.DemiBold; opacity: thh.hovered ? 0 : 1; Behavior on opacity { enabled: li.motion; NumberAnimation { duration: 120 } } }
            MouseArea { id: tkm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.sel = tk.modelData.s }
            Btn { id: rmv; readonly property bool hov: thh.hovered; visible: hov; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; n: "x"; s: 28; i: 11; c: Ui.dim; onTap: r.drop(tk.modelData.s) }
        }
    }
    LiveEmpty { visible: !r.rows.length; anchors.horizontalCenter: parent.horizontalCenter; y: 104; n: "up"; t: live.tickbusy ? "Fetching prices…" : "Track anything"; d: live.tickbusy ? "This takes a few seconds" : "Type a name like RELIANCE, TCS, BTC or NIFTY, or tap a quick add. They also rotate in the idle island." }
}
