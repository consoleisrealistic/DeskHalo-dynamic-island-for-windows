import QtQuick
import QtQuick.Effects
import "."

Item {
    id: root
    signal done(bool clock)
    signal quit()
    property int step: 0
    property int dir: 1
    property bool ok: false
    property bool isopen: false
    property bool tried: false
    property bool clock: true
    property bool leaving: false
    readonly property int last: 4
    readonly property bool anim: cfg.anim
    property real t: 0
    width: 900
    height: 660
    focus: true

    function go(n) {
        if (n < 0 || n > last || n === step) return
        if (step === 0 && !ok) return
        dir = n > step ? 1 : -1
        step = n
    }
    function finish() {
        if (leaving) return
        leaving = true
        out.start()
    }
    onIsopenChanged: if (isopen && step === 2) { tried = true; nx.restart() }
    Timer { id: nx; interval: 1400; onTriggered: if (root.step === 2) root.go(3) }

    Keys.onPressed: (e) => {
        if (e.key === Qt.Key_Escape && step > 0) { e.accepted = true; root.go(root.last) }
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (step > 0 || ok)) { e.accepted = true; step === last ? root.finish() : root.go(step + 1) }
        else if (e.key === Qt.Key_Left && step > 1) { e.accepted = true; root.go(step - 1) }
        else if (e.key === Qt.Key_Right && step > 0 && step < last) { e.accepted = true; root.go(step + 1) }
    }

    FrameAnimation { running: root.visible && root.anim; onTriggered: root.t += frameTime }

    component Logo: Rectangle {
        property real sz: 64
        width: sz
        height: sz
        radius: sz * .3
        gradient: Gradient { GradientStop { position: 0; color: "#303035" } GradientStop { position: 1; color: "#0d0d0f" } }
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .14)
        Rectangle {
            anchors.centerIn: parent
            width: parent.sz * .58
            height: parent.sz * .22
            radius: height / 2
            color: "#000000"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .32)
            Rectangle { x: parent.width * .62; anchors.verticalCenter: parent.verticalCenter; width: parent.height * .44; height: width; radius: width / 2; color: Ui.green; SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: .3; duration: 900 } NumberAnimation { to: 1; duration: 900 } } }
        }
    }

    component Cta: Rectangle {
        id: ct
        property string t
        property bool dis: false
        signal tap()
        width: ctl.implicitWidth + 44
        height: 40
        radius: 20
        color: dis ? "#26262a" : cm.containsMouse ? "#ffffff" : "#f2f2f4"
        Behavior on color { ColorAnimation { duration: 180 } }
        scale: cm.pressed && !dis ? .95 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        RectangularShadow { anchors.fill: parent; radius: 20; blur: 26; color: "#ffffff"; opacity: ct.dis ? 0 : cm.containsMouse ? .22 : .08; z: -1; Behavior on opacity { NumberAnimation { duration: 200 } } }
        T { id: ctl; anchors.centerIn: parent; text: Ui.tr(ct.t); font.pixelSize: 14; font.weight: Font.Bold; color: ct.dis ? Ui.faint : "#0d0d0f"; Behavior on color { ColorAnimation { duration: 180 } } }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: ct.dis ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: if (!ct.dis) ct.tap() }
    }

    component Ghost: Rectangle {
        id: gh
        property string t
        signal tap()
        width: gl.implicitWidth + 30
        height: 40
        radius: 20
        color: gm.containsMouse ? Qt.rgba(1, 1, 1, .08) : "transparent"
        Behavior on color { ColorAnimation { duration: 160 } }
        scale: gm.pressed ? .95 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        T { id: gl; anchors.centerIn: parent; text: Ui.tr(gh.t); font.pixelSize: 14; font.weight: Font.DemiBold; color: gm.containsMouse ? Ui.fg : Ui.dim; Behavior on color { ColorAnimation { duration: 160 } } }
        MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gh.tap() }
    }

    component Rise: Item {
        id: rs
        property int at: 0
        property int ord: 0
        readonly property bool on: root.step === at
        opacity: 0
        property real dy: 18
        transform: Translate { y: rs.dy }
        onOnChanged: { if (on) { gin.restart() } else { gin.stop(); rs.opacity = 0; rs.dy = 18 } }
        Component.onCompleted: if (on) gin.restart()
        SequentialAnimation {
            id: gin
            PropertyAction { target: rs; property: "opacity"; value: 0 }
            PropertyAction { target: rs; property: "dy"; value: 18 }
            PauseAnimation { duration: root.anim ? 120 + rs.ord * 70 : 0 }
            ParallelAnimation {
                NumberAnimation { target: rs; property: "opacity"; to: 1; duration: root.anim ? 420 : 0; easing.type: Easing.OutCubic }
                NumberAnimation { target: rs; property: "dy"; to: 0; duration: root.anim ? 560 : 0; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            }
        }
    }

    component Pane: Item {
        id: pn
        property int at: 0
        readonly property bool on: root.step === at
        width: card.width
        height: card.height - 96
        visible: opacity > 0
        opacity: on ? 1 : 0
        x: on ? 0 : (at < root.step ? -60 : 60)
        Behavior on opacity { NumberAnimation { duration: root.anim ? (pn.on ? 380 : 200) : 0; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: root.anim ? 520 : 0; easing.type: Easing.OutQuint } }
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: 0
        scale: .94
        Component.onCompleted: inn.start()
        ParallelAnimation {
            id: inn
            NumberAnimation { target: stage; property: "opacity"; to: 1; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: stage; property: "scale"; to: 1; duration: 620; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
        }
        ParallelAnimation {
            id: out
            NumberAnimation { target: stage; property: "opacity"; to: 0; duration: 240; easing.type: Easing.InCubic }
            NumberAnimation { target: stage; property: "scale"; to: .96; duration: 260; easing.type: Easing.InCubic }
            onFinished: root.done(root.clock)
        }

        RectangularShadow { anchors.fill: card; radius: card.radius; blur: 70; spread: 4; color: "#000000"; opacity: .7 }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: 780
            height: 560
            radius: 20
            color: "#0d0d0f"
            clip: true
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .09)

            Item {
                id: aura
                // Drawn at a quarter of the size: it is all blur, so it looks the same and costs a sixteenth.
                width: parent.width / 4
                height: parent.height / 4
                scale: 4
                transformOrigin: Item.TopLeft
                opacity: .9
                layer.enabled: true
                layer.smooth: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 32 }
                Item {
                    scale: .25
                    transformOrigin: Item.TopLeft
                    Rectangle { width: 380; height: 380; radius: 190; x: 90 + 50 * Math.sin(root.t * .35); y: -220 + 30 * Math.cos(root.t * .3); color: ["#5e5ce6", "#5e5ce6", "#30d158", "#bf5af2", "#ff9f0a"][root.step]; opacity: .38; Behavior on color { ColorAnimation { duration: 900 } } }
                    Rectangle { width: 340; height: 340; radius: 170; x: card.width - 460 + 50 * Math.cos(root.t * .28); y: -200 + 40 * Math.sin(root.t * .33); color: ["#ff375f", "#64d2ff", "#0a84ff", "#ff375f", "#30d158"][root.step]; opacity: .3; Behavior on color { ColorAnimation { duration: 900 } } }
                }
            }
            Rectangle { anchors.fill: parent; radius: parent.radius; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.03, 0.03, 0.04, .35) } GradientStop { position: .45; color: "#0d0d0f" } } }
            Rectangle { x: 30; width: parent.width - 60; height: 1; color: Qt.rgba(1, 1, 1, .14); opacity: .6 }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                width: 32
                height: 32
                radius: 16
                visible: root.step > 0
                color: xm.containsMouse ? Qt.rgba(1, 1, 1, .12) : Qt.rgba(1, 1, 1, .05)
                Behavior on color { ColorAnimation { duration: 140 } }
                Ico { anchors.centerIn: parent; n: "x"; s: 12; w: 2; c: xm.containsMouse ? Ui.fg : Ui.dim }
                MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.finish() }
            }

            Rectangle {
                id: lgb
                objectName: "helloLang"
                property bool open: false
                x: 22
                y: 20
                z: 5
                visible: opacity > 0
                opacity: root.step <= 1 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.anim ? 200 : 0 } }
                width: lgr.width + 26
                height: 34
                radius: 17
                color: lgm.containsMouse ? Qt.rgba(1, 1, 1, .13) : Qt.rgba(1, 1, 1, .07)
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on width { NumberAnimation { duration: root.anim ? 220 : 0; easing.type: Easing.OutCubic } }
                Row {
                    id: lgr
                    x: 13
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Ico { anchors.verticalCenter: parent.verticalCenter; n: "globe"; s: 14; w: 1.8; c: Ui.fg }
                    T { text: hub.lname; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
                }
                MouseArea { id: lgm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lgb.open = !lgb.open }
            }
            Rectangle {
                anchors.fill: parent
                z: 4
                radius: card.radius
                color: "#0d0d0f"
                visible: opacity > 0
                opacity: lgb.open && lgb.visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.anim ? 220 : 0; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: lgb.open = false }
                Flickable {
                    x: 24
                    y: 72
                    width: parent.width - 48
                    height: parent.height - 96
                    contentHeight: hlg.item ? hlg.item.height : 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Loader {
                        id: hlg
                        property bool used: false
                        readonly property bool want: lgb.open
                        onWantChanged: if (want) used = true
                        active: used
                        width: parent.width
                        sourceComponent: Component { Langs { width: hlg.width; onPicked: lgb.open = false } }
                    }
                }
            }

            Pane {
                at: 0
                Rise { at: 0; ord: 0; anchors.horizontalCenter: parent.horizontalCenter; y: 96; width: 72; height: 72; Logo { sz: 72 } }
                Rise { at: 0; ord: 1; width: parent.width; y: 190; height: 50; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Before you start"); font.pixelSize: 34; font.weight: Font.DemiBold; font.letterSpacing: -.5 } }
                Rise { at: 0; ord: 2; width: parent.width; y: 244; height: 24; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Please read and accept the DeskHalo End User License Agreement."); font.pixelSize: 14; color: Ui.dim } }
                Rise {
                    at: 0; ord: 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 294
                    width: 520
                    height: rd.open ? 150 : 56
                    Behavior on height { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                    Rectangle {
                        id: rd
                        objectName: "rd"
                        property bool open: false
                        anchors.fill: parent
                        radius: 16
                        color: am.containsMouse ? "#161618" : "#0d0d0f"
                        border.width: 1
                        border.color: root.ok ? Qt.rgba(.19, .82, .35, .45) : Qt.rgba(1, 1, 1, .08)
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 220 } }
                        clip: true
                        Rectangle {
                            x: 18; y: 17; width: 22; height: 22; radius: 6
                            color: root.ok ? Ui.green : "transparent"
                            border.width: root.ok ? 0 : 1.5
                            border.color: Qt.rgba(1, 1, 1, .35)
                            Behavior on color { ColorAnimation { duration: 180 } }
                            Ico { anchors.centerIn: parent; n: "check"; s: 13; w: 2.6; c: "#000000"; scale: root.ok ? 1 : 0; Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } } }
                        }
                        T { x: 52; y: 19; width: parent.width - 52 - 18; text: Ui.tr("I have read and agree to the End User License Agreement"); font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        MouseArea { id: am; x: 0; y: 0; width: parent.width; height: 56; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.ok = !root.ok }
                        Flickable {
                            x: 18; y: 58; width: parent.width - 36; height: parent.height - 70
                            visible: rd.open
                            clip: true
                            contentHeight: et.height
                            boundsBehavior: Flickable.StopAtBounds
                            T { id: et; width: parent.width; text: hub.eula(); font.pixelSize: 11; color: Ui.dim; wrapMode: Text.WordWrap; lineHeight: 1.15 }
                        }
                    }
                }
                Rise {
                    at: 0; ord: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: rd.open ? 460 : 366
                    Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                    width: lk.width
                    height: 24
                    Row {
                        id: lk
                        spacing: 10
                        Repeater {
                            model: [[rd.open ? "Hide agreement" : "Read the agreement", ""], ["Privacy Policy", "https://deskhalo.online/privacy"], ["Support", "https://deskhalo.online/support"]]
                            Row {
                                required property var modelData
                                required property int index
                                spacing: 10
                                T { visible: index > 0; text: "·"; color: Ui.faint; font.pixelSize: 13 }
                                T {
                                    text: Ui.tr(modelData[0])
                                    font.pixelSize: 13
                                    font.underline: lm.containsMouse
                                    color: lm.containsMouse ? Ui.fg : Ui.dim
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData[1] ? Qt.openUrlExternally(modelData[1]) : (rd.open = !rd.open) }
                                }
                            }
                        }
                    }
                }
            }

            Pane {
                at: 1
                Rise { at: 1; ord: 0; anchors.horizontalCenter: parent.horizontalCenter; y: 58; width: 64; height: 64; Logo { sz: 64 } }
                Rise { at: 1; ord: 1; width: parent.width; y: 142; height: 52; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Welcome to DeskHalo"); font.pixelSize: 38; font.weight: Font.DemiBold; font.letterSpacing: -.8 } }
                Rise { at: 1; ord: 2; width: parent.width; y: 198; height: 24; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("A living island on top of your Windows."); font.pixelSize: 15; color: Ui.dim } }
                Rise {
                    at: 1; ord: 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 252
                    width: 520
                    height: 190
                    Rectangle {
                        anchors.fill: parent
                        radius: 20
                        gradient: Gradient { GradientStop { position: 0; color: "#1e1e21" } GradientStop { position: 1; color: "#0d0d0f" } }
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, .07)
                        clip: true
                        Rectangle { x: 40; y: 120; width: 200; height: 50; radius: 12; color: Qt.rgba(1, 1, 1, .04) }
                        Rectangle { x: 260; y: 104; width: 220; height: 66; radius: 12; color: Qt.rgba(1, 1, 1, .04) }
                        Item {
                            id: demo
                            readonly property int ph: Math.floor(root.t / 3.2) % 3
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            width: [250, 330, 270][ph]
                            height: [40, 76, 40][ph]
                            Behavior on width { SpringAnimation { spring: 3.2; damping: .32; epsilon: .5 } }
                            Behavior on height { SpringAnimation { spring: 3.2; damping: .32; epsilon: .5 } }
                            Rectangle { anchors.fill: parent; color: "#000000"; topLeftRadius: 0; topRightRadius: 0; bottomLeftRadius: 20; bottomRightRadius: 20; border.width: 1; border.color: Qt.rgba(1, 1, 1, .1) }
                            Item {
                                anchors.fill: parent
                                opacity: demo.ph === 0 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 260 } }
                                T { x: 22; anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(new Date(), cfg.h24 ? "HH:mm" : "h:mm AP"); font.pixelSize: 15; font.weight: Font.Bold }
                                Row { anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 6; Rectangle { width: 22; height: 11; radius: 2; color: "transparent"; border.width: 1.5; border.color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter; Rectangle { x: 2.5; y: 2.5; width: 12; height: 6; radius: 1.5; color: Ui.green } } T { text: "84"; font.pixelSize: 14; font.weight: Font.Bold } }
                            }
                            Item {
                                anchors.fill: parent
                                opacity: demo.ph === 1 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 300 } }
                                Rectangle { x: 16; y: 14; width: 48; height: 48; radius: 12; gradient: Gradient { GradientStop { position: 0; color: "#ff375f" } GradientStop { position: 1; color: "#5e5ce6" } } }
                                T { x: 76; y: 18; text: Ui.tr("Midnight Drive"); font.pixelSize: 14; font.weight: Font.Bold }
                                T { x: 76; y: 38; text: Ui.tr("Night Signals"); font.pixelSize: 12; color: Ui.dim }
                                Row {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Repeater { model: 5; Rectangle { required property int index; width: 3; radius: 1.5; anchors.verticalCenter: parent.verticalCenter; height: 6 + 14 * Math.abs(Math.sin(root.t * 6 + index * 1.3)); color: "#ff375f" } }
                                }
                            }
                            Item {
                                anchors.fill: parent
                                opacity: demo.ph === 2 ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 260 } }
                                Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 11; color: Qt.rgba(.19, .82, .35, .2); Ico { anchors.centerIn: parent; n: "clip"; s: 12; w: 2; c: Ui.green } }
                                T { x: 48; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Copied"); font.pixelSize: 14; font.weight: Font.Bold }
                                T { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: "deskhalo.online"; font.pixelSize: 12; color: Ui.dim }
                            }
                        }
                    }
                }
            }

            Pane {
                at: 2
                Rise { at: 2; ord: 0; width: parent.width; y: 58; height: 50; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.tried ? Ui.tr("That's the island") : Ui.tr("Open the island"); font.pixelSize: 34; font.weight: Font.DemiBold; font.letterSpacing: -.5 } }
                Rise { at: 2; ord: 1; width: parent.width; y: 112; height: 24; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.tried ? Ui.tr("Move away and it tucks itself back in.") : Ui.tr("Move your pointer to the top centre of your screen."); font.pixelSize: 15; color: Ui.dim } }
                Rise {
                    at: 2; ord: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 164
                    width: 440
                    height: 240
                    Rectangle {
                        anchors.fill: parent
                        radius: 20
                        color: "#0d0d0f"
                        border.width: 1
                        border.color: root.tried ? Qt.rgba(.19, .82, .35, .5) : Qt.rgba(1, 1, 1, .07)
                        Behavior on border.color { ColorAnimation { duration: 300 } }
                        clip: true
                        Rectangle {
                            id: mi
                            readonly property real k: root.tried ? 1 : Math.max(0, Math.sin(root.t * 1.6)) > .92 ? 1 : 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 140 + 150 * mi.k
                            height: 26 + 64 * mi.k
                            color: "#000000"
                            topLeftRadius: 0
                            topRightRadius: 0
                            bottomLeftRadius: 14 + 6 * mi.k
                            bottomRightRadius: 14 + 6 * mi.k
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, .12)
                            Behavior on width { SpringAnimation { spring: 3.5; damping: .3; epsilon: .5 } }
                            Behavior on height { SpringAnimation { spring: 3.5; damping: .3; epsilon: .5 } }
                            Row { anchors.centerIn: parent; spacing: 8; opacity: mi.k; Behavior on opacity { NumberAnimation { duration: 200 } } Repeater { model: ["home", "clip", "timer", "wx", "notes"]; Rectangle { required property string modelData; width: 32; height: 32; radius: 16; color: Qt.rgba(1, 1, 1, .08); Ico { anchors.centerIn: parent; n: parent.modelData; s: 14; w: 2; c: Ui.fg } } } }
                        }
                        Rectangle { x: 40; y: 150; width: 170; height: 64; radius: 12; color: Qt.rgba(1, 1, 1, .04) }
                        Rectangle { x: 230; y: 166; width: 170; height: 48; radius: 12; color: Qt.rgba(1, 1, 1, .04) }
                        Item {
                            visible: !root.tried
                            readonly property real p: (root.t * .55) % 1
                            x: parent.width / 2 - 6
                            y: 200 - 150 * Math.min(1, p * 1.4)
                            opacity: p < .85 ? 1 : (1 - p) / .15
                            width: 20
                            height: 24
                            Ico { n: "cursor"; s: 20; w: 1.8; c: "#ffffff" }
                        }
                        Rectangle {
                            visible: root.tried
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 40
                            width: 46; height: 46; radius: 23
                            color: Ui.green
                            scale: root.tried ? 1 : 0
                            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                            Ico { anchors.centerIn: parent; n: "check"; s: 22; w: 3; c: "#000000" }
                        }
                    }
                }
                Rise { at: 2; ord: 3; width: parent.width; y: 420; height: 22; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: cfg.kopen ? Ui.tr("Or press ") + cfg.kopen.split("+").join(" + ") : Ui.tr("You can also click it"); font.pixelSize: 12; color: Ui.faint } }
            }

            Pane {
                at: 3
                Rise { at: 3; ord: 0; width: parent.width; y: 58; height: 50; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Make it yours"); font.pixelSize: 34; font.weight: Font.DemiBold; font.letterSpacing: -.5 } }
                Rise { at: 3; ord: 1; width: parent.width; y: 112; height: 24; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Pick a shape. You can change everything later in Settings."); font.pixelSize: 15; color: Ui.dim } }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 164
                    spacing: 16
                    Repeater {
                        model: [["Floating pill", "Hovers just below the top edge", false], ["Notch", "Melts into the top of the screen", true]]
                        Rise {
                            id: sh
                            required property var modelData
                            required property int index
                            at: 3; ord: 2 + index
                            readonly property bool sel: cfg.dock === modelData[2]
                            width: 250
                            height: 170
                            Rectangle {
                                anchors.fill: parent
                                radius: 20
                                color: shm.containsMouse ? "#161618" : "#0d0d0f"
                                border.width: sh.sel ? 2 : 1
                                border.color: sh.sel ? "#f2f2f4" : Qt.rgba(1, 1, 1, .08)
                                Behavior on color { ColorAnimation { duration: 160 } }
                                Behavior on border.color { ColorAnimation { duration: 200 } }
                                scale: shm.pressed ? .97 : 1
                                Behavior on scale { NumberAnimation { duration: 120 } }
                                Rectangle {
                                    x: 14; y: 14; width: parent.width - 28; height: 80; radius: 12
                                    gradient: Gradient { GradientStop { position: 0; color: "#26262a" } GradientStop { position: 1; color: "#161618" } }
                                    clip: true
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: sh.modelData[2] ? 0 : 12
                                        width: 110
                                        height: 24
                                        color: "#000000"
                                        radius: sh.modelData[2] ? 0 : 12
                                        bottomLeftRadius: 12
                                        bottomRightRadius: 12
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, .14)
                                        Rectangle { x: 78; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: Ui.green }
                                    }
                                }
                                T { x: 18; y: 108; text: Ui.tr(sh.modelData[0]); font.pixelSize: 14; font.weight: Font.Bold }
                                T { x: 18; y: 130; width: parent.width - 36; text: Ui.tr(sh.modelData[1]); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideRight }
                                Rectangle {
                                    anchors.right: parent.right; anchors.rightMargin: 16; y: 108
                                    width: 20; height: 20; radius: 10
                                    color: sh.sel ? "#f2f2f4" : "transparent"
                                    border.width: sh.sel ? 0 : 1.5
                                    border.color: Qt.rgba(1, 1, 1, .3)
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    Ico { anchors.centerIn: parent; n: "check"; s: 11; w: 2.8; c: "#000000"; scale: sh.sel ? 1 : 0; Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 2 } } }
                                }
                                MouseArea { id: shm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfg.dock = sh.modelData[2] }
                            }
                        }
                    }
                }
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 352
                    width: 516
                    spacing: 8
                    Repeater {
                        model: [["Start with Windows", "Open quietly when you sign in", "boot"], ["Clock on my desktop", "Add a clock widget you can move and restyle", "clock"]]
                        Rise {
                            id: op
                            required property var modelData
                            required property int index
                            at: 3; ord: 4 + index
                            readonly property bool v: modelData[2] === "clock" ? root.clock : !!cfg[modelData[2]]
                            width: parent.width
                            height: 50
                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: opm.containsMouse ? "#161618" : "#0d0d0f"
                                Behavior on color { ColorAnimation { duration: 140 } }
                                T { x: 18; y: 8; text: Ui.tr(op.modelData[0]); font.pixelSize: 13; font.weight: Font.Bold }
                                T { x: 18; y: 27; text: Ui.tr(op.modelData[1]); font.pixelSize: 11; color: Ui.dim }
                                Tog { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; v: op.v; onFlip: (x) => op.set(x) }
                                MouseArea { id: opm; anchors.fill: parent; anchors.rightMargin: 70; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: op.set(!op.v) }
                            }
                            function set(x) { if (modelData[2] === "clock") root.clock = x; else cfg[modelData[2]] = x }
                        }
                    }
                }
            }

            Pane {
                at: 4
                Rise { at: 4; ord: 0; anchors.horizontalCenter: parent.horizontalCenter; y: 50; width: 60; height: 60
                    Rectangle { anchors.fill: parent; radius: 20; color: Ui.green; Ico { anchors.centerIn: parent; n: "check"; s: 28; w: 3; c: "#000000" } }
                    Rectangle { anchors.centerIn: parent; width: 60 + 60 * ((root.t * .7) % 1); height: width; radius: width / 2; color: "transparent"; border.width: 2; border.color: Ui.green; opacity: 1 - ((root.t * .7) % 1) }
                }
                Rise { at: 4; ord: 1; width: parent.width; y: 128; height: 50; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("You're all set"); font.pixelSize: 36; font.weight: Font.DemiBold; font.letterSpacing: -.6 } }
                Rise { at: 4; ord: 2; width: parent.width; y: 182; height: 24; T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Here's some of what lives in the island."); font.pixelSize: 15; color: Ui.dim } }
                Grid {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 234
                    columns: 3
                    columnSpacing: 12
                    rowSpacing: 12
                    Repeater {
                        model: [["disc", "Music & lyrics", "#ff375f"], ["clip", "Clipboard history", "#0a84ff"], ["timer", "Timers & focus", "#ff9f0a"], ["time", "Screen Time", "#5e5ce6"], ["grid", "Desktop widgets", "#30d158"], ["phone", "Phone link", "#64d2ff"]]
                        Rise {
                            id: ft
                            required property var modelData
                            required property int index
                            at: 4; ord: 3 + index
                            width: 196
                            height: 76
                            Rectangle {
                                anchors.fill: parent
                                radius: 16
                                color: ftm.containsMouse ? "#161618" : "#0d0d0f"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, .06)
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 12; color: Qt.rgba(Qt.color(ft.modelData[2]).r, Qt.color(ft.modelData[2]).g, Qt.color(ft.modelData[2]).b, .16); Ico { anchors.centerIn: parent; n: ft.modelData[0]; s: 18; w: 2; c: ft.modelData[2] } }
                                T { x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 76; text: Ui.tr(ft.modelData[1]); font.pixelSize: 13; font.weight: Font.Bold; wrapMode: Text.WordWrap }
                                MouseArea { id: ftm; anchors.fill: parent; hoverEnabled: true }
                            }
                        }
                    }
                }
            }

            Item {
                x: 32
                y: card.height - 70
                width: card.width - 64
                height: 40
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: root.last + 1
                        Rectangle {
                            required property int index
                            width: index === root.step ? 22 : 7
                            height: 7
                            radius: 3.5
                            color: index === root.step ? "#ffffff" : index < root.step ? Qt.rgba(1, 1, 1, .45) : Qt.rgba(1, 1, 1, .16)
                            Behavior on width { NumberAnimation { duration: 360; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 260 } }
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Ghost { visible: root.step === 0; t: "Decline and exit"; onTap: root.quit() }
                    Ghost { visible: root.step === 1; t: "Skip"; onTap: root.go(root.last) }
                    Ghost { visible: root.step > 1; t: "Back"; onTap: root.go(root.step - 1) }
                    Cta {
                        t: ["Accept and continue", "Get started", root.tried ? "Continue" : "Skip this step", "Continue", "Start using DeskHalo"][root.step]
                        dis: root.step === 0 && !root.ok
                        onTap: root.step === root.last ? root.finish() : root.go(root.step + 1)
                    }
                }
            }
        }
    }
}
