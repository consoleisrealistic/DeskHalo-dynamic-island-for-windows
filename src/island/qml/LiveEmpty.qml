import QtQuick
import "."

// Part of the Live page: colours come from the page itself (id li).
Column {
    id: em
    property string t
    property string d
    property string n: "live"
    width: 380
    spacing: 6
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 72; height: 72
        Repeater { model: 2; Rectangle { id: rip; required property int index; anchors.centerIn: parent; width: 44; height: 44; radius: 22; color: "transparent"; border.width: 1.5; border.color: li.tint; opacity: 0
            SequentialAnimation { running: em.visible && li.motion; loops: Animation.Infinite; PauseAnimation { duration: rip.index * 1100 } ParallelAnimation { NumberAnimation { target: rip; property: "scale"; from: 1; to: 1.7; duration: 2200; easing.type: Easing.OutCubic } NumberAnimation { target: rip; property: "opacity"; from: .5; to: 0; duration: 2200 } } PauseAnimation { duration: (1 - rip.index) * 1100 } } } }
        Rectangle { anchors.centerIn: parent; width: 48; height: 48; radius: 24; color: Qt.tint("#161618", Qt.alpha(li.tint, .22)); Ico { anchors.centerIn: parent; n: em.n; s: 22; w: 1.7; c: li.tint } }
    }
    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr(em.t); font.pixelSize: 15; font.weight: Font.Bold }
    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr(em.d); font.pixelSize: 12; color: Ui.dim; wrapMode: Text.Wrap; maximumLineCount: 3 }
}
