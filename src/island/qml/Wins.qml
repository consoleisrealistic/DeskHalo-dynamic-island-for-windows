import QtQuick
import QtQuick.Effects
import "."

// Every open window as a live picture, as large as the space allows. Click one to go to it, or give it a place on the screen.
Item {
    id: r
    anchors.fill: parent
    readonly property bool on: root.st === "open" && root.page === "wins"
    readonly property color hue: cfg.theme >= 6 ? root.accent : Ui.blue
    property string sel: ""
    readonly property var list: { const q = find.text.trim().toLowerCase(); return q ? tile.rows.filter(w => (w.t + " " + w.a).toLowerCase().includes(q)) : tile.rows }
    readonly property int at: Math.max(0, list.findIndex(w => w.h === sel))
    readonly property var cur: list[at] || null
    onOnChanged: { tile.look(on); if (on) { find.text = ""; sel = ""; find.forceActiveFocus() } }
    Component.onCompleted: { if (on) { tile.look(true); find.forceActiveFocus() } }
    Component.onDestruction: if (tile) tile.look(false)
    function step(d) { if (list.length) { sel = list[(at + d + list.length) % list.length].h; show() } }
    // Up and down: the window in the next row that is closest.
    function hop(d) {
        const p = spots.list[at]; if (!p) return
        let best = -1, far = 1e9
        for (let i = 0; i < spots.list.length; i++) { const q = spots.list[i]; if (q.row === p.row + d) { const m = Math.abs(q.x + q.w / 2 - p.x - p.w / 2); if (m < far) { far = m; best = i } } }
        if (best >= 0) { sel = list[best].h; show() }
    }
    function show() { const p = spots.list[at]; if (p) fk.contentY = Math.max(0, Math.min(fk.contentHeight - fk.height, p.y < fk.contentY ? p.y - 8 : p.y + p.h > fk.contentY + fk.height ? p.y + p.h - fk.height + 8 : fk.contentY)) }
    function pick(w) { if (w) { tile.act(w.h, "focus"); root.shut() } }
    function close(w) { if (!w) return; tile.act(w.h, "close"); sel = "" }
    Connections { target: tile; function onNudge() { r.step(1) } }

    // Rows of pictures with their own shapes, in the largest size at which all of them fit.
    QtObject {
        id: spots
        readonly property int gap: 12
        readonly property int cap: 30
        readonly property string sig: r.list.map(w => Math.round((w.has ? Math.max(.62, Math.min(2.1, w.r)) : 1.5) * 20)).join(",")
        readonly property var plan: make(sig, fk.width - 14, fk.height - 10)
        readonly property var list: plan.at
        function lay(rs, H, W) {
            const rows = []; let row = [], w = 0
            for (let i = 0; i < rs.length; i++) {
                const q = Math.max(118, rs[i] * H)
                if (row.length && w + gap + q > W) { rows.push([row, w]); row = []; w = 0 }
                w += (row.length ? gap : 0) + q; row.push([i, q])
            }
            if (row.length) rows.push([row, w])
            return rows
        }
        function make(s, W, H) {
            if (!s || W < 50) return { at: [], h: 0 }
            const rs = s.split(",").map(x => x / 20)
            let ph = 210, rows
            for (;; ph -= 6) { rows = lay(rs, ph, W); if (ph <= 92 || rows.length * (ph + cap) + (rows.length - 1) * gap <= H) break }
            const all = rows.length * (ph + cap) + (rows.length - 1) * gap, out = []
            let y = 4 + Math.max(0, (H - all) / 2)
            rows.forEach((q, n) => { let x = 7 + (W - q[1]) / 2; q[0].forEach(p => { out[p[0]] = { x: x, y: y, w: p[1], h: ph + cap, row: n }; x += p[1] + gap }); y += ph + cap + gap })
            return { at: out, h: all }
        }
    }

    Rectangle {
        id: bar
        width: 250; height: 36; radius: 18
        color: "#1c1c20"
        Ico { x: 13; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 15; c: Ui.dim }
        TextInput {
            id: find
            objectName: "winFind"
            anchors.fill: parent; anchors.leftMargin: 38; anchors.rightMargin: 14
            verticalAlignment: TextInput.AlignVCenter
            color: Ui.fg; font.pixelSize: 13; clip: true; selectionColor: Ui.blue
            T { visible: !find.text; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Find a window"); color: Ui.dim }
            Keys.onPressed: (e) => {
                if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) r.step(1)
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) r.step(-1)
                else if (e.key === Qt.Key_Down) r.hop(1)
                else if (e.key === Qt.Key_Up) r.hop(-1)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) r.pick(r.cur)
                else if (e.key === Qt.Key_Delete && !find.text) r.close(r.cur)
                else if (e.key === Qt.Key_Escape) { if (find.text) find.text = ""; else root.shut() }
                else return
                e.accepted = true
            }
        }
    }
    T { visible: tile.msg !== ""; anchors.left: bar.right; anchors.leftMargin: 14; anchors.right: sbs.left; anchors.rightMargin: 10; anchors.verticalCenter: bar.verticalCenter; text: tile.msg; color: Ui.orange; font.pixelSize: 12 }
    Chip { id: sbs; objectName: "arr"; visible: tile.rows.filter(w => !w.min).length > 1; anchors.right: parent.right; height: 36; pad: 34; fs: 13; bg: "#1c1c20"; t: "Side by side"; onTap: tile.arrange(Math.min(4, tile.rows.filter(w => !w.min).length)) }

    Flickable {
        id: fk
        y: 46
        width: parent.width; height: parent.height - y - 80
        contentHeight: Math.max(height, spots.plan.h + 12)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Behavior on contentY { enabled: cfg.anim && !fk.moving; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        // One soft frame that glides to the chosen window.
        Rectangle {
            readonly property var p: spots.list[r.at] || ({ x: 0, y: 0, w: 0, h: 0 })
            visible: r.list.length > 0
            x: p.x - 5; y: p.y - 3; width: p.w + 10; height: p.h + 7
            radius: 17
            color: Qt.alpha(r.hue, .2)
            border.width: 2; border.color: r.hue
            component Glide: NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            Behavior on x { enabled: cfg.anim; Glide {} }
            Behavior on y { enabled: cfg.anim; Glide {} }
            Behavior on width { enabled: cfg.anim; Glide {} }
            Behavior on height { enabled: cfg.anim; Glide {} }
        }
        Repeater {
            model: r.list.length
            Item {
                id: wd
                required property int index
                readonly property var w: r.list[index] || ({ h: "", t: "", a: "", ic: "", r: 1.6, has: false, min: false })
                readonly property var p: spots.list[index] || ({ x: 0, y: 0, w: 0, h: 0 })
                readonly property bool on: r.at === index
                x: p.x; y: p.y; width: p.w; height: p.h
                HoverHandler { id: wh; onHoveredChanged: if (hovered && wd.w.h) r.sel = wd.w.h }
                Image { asynchronous: true; id: ic; x: 5; y: 5; width: 17; height: 17; source: wd.w.ic; mipmap: true; visible: wd.w.ic !== "" }
                T { x: ic.visible ? 28 : 6; y: 5; width: parent.width - x - (wh.hovered ? 28 : 4); text: wd.w.t || wd.w.a; font.pixelSize: 12; font.weight: Font.DemiBold; color: wd.on ? "#ffffff" : "#b9b9c0" }
                Item {
                    id: th
                    y: 27; width: parent.width; height: parent.height - 27 - 2
                    scale: wm.pressed ? .98 : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Rectangle { anchors.fill: parent; radius: 11; color: "#1c1c20" }
                    DkClip {
                        anchors.fill: parent
                        radius: 11
                        opacity: wd.w.has ? wd.w.min ? .45 : 1 : 0
                        Image { anchors.fill: parent; source: wd.w.has ? "image://win/" + wd.w.h + "?" + tile.rev : ""; cache: false; smooth: true; mipmap: true; fillMode: Image.PreserveAspectCrop; verticalAlignment: Image.AlignTop }
                    }
                    Rectangle { anchors.fill: parent; radius: 11; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .1) }
                    // A window that is minimized has no picture, so its app stands in for it.
                    Column {
                        visible: !wd.w.has
                        anchors.centerIn: parent
                        spacing: 7
                        Image { asynchronous: true; visible: wd.w.ic !== ""; anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 38; source: wd.w.ic; mipmap: true }
                        Ico { visible: wd.w.ic === ""; anchors.horizontalCenter: parent.horizontalCenter; n: "win"; s: 32; w: 1.3; c: Ui.dim }
                        T { visible: wd.w.min; anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Minimized"); font.pixelSize: 11; color: Ui.dim; elide: Text.ElideNone }
                    }
                }
                MouseArea { id: wm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.MiddleButton; onClicked: (e) => { if (e.button === Qt.MiddleButton) r.close(wd.w); else r.pick(wd.w) } }
                Btn { visible: wh.hovered; x: parent.width - 24; y: 2; s: 23; i: 10; n: "x"; bg: "#33333a"; hi: Ui.red; onTap: r.close(wd.w) }
            }
        }
    }
    Column {
        visible: !r.list.length
        anchors.centerIn: fk
        spacing: 8
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "wins"; s: 40; w: 1.3; c: Ui.dim }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: find.text ? Ui.tr("No window with that name") : Ui.tr("No open windows"); font.pixelSize: 15; font.weight: Font.DemiBold }
    }

    // Small screens. Press the part where the chosen window should go.
    Item {
        anchors.bottom: parent.bottom
        width: parent.width; height: 70
        enabled: !!r.cur
        opacity: r.cur ? 1 : .35
        Rectangle { width: parent.width; height: 1; color: "#232327" }
        Column {
            y: 20; width: 132
            T { width: parent.width; text: r.cur ? r.cur.a : ""; font.pixelSize: 13; font.weight: Font.Bold }
            T { width: parent.width; text: Ui.tr("Choose its place"); font.pixelSize: 11; color: Ui.dim }
        }
        Row {
            y: 13
            anchors.right: parent.right
            spacing: 9
            Repeater {
                model: [[["max", 0, 0, 1, 1]], [["left", 0, 0, .5, 1], ["right", .5, 0, .5, 1]], [["l23", 0, 0, .6667, 1], ["r3", .6667, 0, .3333, 1]], [["l3", 0, 0, .3333, 1], ["m3", .3333, 0, .3333, 1], ["r3", .6667, 0, .3333, 1]], [["tl", 0, 0, .5, .5], ["tr", .5, 0, .5, .5], ["bl", 0, .5, .5, .5], ["br", .5, .5, .5, .5]]]
                Rectangle {
                    id: sc
                    required property var modelData
                    width: 84; height: 54; radius: 11
                    color: "#161618"
                    border.width: 1; border.color: "#2c2c31"
                    Repeater {
                        model: sc.modelData
                        Rectangle {
                            id: zn
                            required property var modelData
                            objectName: "lay_" + modelData[0]
                            signal tap()
                            onTap: if (r.cur) tile.place(r.cur.h, modelData[0])
                            x: 4 + 76 * modelData[1] + (modelData[1] > 0 ? 1.5 : 0); y: 4 + 46 * modelData[2] + (modelData[2] > 0 ? 1.5 : 0)
                            width: 76 * modelData[3] - (modelData[3] < 1 ? modelData[1] > 0 && modelData[1] + modelData[3] < .99 ? 3 : 1.5 : 0); height: 46 * modelData[4] - (modelData[4] < 1 ? 1.5 : 0)
                            radius: 6
                            color: zm.containsMouse ? r.hue : "#3a3a41"
                            scale: zm.pressed ? .94 : 1
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Behavior on scale { NumberAnimation { duration: 90 } }
                            MouseArea { id: zm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: zn.tap() }
                        }
                    }
                }
            }
            Btn { visible: tile.screens > 1; anchors.verticalCenter: parent.verticalCenter; n: "full"; s: 38; i: 16; bg: "#1c1c20"; onTap: if (r.cur) tile.hop(r.cur.h) }
            Btn { anchors.verticalCenter: parent.verticalCenter; n: "undo"; s: 38; i: 16; bg: "#1c1c20"; onTap: if (r.cur) tile.undo(r.cur.h) }
        }
    }
}
