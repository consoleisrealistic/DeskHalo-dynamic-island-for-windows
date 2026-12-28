import QtQuick
import "."

// What the world is talking about: trending searches, or headlines by subject. A click opens the story in the browser.
Item {
    id: r
    readonly property var kinds: [["trend", "Trending"], ["top", "Top stories"], ["world", "World"], ["tech", "Tech"], ["money", "Business"], ["sport", "Sport"], ["fun", "Movies & TV"]]
    readonly property bool hot: news.kind === "trend"
    readonly property var rows: news.rows
    readonly property int turn: Math.min(5, rows.length)
    property int at: 0
    readonly property var cur: rows[at] || null
    function ago(t) {
        const m = Math.max(0, Math.round((root.now.getTime() / 1000 - t) / 60))
        return !t ? "" : m < 1 ? Ui.tr("now") : m < 60 ? m + Ui.tr(" min ago") : m < 1440 ? Math.floor(m / 60) + Ui.tr(" h ago") : Math.floor(m / 1440) + Ui.tr(" d ago")
    }
    onRowsChanged: at = 0
    Component.onCompleted: news.show(news.kind)
    Timer { interval: 600000; repeat: true; running: r.visible && root.st === "open"; onTriggered: news.show(news.kind) }
    Timer { id: next; interval: 7000; repeat: true; running: li.motion && r.turn > 1 && !hm.containsMouse && root.st === "open"; onTriggered: r.at = (r.at + 1) % r.turn }

    Row {
        spacing: 4
        Repeater {
            model: r.kinds
            Rectangle {
                id: kc
                required property var modelData
                readonly property bool on: news.kind === modelData[0]
                objectName: "news_" + modelData[0]
                width: kt.implicitWidth + 24
                height: 30
                radius: 15
                color: on ? li.high : km.containsMouse ? li.surf : "transparent"
                Behavior on color { enabled: li.motion; ColorAnimation { duration: 140 } }
                T { id: kt; anchors.centerIn: parent; text: Ui.tr(kc.modelData[1]); font.pixelSize: 12; font.weight: Font.DemiBold; color: kc.on ? li.tint : km.containsMouse ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: news.show(kc.modelData[0]) }
            }
        }
    }
    Btn {
        id: re
        anchors.right: parent.right
        n: "sync"; s: 30; i: 14; c: news.busy ? li.tint : Ui.dim
        onTap: news.again()
        RotationAnimation on rotation { running: news.busy && li.motion; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onRunningChanged: if (!running) re.rotation = 0 }
    }

    // The story in front: the first five take turns.
    // The clipped picture lives in its own layer, which takes no clicks, so words and mouse areas sit beside it.
    Item {
        id: hero
        visible: !!r.cur
        y: 40
        width: 360
        height: parent.height - y
        DkClip {
            anchors.fill: parent
            radius: 20
            Rectangle { anchors.fill: parent; color: Qt.tint("#141416", Qt.alpha(li.tint, .16)) }
            Ico { anchors.centerIn: parent; anchors.verticalCenterOffset: -34; n: r.hot ? "up" : "globe"; s: 42; w: 1.2; c: Qt.alpha(li.tint, .6); visible: pic.status !== Image.Ready }
            Image {
                id: pic
                anchors.fill: parent
                source: r.cur ? r.cur.im : ""
                sourceSize.width: 720
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                scale: hm.containsMouse ? 1.04 : 1
                Behavior on opacity { enabled: li.motion; NumberAnimation { duration: 420 } }
                Behavior on scale { enabled: li.motion; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
            Rectangle { y: parent.height - height; width: parent.width; height: 190; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: .55; color: "#b3000000" } GradientStop { position: 1; color: "#f2000000" } } }
        }
        Column {
            id: words
            x: 18
            width: parent.width - 36
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 34
            spacing: 5
            T { width: parent.width; text: !r.cur ? "" : r.hot ? "#" + (r.at + 1) + (r.cur.n ? "  ·  " + r.cur.n + Ui.tr(" searches") : "") : r.cur.src; font.pixelSize: 12; font.weight: Font.DemiBold; color: li.tint }
            T { width: parent.width; text: r.cur ? r.cur.t : ""; font.pixelSize: 19; font.weight: Font.Bold; font.capitalization: r.hot ? Font.Capitalize : Font.MixedCase; wrapMode: Text.Wrap; maximumLineCount: 3; lineHeight: .98; color: "#ffffff" }
            T { visible: r.hot && !!r.cur && r.cur.d !== ""; width: parent.width; text: r.cur && r.hot ? r.cur.d : ""; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2; color: Qt.rgba(1, 1, 1, .82) }
        }
        Connections { target: r; function onCurChanged() { if (li.motion) rise.restart() } }
        ParallelAnimation { id: rise; NumberAnimation { target: words; property: "opacity"; from: 0; to: 1; duration: 360; easing.type: Easing.OutCubic } NumberAnimation { target: words; property: "anchors.bottomMargin"; from: 22; to: 34; duration: 420; easing.type: Easing.OutQuint } }
        T { anchors.right: parent.right; anchors.rightMargin: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; text: r.cur ? r.ago(r.cur.at) : ""; font.pixelSize: 11; color: Qt.rgba(1, 1, 1, .75); elide: Text.ElideNone }
        MouseArea { id: hm; objectName: "newsHero"; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (r.cur) news.open(r.cur.u) }
        Row {
            x: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 15
            spacing: 5
            Repeater { model: r.turn > 1 ? r.turn : 0; Rectangle { id: dt; required property int index; width: r.at === index ? 18 : 6; height: 6; radius: 3; color: r.at === index ? li.tint : Qt.rgba(1, 1, 1, .4); Behavior on width { enabled: li.motion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: { r.at = dt.index; next.restart() } } } }
        }
    }

    ListView {
        id: ls
        visible: count > 0
        x: hero.width + 14
        y: 40
        width: parent.width - x
        height: parent.height - y
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: r.rows
        delegate: Rectangle {
            id: ro
            required property var modelData
            required property int index
            width: ls.width
            height: 66
            radius: 14
            color: rm.containsMouse ? li.high : li.surf
            scale: rm.pressed ? .985 : 1
            Behavior on color { enabled: li.motion; ColorAnimation { duration: 160 } }
            Behavior on scale { enabled: li.motion; NumberAnimation { duration: 120 } }
            opacity: 0
            transform: Translate { id: sl; y: 12 }
            Component.onCompleted: if (li.motion) come.start(); else { opacity = 1; sl.y = 0 }
            SequentialAnimation { id: come; PauseAnimation { duration: Math.min(5, ro.index) * 45 } ParallelAnimation { NumberAnimation { target: ro; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutCubic } NumberAnimation { target: sl; property: "y"; to: 0; duration: 340; easing.type: Easing.OutQuint } } }
            DkClip {
                x: 8; y: 8; width: 50; height: 50; radius: 10
                Rectangle { anchors.fill: parent; color: r.hot ? li.high : li.hue(ro.modelData.src) }
                T { anchors.centerIn: parent; text: r.hot ? ro.index + 1 : ro.modelData.src.slice(0, 1); font.pixelSize: 19; font.weight: Font.Bold; elide: Text.ElideNone }
                Image { anchors.fill: parent; source: ro.modelData.im; sourceSize.width: 120; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { enabled: li.motion; NumberAnimation { duration: 240 } } }
            }
            T { x: 70; y: 9; width: parent.width - 82; height: 32; text: ro.modelData.t; font.pixelSize: 13; font.weight: Font.DemiBold; font.capitalization: r.hot ? Font.Capitalize : Font.MixedCase; wrapMode: r.hot ? Text.NoWrap : Text.Wrap; maximumLineCount: r.hot ? 1 : 2; lineHeight: .95 }
            T { visible: r.hot; x: 70; y: 27; width: parent.width - 82; text: ro.modelData.d; font.pixelSize: 11; color: Ui.dim }
            T { x: 70; y: 46; width: parent.width - 82; text: r.hot ? (ro.modelData.n ? ro.modelData.n + Ui.tr(" searches") + "  ·  " : "") + r.ago(ro.modelData.at) : ro.modelData.src + "  ·  " + r.ago(ro.modelData.at); font.pixelSize: 11; color: r.hot ? li.tint : Ui.dim }
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: news.open(ro.modelData.u) }
        }
    }

    // While the first headlines load, their shape is already there.
    Item {
        y: 40
        width: parent.width
        height: parent.height - y
        visible: news.busy && !r.rows.length
        SequentialAnimation on opacity { running: news.busy && !r.rows.length && li.motion; loops: Animation.Infinite; NumberAnimation { to: .45; duration: 560 } NumberAnimation { to: 1; duration: 560 } }
        Rectangle { width: 360; height: parent.height; radius: 20; color: li.surf }
        Column { x: 374; spacing: 6; Repeater { model: 4; Rectangle { width: r.width - 374; height: 66; radius: 14; color: li.surf } } }
    }
    LiveEmpty { visible: !news.busy && !r.rows.length; anchors.horizontalCenter: parent.horizontalCenter; y: 84; n: "globe"; t: news.err || "No news yet"; d: "Check your internet connection, then press refresh." }
}
