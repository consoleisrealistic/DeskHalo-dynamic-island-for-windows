import QtQuick
import "."

// The week on one page, with a picture of it to save.
Item {
    id: r
    anchors.fill: parent
    readonly property var d: recap.data
    readonly property bool some: (d.tot || 0) > 300
    readonly property bool motion: cfg.anim
    readonly property color tint: cfg.theme >= 6 ? root.accent : "#ff9d7a"
    property real grow: 1
    property bool saving: false
    function dur(s) { const m = Math.round((s || 0) / 60); return m >= 60 ? Math.floor(m / 60) + Ui.tr("h ") + String(m % 60).padStart(2, "0") + Ui.tr("m") : m + Ui.tr("m") }
    readonly property real most: Math.max(1, ...(d.days || []).map(x => x.t))
    readonly property int diff: (d.prev || 0) > 1800 ? Math.round((d.tot - d.prev) / d.prev * 100) : 0
    function show(o) { recap.show(o); if (motion) up.restart() }
    Component.onCompleted: show(0)
    onVisibleChanged: if (visible) show(0)
    NumberAnimation { id: up; target: r; property: "grow"; from: 0; to: 1; duration: 700; easing.type: Easing.OutQuint }

    Row {
        spacing: 2
        Btn { objectName: "recapPrev"; n: "left"; s: 30; i: 12; dis: !r.d.more; onTap: r.show(r.d.off - 1) }
        Btn { n: "right"; s: 30; i: 12; dis: (r.d.off || 0) >= 0; onTap: r.show(r.d.off + 1) }
        T { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: (r.d.off || 0) === 0 ? Ui.tr("This week") : r.d.off === -1 ? Ui.tr("Last week") : r.d.label || ""; font.pixelSize: 15; font.weight: Font.Bold; elide: Text.ElideNone }
        T { visible: (r.d.off || 0) > -2; anchors.verticalCenter: parent.verticalCenter; leftPadding: 10; text: r.d.label || ""; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
    }
    Row {
        anchors.right: parent.right
        spacing: 6
        visible: r.some
        Chip { visible: recap.saved !== ""; height: 30; t: "Show in folder"; bg: "#1e1e21"; onTap: recap.reveal() }
        Chip { objectName: "recapSave"; height: 30; pad: 28; bg: "#1e1e21"; sel: !recap.saved; c: recap.saved ? Ui.green : "#f2f2f4"; t: recap.saved ? Ui.tr("Saved and copied") + "  ✓" : r.saving ? Ui.tr("Saving…") : Ui.tr("Save as picture"); onTap: if (!r.saving && !recap.saved) { r.saving = true; shot.active = true } }
    }
    // Drawn only when it is asked for, out of sight.
    Loader {
        id: shot
        active: false
        x: -4000
        sourceComponent: RecapCard { d: r.d }
        onLoaded: Qt.callLater(() => wait.restart())
        Timer { id: wait; interval: 260; onTriggered: if (shot.item && !shot.item.grabToImage(g => { const p = recap.target(); g.saveToFile(p); recap.keep(p); r.saving = false; shot.active = false }, Qt.size(1080, 1350))) { r.saving = false; shot.active = false } }
    }

    Item {
        visible: r.some
        y: 42
        width: parent.width
        height: parent.height - y
        Rectangle {
            id: hero
            width: 330
            height: parent.height
            radius: 20
            color: "#141416"
            T { x: 20; y: 16; text: r.dur(r.d.tot * (.6 + .4 * r.grow)); font.pixelSize: 40; font.weight: Font.Bold; font.letterSpacing: -1; elide: Text.ElideNone }
            T { x: 20; y: 66; width: parent.width - 40; text: r.diff === 0 ? Ui.tr("at the computer") : Math.abs(r.diff) + "% " + (r.diff > 0 ? Ui.tr("more than the week before") : Ui.tr("less than the week before")); font.pixelSize: 12; color: Ui.dim }
            Row {
                id: bars
                x: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                spacing: 8
                readonly property real bh: hero.height - 96 - 14 - 26
                Repeater {
                    model: r.d.days || []
                    Item {
                        id: b
                        required property var modelData
                        required property int index
                        readonly property bool best: index === r.d.best
                        width: (hero.width - 40 - 48) / 7
                        height: bars.bh + 26
                        Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 22; width: parent.width; height: Math.max(4, bars.bh * b.modelData.t / r.most * r.grow); radius: Math.min(9, height / 2); color: b.best ? r.tint : bh.hovered ? "#3a3a40" : "#2a2a2e"; Behavior on color { enabled: r.motion; ColorAnimation { duration: 140 } } }
                        T { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; text: bh.hovered ? r.dur(b.modelData.t) : b.modelData.d; font.pixelSize: bh.hovered ? 10 : 11; font.weight: b.modelData.now ? Font.Bold : Font.Normal; color: b.best || b.modelData.now ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                        HoverHandler { id: bh }
                    }
                }
            }
        }
        Column {
            x: hero.width + 24
            width: parent.width - x
            spacing: 7
            T { text: Ui.tr("Top apps"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
            Repeater {
                model: (r.d.apps || []).slice(0, 4)
                Item {
                    id: ar
                    required property var modelData
                    width: parent.width
                    height: 30
                    Item { anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; Rectangle { anchors.fill: parent; radius: 7; color: ar.modelData.col; visible: ai.status !== Image.Ready; T { anchors.centerIn: parent; text: ar.modelData.name.slice(0, 1); font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideNone } } Image { asynchronous: true; id: ai; anchors.fill: parent; source: ar.modelData.icon; mipmap: true } }
                    T { x: 34; y: 2; width: parent.width - 100; text: ar.modelData.name; font.pixelSize: 13; font.weight: Font.DemiBold }
                    T { anchors.right: parent.right; y: 2; text: r.dur(ar.modelData.t); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                    Rectangle { x: 34; y: 23; width: parent.width - 34; height: 4; radius: 2; color: "#1e1e21"; Rectangle { width: parent.width * ar.modelData.t / Math.max(1, r.d.apps[0].t) * r.grow; height: 4; radius: 2; color: ar.modelData.col } }
                }
            }
            Item { width: 1; height: 4 }
            Row {
                width: parent.width
                spacing: 20
                Column {
                    width: (parent.width - 20) * .52
                    spacing: 5
                    T { text: Ui.tr("On repeat"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
                    Repeater { model: (r.d.songs || []).slice(0, 3); Row { id: sr; required property var modelData; required property int index; width: parent.width; spacing: 8; T { width: 12; text: sr.index + 1; font.pixelSize: 12; font.weight: Font.Bold; color: r.tint; elide: Text.ElideNone } T { width: parent.width - 20; text: sr.modelData.t + (sr.modelData.a ? "  ·  " + sr.modelData.a : ""); font.pixelSize: 12 } } }
                    T { visible: !(r.d.songs || []).length; width: parent.width; text: Ui.tr("Songs you play from now on show up here"); font.pixelSize: 12; color: Ui.faint; wrapMode: Text.WordWrap }
                }
                Column {
                    width: (parent.width - 20) * .48
                    spacing: 5
                    T { text: Ui.tr("Highlights"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
                    T { visible: !!r.d.bestday; width: parent.width; text: Ui.tr("Busiest: ") + r.d.bestday; font.pixelSize: 12 }
                    T { visible: (r.d.long || 0) > 300; width: parent.width; text: Ui.tr("Longest focus: ") + r.dur(r.d.long); font.pixelSize: 12 }
                    T { width: parent.width; text: Ui.tr("Tasks done: ") + (r.d.done || 0); font.pixelSize: 12 }
                }
            }
        }
    }
    Column {
        visible: !r.some
        anchors.centerIn: parent
        spacing: 6
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "recap"; s: 34; w: 1.4; c: Ui.dim }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Nothing to show for this week yet"); font.pixelSize: 15; font.weight: Font.DemiBold }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: cfg.sttrack ? Ui.tr("Use the PC for a while and come back") : Ui.tr("Turn on Screen Time in Settings first"); font.pixelSize: 12; color: Ui.dim }
    }
}
