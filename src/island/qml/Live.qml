import QtQuick
import "."

// Live: scores, markets, flights and nearby PCs. Surfaces are see-through whites, so every island theme shows through.
Item {
    id: li
    anchors.fill: parent
    property string tab: "scores"
    readonly property bool themed: cfg.theme >= 6
    readonly property color tint: themed ? root.accent : "#ff7a59"
    readonly property color surf: Qt.rgba(1, 1, 1, .055)
    readonly property color high: Qt.rgba(1, 1, 1, .11)
    readonly property color ink: "#0d0d0f"
    readonly property bool motion: cfg.anim
    readonly property int nlive: live.scores.filter(x => x.st === "in").length
    readonly property var tabs: [["scores", "Scores", "ball"], ["markets", "Markets", "up"]].concat(cfg.lnews ? [["news", "News", "globe"]] : []).concat([["fly", "Flights", "fly"], ["near", "Nearby", "nearby"]])
    readonly property int at: Math.max(0, tabs.findIndex(t => t[0] === tab))
    readonly property int seat: tabs.length > 4 ? 98 : 104
    onTabsChanged: if (!tabs.some(t => t[0] === tab)) tab = "scores"
    function go(t) { if (t !== tab) { tab = t } }
    function hop() { if (root.livetab !== undefined && root.livetab !== "") { go(root.livetab); root.livetab = "" } }
    Component.onCompleted: hop()
    Connections { target: root; ignoreUnknownSignals: true; function onLivetabChanged() { li.hop() } }
    function hue(s) { let h = 0; s = String(s || "?"); for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 360; return Qt.hsla(h / 360, .5, .42, 1) }

    // Tabs, with one highlight that slides between them.
    Rectangle {
        id: seg
        width: li.tabs.length * li.seat + 8
        height: 36
        radius: 18
        color: li.surf
        Rectangle { x: 4 + li.at * li.seat; y: 4; width: li.seat; height: 28; radius: 14; color: li.tint; Behavior on x { enabled: li.motion; NumberAnimation { duration: 320; easing.type: Easing.OutQuint } } }
        Row {
            x: 4; y: 4
            Repeater {
                model: li.tabs
                Item {
                    id: tb
                    required property var modelData
                    required property int index
                    readonly property bool on: li.at === index
                    width: li.seat; height: 28
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Ico { anchors.verticalCenter: parent.verticalCenter; n: tb.modelData[2]; s: 14; w: 2; c: tb.on ? li.ink : tm.containsMouse ? Ui.fg : Ui.dim }
                        T { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, li.seat - 34); text: Ui.tr(tb.modelData[1]); font.pixelSize: 12; font.weight: Font.DemiBold; color: tb.on ? li.ink : tm.containsMouse ? Ui.fg : Ui.dim }
                        Rectangle { visible: tb.index === 0 && li.nlive > 0; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: tb.on ? "#c4001d" : Ui.red; SequentialAnimation on opacity { running: li.motion && li.nlive > 0; loops: Animation.Infinite; NumberAnimation { to: .3; duration: 800 } NumberAnimation { to: 1; duration: 800 } } }
                    }
                    MouseArea { id: tm; objectName: "live_" + tb.modelData[0]; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: li.go(tb.modelData[0]) }
                }
            }
        }
    }
    Rectangle {
        anchors.right: parent.right
        y: 4
        readonly property bool cam: live.cam.length > 0
        readonly property color col: cam ? Ui.green : Ui.orange
        visible: live.cam.length > 0 || live.mic.length > 0
        width: pr.implicitWidth + 22
        height: 28
        radius: 14
        color: Qt.alpha(col, .14)
        Row {
            id: pr
            anchors.centerIn: parent
            spacing: 6
            Rectangle { width: 6; height: 6; radius: 3; color: parent.parent.col; anchors.verticalCenter: parent.verticalCenter }
            T { width: Math.min(implicitWidth, 138); text: live.cam.concat(live.mic).filter((x, i, a) => a.indexOf(x) === i).join(", ") + " · " + (live.cam.length && live.mic.length ? Ui.tr("camera and mic") : live.cam.length ? Ui.tr("camera") : Ui.tr("mic")); font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.parent.col }
        }
    }

    Item {
        y: 48
        width: parent.width
        height: parent.height - y
        clip: true
        Repeater {
            model: li.tabs
            Loader {
                id: pane
                required property var modelData
                required property int index
                readonly property bool on: li.tab === modelData[0]
                width: parent.width
                height: parent.height
                active: on || opacity > 0
                opacity: on ? 1 : 0
                x: on ? 0 : index < li.at ? -36 : 36
                enabled: on
                Behavior on opacity { enabled: li.motion; NumberAnimation { duration: pane.on ? 260 : 120; easing.type: Easing.OutCubic } }
                Behavior on x { enabled: li.motion; NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
                sourceComponent: modelData[0] === "scores" ? scores : modelData[0] === "markets" ? markets : modelData[0] === "news" ? headlines : modelData[0] === "fly" ? flights : near
            }
        }
    }
    Component { id: scores; LiveScores {} }
    Component { id: markets; LiveMarkets {} }
    Component { id: headlines; LiveNews {} }
    Component { id: flights; Flights {} }
    Component { id: near; LiveNear {} }
}
