import QtQuick
import "."
import "pets.js" as Pets

// The pet tab: its room on the left, how it feels and what you can do on the right.
Item {
    id: r
    anchors.fill: parent
    readonly property bool here: root.page === "pet" && root.st === "open"
    property string tray: ""
    onHereChanged: pet.watch(r.here)
    Component.onCompleted: pet.watch(r.here)
    Component.onDestruction: pet.watch(false)

    Loader { anchors.fill: parent; active: pet.picking; sourceComponent: Component { PetPick {} } }

    Item {
        anchors.fill: parent
        visible: !pet.picking
        Loader {
            id: left
            width: 332
            height: parent.height
            active: !pet.picking
            sourceComponent: Component { PetRoom { live: r.here } }
        }
        Item {
            id: side
            x: 350
            width: parent.width - x
            height: parent.height

            // Name and mood
            Item {
                width: parent.width
                height: 30
                TextInput {
                    id: nm
                    objectName: "petRename"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth + 4, 170)
                    clip: true
                    text: pet.name
                    color: Ui.fg
                    font.pixelSize: 21
                    font.weight: Font.Bold
                    maximumLength: 21
                    selectByMouse: true
                    onActiveFocusChanged: { if (activeFocus) root.kb = true; else { pet.rename(text); text = Qt.binding(() => pet.name) } }
                    onAccepted: focus = false
                    HoverHandler { cursorShape: Qt.IBeamCursor }
                }
                Rectangle {
                    x: nm.width + 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: mt.implicitWidth + 32
                    height: 24
                    radius: 12
                    color: Ui.card
                    Rectangle {
                        x: 11; anchors.verticalCenter: parent.verticalCenter
                        width: 7; height: 7; radius: 4
                        color: ["Ecstatic", "Happy", "Content"].includes(pet.mood) ? Ui.green : ["Sleeping", "Sleepy"].includes(pet.mood) ? "#8f9bff" : ["Hungry", "Thirsty", "Bored"].includes(pet.mood) ? Ui.orange : Ui.red
                        Behavior on color { ColorAnimation { duration: 240 } }
                    }
                    T { id: mt; x: 23; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(pet.mood); font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Btn { objectName: "petMute"; n: cfg.petsnd ? "vol" : "mute"; s: 30; i: 15; c: Ui.dim; onTap: cfg.petsnd = !cfg.petsnd }
                    Btn { objectName: "petSwap"; n: "swap"; s: 30; i: 15; c: Ui.dim; onTap: pet.choose(true) }
                }
            }
            // Level
            Item {
                y: 40
                width: parent.width
                height: 28
                T { text: Ui.tr("Level ") + pet.level; font.pixelSize: 12; font.weight: Font.Bold; color: "#b9a6ff" }
                T { anchors.right: parent.right; text: pet.xp + " / " + pet.need_ + "  ·  " + (pet.days === 1 ? Ui.tr("first day") : Ui.tr("day ") + pet.days); font.pixelSize: 11; color: Ui.dim }
                Meter { y: 20; width: parent.width; v: pet.xp / Math.max(1, pet.need_); a: "#7c5cff"; b: "#c9a8ff" }
            }
            Column {
                y: 78
                width: parent.width
                spacing: 9
                Bar3 { n: "bowl"; t: "Fullness"; v: pet.full; a: "#ff8a3d"; b: "#ffb35c" }
                Bar3 { n: "heart"; t: "Happiness"; v: pet.joy; a: "#ff4f86"; b: "#ff86ab" }
                Bar3 { n: "spark"; t: "Energy"; v: pet.energy; a: "#1fbf8f"; b: "#4fe0a8" }
            }
            component Bar3: Item {
                id: b3
                property string n
                property string t
                property real v
                property color a
                property color b
                width: parent.width
                height: 24
                Ico { y: 1; n: b3.n; s: 14; w: 2; c: b3.b }
                T { x: 21; text: Ui.tr(b3.t); font.pixelSize: 12; font.weight: Font.Medium; color: Ui.fg }
                T { anchors.right: parent.right; text: Math.round(b3.v) + "%"; font.pixelSize: 12; font.weight: Font.DemiBold; color: b3.v < 25 ? Ui.orange : Ui.dim }
                Meter { y: 18; width: parent.width; v: b3.v / 100; a: b3.a; b: b3.b }
            }

            // What you can do
            Item {
                id: main
                y: 184
                width: parent.width
                height: parent.height - y
                opacity: r.tray === "" ? 1 : 0
                visible: opacity > 0
                transform: Translate { x: (1 - main.opacity) * -14 }
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Row {
                    spacing: 8
                    component Tile: Rectangle {
                        id: tl
                        property string n
                        property string t
                        property color k
                        property bool on: true
                        signal tap()
                        width: (side.width - 24) / 4
                        height: 74
                        radius: 18
                        color: tm.containsMouse ? "#222226" : Ui.card
                        opacity: on ? 1 : .45
                        scale: tm.pressed ? .95 : 1
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 10
                            width: 34; height: 34; radius: 17
                            color: Qt.rgba(tl.k.r, tl.k.g, tl.k.b, .20)
                            Ico { anchors.centerIn: parent; n: tl.n; s: 17; w: 1.9; c: tl.k }
                        }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 50; text: Ui.tr(tl.t); font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tl.tap() }
                    }
                    Tile { objectName: "petStroke"; n: "hand"; t: "Pet"; k: "#ff7ba4"; on: !pet.out; onTap: pet.stroke() }
                    Tile { objectName: "petFeed"; n: "bowl"; t: "Feed"; k: "#ffab5c"; on: !pet.asleep; onTap: r.tray = "feed" }
                    Tile { objectName: "petPlay"; n: "toy"; t: "Play"; k: "#4fd8a4"; on: !pet.asleep; onTap: r.tray = "play" }
                    Tile { objectName: "petNap"; n: pet.asleep ? "sun" : "moon"; t: pet.asleep ? "Wake" : "Nap"; k: "#9aa2ff"; onTap: pet.nap() }
                }
                Row {
                    y: 82
                    spacing: 8
                    component Wide: Rectangle {
                        id: wd
                        property string n
                        property string t
                        property color k: Ui.fg
                        signal tap()
                        height: 40
                        radius: 14
                        color: wm.containsMouse ? "#222226" : Ui.card
                        scale: wm.pressed ? .97 : 1
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                        Row { anchors.centerIn: parent; spacing: 8; Ico { anchors.verticalCenter: parent.verticalCenter; n: wd.n; s: 15; c: wd.k } T { anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(wd.t); font.pixelSize: 12; font.weight: Font.DemiBold; width: Math.min(implicitWidth, wd.width - 42) } }
                        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wd.tap() }
                    }
                    Wide { objectName: "petOut"; width: side.width - 2 * 90 - 16; n: pet.out ? "home" : "screen"; t: pet.out ? "Call back" : "Let it out"; k: "#b9a6ff"; onTap: pet.out ? pet.home() : pet.leave() }
                    Wide { objectName: "petWear"; width: 90; n: "shirt"; t: "Wear"; k: "#ff8fc7"; onTap: r.tray = "wear" }
                    Wide { objectName: "petCoat"; width: 90; n: "palette"; t: "Colour"; k: "#7fd0ff"; onTap: r.tray = "coat" }
                }
                T {
                    y: 129
                    width: parent.width
                    readonly property var d: pet.diary.length ? pet.diary[0] : null
                    property real now: Date.now() / 1000
                    Timer { interval: 20000; repeat: true; running: r.here; triggeredOnStart: true; onTriggered: parent.now = Date.now() / 1000 }
                    readonly property int m: d ? Math.max(0, Math.floor((now - d.at) / 60)) : 0
                    text: d ? d.t.split(": ").map(x => Ui.tr(x)).join(": ") + "  ·  " + (m < 1 ? Ui.tr("just now") : m < 60 ? m + Ui.tr(" min ago") : m < 1440 ? Math.floor(m / 60) + Ui.tr(" h ago") : Math.floor(m / 1440) + Ui.tr(" days ago")) : ""
                    font.pixelSize: 11
                    color: Ui.faint
                }
            }

            // Food, toys, clothes and colours
            Item {
                id: box
                y: 184
                width: parent.width
                height: parent.height - y
                opacity: r.tray !== "" ? 1 : 0
                visible: opacity > 0
                transform: Translate { x: (1 - box.opacity) * 14 }
                Behavior on opacity { NumberAnimation { duration: 160 } }
                property string last: "feed"
                Connections { target: r; function onTrayChanged() { if (r.tray) box.last = r.tray } }
                Item {
                    width: parent.width
                    height: 26
                    Btn { objectName: "petTrayBack"; x: -4; y: -2; n: "left"; s: 28; i: 13; c: Ui.dim; onTap: r.tray = "" }
                    T { x: 30; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(({ feed: "What should it eat?", play: "Which game?", wear: "What it wears", coat: "Its colour" })[box.last]); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
                }
                Flickable {
                    visible: box.last === "feed"
                    y: 34
                    width: parent.width
                    height: 100
                    contentWidth: fr.width
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    WheelHandler { onWheel: (e) => { const f = parent; f.contentX = Math.max(0, Math.min(f.contentWidth - f.width, f.contentX - (e.angleDelta.y || -e.angleDelta.x) * .6)) } }
                    Row {
                        id: fr
                        spacing: 8
                        Repeater {
                            model: pet.foods
                            Rectangle {
                                id: fd
                                required property var modelData
                                readonly property bool ok: modelData.no === "" && pet.act !== "eat"
                                objectName: "food_" + modelData.k
                                width: 73
                                height: 98
                                radius: 18
                                color: fm.containsMouse ? "#222226" : Ui.card
                                scale: fm.pressed ? .95 : 1
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 130 } }
                                Treat { anchors.horizontalCenter: parent.horizontalCenter; y: fm.containsMouse ? 5 : 8; Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } width: 52; height: 52; pic: fd.modelData.pic; cw: ["#ff8f8f", "#5aa9ff", "#6cc27a", "#b795f2"][pet.kind]; opacity: fd.ok ? 1 : .35 }
                                Ico { visible: fd.modelData.love; x: parent.width - 21; y: 8; n: "love"; s: 12; c: "#ff5f86" }
                                T { anchors.horizontalCenter: parent.horizontalCenter; y: 62; width: 68; horizontalAlignment: Text.AlignHCenter; text: Ui.tr(fd.modelData.n); font.pixelSize: 11; font.weight: Font.DemiBold; color: fd.ok ? Ui.fg : Ui.dim }
                                T { anchors.horizontalCenter: parent.horizontalCenter; y: 77; width: 68; horizontalAlignment: Text.AlignHCenter; text: Ui.tr(({ full: "It is full", justate: "Just ate", asleep: "Asleep", sore: "Tummy ache", notthirsty: "Not thirsty" })[fd.modelData.no] || ({ meal: "Meal", snack: "Snack", treat: "Treat", drink: "Drink" })[fd.modelData.sort]); font.pixelSize: 11; color: Ui.faint }
                                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pet.feed(fd.modelData.k) }
                            }
                        }
                    }
                }
                Row {
                    visible: box.last === "play"
                    y: 34
                    spacing: 8
                    Repeater {
                        model: pet.toys
                        Rectangle {
                            id: ty
                            required property var modelData
                            objectName: "toy_" + modelData.k
                            width: (side.width - 8) / 2
                            height: 98
                            radius: 18
                            color: gm.containsMouse ? "#222226" : Ui.card
                            scale: gm.pressed ? .96 : 1
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 130 } }
                            Treat { visible: ty.modelData.k === "ball" || ty.modelData.k === "feather"; anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 44; height: 44; pic: ty.modelData.k === "ball" ? 13 : 15; cw: ty.modelData.k === "ball" ? "#ff6b7d" : "#ff7eb0"; spin: gm.containsMouse ? 1.2 : .3; Behavior on spin { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } }
                            Ico { visible: !(ty.modelData.k === "ball" || ty.modelData.k === "feather"); anchors.horizontalCenter: parent.horizontalCenter; y: 17; n: ty.modelData.ic; s: 34; w: 1.5; c: "#4fd8a4" }
                            T { anchors.horizontalCenter: parent.horizontalCenter; y: 62; text: Ui.tr(ty.modelData.n); font.pixelSize: 12; font.weight: Font.DemiBold }
                            T { anchors.horizontalCenter: parent.horizontalCenter; y: 78; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; text: Ui.tr(({ ball: "Click the room to throw", feather: "Move your mouse", dig: "It races around", roll: "Head over heels", wheel: "Run, run, run" })[ty.modelData.k]); font.pixelSize: 11; color: Ui.faint }
                            MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pet.play(ty.modelData.k) }
                        }
                    }
                }
                Column {
                    visible: box.last === "wear"
                    y: 34
                    spacing: 10
                    Flow {
                        width: side.width
                        spacing: 6
                        Repeater {
                            model: pet.closet
                            Rectangle {
                                id: cl
                                required property var modelData
                                readonly property bool on: pet.wear === modelData.k
                                objectName: "wear" + modelData.k
                                width: wt.implicitWidth + (modelData.ok ? 24 : 40)
                                height: 28
                                radius: 14
                                color: on ? "#f2f2f4" : om.containsMouse ? "#222226" : Ui.card
                                opacity: modelData.ok ? 1 : .55
                                Ico { visible: !cl.modelData.ok; x: 11; anchors.verticalCenter: parent.verticalCenter; n: "lock"; s: 11; w: 2; c: Ui.dim }
                                T { id: wt; x: cl.modelData.ok ? 12 : 26; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(cl.modelData.n) + (cl.modelData.ok ? "" : "  " + cl.modelData.lv); font.pixelSize: 11; font.weight: Font.DemiBold; color: cl.on ? "#111113" : Ui.fg; elide: Text.ElideNone }
                                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (cl.modelData.ok) pet.dress(cl.modelData.k, pet.dye_); else pet.talk(Ui.tr("From level ") + cl.modelData.lv) }
                            }
                        }
                    }
                    Row {
                        spacing: 7
                        visible: pet.wear > 0 && pet.wear < 6
                        Repeater {
                            model: Pets.dyes
                            Rectangle { required property string modelData; required property int index; width: 24; height: 24; radius: 12; color: modelData; border.width: pet.dye_ === index ? 2 : 0; border.color: "#ffffff"; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pet.dress(pet.wear, parent.index) } }
                        }
                    }
                }
                Row {
                    visible: box.last === "coat"
                    y: 42
                    spacing: 14
                    Repeater { model: 6; Coat { required property int index; objectName: "recoat" + index; kind: pet.kind; at: index; on: pet.colour === index; onTap: pet.paint(index) } }
                }
                T { visible: box.last === "coat"; y: 90; text: Ui.tr(Pets.coat(pet.kind, pet.colour)[0]); font.pixelSize: 12; font.weight: Font.DemiBold; color: Ui.dim }
            }
        }
    }
}
