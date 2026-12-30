import QtQuick
import QtQuick.Effects
import "."

Item {
    id: home
    anchors.fill: parent
    readonly property var cards: IslandLayout.home(cfg.homecards)

    function customize() { hub.act("prefs:homeLayout") }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: grid.implicitHeight
        acceptedButtons: Qt.NoButton
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Flow {
            id: grid
            width: parent.width
            spacing: 8

            Repeater {
                model: home.cards
                delegate: Loader {
                    required property string modelData
                    width: modelData === "media" ? grid.width
                           : modelData === "actions" ? 238
                           : modelData === "volume" ? Math.max(200, grid.width - 246)
                           : Math.max(130, Math.floor((grid.width - 24) / 4))
                    height: modelData === "media" ? 104
                            : modelData === "actions" || modelData === "volume" ? 36 : 42
                    sourceComponent: modelData === "media" ? mediaCard
                                     : modelData === "actions" ? actionsCard
                                     : modelData === "volume" ? volumeCard : shortcutCard
                    onLoaded: if (sourceComponent === shortcutCard) item.key = modelData
                }
            }

            Chip {
                t: "Customize Home"
                visible: !home.cards.length
                onTap: home.customize()
            }
        }
    }

    Component {
        id: mediaCard
        Item {
            RectangularShadow {
                x: art.x + 10
                y: art.y + 14
                width: art.width - 20
                height: art.height - 20
                radius: 24
                blur: 34
                color: media.accent
                opacity: media.has && media.play ? .5 : 0
                Behavior on opacity { NumberAnimation { duration: 500 } }
                Behavior on color { ColorAnimation { duration: 600 } }
            }
            Art {
                id: art
                width: 104
                height: 104
                rad: 24
                ico: 30
                src: media.hd !== "" ? media.hd : media.art
                scale: media.has && !media.play ? .9 : 1
                Behavior on scale { SpringAnimation { spring: 4; damping: .32; epsilon: .001 } }
            }

            Item {
                x: 122
                width: parent.width - 122
                height: 104

                T { y: 4; width: parent.width - 108; text: media.has ? media.title : Ui.tr("Nothing playing"); font.pixelSize: 16; font.weight: Font.DemiBold }
                T { y: 27; width: parent.width - 44; text: !media.has ? Ui.tr("Start something and it shows up here") : cfg.lyrics && media.line ? media.line : media.artist; color: media.has && cfg.lyrics && media.line ? media.accent : Ui.dim }
                Btn { objectName: "floatOpen"; anchors.right: parent.right; anchors.rightMargin: 64; y: 2; s: 30; i: 15; n: "pip"; c: cfg.floaton ? media.accent : Ui.dim; visible: media.has; onTap: cfg.floaton = !cfg.floaton }
                Btn { anchors.right: parent.right; anchors.rightMargin: 34; y: 2; s: 30; i: 15; n: "expand"; c: Ui.dim; visible: media.has; onTap: { root.shut(); hub.act("ambient") } }
                Eq { anchors.right: parent.right; y: 10; h: 18; c: media.accent; run: media.play && cfg.viz && root.pace !== 2; free: root.glide && root.wantpos; t: root.wantpos ? root.beat : 0; opacity: media.has ? 1 : 0 }

                Bar {
                    y: 50
                    width: parent.width
                    c: media.accent
                    live: media.has && media.dur > 0
                    v: media.dur > 0 ? media.pos / media.dur : 0
                    glide: 1000
                    onDone: (v) => media.seek(v)
                }
                T { y: 78; text: Ui.clock(media.pos); color: Ui.dim; font.pixelSize: 11; opacity: media.dur > 0 ? 1 : 0 }
                T { y: 78; anchors.right: parent.right; text: "-" + Ui.clock(media.dur - media.pos); color: Ui.dim; font.pixelSize: 11; opacity: media.dur > 0 ? 1 : 0 }
                Row {
                    y: 68
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14
                    Btn { n: "prev"; i: 18; dis: !media.has; onTap: media.prev() }
                    Btn { n: media.play ? "pause" : "play"; s: 38; i: 22; dis: !media.has; anchors.verticalCenter: parent.verticalCenter; onTap: media.tog() }
                    Btn { n: "next"; i: 18; dis: !media.has; onTap: media.next() }
                }
            }
        }
    }

    Component {
        id: actionsCard
        Item {
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Btn { n: vol.mic ? "micoff" : "mic"; bg: Ui.card; sel: vol.mic; hi: Ui.red; onTap: vol.hush() }
                Btn { n: "awake"; bg: Ui.card; sel: hub.awake; hi: Ui.orange; onTap: hub.act("awake") }
                Btn { n: "shot"; bg: Ui.card; onTap: { root.shut(); snap.take("region", 0) } }
                Btn { n: "moon"; bg: Ui.card; visible: !hub.pkg; onTap: hub.act("theme") }
                Btn { n: "task"; bg: Ui.card; onTap: { root.shut(); hub.act("task") } }
                Btn { n: "lock"; bg: Ui.card; onTap: hub.act("lock") }
            }
        }
    }

    Component {
        id: volumeCard
        Item {
            Rectangle {
                anchors.fill: parent
                radius: 17
                color: Ui.card
                Btn { n: vol.mute || vol.v <= 0 ? "mute" : "vol"; s: 34; c: vol.mute ? Ui.red : Ui.fg; onTap: vol.tog() }
                Bar {
                    x: 38
                    width: parent.width - 38 - 48
                    anchors.verticalCenter: parent.verticalCenter
                    v: vol.mute ? 0 : vol.v
                    onMoved: (v) => vol.set(v)
                }
                T { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: Math.round((vol.mute ? 0 : vol.v) * 100); color: Ui.dim; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
        }
    }

    Component {
        id: shortcutCard
        Rectangle {
            id: card
            property string key
            readonly property bool app: key.startsWith("app:")
            readonly property var appInfo: {
                let rev = apps.rev
                return app ? apps.shortcut(key.slice(4)) : ({})
            }
            radius: 11; scale: hit.pressed ? .94 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            color: hit.containsMouse ? Ui.hov : Ui.card; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
            border.width: 1
            border.color: cfg.theme >= 6 ? Qt.alpha(root.accent, .26) : Qt.rgba(1, 1, 1, .08)
            Item {
                x: 10
                width: 22
                height: width
                anchors.verticalCenter: parent.verticalCenter
                Image {
                    id: icon
                    anchors.fill: parent
                    source: card.appInfo.i || ""
                    sourceSize: Qt.size(32, 32)
                    asynchronous: true
                }
                Ico {
                    anchors.centerIn: parent
                    visible: icon.status !== Image.Ready
                    n: card.app ? "apps" : card.key
                    s: 17
                    c: cfg.theme >= 6 ? root.accent : Ui.fg
                }
            }
            T {
                x: 40
                width: parent.width - x - 10
                anchors.verticalCenter: parent.verticalCenter
                visible: !error.running
                text: card.app ? card.appInfo.n || "" : IslandLayout.title(card.key)
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!card.app) root.open(card.key)
                    else if (apps.open_shortcut(card.key.slice(4))) root.shut()
                    else error.restart()
                }
            }
            Timer { id: error; interval: 2500 }
            T {
                anchors.fill: parent
                anchors.margins: 6
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                visible: error.running
                color: Ui.red
                text: Ui.tr("App unavailable")
            }
        }
    }
}
