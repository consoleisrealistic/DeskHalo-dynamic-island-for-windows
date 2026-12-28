import QtQuick
import "."
import "pets.js" as Pets

// Choosing an animal: four of them wait, each with its own voice.
Item {
    id: r
    property int sel: pet.has ? pet.kind : -1
    property var tone: [0, 0, 0, 0]
    readonly property var mine: { const o = pet.owned; return o.find(x => x.kind === r.sel) || null }
    property int calls: 0
    function pick(k) {
        r.sel = k
        const m = pet.owned.find(x => x.kind === k)
        ni.text = m ? m.name : ""
        if (m) r.dyeing(m.colour)
        r.calls++
        pet.hear(k, r.calls)
    }
    function dyeing(c) { const a = r.tone.slice(); a[r.sel] = c; r.tone = a }
    function shuffle() { let n = ni.text; while (n === ni.text) n = Pets.names[Math.floor(Math.random() * Pets.names.length)]; ni.text = n }
    function take() { if (r.sel >= 0) pet.adopt(r.sel, r.tone[r.sel], ni.text.trim() || Pets.names[Math.floor(Math.random() * Pets.names.length)]) }
    Component.onCompleted: { const a = [0, 0, 0, 0]; for (const o of pet.owned) a[o.kind] = o.colour; r.tone = a; if (pet.has) ni.text = pet.name }

    T { text: pet.has ? Ui.tr("Who should live here?") : Ui.tr("Choose your pet"); font.pixelSize: 19; font.weight: Font.Bold }
    T { y: 27; text: Ui.tr("Click one to hear it. It gets hungry, plays, sleeps and grows up here"); font.pixelSize: 12; color: Ui.dim }
    Btn { visible: pet.has; anchors.right: parent.right; n: "x"; s: 30; i: 12; bg: Ui.card; c: Ui.dim; onTap: pet.choose(false) }

    Row {
        y: 56
        spacing: 12
        Repeater {
            model: 4
            Rectangle {
                id: card
                required property int index
                readonly property bool on: r.sel === index
                readonly property var kept: pet.owned.find(x => x.kind === index) || null
                objectName: "petCard" + index
                width: (r.width - 36) / 4
                height: 196
                radius: 20
                color: "#141416"
                scale: cm.pressed ? .97 : 1
                Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                DkClip {
                    anchors.fill: parent
                    radius: 20
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0; color: [["#4a3140", "#2c2038"], ["#2c4a63", "#1f3044"], ["#28503d", "#1b352c"], ["#5a4426", "#372a1c"]][card.index][0]; Behavior on color { ColorAnimation { duration: 200 } } }
                            GradientStop { position: 1; color: [["#4a3140", "#2c2038"], ["#2c4a63", "#1f3044"], ["#28503d", "#1b352c"], ["#5a4426", "#372a1c"]][card.index][1] }
                        }
                        opacity: card.on ? 1 : cm.containsMouse ? .85 : .55
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }
                }
                Rectangle { x: parent.width / 2 - 44; y: 148; width: 88; height: 9; radius: 5; color: "#000000"; opacity: .25 }
                Pet {
                    id: pt
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6
                    width: 156
                    height: 156
                    kind: card.index
                    colour: r.tone[card.index]
                    baby: card.kept ? Math.max(0, 1 - (card.kept.level - 1) / 7) : 1
                    wear: card.kept ? card.kept.wear : 0
                    dye: card.kept ? Pets.dyes[card.kept.dye] || Pets.dyes[0] : Pets.dyes[0]
                    seen: cm.containsMouse
                    calm: true
                    eye: Qt.point((cm.mouseX - width / 2) / 60, -(cm.mouseY - 70) / 60)
                    act: joy.running ? "greet" : "sit"
                }
                Timer { id: joy; interval: 1700 }
                Connections { target: r; function onCallsChanged() { if (card.on) { joy.stop(); pt.age = 0; joy.start() } } }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: 166; text: card.kept ? card.kept.name : Ui.tr(Pets.kinds[card.index]); font.pixelSize: 14; font.weight: Font.Bold; width: Math.min(implicitWidth, parent.width - 20) }
                Rectangle { visible: !!card.kept; anchors.right: parent.right; anchors.margins: 10; anchors.top: parent.top; width: lk.implicitWidth + 14; height: 20; radius: 10; color: Qt.rgba(0, 0, 0, .4); T { id: lk; anchors.centerIn: parent; text: Ui.tr("Level ") + (card.kept ? card.kept.level : ""); font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone } }
                Rectangle { anchors.fill: parent; radius: 20; color: "transparent"; border.width: card.on ? 2 : 1; border.color: card.on ? "#ffffff" : Qt.rgba(1, 1, 1, .07) }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.pick(card.index) }
            }
        }
    }

    Item {
        y: 268
        width: parent.width
        height: 64
        opacity: r.sel >= 0 ? 1 : .35
        enabled: r.sel >= 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        T { text: Ui.tr("Colour") + (r.sel >= 0 ? "  ·  " + Ui.tr(Pets.coat(r.sel, r.tone[r.sel])[0]) : ""); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim }
        Row {
            y: 24
            spacing: 8
            Repeater {
                model: 6
                Coat { required property int index; objectName: "coat" + index; kind: Math.max(0, r.sel); at: index; on: r.sel >= 0 && r.tone[r.sel] === index; onTap: r.dyeing(index) }
            }
        }
        T { x: 270; text: Ui.tr("Name"); font.pixelSize: 11; font.weight: Font.DemiBold; color: Ui.dim }
        Rectangle {
            x: 270; y: 20
            width: 230; height: 40
            radius: 14
            color: ni.activeFocus ? "#1e1e21" : Ui.card
            TextInput {
                id: ni
                objectName: "petName"
                x: 16
                width: parent.width - 62
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: Ui.fg
                font.pixelSize: 14
                font.weight: Font.DemiBold
                maximumLength: 21
                clip: true
                selectByMouse: true
                onActiveFocusChanged: if (activeFocus) root.kb = true
                onAccepted: r.take()
                T { anchors.verticalCenter: parent.verticalCenter; visible: !ni.text; text: Ui.tr("Give it a name"); color: Ui.faint; font.pixelSize: 14 }
            }
            MouseArea { width: parent.width - 44; height: parent.height; cursorShape: Qt.IBeamCursor; onPressed: (e) => { root.kb = true; ni.forceActiveFocus(); e.accepted = false } }
            Btn { anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter; n: "dice"; s: 30; i: 16; c: Ui.dim; onTap: r.shuffle() }
        }
        Rectangle {
            objectName: "petAdopt"
            signal tap()
            anchors.right: parent.right
            y: 20
            width: 168; height: 40
            radius: 20
            color: am.containsMouse ? "#ffffff" : "#f2f2f4"
            scale: am.pressed ? .97 : 1
            Behavior on scale { enabled: cfg.anim; NumberAnimation { duration: 120 } }
            T { anchors.centerIn: parent; text: r.mine ? Ui.tr("Welcome back") : Ui.tr("Take it home"); color: "#111113"; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideNone }
            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.take() }
        }
    }
}
