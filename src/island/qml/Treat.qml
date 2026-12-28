import QtQuick

// One piece of food, a bowl or a toy.
ShaderEffect {
    property int pic: 0
    property color cw: "#5aa9ff"
    property real eaten: 0
    property real spin: 0
    property real kind: pic
    property real px: 1.6 / Math.max(8, width * Screen.devicePixelRatio)
    property vector4d pe: Qt.vector4d(0, 0, 0, 0)
    fragmentShader: Qt.resolvedUrl("fx/treat.frag.qsb")
}
