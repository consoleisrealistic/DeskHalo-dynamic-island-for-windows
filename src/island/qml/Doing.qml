import QtQuick
import "."

// What DeskHalo was told, and the steps it takes, ticked off one by one.
Item {
    id: r
    readonly property bool hears: talk.st !== "" && talk.order_
    readonly property bool busy: hears || doer.st !== ""
    signal over()
    // Typed words already stand in the box above.
    property string typed
    Connections { target: doer; function onDone(good) { if (good) bye.restart() } }
    Timer { id: bye; interval: 1500; onTriggered: { if (doer.st !== "done") return; doer.clear(); r.over() } }

    // Listening
    Item {
        anchors.fill: parent
        visible: r.hears
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 54
            height: 90
            spacing: 5
            Repeater {
                model: 41
                Rectangle {
                    required property int index
                    // The newest sound is in the middle and runs out to both sides.
                    readonly property int far: Math.abs(index - 20)
                    readonly property real lv: talk.st === "on" ? talk.levels[Math.max(0, 13 - Math.floor(far * .68))] || 0 : 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4
                    height: 5 + 78 * lv * (1 - far / 28)
                    radius: 2
                    color: Ui.blue
                    opacity: 1 - far / 26
                    Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                }
            }
        }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 170; text: talk.st === "busy" ? Ui.tr("Got it…") : Ui.tr("Listening"); font.pixelSize: 20; font.weight: Font.Bold; elide: Text.ElideNone }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 200; visible: talk.st === "on"; text: Ui.tr("Say everything you want done, then press the shortcut again or click Done"); font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 240
            spacing: 8
            visible: talk.st === "on"
            Chip { objectName: "doerDone"; height: 34; pad: 32; sel: true; c: "#f2f2f4"; t: "Done"; onTap: talk.order() }
            Chip { height: 34; pad: 32; bg: "#26262a"; t: "Cancel"; onTap: talk.cancel() }
        }
    }

    // What was said
    T { id: said; readonly property bool twice: text === r.typed.trim().replace(/\s+/g, " "); visible: !r.hears && doer.st !== "" && !twice; x: 14; y: 14; width: parent.width - 28; text: doer.said; font.pixelSize: 18; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 2 }
    Row {
        visible: !r.hears && doer.st === "think"
        x: 14; y: said.visible ? said.y + said.height + 18 : 18
        spacing: 10
        Repeater {
            model: 3
            Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: Ui.blue
                SequentialAnimation on opacity { running: doer.st === "think"; loops: Animation.Infinite; PauseAnimation { duration: index * 140 } NumberAnimation { from: .25; to: 1; duration: 320 } NumberAnimation { to: .25; duration: 420 } PauseAnimation { duration: 420 - index * 140 } } }
        }
        T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Working out the steps"); font.pixelSize: 13; color: Ui.dim; elide: Text.ElideNone }
    }
    ListView {
        id: ls
        visible: !r.hears && doer.steps.length > 0
        x: 14; y: said.visible ? said.y + said.height + 14 : 10
        width: parent.width - 28
        height: Math.min(contentHeight, parent.height - y - foot.height - 10)
        clip: true
        model: doer.steps.length
        boundsBehavior: Flickable.StopAtBounds
        readonly property int at: doer.steps.findIndex(x => x.st === "run")
        onAtChanged: if (at >= 0) positionViewAtIndex(at, ListView.Contain)
        delegate: Item {
            id: d
            required property int index
            readonly property var x0: doer.steps[index] || ({ k: "", o: "", st: "", m: "" })
            readonly property var kind: r.kinds[x0.k] || ["", "dot"]
            readonly property bool two: x0.m !== ""
            width: ls.width
            height: two ? 54 : 44
            opacity: 0
            Component.onCompleted: if (cfg.anim) come.start(); else opacity = 1
            SequentialAnimation { id: come; PauseAnimation { duration: d.index * 55 } ParallelAnimation { NumberAnimation { target: d; property: "opacity"; to: 1; duration: 240 } NumberAnimation { target: tr0; property: "y"; from: 14; to: 0; duration: 380; easing.type: Easing.OutQuint } } }
            transform: Translate { id: tr0 }
            // The line down to the next step fills once this one is done.
            Rectangle { visible: d.index < doer.steps.length - 1; x: 13; y: 34; width: 2; height: d.height - 26; radius: 1; color: "#26262a"; Rectangle { width: 2; height: d.x0.st === "ok" || d.x0.st === "bad" ? parent.height : 0; radius: 1; color: d.x0.st === "bad" ? Ui.orange : Ui.green; Behavior on height { enabled: cfg.anim; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } } }
            Rectangle {
                y: 8; width: 28; height: 28; radius: 14
                color: d.x0.st === "ok" ? Ui.green : d.x0.st === "bad" ? Ui.orange : "#1e1e21"
                Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 200 } }
                Ico { anchors.centerIn: parent; n: d.x0.st === "ok" ? "check" : d.x0.st === "bad" ? "x" : d.kind[1]; s: d.x0.st === "ok" || d.x0.st === "bad" ? 13 : 14; w: d.x0.st === "ok" || d.x0.st === "bad" ? 3 : 1.9; c: d.x0.st === "ok" || d.x0.st === "bad" ? "#0b0b0d" : d.x0.st === "run" ? Ui.fg : Ui.dim }
                Ring { anchors.fill: parent; visible: d.x0.st === "run"; w: 2; v: .3; c: Ui.blue; RotationAnimation on rotation { running: d.x0.st === "run"; loops: Animation.Infinite; from: 0; to: 360; duration: 800 } }
            }
            Row {
                x: 42; y: d.two ? 6 : 12
                spacing: 6
                T { id: vb; visible: text !== ""; text: d.kind[0] ? Ui.tr(d.kind[0]) : ""; font.pixelSize: 14; color: d.x0.o ? Ui.dim : Ui.fg; font.weight: d.x0.o ? Font.Normal : Font.DemiBold; elide: Text.ElideNone }
                T { width: Math.min(implicitWidth, d.width - 60 - vb.width); text: d.x0.loc ? Ui.tr(d.x0.o) : d.x0.o; font.pixelSize: 14; font.weight: Font.DemiBold }
                T { visible: !!d.x0.w; text: d.x0.w || ""; font.pixelSize: 14; color: Ui.dim; elide: Text.ElideNone }
            }
            T { visible: d.two; x: 42; y: 27; width: parent.width - 50; text: d.x0.m; font.pixelSize: 12; color: d.x0.st === "bad" ? Ui.orange : Ui.dim }
        }
    }
    readonly property var kinds: doer.kinds

    Item {
        id: foot
        visible: !r.hears && (doer.st === "sure" || doer.st === "no" || (doer.st === "done" && !bye.running) || (doer.st === "run"))
        x: 14
        y: doer.steps.length ? ls.y + ls.height + 8 : (said.visible ? said.y + said.height + 12 : 14)
        width: parent.width - 28
        height: (ft.visible ? ft.height + 12 : 0) + fr.height
        T { id: ft; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; visible: text !== ""; text: doer.msg; font.pixelSize: 13; color: Ui.dim }
        Row {
            id: fr
            y: ft.visible ? ft.height + 12 : 0
            spacing: 8
            Chip { objectName: "doerYes"; visible: doer.st === "sure"; height: 34; pad: 32; sel: true; c: "#f2f2f4"; t: "Do it"; onTap: doer.sure() }
            Chip { visible: doer.st === "no" && doer.question; height: 34; pad: 32; sel: true; c: "#f2f2f4"; t: "Ask"; onTap: doer.toask() }
            Chip { visible: doer.st === "no" && !doer.question && !asker.keyok; height: 34; pad: 32; sel: true; c: "#f2f2f4"; t: "Add the key"; onTap: { doer.clear(); hub.act("prefs:ask") } }
            Chip { height: 34; pad: 32; bg: "#26262a"; t: doer.st === "run" ? "Stop" : doer.st === "sure" ? "Cancel" : "Back"; onTap: doer.clear() }
        }
    }
}
