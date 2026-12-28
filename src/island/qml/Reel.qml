import QtQuick
import QtQuick.Effects
import "."
import "words.js" as Words

// Makes a short vertical video from a few lines of the song: pick the lines, pick a look, save.
Item {
    id: w
    signal quit()
    focus: true
    property real k: 0
    property bool closing: false
    // The song is kept as it was when the window opened, so the next one does not change the video.
    property var song: ({ t: "", a: "", pic: "", pal: ["#3d4466", "#5b4a78", "#2f5568"], hot: "#ffffff", lines: [], stamps: [], cues: [] })
    property int from: 0
    property int to: 0
    property real shift: 0
    readonly property var styles: ["Glow", "Poster", "Vinyl", "Cover", "Chat"]
    readonly property real lead: .7
    readonly property real most: 20
    readonly property var clip: make(from, to)
    readonly property bool busy: reel.st === "rec" || reel.st === "make" || reel.st === "end"
    function hold() {
        // Copies, because the lists of the player change with the next song.
        const own = (x) => JSON.parse(JSON.stringify(x))
        song = { t: media.title, a: media.artist, pic: media.hd || media.art, pal: media.pal.length >= 3 ? own(media.pal).map(String) : song.pal, hot: String(media.accent), lines: own(media.lines), stamps: own(media.stamps), cues: own(media.cues) }
        const n = song.lines.length
        let i = Math.max(0, Math.min(n - 1, media.at))
        while (i < n - 1 && !song.lines[i]) i++
        from = i
        to = i
        for (let j = i + 1; j < Math.min(n, i + 4) && fine(i, j); j++) if (song.lines[j]) to = j
        reel.fresh()
    }
    function stop(i) { return i + 1 < song.stamps.length ? Math.min(song.stamps[i + 1], song.stamps[i] + 7) : song.stamps[i] + 5 }
    function fine(i, j) { return stop(j) - song.stamps[i] + lead + 1 <= most }
    function make(i, j) {
        if (!song.lines.length) return { lines: [], dur: 4 }
        const t0 = song.stamps[i] - lead, out = []
        for (let q = i; q <= j; q++) {
            const ws = Words.split(song.lines, song.stamps, song.cues, q)
            if (ws.length) out.push({ ws: ws.map(o => ({ w: o.w, s: o.s - t0, e: o.e - t0 })), s: song.stamps[q] - t0 })
        }
        return { lines: out, dur: Math.min(most, Math.max(3.5, stop(j) - t0 + .5)) }
    }
    // A click starts at that line; a second click after it ends there.
    property bool half: false
    function press(i) {
        if (busy) return
        reel.fresh()
        if (half && i > from) { let e = i; while (e > from && !fine(from, e)) e--; to = e; half = false }
        else { from = i; to = i; half = true }
        aim()
    }
    Component.onCompleted: { hold(); forceActiveFocus(); if (cfg.anim) grow.start(); else k = 1 }
    function close() { if (closing) return; closing = true; if (cfg.anim) shrink.start(); else quit() }
    Keys.onEscapePressed: close()
    NumberAnimation { id: grow; target: w; property: "k"; to: 1; duration: 420; easing.type: Easing.OutQuint }
    SequentialAnimation { id: shrink; NumberAnimation { target: w; property: "k"; to: 0; duration: 200; easing.type: Easing.InCubic } ScriptAction { script: w.quit() } }

    // While the song plays, the picture follows it, so words and sound stay together whatever look is picked. The chosen part goes round and round.
    // Without the song, or with a player that cannot jump, the picture runs by its own clock.
    readonly property bool same: media.has && media.dur > 0 && media.title === song.t && media.artist === song.a
    readonly property real t0: song.lines.length ? song.stamps[from] - lead + cfg.lyoff : 0
    readonly property bool follow: same && media.play && !loose
    property bool loose: false
    property int missed: 0
    property real since: 9
    function aim() {
        play.t = 0
        if (follow) { since = 0; media.seek(Math.max(0, t0) / media.dur) }
    }
    FrameAnimation {
        id: play
        property real t: 0
        running: !w.closing && (!w.busy || reel.st === "rec")
        onTriggered: {
            w.since += frameTime
            const x = media.now() - w.t0
            if (reel.st === "rec") { t = Math.max(0, Math.min(w.clip.dur, x)); return }
            if (!w.follow) { t += Math.min(.1, frameTime); if (t > w.clip.dur) t = 0; return }
            if (w.since > 3) w.missed = 0
            if (x > w.clip.dur || x < -1.5) {
                // Two jumps in a row that did not last: this player does not take them.
                if (w.since < 3 && ++w.missed > 1) { w.loose = true; return }
                w.aim()
            } else t = Math.max(0, x)
        }
    }

    // Saving: one picture after another, each drawn at full size.
    property int n: 0
    property int all: 0
    function save() {
        if (busy || !clip.lines.length) return
        if (cfg.reelsnd && same && !loose) reel.record(t0, clip.dur)
        else shoot()
    }
    function shoot() {
        n = 0
        all = Math.round(clip.dur * 30)
        reel.begin(all, song.t + " - " + song.a)
        if (reel.st === "make") step()
    }
    function step() {
        if (reel.st !== "make" || n >= all) return
        full.t = n / 30
        Qt.callLater(grab)
    }
    function grab() {
        if (reel.st !== "make") return
        if (!full.ready) { late.restart(); return }
        const ok = full.grabToImage(r => { n++; if (reel.frame(r.image)) w.step() }, Qt.size(1080, 1920))
        if (!ok) reel.cancel()
    }
    Timer { id: late; interval: 60; onTriggered: w.grab() }
    Connections { target: reel; function onGo() { w.step() } function onTaken() { w.shoot() } }

    Rectangle { anchors.fill: parent; color: "#000000"; opacity: .62 * w.k }
    MouseArea { anchors.fill: parent; onClicked: w.close() }
    Item {
        id: shell
        width: Math.min(940, w.width - 48)
        height: Math.min(720, w.height - 48)
        anchors.centerIn: parent
        opacity: w.k
        scale: .96 + .04 * w.k
        MouseArea { anchors.fill: parent }
        RectangularShadow { anchors.fill: parent; radius: 26; blur: 80; offset.y: 24; color: Qt.rgba(0, 0, 0, .6) }
        Rectangle { anchors.fill: parent; radius: 26; color: "#0d0d0f"; border.width: 1; border.color: Qt.rgba(1, 1, 1, .08) }

        readonly property real ph: height - 56
        readonly property real pw: ph * 9 / 16
        // The preview
        Item {
            id: pv
            x: shell.width - shell.pw - 28; y: 28
            width: shell.pw; height: shell.ph
            Rectangle { id: pm; anchors.fill: parent; radius: 20; visible: false; layer.enabled: true; layer.smooth: true }
            Item {
                id: ps
                anchors.fill: parent
                layer.enabled: true
                layer.smooth: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: pm; maskThresholdMin: .5; maskSpreadAtMin: 1; autoPaddingEnabled: false }
                ReelScene { id: small; transformOrigin: Item.TopLeft; scale: pv.width / 1080; t: w.busy && reel.st !== "rec" ? full.t : play.t; dur: w.clip.dur; lines: w.clip.lines; pic: w.song.pic; title: w.song.t; artist: w.song.a; pal: w.song.pal; hot: w.song.hot; sty: cfg.reelsty; mark: cfg.reelmark }
            }
            Rectangle { x: 14; y: parent.height - 14; width: parent.width - 28; height: 3; radius: 1.5; color: Qt.rgba(1, 1, 1, .2); Rectangle { height: 3; radius: 1.5; color: "#ffffff"; width: parent.width * Math.min(1, small.t / w.clip.dur) } }
        }

        Item {
            x: 28; y: 24
            width: pv.x - 28 - 28
            height: shell.height - 48
            T { text: Ui.tr("Lyric video"); font.pixelSize: 22; font.weight: Font.Bold }
            Btn { anchors.right: parent.right; y: -3; n: "x"; s: 34; i: 13; c: Ui.dim; onTap: w.close() }
            T { y: 32; width: parent.width - 40; text: w.song.lines.length ? Ui.tr("Click the first line, then the last one") : Ui.tr("This song has no synced lyrics"); color: Ui.dim }
            ListView {
                id: ll
                y: 66
                width: parent.width
                height: parent.height - y - low.height - 18
                clip: true
                model: w.song.lines
                boundsBehavior: Flickable.StopAtBounds
                Component.onCompleted: Qt.callLater(() => positionViewAtIndex(Math.max(0, w.from - 2), ListView.Beginning))
                delegate: Item {
                    id: ld
                    required property string modelData
                    required property int index
                    readonly property bool on: index >= w.from && index <= w.to
                    readonly property bool can: !w.half || index <= w.from || w.fine(w.from, index)
                    width: ll.width
                    height: modelData ? 36 : 0
                    visible: modelData !== ""
                    objectName: "reelLine"
                    // One block for the whole choice: only its ends are round.
                    Rectangle { anchors.fill: parent; radius: ld.index === w.from || ld.index === w.to ? 10 : 0; color: ld.on ? "#26262a" : lm.containsMouse && ld.can ? "#161618" : "transparent"
                        Rectangle { visible: ld.on && ld.index === w.from && w.to > w.from; y: parent.height / 2; width: parent.width; height: parent.height / 2; color: "#26262a" }
                        Rectangle { visible: ld.on && ld.index === w.to && w.to > w.from; width: parent.width; height: parent.height / 2; color: "#26262a" } }
                    T { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 70; text: ld.modelData; font.pixelSize: 14; font.weight: ld.on ? Font.DemiBold : Font.Normal; color: ld.on ? Ui.fg : ld.can ? "#b4b4ba" : Ui.faint }
                    T { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: Ui.clock(w.song.stamps[ld.index]); font.pixelSize: 12; color: Ui.faint; elide: Text.ElideNone }
                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: w.press(ld.index) }
                }
            }
            Column {
                id: low
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: 14
                Row {
                    spacing: 6
                    Repeater { model: w.styles; Chip { required property string modelData; required property int index; objectName: "reelSty" + index; height: 32; pad: 26; t: modelData; bg: "#1e1e21"; sel: cfg.reelsty === index; c: sel ? "#f2f2f4" : Ui.fg; onTap: if (!w.busy) { reel.fresh(); cfg.reelsty = index } } }
                }
                Item {
                    width: parent.width; height: 26
                    Tog { id: sg; objectName: "reelSnd"; anchors.verticalCenter: parent.verticalCenter; v: cfg.reelsnd; onFlip: (v) => { if (!w.busy) { reel.fresh(); cfg.reelsnd = v } } }
                    T { anchors.left: sg.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Sound of the song"); elide: Text.ElideNone }
                }
                Item {
                    width: parent.width; height: 26
                    Tog { id: tg; anchors.verticalCenter: parent.verticalCenter; v: cfg.reelmark; onFlip: (v) => { if (!w.busy) { reel.fresh(); cfg.reelmark = v } } }
                    T { anchors.left: tg.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Small DeskHalo mark"); elide: Text.ElideNone }
                    T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: Math.round(w.clip.dur) + " s"; color: Ui.dim; elide: Text.ElideNone }
                }
                Item {
                    width: parent.width; height: 44
                    Rectangle {
                        id: sv
                        objectName: "reelSave"
                        readonly property bool dead: !w.clip.lines.length
                        visible: reel.st !== "ok"
                        width: parent.width - (w.busy ? 100 : 0); height: 44; radius: 14
                        color: w.busy ? "#26262a" : dead ? "#1e1e21" : sma.containsMouse ? "#ffffff" : "#f2f2f4"
                        Behavior on width { enabled: cfg.anim; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        DkClip { anchors.fill: parent; radius: 14; Rectangle { width: parent.width * reel.part; height: parent.height; color: Ui.blue; opacity: w.busy ? 1 : 0 } }
                        T { anchors.centerIn: parent; text: w.busy ? Ui.tr(reel.st === "rec" ? "Recording the song" : "Making the video") + "  " + Math.round(reel.part * 100) + "%" : Ui.tr("Save the video"); font.pixelSize: 14; font.weight: Font.Bold; color: w.busy ? "#ffffff" : sv.dead ? Ui.faint : "#0d0d0f"; elide: Text.ElideNone }
                        MouseArea { id: sma; anchors.fill: parent; enabled: !w.busy && !sv.dead; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: w.save() }
                    }
                    Chip { visible: w.busy; anchors.right: parent.right; height: 44; width: 92; bg: "#26262a"; t: "Cancel"; onTap: reel.cancel() }
                    Row {
                        visible: reel.st === "ok"
                        spacing: 8
                        Chip { objectName: "reelShow"; height: 44; pad: 36; fs: 13; sel: true; c: "#f2f2f4"; t: "Show in folder"; onTap: { reel.show(); w.close() } }
                        Chip { height: 44; pad: 36; fs: 13; bg: "#26262a"; t: "Play"; onTap: reel.play() }
                        Chip { id: rc; property bool ok: false; height: 44; pad: 36; fs: 13; bg: "#26262a"; t: ok ? "Copied" : "Copy file"; onTap: { ok = reel.copy(); rt.restart() } Timer { id: rt; interval: 1400; onTriggered: rc.ok = false } }
                    }
                }
                T { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; font.pixelSize: 12; color: reel.st === "bad" ? Ui.orange : Ui.dim; text: reel.st === "bad" ? reel.msg : reel.st === "ok" ? (reel.hush !== "" ? Ui.tr("Saved without sound") + " · " + reel.hush : reel.loud ? Ui.tr("Saved with the sound of the song") : Ui.tr("Saved. Add the song in Instagram, then it fits the words")) : !cfg.reelsnd ? Ui.tr("The video has no sound. Add the song in Instagram or any editor") : !w.same || w.loose ? Ui.tr("Play this song on the PC to get its sound into the video") : reel.st === "rec" ? Ui.tr("The part plays once and is recorded. Other sounds of the PC would be heard too") : Ui.tr("The part plays once while its sound is recorded, then the video is made") }
            }
        }
        // The full-size picture that is saved. It is drawn off the visible part.
        Item { width: 1; height: 1; clip: true; opacity: w.busy ? 1 : 0; visible: w.busy; ReelScene { id: full; dur: w.clip.dur; lines: w.clip.lines; pic: w.song.pic; title: w.song.t; artist: w.song.a; pal: w.song.pal; hot: w.song.hot; sty: cfg.reelsty; mark: cfg.reelmark } }
    }
}
