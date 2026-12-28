import QtQuick
import QtQuick.Layouts
import "."

Column {
    id: gallery
    spacing: 12
    readonly property var activePalette: IslandThemes.get(cfg.theme)
    property bool expandedList: false
    readonly property var featured: [0, 28, 6, 7, 8, 11, 12, 26]
    readonly property var themeIds: {
        if (expandedList) return IslandThemes.palettes.map((themeColors, index) => index)
        if (featured.includes(cfg.theme)) return featured
        return featured.slice(0, -1).concat([cfg.theme])
    }

    component Scene: Rectangle {
        id: scene
        required property var themeColors
        property bool large: false
        readonly property color accent: themeColors[3]
        radius: large ? 16 : 10
        clip: true
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#111116" }
            GradientStop { position: .57; color: Qt.tint("#17171e", Qt.alpha(scene.accent, .19)) }
            GradientStop { position: 1; color: Qt.tint("#15151d", Qt.alpha(scene.accent, .37)) }
        }

        Rectangle {
            width: scene.width * .75
            height: width
            x: scene.width * .28
            y: -height * .28
            radius: width / 2
            color: "transparent"
            border.color: Qt.alpha(scene.accent, .22)
        }
        Rectangle {
            width: scene.width * .93
            height: width
            x: scene.width * .19
            y: -height * .29
            radius: width / 2
            color: "transparent"
            border.color: Qt.alpha(scene.accent, .09)
        }

        Rectangle {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * .12
            width: parent.width * .40
            height: parent.height * .14
            radius: height / 2
            color: scene.themeColors[2]
            border.color: Qt.alpha(scene.accent, .39)
            Rectangle {
                x: pill.width * .12
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(3, pill.height * .37)
                height: width
                radius: width / 2
                color: scene.accent
            }
            Rectangle {
                x: pill.width * .3
                anchors.verticalCenter: parent.verticalCenter
                width: pill.width * .46
                height: Math.max(1, pill.height * .13)
                radius: height / 2
                color: Qt.alpha(scene.accent, .42)
            }
        }

        Rectangle {
            id: expanded
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * .34
            width: parent.width * .76
            height: parent.height * .50
            radius: scene.large ? 13 : 7
            border.color: Qt.alpha(scene.accent, .36)
            gradient: Gradient {
                GradientStop { position: 0; color: scene.themeColors[1] }
                GradientStop { position: 1; color: scene.themeColors[2] }
            }
            Row {
                x: expanded.width * .09
                y: expanded.height * .18
                spacing: Math.max(2, expanded.width * .027)
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        width: expanded.width * (index === 0 ? .17 : .058)
                        height: Math.max(2, expanded.height * .085)
                        radius: height / 2
                        color: Qt.alpha(scene.accent, index === 0 ? .85 : .38)
                    }
                }
            }
            Rectangle {
                x: expanded.width * .09
                y: expanded.height * .42
                width: expanded.width * .21
                height: expanded.height * .39
                radius: scene.large ? 7 : 4
                gradient: Gradient {
                    GradientStop { position: 0; color: scene.accent }
                    GradientStop { position: 1; color: Qt.darker(scene.accent, 2.1) }
                }
            }
            Rectangle {
                x: expanded.width * .37
                y: expanded.height * .44
                width: expanded.width * .34
                height: Math.max(2, expanded.height * .064)
                radius: height / 2
                color: Qt.alpha(scene.accent, .8)
            }
            Rectangle {
                x: expanded.width * .37
                y: expanded.height * .59
                width: expanded.width * .23
                height: Math.max(1, expanded.height * .043)
                radius: height / 2
                color: Qt.alpha(scene.accent, .42)
            }
            Rectangle {
                x: expanded.width * .37
                y: expanded.height * .76
                width: expanded.width * .48
                height: Math.max(1, expanded.height * .035)
                radius: height / 2
                color: Qt.alpha(scene.accent, .2)
                Rectangle { width: parent.width * .62; height: parent.height; radius: height / 2; color: scene.accent }
            }
        }
    }

    Rectangle {
        width: gallery.width
        height: gallery.width >= 520 ? 182 : 143
        radius: 18
        color: "#16161c"
        border.color: Qt.alpha(gallery.activePalette[3], .37)

        ColumnLayout {
            anchors.left: parent.left
            anchors.leftMargin: gallery.width >= 520 ? 23 : 13
            anchors.verticalCenter: parent.verticalCenter
            width: heroScene.x - x - 12
            spacing: 7
            T { Layout.fillWidth: true; text: Ui.tr("Island theme"); color: Ui.dim; font.pixelSize: 12 }
            T {
                Layout.fillWidth: true
                text: gallery.activePalette[0]
                font.pixelSize: gallery.width >= 520 ? 27 : 17
                font.weight: Font.Bold
            }
            Row {
                spacing: 5
                Repeater {
                    model: [gallery.activePalette[1], gallery.activePalette[2], gallery.activePalette[3]]
                    Rectangle {
                        required property color modelData
                        width: 22
                        height: 7
                        radius: height / 2
                        color: modelData
                        border.color: Qt.alpha(gallery.activePalette[3], .3)
                    }
                }
            }
        }

        Scene {
            id: heroScene
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 13
            width: (parent.width - 26) * (gallery.width >= 520 ? .56 : .50)
            large: true
            themeColors: gallery.activePalette
        }
    }

    RowLayout {
        width: gallery.width
        T {
            Layout.fillWidth: true
            text: gallery.expandedList ? Ui.tr("All themes") : Ui.tr("Featured themes")
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        Chip {
            t: gallery.expandedList ? Ui.tr("Show featured") : Ui.tr("All ") + IslandThemes.palettes.length + Ui.tr(" themes")
            onTap: gallery.expandedList = !gallery.expandedList
        }
    }

    Grid {
        id: thumbnails
        width: gallery.width
        columns: width >= 690 ? 4 : width >= 490 ? 3 : 2
        spacing: 9
        Repeater {
            model: gallery.visible ? gallery.themeIds : []
            Rectangle {
                id: tile
                required property int modelData
                readonly property var colors: IslandThemes.get(modelData)
                readonly property bool selected: cfg.theme === modelData
                width: (thumbnails.width - (thumbnails.columns - 1) * thumbnails.spacing) / thumbnails.columns
                height: 104
                radius: 12; scale: tap.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: tile.selected || tap.containsMouse ? "#22222a" : "#18181e"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                border.width: tile.selected ? 2 : 1
                border.color: tile.selected || tile.activeFocus ? colors[3] : "#2a2a31"

                Accessible.role: Accessible.RadioButton
                Accessible.name: colors[0]
                Accessible.checked: selected
                Accessible.onPressAction: cfg.theme = modelData
                activeFocusOnTab: true
                Keys.onSpacePressed: cfg.theme = modelData
                Keys.onReturnPressed: cfg.theme = modelData

                Scene {
                    x: 6
                    y: 6
                    width: parent.width - 12
                    height: 66
                    themeColors: tile.colors
                }
                T {
                    x: 10
                    y: 78
                    width: parent.width - 38
                    text: tile.colors[0]
                    font.pixelSize: 12
                    font.weight: tile.selected ? Font.Bold : Font.DemiBold
                }
                Ico {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    y: 78
                    n: "check"
                    s: 15
                    c: tile.colors[3]
                    visible: tile.selected
                }
                MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfg.theme = tile.modelData }
            }
        }
    }
}
