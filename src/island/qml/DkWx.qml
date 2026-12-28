import QtQuick
import "."

// More weather looks.
Item {
    id: wk
    property int sty: 0
    readonly property color tint: root.tint
    readonly property var today: wx.days[0] || null
    readonly property bool wet: wx.code >= 51 && wx.code < 70 || wx.code >= 80 && wx.code < 85 || wx.code >= 95
    readonly property bool snow: wx.code >= 70 && wx.code < 80 || wx.code === 85 || wx.code === 86
    readonly property bool cloudy: wx.code >= 2
    readonly property string tmp: wx.ok ? Ui.deg(wx.temp, cfg.wxf) : "--"
    readonly property string cond: wx.ok ? Ui.wxt(wx.code) : (wx.msg || Ui.tr("Set a city in Settings"))
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    Loader { id: ld; sourceComponent: [sky, dots, curve, line][wk.sty] || sky }

    Component {
        id: sky
        DkClip {
            id: sk
            width: 330
            height: 176
            radius: 28
            readonly property var cols: !wx.ok || (!wx.day && !wk.wet) ? ["#0a1030", "#2b3470"] : wk.snow ? ["#7f93ab", "#c3d0dd"] : wk.wet ? ["#39485a", "#71849a"] : wx.code >= 3 ? ["#5f7d9c", "#a5bacd"] : ["#2f86e8", "#8ec9ff"]
            Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: sk.cols[0] } GradientStop { position: 1; color: sk.cols[1] } } }
            // stars
            Repeater {
                model: wx.ok && !wx.day && !wk.wet ? 26 : 0
                Rectangle {
                    required property int index
                    x: (index * 73) % 320 + 4; y: (index * 41) % 110 + 6
                    width: index % 4 ? 1.6 : 2.6; height: width; radius: width / 2
                    SequentialAnimation on opacity { running: root.lively; loops: Animation.Infinite; PauseAnimation { duration: index * 130 } NumberAnimation { from: .9; to: .25; duration: 1600 } NumberAnimation { to: .9; duration: 1600 } }
                }
            }
            // sun or moon
            Item {
                x: 236; y: 22
                visible: wx.ok && !wk.wet && !wk.snow
                Repeater { model: 3; Rectangle { required property int index; anchors.centerIn: parent; width: 56 + index * 28; height: width; radius: width / 2; color: wx.day ? "#ffe27a" : "#e8edff"; opacity: [1, .22, .1][index]; SequentialAnimation on scale { running: root.lively && index > 0 && wx.day; loops: Animation.Infinite; NumberAnimation { to: 1.08; duration: 2600; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 2600; easing.type: Easing.InOutSine } } } }
            }
            component Cloud: Item {
                id: cl
                property real s: 1
                property real by: 14
                property real x0
                x: x0
                opacity: .92
                Rectangle { x: 0; y: 20 * cl.s; width: 96 * cl.s; height: 30 * cl.s; radius: 15 * cl.s; color: wk.wet ? "#c9d3de" : "#ffffff" }
                Rectangle { x: 18 * cl.s; y: 4 * cl.s; width: 40 * cl.s; height: 40 * cl.s; radius: 20 * cl.s; color: wk.wet ? "#c9d3de" : "#ffffff" }
                Rectangle { x: 44 * cl.s; y: 10 * cl.s; width: 34 * cl.s; height: 34 * cl.s; radius: 17 * cl.s; color: wk.wet ? "#c9d3de" : "#ffffff" }
                SequentialAnimation on x { running: root.lively && cl.visible; loops: Animation.Infinite; NumberAnimation { from: cl.x0; to: cl.x0 + cl.by; duration: 7000; easing.type: Easing.InOutSine } NumberAnimation { to: cl.x0; duration: 7000; easing.type: Easing.InOutSine } }
            }
            Cloud { visible: wx.ok && wk.cloudy; x0: 196; y: 34 }
            Cloud { visible: wx.ok && (wx.code >= 3); x0: 150; y: 16; s: .7; by: -18; opacity: .7 }
            Repeater {
                model: wk.wet || wk.snow ? 16 : 0
                Rectangle {
                    id: dr
                    required property int index
                    x: 176 + (index * 37) % 140
                    width: wk.snow ? 4 : 1.6
                    height: wk.snow ? 4 : 14
                    radius: width / 2
                    color: Qt.rgba(1, 1, 1, .7)
                    y: 90
                    SequentialAnimation on y { running: root.lively; loops: Animation.Infinite; PauseAnimation { duration: (dr.index * 97) % 700 } NumberAnimation { from: 76; to: 190; duration: wk.snow ? 3200 : 700 + (dr.index % 4) * 90 } }
                }
            }
            T { x: 22; y: 18; width: 190; text: wx.city || Ui.tr("Weather"); font.pixelSize: 14; font.weight: Font.DemiBold; color: "#ffffff" }
            T { x: 19; y: 40; text: wk.tmp; font.pixelSize: 62; font.weight: Font.Medium; color: "#ffffff"; elide: Text.ElideNone }
            T { x: 22; y: 124; width: 280; text: wk.cond; font.pixelSize: 15; font.weight: Font.DemiBold; color: "#ffffff" }
            T { x: 22; y: 145; visible: !!wk.today; text: wk.today ? "H " + Ui.deg(wk.today.hi, cfg.wxf) + "   L " + Ui.deg(wk.today.lo, cfg.wxf) : ""; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, .85); elide: Text.ElideNone }
        }
    }
    Component {
        id: dots
        DkGlass {
            width: Math.max(240, dt.width + 96)
            height: 168
            color: Qt.rgba(.03, .03, .035, .92)
            DkDots { id: dt; x: 24; y: 24; text: wx.ok ? wk.tmp.replace(/[CF]/, "") : "--"; dot: 9; gap: 2.6 }
            Ico { anchors.right: parent.right; anchors.rightMargin: 22; y: 24; n: Ui.wxi(wx.code, wx.day); s: 34; w: 1.6; c: wk.tint }
            T { x: 24; y: 118; width: parent.width - 48; text: wk.cond; font.pixelSize: 14; font.weight: Font.DemiBold }
            T { x: 24; y: 138; width: parent.width - 48; text: wx.city; font.pixelSize: 12; color: Ui.dim }
        }
    }
    Component {
        id: curve
        DkGlass {
            id: cu
            width: 380
            height: 190
            readonly property var hs: wx.hours.slice(0, 8)
            T { x: 22; y: 16; text: wk.tmp; font.pixelSize: 34; font.weight: Font.DemiBold; elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 22; y: 18; width: 230; horizontalAlignment: Text.AlignRight; text: wx.city; font.pixelSize: 13; font.weight: Font.DemiBold }
            T { anchors.right: parent.right; anchors.rightMargin: 22; y: 37; width: 230; horizontalAlignment: Text.AlignRight; text: wk.cond; font.pixelSize: 12; color: Ui.dim }
            Canvas {
                id: cv
                x: 0; y: 76; width: parent.width; height: 74
                readonly property var ts: cu.hs.map(h => h.t)
                readonly property color c: wk.tint
                onTsChanged: requestPaint()
                onCChanged: requestPaint()
                function px(i) { return 34 + i * (width - 68) / 7 }
                function py(v) { const a = Math.min.apply(null, ts), b = Math.max.apply(null, ts); return 58 - (v - a) / ((b - a) || 1) * 36 }
                onPaint: {
                    const g = getContext("2d"); g.reset()
                    if (ts.length < 2) return
                    const path = () => { g.beginPath(); g.moveTo(px(0), py(ts[0])); for (let i = 1; i < ts.length; i++) { const m = (px(i - 1) + px(i)) / 2; g.bezierCurveTo(m, py(ts[i - 1]), m, py(ts[i]), px(i), py(ts[i])) } }
                    path(); g.lineTo(px(ts.length - 1), height); g.lineTo(px(0), height); g.closePath()
                    const f = g.createLinearGradient(0, 10, 0, height); f.addColorStop(0, Qt.rgba(c.r, c.g, c.b, .35)); f.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0)); g.fillStyle = f; g.fill()
                    path(); g.strokeStyle = c; g.lineWidth = 2.5; g.stroke()
                    g.fillStyle = "#ffffff"; g.beginPath(); g.arc(px(0), py(ts[0]), 4, 0, 7); g.fill()
                }
                Repeater { model: cu.hs; T { required property int index; required property var modelData; x: cv.px(index) - width / 2; y: cv.py(modelData.t) - 22; text: Ui.deg(modelData.t, cfg.wxf); font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone } }
            }
            Repeater { model: cu.hs; T { required property int index; required property var modelData; x: cv.px(index) - width / 2; y: 158; text: index ? modelData.h.replace(":00", "") : Ui.tr("Now"); font.pixelSize: 11; color: index ? Ui.dim : wk.tint; elide: Text.ElideNone } }
            T { visible: !cu.hs.length; anchors.centerIn: parent; text: wk.cond; color: Ui.dim }
        }
    }
    Component {
        id: line
        Item {
            width: 380
            height: tx.height + 16
            layer.enabled: true
            layer.effect: DkShade {}
            Column {
                id: tx
                width: parent.width
                spacing: 4
                T { text: wx.city || Ui.tr("Weather"); font.pixelSize: 16; font.weight: Font.DemiBold; color: wk.tint; width: parent.width }
                T { width: parent.width; text: wx.ok ? wk.tmp + "  " + wk.cond : wk.cond; font.pixelSize: 40; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 3; lineHeight: .95 }
                T { visible: wx.ok; width: parent.width; text: Ui.tr("Feels like ") + Ui.deg(wx.feel, cfg.wxf) + "  ·  " + wx.pop + Ui.tr("% rain"); font.pixelSize: 15; color: Qt.rgba(1, 1, 1, .8) }
            }
        }
    }
}
