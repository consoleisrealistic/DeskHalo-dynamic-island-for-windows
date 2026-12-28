import QtQuick
import QtQuick.Shapes
import "."

// More system looks.
Item {
    id: sk
    property int sty: 0
    readonly property color tint: root.tint
    readonly property bool g: mon.gpu.length > 0
    readonly property var rows: [["CPU", mon.cpu], ["RAM", mon.ram]].concat(g ? [["GPU", mon.gpu[1]]] : [])
    function heat(v) { return v >= 90 ? Ui.red : v >= 75 ? Ui.orange : tint }
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    Loader { id: ld; sourceComponent: [grid, led, dial, big][sk.sty] || grid }
    Component {
        id: grid
        DkGlass {
            width: gr.width + 48
            height: 172
            Row {
                id: gr
                x: 24; y: 22; spacing: 26
                Repeater {
                    model: sk.rows.length
                    Column {
                        required property int index
                        readonly property var m: sk.rows[index] || ["", 0]
                        spacing: 12
                        DkGrid { total: 100; columns: 10; dot: 6; gap: 3.4; lit: Math.round(parent.m[1]); on: sk.heat(parent.m[1]) }
                        Item { width: 90; height: 20; T { text: parent.parent.m[0]; font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone } T { anchors.right: parent.right; text: Math.round(parent.parent.m[1]) + "%"; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone } }
                    }
                }
            }
        }
    }
    Component {
        id: led
        DkGlass {
            width: 330
            height: 30 + sk.rows.length * 40
            Column {
                x: 22; y: 18; spacing: 14
                Repeater {
                    model: sk.rows.length
                    Row {
                        id: rw
                        required property int index
                        readonly property var m: sk.rows[index] || ["", 0]
                        spacing: 12
                        height: 26
                        T { width: 34; anchors.verticalCenter: parent.verticalCenter; text: rw.m[0]; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.dim }
                        Row { spacing: 3; Repeater { model: 24; Rectangle { required property int index; readonly property bool lit: index < Math.round(rw.m[1] / 100 * 24); width: 5; height: 26; radius: 1.5; color: lit ? (index > 21 ? Ui.red : index > 17 ? Ui.orange : sk.tint) : Qt.rgba(1, 1, 1, .1); Behavior on color { ColorAnimation { duration: 260 } } } } }
                        T { width: 40; anchors.verticalCenter: parent.verticalCenter; text: Math.round(rw.m[1]) + "%"; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone }
                    }
                }
            }
        }
    }
    Component {
        id: dial
        DkGlass {
            width: 40 + sk.rows.length * 130
            height: 150
            Row {
                x: 20; y: 16
                Repeater {
                    model: sk.rows.length
                    Item {
                        id: dl
                        required property int index
                        readonly property var m: sk.rows[index] || ["", 0]
                        property real v: m[1]
                        Behavior on v { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        width: 130; height: 124
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath { strokeColor: Qt.rgba(1, 1, 1, .12); strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 65; centerY: 62; radiusX: 50; radiusY: 50; startAngle: 145; sweepAngle: 250 } }
                            ShapePath { strokeColor: sk.heat(dl.m[1]); strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 65; centerY: 62; radiusX: 50; radiusY: 50; startAngle: 145; sweepAngle: Math.max(.1, 2.5 * Math.min(100, dl.v)) } }
                        }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 42; text: Math.round(dl.v); font.pixelSize: 30; font.weight: Font.DemiBold; elide: Text.ElideNone }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 92; text: dl.m[0]; font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone }
                    }
                }
            }
        }
    }
    Component {
        id: big
        Item {
            width: 330
            height: 132
            layer.enabled: true
            layer.effect: DkShade {}
            T { id: n; y: 98 - baselineOffset; text: Math.round(mon.cpu); font.pixelSize: 122; font.weight: Font.Black; font.letterSpacing: -6; color: sk.heat(mon.cpu); elide: Text.ElideNone }
            T { x: n.width + 4; y: 8; text: "%"; font.pixelSize: 34; font.weight: Font.Bold; elide: Text.ElideNone }
            Column { x: n.width + 44; y: 20; spacing: 6; Repeater { model: [Ui.tr("CPU") + (mon.freq > 0 ? "  " + (mon.freq / 1000).toFixed(1) + " GHz" : ""), "RAM  " + mon.ramu.toFixed(1) + " GB", "↓ " + Ui.rate(mon.down)]; T { required property string modelData; text: modelData; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideNone } } }
        }
    }
}
