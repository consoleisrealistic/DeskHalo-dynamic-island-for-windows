import QtQuick

Row {
    id: r
    property color c: "#ffffff"
    property bool run: true
    property real t: 0
    property real h: 14
    property real w: 3
    readonly property var sp: [5.1, 3.7, 6.3, 4.4, 5.6]
    readonly property var ph: [0, 1.7, 3.1, .6, 2.3]
    spacing: 2
    height: h
    Repeater {
        model: 5
        Item {
            width: r.w
            height: r.h
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: r.w
                height: Math.max(r.w, r.h * (r.run ? .28 + .72 * Math.abs(Math.sin(r.t * r.sp[index] + r.ph[index])) : .22))
                radius: r.w / 2
                color: r.c
            }
        }
    }
}
