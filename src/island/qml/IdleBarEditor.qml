import QtQuick
import QtQuick.Layouts
import "."

Column {
    id: editor
    spacing: 12
    property int selected: 0
    property bool previewHover: false
    property date now: new Date()
    readonly property string key: IdleBarLayout.slots[selected][0]
    readonly property color accent: cfg.theme >= 6 ? IslandThemes.get(cfg.theme)[3] : "#9fb9ff"

    function assign(item) {
        cfg[key] = item
        cfg.idlecustom = true
    }
    function recover() {
        for (let i = 0; i < IdleBarLayout.slots.length; i++) {
            const key = IdleBarLayout.slots[i][0]
            cfg[key] = IdleBarLayout.defaults[i]
            cfg[key + "when"] = "always"
        }
        cfg.idlewidth = 330
        cfg.idleicons = true
        cfg.idlecolor = true
        cfg.idlerotate = 6000
        cfg.idleblocked = ""
        cfg.idlepriority = ""
        cfg.idlecustom = false
    }
    function swap() {
        const left = cfg.idleleft, leftWhen = cfg.idleleftwhen
        cfg.idleleft = cfg.idleright
        cfg.idleleftwhen = cfg.idlerightwhen
        cfg.idleright = left
        cfg.idlerightwhen = leftWhen
        cfg.idlecustom = true
    }

    Timer { interval: 1000; repeat: true; running: editor.visible; onTriggered: editor.now = new Date() }

    Rectangle {
        width: editor.width
        height: 133
        radius: 16
        color: "#161618"
        border.color: Qt.alpha(editor.accent, .24)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.tint("#161618", Qt.alpha(editor.accent, .13)) }
            GradientStop { position: 1; color: "#161618" }
        }

        RowLayout {
            x: 13; y: 8
            width: parent.width - 26
            spacing: 6
            T { Layout.fillWidth: true; text: Ui.tr("Live preview"); font.pixelSize: 14; font.weight: Font.Bold }
            Chip { t: "Idle"; sel: !editor.previewHover; onTap: editor.previewHover = false }
            Chip { t: "Hover"; sel: editor.previewHover; onTap: editor.previewHover = true }
            Chip { t: "Swap sides"; onTap: editor.swap() }
        }

        Rectangle {
            id: previewShell
            anchors.horizontalCenter: parent.horizontalCenter
            y: 64
            height: 38
            width: Math.min(parent.width - 24, IdleBarLayout.widthFor(cfg.idlewidth))
            radius: height / 2
            color: IslandThemes.get(cfg.theme)[2]
            border.color: Qt.alpha(editor.accent, .49)
            IdleBarStrip {
                anchors.fill: parent
                example: true
                hovered: editor.previewHover
                direction: editor.previewHover ? Qt.point(.55, -.35) : Qt.point(0, 0)
                when: editor.now
            }
        }
    }

    RowLayout {
        width: editor.width
        spacing: 8
        Repeater {
            model: IdleBarLayout.slots
            Rectangle {
                id: slotCard
                required property var modelData
                required property int index
                readonly property bool selected: editor.selected === index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                height: 49
                radius: 10
                color: selected ? Qt.tint("#1e1e21", Qt.alpha(editor.accent, .17)) : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                border.color: selected ? editor.accent : "#26262a"
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData[1] + Ui.tr(" slot")
                Accessible.checked: selected
                Accessible.onPressAction: editor.selected = index
                Keys.onSpacePressed: editor.selected = index
                Keys.onReturnPressed: editor.selected = index
                T { x: 10; y: 6; text: Ui.tr(slotCard.modelData[1]); color: Ui.dim; font.pixelSize: 11 }
                T {
                    x: 10; y: 23
                    width: parent.width - 20
                    text: Ui.tr(IdleBarLayout.info(cfg[slotCard.modelData[0]])[1])
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editor.selected = slotCard.index }
            }
        }
    }

    RowLayout {
        width: editor.width
        T { Layout.fillWidth: true; text: Ui.tr("Show ") + IdleBarLayout.slots[editor.selected][1].toLowerCase() + Ui.tr(" slot"); font.weight: Font.DemiBold }
        Repeater {
            model: IdleBarLayout.visibility
            Chip {
                required property var modelData
                t: modelData[0]
                sel: cfg[editor.key + "when"] === modelData[1]
                onTap: { cfg[editor.key + "when"] = modelData[1]; cfg.idlecustom = true }
            }
        }
    }

    Grid {
        id: library
        width: editor.width
        spacing: 7
        columns: width >= 610 ? 4 : width >= 435 ? 3 : 2
        Repeater {
            model: IdleBarLayout.widgets
            Rectangle {
                id: choice
                required property var modelData
                objectName: "idleChoice_" + modelData[0]
                readonly property bool selected: cfg[editor.key] === modelData[0]
                width: (library.width - (library.columns - 1) * library.spacing) / library.columns
                height: 33
                radius: 8; scale: hit.pressed ? .985 : 1; Behavior on scale { enabled: (typeof cfg === "undefined" || cfg.anim !== false); NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                color: selected || hit.containsMouse ? Qt.tint("#1e1e21", Qt.alpha(modelData[3], .14)) : "#161618"; Behavior on color { enabled: (typeof cfg === "undefined" || cfg.anim !== false); ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                border.color: selected || activeFocus ? modelData[3] : "#26262a"
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData[1]
                Accessible.checked: selected
                Accessible.onPressAction: editor.assign(modelData[0])
                Keys.onSpacePressed: editor.assign(modelData[0])
                Keys.onReturnPressed: editor.assign(modelData[0])
                Ico { x: 9; anchors.verticalCenter: parent.verticalCenter; n: choice.modelData[2]; s: 13; c: choice.modelData[3] }
                T { x: 29; width: parent.width - 34; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(choice.modelData[1]); font.pixelSize: 11; font.weight: Font.DemiBold }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: editor.assign(choice.modelData[0]) }
            }
        }
    }
}
