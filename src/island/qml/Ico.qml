import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: r
    property string n
    property color c: "#ffffff"
    property real s: 18
    property real w: 1.8
    width: s
    height: s

    readonly property var d: Ui.icons[n] || ["", 0]
    Behavior on c { enabled: typeof cfg !== "undefined" && cfg.anim !== false; ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Shape {
        width: 24
        height: 24
        scale: r.s / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: r.c
            fillColor: r.d[1] ? r.c : "transparent"
            strokeWidth: r.d[2] || r.w
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: r.d[0] }
        }
    }
}
