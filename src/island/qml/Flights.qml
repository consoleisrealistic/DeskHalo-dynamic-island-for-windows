import QtQuick
import QtQuick.Shapes
import "."

// Flights you follow, each with its plane on an arc between the two cities.
Item {
    id: r
    readonly property var names: ({ wait: "Not in the air yet", soon: "At the airport", air: "In the air", down: "Landed" })
    function add() { fly.add(inp.text) }
    property int had: fly.items.length
    onHadChanged: if (had > 0) inp.text = ""

    LiveField { id: inp; width: parent.width - gb.width - 8; ico: "fly"; bad: fly.err !== ""; hint: "Flight number, like 6E 2341 or AI 101"; input.objectName: "flightInput"; input.maximumLength: 14; onEdited: if (fly.err) fly.calm(); onDone: r.add() }
    LiveGo { id: gb; anchors.right: parent.right; t: fly.busy ? "Looking…" : "Follow"; onTap: r.add() }
    T { x: 6; y: 40; width: parent.width - 8; visible: fly.err !== ""; text: Ui.tr(fly.err); color: "#ff6961"; font.pixelSize: 12 }

    ListView {
        id: ls
        y: fly.err ? 62 : 46
        width: parent.width
        height: parent.height - y - 20
        Behavior on y { enabled: li.motion; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        clip: true
        spacing: 8
        boundsBehavior: Flickable.StopAtBounds
        model: fly.items
        delegate: Rectangle {
            id: c
            required property var modelData
            readonly property var f: modelData
            readonly property bool air: f.st === "air"
            readonly property bool down: f.st === "down"
            readonly property color hot: down ? Ui.green : air ? li.tint : Ui.dim
            property real p: down ? 1 : f.pct
            Behavior on p { enabled: li.motion; NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
            width: ls.width
            height: 128
            radius: 20
            color: li.surf
            T { x: 20; y: 14; width: 240; text: c.f.no + (c.f.line ? "  ·  " + c.f.line : ""); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 44; y: 10; width: stt.implicitWidth + 20; height: 24; radius: 12; color: Qt.alpha(c.hot, .16); T { id: stt; anchors.centerIn: parent; text: Ui.tr(r.names[c.f.st] || "") + (c.air && !c.f.sure ? Ui.tr(" · estimated") : ""); font.pixelSize: 11; font.weight: Font.DemiBold; color: c.hot; elide: Text.ElideNone } }
            Btn { anchors.right: parent.right; anchors.rightMargin: 10; y: 8; n: "x"; s: 28; i: 11; c: Ui.dim; onTap: fly.remove(c.f.no) }
            Column { x: 20; y: 50; width: 120; T { text: c.f.a.c; font.pixelSize: 30; font.weight: Font.Bold; elide: Text.ElideNone } T { width: 120; text: c.f.a.city; font.pixelSize: 12; color: Ui.dim } }
            Column { anchors.right: parent.right; anchors.rightMargin: 20; y: 50; width: 120; T { width: 120; horizontalAlignment: Text.AlignRight; text: c.f.b.c; font.pixelSize: 30; font.weight: Font.Bold; elide: Text.ElideNone } T { width: 120; horizontalAlignment: Text.AlignRight; text: c.f.b.city; font.pixelSize: 12; color: Ui.dim } }
            Item {
                id: arc
                x: 150
                y: 30
                width: parent.width - 300
                height: 56
                // A quadratic curve from corner to corner, 42 px high in the middle.
                function at(t) { return Qt.point(t * width, 50 - 168 * t * (1 - t)) }
                Repeater { model: 45; Rectangle { required property int index; readonly property real t: index / 44; readonly property var o: { arc.width; return arc.at(t) } x: o.x - width / 2; y: o.y - height / 2; width: t <= c.p ? 4 : 3; height: width; radius: width / 2; color: t <= c.p ? c.hot : Qt.rgba(1, 1, 1, .22) } }
                Item {
                    readonly property var o: { arc.width; return arc.at(c.p) }
                    readonly property var o2: arc.at(Math.min(1, c.p + .02))
                    readonly property var o1: arc.at(Math.max(0, c.p - .02))
                    x: o.x; y: o.y
                    Rectangle { x: -15; y: -15; width: 30; height: 30; radius: 15; color: c.hot; Ico { anchors.centerIn: parent; n: "fly"; s: 18; w: 1.8; c: li.ink; rotation: 90 + Math.atan2(parent.parent.o2.y - parent.parent.o1.y, parent.parent.o2.x - parent.parent.o1.x) * 180 / Math.PI } }
                }
            }
            T { x: 150; y: 88; width: parent.width - 300; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13; font.weight: Font.DemiBold; text: c.air ? Ui.tr("Lands in about ") + root.span(c.f.eta - root.now.getTime() / 1000) + "  ·  " + root.time(new Date(c.f.eta * 1000)) : c.down ? Ui.tr("Arrived") : c.f.full + " km" }
            T { x: 130; y: 106; width: parent.width - 260; visible: c.air; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: Ui.dim; text: c.f.left + Ui.tr(" km left") + "  ·  " + Math.round(c.f.gs * 1.852) + " km/h  ·  " + Math.round(c.f.alt * .3048 / 100) * 100 + " m" }
        }
    }
    LiveEmpty { visible: ls.count === 0; anchors.horizontalCenter: parent.horizontalCenter; y: 78; width: 440; n: "fly"; t: "Follow a flight"; d: "See how far it is and when it lands. The island tells you when it takes off, 30 minutes before landing, and when it is down." }
    T { anchors.bottom: parent.bottom; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: Ui.faint; text: Ui.tr("Live position only, so no gate or delay details.") + " Data: adsb.lol, adsb.fi (ODbL), adsbdb.com" }
}
