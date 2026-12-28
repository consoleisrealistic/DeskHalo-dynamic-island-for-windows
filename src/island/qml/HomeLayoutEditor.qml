import QtQuick
import QtQuick.Layouts
import "."

Item {
    id: editor
    readonly property var cards: IslandLayout.home(cfg.homecards)
    readonly property color accent: IslandThemes.get(cfg.theme)[3]
    readonly property bool stacked: width < 565
    property bool showLibrary: false
    property bool widgetLibrary: false
    property string query: ""
    implicitHeight: 536

    onWidgetLibraryChanged: search.clear()

    function save(items) { cfg.homecards = JSON.stringify(items) }
    function add(key) {
        if (!cards.includes(key) && cards.length < 80) save(cards.concat([key]))
    }

    component TileIcon: Rectangle {
        property string iconName: "apps"
        property url iconSource
        implicitWidth: 32
        implicitHeight: 32
        radius: 8
        color: Qt.alpha(editor.accent, .12)
        Image {
            id: asset
            anchors.centerIn: parent
            width: 22
            height: 22
            sourceSize: Qt.size(32, 32)
            source: parent.iconSource
            asynchronous: true
        }
        Ico { anchors.centerIn: parent; n: parent.iconName; s: 16; c: editor.accent; visible: asset.status !== Image.Ready }
    }

    component IconAction: Item {
        id: action
        property string iconName
        property string label
        signal triggered()
        implicitWidth: 32
        implicitHeight: 32
        opacity: enabled ? 1 : .32
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled) triggered()
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 8
            color: click.containsMouse || action.activeFocus ? Qt.alpha(editor.accent, .14) : "transparent"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Ico { anchors.centerIn: parent; n: action.iconName; s: 14; c: Ui.fg }
        activeFocusOnTab: enabled
        Keys.onSpacePressed: triggered()
        Keys.onReturnPressed: triggered()
        MouseArea { id: click; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: action.triggered() }
    }

    RowLayout {
        id: switcher
        visible: editor.stacked
        width: parent.width
        spacing: 6
        Chip { t: "Home"; sel: !editor.showLibrary; onTap: editor.showLibrary = false }
        Chip { t: "Add cards"; sel: editor.showLibrary; onTap: editor.showLibrary = true }
    }

    RowLayout {
        anchors.top: editor.stacked ? switcher.bottom : parent.top
        anchors.topMargin: editor.stacked ? 10 : 0
        anchors.bottom: parent.bottom
        width: parent.width
        spacing: 14

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            visible: !editor.stacked || !editor.showLibrary
            radius: 16
            color: "#161618"
            border.color: "#26262a"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    TileIcon { iconName: "home" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        T { text: Ui.tr("Your Home"); font.pixelSize: 15; font.weight: Font.Bold }
                        T { text: editor.cards.length + (editor.cards.length === 1 ? Ui.tr(" card") : Ui.tr(" cards")); color: Ui.dim; font.pixelSize: 11 }
                    }
                    Chip { t: "Reset"; onTap: cfg.homecards = "" }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#26262a" }

                ListView {
                    id: selected
                    objectName: "homeSelected"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    acceptedButtons: Qt.NoButton
                    spacing: 6
                    model: editor.cards
                    T {
                        anchors.centerIn: parent
                        visible: !selected.count
                        text: Ui.tr("Add an app or widget to get started")
                        color: Ui.dim
                    }
                    delegate: Rectangle {
                        id: row
                        required property string modelData
                        required property int index
                        readonly property bool app: modelData.startsWith("app:")
                        readonly property var info: {
                            let revision = apps.rev
                            return app ? apps.shortcut(modelData.slice(4)) : ({})
                        }
                        width: ListView.view.width
                        height: 52
                        color: "#1e1e21"
                        radius: 10
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 4
                            spacing: 3
                            TileIcon {
                                iconName: row.app ? "apps" : IslandLayout.icon(row.modelData)
                                iconSource: row.info.i || ""
                            }
                            T {
                                Layout.fillWidth: true
                                Layout.leftMargin: 4
                                text: row.app ? row.info.n : IslandLayout.title(row.modelData)
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            IconAction { iconName: "up"; label: "Move up"; enabled: row.index > 0; onTriggered: editor.save(IslandLayout.move(editor.cards, row.index, -1)) }
                            IconAction { iconName: "down"; label: "Move down"; enabled: row.index + 1 < editor.cards.length; onTriggered: editor.save(IslandLayout.move(editor.cards, row.index, 1)) }
                            IconAction { iconName: "x"; label: "Remove from Home"; onTriggered: editor.save(editor.cards.filter(key => key !== row.modelData)) }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            visible: !editor.stacked || editor.showLibrary
            radius: 16
            color: "#161618"
            border.color: "#26262a"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    T { Layout.fillWidth: true; text: Ui.tr("Add to Home"); font.pixelSize: 15; font.weight: Font.Bold }
                    Chip { t: "Apps"; sel: !editor.widgetLibrary; onTap: editor.widgetLibrary = false }
                    Chip { t: "Widgets"; sel: editor.widgetLibrary; onTap: editor.widgetLibrary = true }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 8
                    color: "#1e1e21"
                    border.width: 1
                    border.color: search.activeFocus ? editor.accent : "#26262a"
                    Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 14; c: Ui.dim }
                    TextInput {
                        id: search
                        objectName: "homeSearch"
                        anchors.fill: parent
                        anchors.leftMargin: 33
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Ui.fg
                        clip: true
                        selectByMouse: true
                        onTextChanged: { editor.query = text.trim().toLowerCase(); library.positionViewAtBeginning() }
                        T { anchors.verticalCenter: parent.verticalCenter; visible: !search.text; text: editor.widgetLibrary ? Ui.tr("Search widgets") : Ui.tr("Search installed apps"); color: Ui.dim }
                    }
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.IBeamCursor; onPressed: event => { search.forceActiveFocus(); event.accepted = false } }
                }

                ListView {
                    id: library
                    objectName: "homeLibrary"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    acceptedButtons: Qt.NoButton
                    spacing: 4
                    model: {
                        if (!editor.visible) return []
                        if (editor.widgetLibrary) return IslandLayout.cards.filter(card => card[1].toLowerCase().includes(editor.query))
                        let revision = apps.rev
                        return apps.home_catalog(editor.query)
                    }
                    onCountChanged: if (contentY > contentHeight - height) positionViewAtBeginning()
                    T {
                        anchors.centerIn: parent
                        visible: !library.count
                        text: editor.query ? Ui.tr("No matches") : editor.widgetLibrary ? Ui.tr("No widgets available") : Ui.tr("No Start menu shortcuts found")
                        color: Ui.dim
                    }
                    delegate: Rectangle {
                        id: choice
                        required property var modelData
                        readonly property string key: editor.widgetLibrary ? modelData[0] : "app:" + modelData.p
                        readonly property bool added: editor.cards.includes(key)
                        width: ListView.view.width
                        height: 46
                        color: Qt.alpha(editor.accent, addButton.activeFocus ? .1 : .045); Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        radius: 8
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 5
                            spacing: 8
                            TileIcon {
                                iconName: editor.widgetLibrary ? IslandLayout.icon(choice.key) : "apps"
                                iconSource: editor.widgetLibrary ? "" : choice.modelData.i || ""
                            }
                            T {
                                Layout.fillWidth: true
                                text: Ui.tr(editor.widgetLibrary ? choice.modelData[1] : choice.modelData.n || "")
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            IconAction {
                                id: addButton
                                iconName: choice.added ? "check" : "plus"
                                label: choice.added ? Ui.tr("Added to Home") : Ui.tr("Add to Home")
                                enabled: !choice.added && editor.cards.length < 80
                                onTriggered: editor.add(choice.key)
                            }
                        }
                    }
                }
            }
        }
    }
}
