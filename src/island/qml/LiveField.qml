import QtQuick
import "."

// Part of the Live page: colours come from the page itself (id li).
Rectangle {
    id: fd
    property alias text: fi.text
    property alias input: fi
    property string hint
    property string ico: "search"
    property bool bad: false
    signal done()
    signal edited()
    height: 36
    radius: 12
    color: fi.activeFocus ? li.high : li.surf
    border.width: 1
    border.color: bad ? Qt.rgba(1, .27, .23, .7) : fi.activeFocus ? Qt.alpha(li.tint, .7) : "transparent"
    Behavior on color { enabled: li.motion; ColorAnimation { duration: 160 } }
    Behavior on border.color { enabled: li.motion; ColorAnimation { duration: 160 } }
    Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: fd.ico; s: 15; w: 1.8; c: fi.activeFocus ? li.tint : Ui.dim }
    TextInput {
        id: fi
        x: 36
        width: parent.width - 48
        anchors.verticalCenter: parent.verticalCenter
        color: Ui.fg
        font.pixelSize: 13
        clip: true
        selectByMouse: true
        selectionColor: Ui.blue
        onActiveFocusChanged: if (activeFocus) root.kb = true
        onTextEdited: fd.edited()
        onAccepted: fd.done()
        T { visible: !fi.text; width: fi.width; text: Ui.tr(fd.hint); color: Ui.dim; font.pixelSize: 13 }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; fi.forceActiveFocus(); e.accepted = false } }
}
