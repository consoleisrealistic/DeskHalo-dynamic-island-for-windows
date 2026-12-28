import QtQuick
import "."

// The week as a picture to keep or share: 1080 × 1350, the size a post or a story takes.
Rectangle {
    id: c
    width: 1080
    height: 1350
    property var d: ({})
    readonly property var pal: ["#2b1d52", "#141026", "#ff9d7a", "#c5a4ff"]
    function dur(s) { const m = Math.round((s || 0) / 60); return m >= 60 ? Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m" : m + "m" }
    readonly property real top_: Math.max(1, ...(d.days || []).map(x => x.t))
    gradient: Gradient { GradientStop { position: 0; color: c.pal[0] } GradientStop { position: 1; color: c.pal[1] } }
    clip: true
    // A low sun behind the bars, drawn as plain rings.
    Repeater { model: 4; Rectangle { required property int index; anchors.horizontalCenter: parent.right; anchors.horizontalCenterOffset: -70; y: 120 - width / 2; width: 300 + index * 190; height: width; radius: width / 2; color: index ? "transparent" : c.pal[2]; border.width: index ? 2 : 0; border.color: Qt.alpha(c.pal[2], .34 - index * .08) } }
    T { x: 80; y: 84; text: Ui.tr("My week"); font.pixelSize: 40; font.weight: Font.DemiBold; color: "#ffffff"; elide: Text.ElideNone }
    T { x: 80; y: 138; text: c.d.label || ""; font.pixelSize: 28; color: Qt.rgba(1, 1, 1, .62); elide: Text.ElideNone }
    T { x: 76; y: 214; text: c.dur(c.d.tot); font.pixelSize: 148; font.weight: Font.Bold; font.letterSpacing: -5; color: "#ffffff"; elide: Text.ElideNone }
    T { x: 80; y: 388; text: Ui.tr("at the computer"); font.pixelSize: 30; color: Qt.rgba(1, 1, 1, .62); elide: Text.ElideNone }
    Row {
        x: 80; y: 480; spacing: 20
        Repeater {
            model: c.d.days || []
            Item {
                id: b
                required property var modelData
                required property int index
                width: 114; height: 270
                Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 46; width: parent.width; height: Math.max(10, 210 * b.modelData.t / c.top_); radius: 18; color: b.index === c.d.best ? c.pal[2] : Qt.rgba(1, 1, 1, .16) }
                T { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; text: b.modelData.d; font.pixelSize: 24; color: Qt.rgba(1, 1, 1, b.index === c.d.best ? 1 : .55); elide: Text.ElideNone }
            }
        }
    }
    Column {
        x: 80; y: 800; width: 440; spacing: 22
        T { text: Ui.tr("Top apps"); font.pixelSize: 26; font.weight: Font.DemiBold; color: c.pal[3]; elide: Text.ElideNone }
        Repeater {
            model: (c.d.apps || []).slice(0, 4)
            Row { id: ar; required property var modelData; spacing: 18
                Item { width: 48; height: 48; Rectangle { anchors.fill: parent; radius: 13; color: ar.modelData.col; visible: ai.status !== Image.Ready; T { anchors.centerIn: parent; text: ar.modelData.name.slice(0, 1); font.pixelSize: 25; font.weight: Font.Bold; color: "#ffffff" } } Image { asynchronous: true; id: ai; anchors.fill: parent; source: ar.modelData.icon; mipmap: true } }
                T { width: 230; anchors.verticalCenter: parent.verticalCenter; text: ar.modelData.name; font.pixelSize: 28; font.weight: Font.DemiBold; color: "#ffffff" }
                T { anchors.verticalCenter: parent.verticalCenter; text: c.dur(ar.modelData.t); font.pixelSize: 26; color: Qt.rgba(1, 1, 1, .62); elide: Text.ElideNone } }
        }
    }
    Column {
        x: 590; y: 800; width: 420; spacing: 22
        T { text: (c.d.songs || []).length ? Ui.tr("On repeat") : Ui.tr("Also this week"); font.pixelSize: 26; font.weight: Font.DemiBold; color: c.pal[3]; elide: Text.ElideNone }
        Repeater {
            model: (c.d.songs || []).slice(0, 3)
            Column { id: sr; required property var modelData; width: 420; spacing: 2
                T { width: parent.width; text: sr.modelData.t; font.pixelSize: 28; font.weight: Font.DemiBold; color: "#ffffff" }
                T { width: parent.width; text: sr.modelData.a; font.pixelSize: 23; color: Qt.rgba(1, 1, 1, .62) } }
        }
        T { visible: (c.d.long || 0) > 600; width: parent.width; text: Ui.tr("Longest focus") + "  " + c.dur(c.d.long); font.pixelSize: 26; color: "#ffffff" }
        T { visible: (c.d.done || 0) > 0; width: parent.width; text: Ui.tr("Tasks done") + "  " + (c.d.done || 0); font.pixelSize: 26; color: "#ffffff" }
    }
    Rectangle { x: 80; y: 1262; width: 46; height: 17; radius: 9; color: "#000000"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .4); Rectangle { x: 29; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: "#30d158" } }
    T { x: 142; y: 1252; text: "DeskHalo"; font.pixelSize: 26; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, .8); elide: Text.ElideNone }
}
