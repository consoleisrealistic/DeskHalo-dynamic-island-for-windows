import QtQuick
import "."

// More calendar looks.
Item {
    id: mo
    property int sty: 0
    readonly property color tint: root.tint
    readonly property var t: root.now
    readonly property int doy: Math.round((new Date(t.getFullYear(), t.getMonth(), t.getDate()) - new Date(t.getFullYear(), 0, 1)) / 864e5) + 1
    readonly property int len: new Date(t.getFullYear(), 1, 29).getMonth() === 1 ? 366 : 365
    width: ld.item ? ld.item.width : 10
    height: ld.item ? ld.item.height : 10
    Loader { id: ld; sourceComponent: [page, year, type, week][mo.sty] || page }
    Component {
        id: page
        Item {
            width: 190
            height: 214
            layer.enabled: true
            layer.effect: DkShade {}
            Rectangle { x: 8; y: 12; width: 174; height: 196; radius: 18; color: "#d9d9de" }
            Rectangle { x: 4; y: 6; width: 182; height: 196; radius: 18; color: "#ececf0" }
            Rectangle { width: 190; height: 196; radius: 18; color: "#ffffff"
                Rectangle { width: parent.width; height: 48; topLeftRadius: 18; topRightRadius: 18; color: mo.tint; T { anchors.centerIn: parent; text: Ui.fd(mo.t, "MMMM"); font.pixelSize: 17; font.weight: Font.Bold; color: "#0b0b0c"; elide: Text.ElideNone } }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: 138 - baselineOffset; text: mo.t.getDate(); font.pixelSize: 92; font.weight: Font.Bold; color: "#17171a"; elide: Text.ElideNone }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: 162; text: Ui.fd(mo.t, "dddd"); font.pixelSize: 15; font.weight: Font.DemiBold; color: "#6a6a72"; elide: Text.ElideNone }
            }
        }
    }
    Component {
        id: year
        DkGlass {
            width: gd.width + 48
            height: gd.height + 78
            T { x: 24; y: 16; text: mo.t.getFullYear(); font.pixelSize: 18; font.weight: Font.Bold; elide: Text.ElideNone }
            T { anchors.right: parent.right; anchors.rightMargin: 24; y: 19; text: (mo.len - mo.doy) + Ui.tr(" days left"); font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone }
            DkGrid { id: gd; x: 24; y: 52; total: mo.len; columns: 31; dot: 7; gap: 4; lit: mo.doy; on: "#ffffff"; now: mo.tint }
        }
    }
    Component {
        id: type
        Item {
            width: Math.max(n.width, d.width) + 12
            height: 206
            layer.enabled: true
            layer.effect: DkShade {}
            T { id: d; x: 6; text: Ui.fd(mo.t, "dddd"); font.pixelSize: 26; font.weight: Font.DemiBold; color: mo.tint; elide: Text.ElideNone }
            T { id: n; y: 150 - baselineOffset; text: mo.t.getDate(); font.pixelSize: 150; font.weight: Font.Black; font.letterSpacing: -8; elide: Text.ElideNone }
            T { x: 6; y: 168; text: Ui.fd(mo.t, "MMMM yyyy"); font.pixelSize: 20; font.weight: Font.DemiBold; elide: Text.ElideNone }
        }
    }
    Component {
        id: week
        DkGlass {
            width: 340
            height: 104
            Row {
                x: 16; y: 14
                Repeater {
                    model: 7
                    Item {
                        required property int index
                        readonly property var dd: new Date(mo.t.getFullYear(), mo.t.getMonth(), mo.t.getDate() + index - 3)
                        readonly property bool on: index === 3
                        width: 44; height: 76
                        Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 20; color: parent.on ? mo.tint : "transparent" }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 12; text: Ui.fd(parent.dd, "ddd"); font.pixelSize: 11; color: parent.on ? "#0b0b0c" : Ui.dim; width: 42; horizontalAlignment: Text.AlignHCenter }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 36; text: parent.dd.getDate(); font.pixelSize: 19; font.weight: Font.Bold; color: parent.on ? "#0b0b0c" : index < 3 ? Ui.faint : Ui.fg; elide: Text.ElideNone }
                    }
                }
            }
        }
    }
}
