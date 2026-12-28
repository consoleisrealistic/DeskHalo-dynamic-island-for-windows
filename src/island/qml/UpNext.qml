import QtQuick
import "."

// The songs that come next. Tap one to go to it, or move it to the top. Rows glide to their new places.
Item {
    id: un
    property real u: 1
    property string who: "list"
    property bool on: visible
    property bool head: true
    property real rh: 58 * u
    readonly property bool ready: upnext.linked && upnext.mine
    onOnChanged: upnext.look(who, on)
    Component.onCompleted: { if (on) upnext.look(who, true); sync() }
    Component.onDestruction: if (upnext) upnext.look(who, false)

    ListModel { id: lm }
    function same(i, x) { const m = lm.get(i); return m.id === x.id }
    // Changes the list step by step, so only the rows that moved move.
    function sync() {
        const xs = upnext.rows
        for (let i = lm.count - 1; i >= 0; i--) if (!xs.some(x => x.id === lm.get(i).id)) lm.remove(i)
        for (let i = 0; i < xs.length; i++) {
            const x = xs[i], row = { id: x.id, t: x.t, a: x.a, d: x.d, p: x.p || "" }
            let at = -1
            for (let k = i; k < lm.count; k++) if (lm.get(k).id === x.id) { at = k; break }
            if (at < 0) lm.insert(i, row)
            else { if (at !== i) lm.move(at, i, 1); lm.set(i, row) }
        }
        while (lm.count > xs.length) lm.remove(lm.count - 1)
    }
    Connections { target: upnext; function onChg() { un.sync() } }

    Item {
        id: hd
        visible: un.head
        width: parent.width
        height: un.head ? 58 * un.u : 0
        T { text: Ui.tr("Playing next"); font.pixelSize: 24 * un.u; font.weight: Font.Bold; color: "#ffffff" }
        T { y: 31 * un.u; width: parent.width - 120 * un.u; text: upnext.msg || (un.ready ? media.album || Ui.tr("From Spotify") : ""); font.pixelSize: 14 * un.u; color: Qt.rgba(1, 1, 1, .6) }
        Row {
            anchors.right: parent.right
            visible: media.modes
            spacing: 8 * un.u
            Gl { u: un.u; n: "shuffle"; on: media.shuf; box: true; tip: "Shuffle"; onTap: media.shuffle() }
            Gl { u: un.u; n: "repeat"; on: media.rep > 0; dot: media.rep === 1 ? "1" : ""; box: true; tip: "Repeat"; onTap: media.loopy() }
        }
    }

    ListView {
        id: lv
        y: hd.height
        width: parent.width
        height: parent.height - y
        visible: un.ready && lm.count > 0
        clip: true
        model: lm
        boundsBehavior: Flickable.StopAtBounds
        add: Transition { enabled: cfg.anim; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 320 } NumberAnimation { property: "scale"; from: .92; to: 1; duration: 420; easing.type: Easing.OutCubic } }
        remove: Transition { enabled: cfg.anim; NumberAnimation { property: "opacity"; to: 0; duration: 200 } NumberAnimation { property: "x"; to: -40; duration: 260; easing.type: Easing.InCubic } }
        displaced: Transition { enabled: cfg.anim; NumberAnimation { properties: "x,y"; duration: 480; easing.type: Easing.OutQuint } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 } }
        move: Transition { enabled: cfg.anim; NumberAnimation { properties: "x,y"; duration: 520; easing.type: Easing.OutQuint } }
        delegate: Item {
            id: rw
            required property int index
            required property string t
            required property string a
            required property string p
            required property int d
            width: lv.width
            height: un.rh
            HoverHandler { id: rh }
            Rectangle { anchors.fill: parent; anchors.margins: 2 * un.u; anchors.leftMargin: -8 * un.u; anchors.rightMargin: -2 * un.u; radius: 14 * un.u; color: Qt.rgba(1, 1, 1, rm.pressed ? .16 : rh.hovered ? .1 : 0); Behavior on color { ColorAnimation { duration: 140 } } }
            Item {
                id: pc
                anchors.verticalCenter: parent.verticalCenter
                width: un.rh - 14 * un.u
                height: width
                scale: rh.hovered ? 1.04 : 1
                Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Rectangle { anchors.fill: parent; radius: 9 * un.u; color: Qt.hsva((rw.t.length * 37 + rw.a.length * 71) % 360 / 360, .45, .55, 1); Ico { anchors.centerIn: parent; n: "note"; s: parent.width * .44; c: Qt.rgba(1, 1, 1, .8) } }
                DkClip { anchors.fill: parent; radius: 9 * un.u; opacity: im.status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 260 } } Image { id: im; anchors.fill: parent; source: rw.p; sourceSize.width: 160; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true } }
            }
            T { x: pc.width + 14 * un.u; y: rw.height / 2 - 19 * un.u; width: parent.width - x - 66 * un.u; text: rw.t; font.pixelSize: 16 * un.u; font.weight: Font.DemiBold; color: "#ffffff" }
            T { x: pc.width + 14 * un.u; y: rw.height / 2 + 2 * un.u; width: parent.width - x - 66 * un.u; text: rw.a; font.pixelSize: 13 * un.u; color: Qt.rgba(1, 1, 1, .62) }
            T { anchors.right: parent.right; anchors.rightMargin: 10 * un.u; anchors.verticalCenter: parent.verticalCenter; text: rw.d ? Ui.clock(rw.d) : ""; font.pixelSize: 13 * un.u; color: Qt.rgba(1, 1, 1, .5); elide: Text.ElideNone; opacity: rh.hovered && rw.index > 0 ? 0 : 1; Behavior on opacity { NumberAnimation { duration: 140 } } }
            Rectangle { visible: rw.index < lm.count - 1; x: pc.width + 14 * un.u; anchors.bottom: parent.bottom; width: parent.width - x; height: 1; color: Qt.rgba(1, 1, 1, .08); opacity: rh.hovered ? 0 : 1 }
            MouseArea { id: rm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: upnext.jump(rw.index) }
            Gl { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; u: un.u * .9; n: "top"; tip: "Play this next"; opacity: rh.hovered && rw.index > 0 ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 140 } } onTap: upnext.top(rw.index) }
        }
    }

    // Nothing to list: say why, and what to do.
    Column {
        visible: !lv.visible
        anchors.centerIn: parent
        width: Math.min(parent.width, 380 * un.u)
        spacing: 9 * un.u
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "queue"; s: 34 * un.u; w: 1.5; c: Qt.rgba(1, 1, 1, .7) }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; font.pixelSize: 17 * un.u; font.weight: Font.Bold; color: "#ffffff"
            text: !upnext.mine ? Ui.tr("Up next works with Spotify") : !upnext.linked ? Ui.tr("See what plays next") : Ui.tr("Nothing is waiting") }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; font.pixelSize: 13 * un.u; color: Qt.rgba(1, 1, 1, .65)
            text: !upnext.mine ? Ui.tr("Windows does not tell other players' queues to apps") : !upnext.linked ? Ui.tr("Connect Spotify once in Settings. It needs Premium") : upnext.msg || Ui.tr("Start a playlist or an album on Spotify") }
        Chip { visible: upnext.mine && !upnext.linked; anchors.horizontalCenter: parent.horizontalCenter; height: 34 * un.u; pad: 34 * un.u; fs: 13 * un.u; sel: true; c: "#f2f2f4"; t: upnext.busy ? "Waiting…" : upnext.have ? "Connect Spotify" : "Set up"; onTap: { if (upnext.have) upnext.signin(); else hub.act("prefs:link") } }
    }
}
