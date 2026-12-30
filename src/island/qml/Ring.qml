import QtQuick
import QtQuick.Shapes

Item {
    id: r
    property real v: 0
    property real w: 3
    property color c: "#ffffff"
    property color bg: Qt.rgba(1, 1, 1, .14)
    property real sv: v
    Behavior on sv { enabled: r.visible; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
    Behavior on c { ColorAnimation { duration: 300 } }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: r.bg
            strokeWidth: r.w
            fillColor: "transparent"
            PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: r.width / 2 - r.w / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: r.sv > 0.001 ? r.c : "transparent"
            strokeWidth: r.w
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: r.width / 2 - r.w / 2; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0, Math.min(1, r.sv)) }
        }
    }
}
