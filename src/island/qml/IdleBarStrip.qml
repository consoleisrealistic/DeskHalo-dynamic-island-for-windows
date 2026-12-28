import QtQuick
import "."

Item {
    id: strip
    height: 34
    property bool example: false
    property bool active: true
    property bool hovered: false
    property bool motion: cfg.anim
    property date when: new Date()
    property point direction: Qt.point(0, 0)
    property real lid: 1
    readonly property var keys: [cfg.idleleft, cfg.idlecenter, cfg.idleright]
    readonly property var states: [cfg.idleleftwhen, cfg.idlecenterwhen, cfg.idlerightwhen]
    property int rotationIndex: 0

    function timeText(seconds) {
        return Qt.formatTime(when, cfg.h24 ? (seconds ? "HH:mm:ss" : "HH:mm")
                                          : (seconds ? "h:mm:ss AP" : "h:mm AP"))
    }
    function value(key) {
        switch (key) {
        case "clock": return timeText(false)
        case "seconds": return timeText(true)
        case "date": return Ui.fd(when, "ddd, d MMM")
        case "weather": return wx.ok ? Ui.deg(wx.temp, cfg.wxf) : example ? "24°" : ""
        case "battery": return mon.bat >= 0 ? Math.round(mon.bat) + "%" : example ? "84%" : ""
        case "cpu": return "CPU " + Math.round(mon.cpu) + "%"
        case "ram": return "RAM " + Math.round(mon.ram) + "%"
        case "network": return !example ? mon.nd || "" : "18 Mb/s"
        case "ping": return mon.ping >= 0 ? mon.ping + Ui.tr(" ms") : example ? "18 ms" : ""
        case "fps": return mon.fps >= 0 ? mon.fps + " FPS" : example ? "120 FPS" : ""
        case "tasks": return String(todo.counts.today || 0) + Ui.tr(" today")
        case "music": return media.has ? media.title : example ? Ui.tr("Night Drive") : ""
        case "timer": return tmr.mode ? Ui.clock(tmr.val) : example ? "04:32" : ""
        case "github": return github.overview.account ? (github.overview.streak || 0) + "d streak" : example ? "7d streak" : ""
        case "limits": {
            let best = null
            for (const l of crew.limits) for (const w of [["5h", l.five], ["7d", l.week]]) if (w[1] && (!best || w[1].p > best.p)) best = { p: w[1].p, w: w[0], id: l.id }
            if (!best) return example ? "5h 34%" : ""
            return (crew.limits.length > 1 ? (best.id === "codex" ? "Cx " : "CC ") : "") + best.w + " " + Math.round(best.p) + "%"
        }
        default: return ""
        }
    }

    Timer {
        interval: Math.max(2000, Math.min(30000, cfg.idlerotate))
        running: strip.active && strip.visible && strip.keys.includes("roll")
        repeat: true
        onTriggered: strip.rotationIndex = (strip.rotationIndex + 1) % 6
    }

    Repeater {
        model: strip.keys.length
        Item {
            id: zone
            required property int index
            readonly property string slotKey: strip.keys[index]
            readonly property string nextKey: slotKey === "roll"
                ? ["date", "weather", "cpu", "ram", "tasks", "battery"][strip.rotationIndex] : slotKey
            readonly property string nextCharacter: nextKey === "eyes" ? cfg.eyestyle : ""
            property string key: nextKey
            property string characterStyle: nextCharacter
            property real contentOpacity: 1
            property real lift: 0
            property bool ready: false
            onNextKeyChanged: transitionContent()
            onNextCharacterChanged: transitionContent()
            Component.onCompleted: { settle(); ready = true }
            function settle() {
                key = nextKey
                characterStyle = nextCharacter
                contentOpacity = 1
                lift = 0
            }
            function transitionContent() {
                if (!ready) return
                change.stop()
                if (strip.motion && strip.active && strip.visible && allowed)
                    change.restart()
                else settle()
            }
            SequentialAnimation {
                id: change
                NumberAnimation { target: zone; property: "contentOpacity"; to: 0; duration: 70 }
                ScriptAction { script: { zone.key = zone.nextKey; zone.characterStyle = zone.nextCharacter; zone.lift = 4 } }
                ParallelAnimation {
                    NumberAnimation { target: zone; property: "contentOpacity"; to: 1; duration: 160; easing.type: Easing.OutCubic }
                    NumberAnimation { target: zone; property: "lift"; to: 0; duration: 180; easing.type: Easing.OutCubic }
                }
            }
            Connections { target: strip; function onMotionChanged() { if (!strip.motion) { change.stop(); zone.settle() } } }
            readonly property string shownKey: strip.value(key) || slotKey !== "roll" ? key : "date"
            readonly property var itemInfo: IdleBarLayout.info(shownKey)
            readonly property string label: strip.value(key) || (slotKey === "roll" ? strip.value("date") : "")
            readonly property bool clock: key === "clock" || key === "seconds"
            readonly property bool allowed: IdleBarLayout.shown(strip.states[index], strip.hovered)
            x: index * strip.width / 3
            width: strip.width / 3
            height: strip.height
            opacity: allowed ? 1 : 0
            visible: allowed || opacity > 0
            Behavior on opacity { enabled: strip.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            clip: true
            Item {
                anchors.fill: parent
                opacity: zone.contentOpacity
                transform: Translate { y: zone.lift }

                CharacterEyes {
                    visible: zone.key === "eyes"
                    x: zone.index === 0 ? 8 : zone.index === 1 ? (zone.width - width) / 2 : zone.width - width - 8
                    anchors.verticalCenter: parent.verticalCenter
                    character: zone.characterStyle
                    direction: strip.direction
                    lid: strip.lid
                    animateGaze: strip.motion
                }

                Item {
                    visible: zone.label !== "" && zone.key !== "empty"
                    x: zone.index === 0 ? 8 : zone.index === 1 ? (zone.width - width) / 2 : zone.width - width - 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(zone.width - 16, labelText.implicitWidth + (badge.visible ? 16 : 0))
                    height: 24
                    Ico {
                        id: badge
                        visible: cfg.idleicons && !zone.clock
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        n: zone.shownKey === "weather" && wx.ok ? Ui.wxi(wx.code, wx.day) : zone.itemInfo[2]
                        s: 12
                        c: zone.itemInfo[3]
                    }
                    T {
                        id: labelText
                        x: badge.visible ? 16 : 0
                        width: parent.width - x
                        anchors.verticalCenter: parent.verticalCenter
                        text: zone.label
                        font.pixelSize: zone.clock ? 13 : 11
                        font.weight: Font.DemiBold
                        color: zone.clock ? Ui.fg : cfg.idlecolor ? zone.itemInfo[3] : Ui.fg
                    }
                }
            }
        }
    }
}
