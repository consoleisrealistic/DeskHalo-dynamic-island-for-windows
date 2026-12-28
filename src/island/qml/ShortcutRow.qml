import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    id: row
    required property string shortcutKey
    required property string title
    required property string description
    property string iconName: "keyboard"
    property color accent: Ui.blue
    property bool showIcon: true
    readonly property bool recording: capture.activeFocus && armed
    readonly property bool blocked: hub.taken.includes(shortcutKey)
    readonly property bool custom: !!cfg[shortcutKey]
    readonly property string value: (blocked ? cfg[shortcutKey] : hub.keys[shortcutKey]) || hub.shortcutLabel(shortcutKey)
    readonly property string feedback: recording ? (recordError || "Press a shortcut. Esc to cancel · Backspace to reset.")
                                      : blocked ? "Windows could not register this shortcut. Choose a different one."
                                      : recordError || description
    readonly property bool wrap: width < 610
    property bool armed: false
    property string recordError: ""
    property var pressedKeys: []

    implicitHeight: content.implicitHeight + 22
    color: "transparent"

    function record() {
        recordError = ""
        pressedKeys = []
        armed = true
        hub.captureShortcut(shortcutKey, true)
        capture.forceActiveFocus()
    }
    function finish() {
        if (!armed) return
        armed = false
        pressedKeys = []
        recordError = ""
        hub.captureShortcut(shortcutKey, false)
    }
    function keyName(k) {
        if (k >= 0x41 && k <= 0x5a || k >= 0x30 && k <= 0x39) return String.fromCharCode(k)
        if (k >= Qt.Key_F1 && k <= Qt.Key_F24) return "F" + (k - Qt.Key_F1 + 1)
        const keys = {}
        keys[Qt.Key_Space] = "Space"; keys[Qt.Key_Print] = "PrintScreen"; keys[Qt.Key_Left] = "Left"; keys[Qt.Key_Right] = "Right"
        keys[Qt.Key_Up] = "Up"; keys[Qt.Key_Down] = "Down"; keys[Qt.Key_Home] = "Home"; keys[Qt.Key_End] = "End"
        keys[Qt.Key_PageUp] = "PageUp"; keys[Qt.Key_PageDown] = "PageDown"; keys[Qt.Key_Insert] = "Insert"; keys[Qt.Key_Delete] = "Delete"
        return keys[k] || ""
    }
    function modifiers(event) {
        const keys = []
        if (event.modifiers & Qt.MetaModifier) keys.push("Win")
        if (event.modifiers & Qt.ControlModifier) keys.push("Ctrl")
        if (event.modifiers & Qt.AltModifier) keys.push("Alt")
        if (event.modifiers & Qt.ShiftModifier) keys.push("Shift")
        return keys
    }
    function accept(keys) {
        const shortcut = keys.join("+")
        const result = hub.shortcutProblem(shortcutKey, shortcut)
        if (result) {
            recordError = result
            return
        }
        cfg[shortcutKey] = shortcut
        finish()
    }

    function reset() {
        const result = hub.shortcutProblem(shortcutKey, hub.shortcutLabel(shortcutKey, true))
        if (result) {
            recordError = result
        } else {
            cfg[shortcutKey] = ""
            recordError = ""
            finish()
        }
    }

    onVisibleChanged: if (!visible) finish()
    Component.onDestruction: if (armed && hub) hub.captureShortcut(shortcutKey, false)
    Connections { target: cfg; function onValueChanged(key, value) { if (key === "hotkey" && !value) row.finish() } }

    GridLayout {
        id: content
        x: 18; y: 11
        width: parent.width - 30
        columns: row.wrap ? 1 : 2
        columnSpacing: 10
        rowSpacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                visible: row.showIcon
                width: 30; height: 30; radius: 8
                color: Qt.rgba(1, 1, 1, .055)
                Ico { anchors.centerIn: parent; n: row.iconName; s: 15; c: Ui.dim }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                T { Layout.fillWidth: true; text: Ui.tr(row.title); font.pixelSize: 13; font.weight: Font.Bold }
                T {
                    Layout.fillWidth: true
                    text: Ui.tr(row.feedback)
                    color: row.blocked || row.recordError ? "#ff9898" : row.recording ? row.accent : Ui.dim
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }
        }

        RowLayout {
            Layout.alignment: row.wrap ? Qt.AlignLeft : Qt.AlignRight
            spacing: 6
            opacity: cfg.hotkey || row.recording ? 1 : .52
            Row {
                spacing: 4
                Repeater {
                    model: row.recording ? (row.pressedKeys.length ? row.pressedKeys : ["…"])
                         : row.value.split(/\s*\+\s*/).filter(Boolean)
                    Rectangle {
                        required property string modelData
                        width: Math.max(25, keycap.implicitWidth + 11)
                        height: 25
                        radius: 6
                        color: row.recording ? Qt.alpha(row.accent, .16) : "#26262a"
                        border.color: row.recording ? Qt.alpha(row.accent, .52) : "#3a3a40"
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 2
                            height: 2
                            radius: 1
                            color: "#161618"
                        }
                        T {
                            id: keycap
                            anchors.centerIn: parent
                            text: parent.modelData
                            font.family: "Consolas"
                            font.pixelSize: 11
                            color: row.recording ? row.accent : Ui.fg
                        }
                    }
                }
            }
            Chip {
                objectName: "changeShortcut_" + row.shortcutKey
                t: row.recording ? Ui.tr("Cancel") : Ui.tr("Change")
                height: 28
                enabled: cfg.hotkey
                bg: row.recording ? Qt.alpha(row.accent, .20) : "#26262a"
                c: row.recording ? row.accent : Ui.fg
                Accessible.role: Accessible.Button
                Accessible.name: t + " " + row.title + Ui.tr(" shortcut")
                Accessible.onPressAction: if (enabled) tap()
                activeFocusOnTab: enabled
                Keys.onReturnPressed: tap()
                Keys.onSpacePressed: tap()
                onTap: row.recording ? row.finish() : row.record()
            }
            Btn {
                objectName: "resetShortcut_" + row.shortcutKey
                n: "sync"; s: 27; i: 13
                visible: row.custom && !row.recording
                dis: !cfg.hotkey
                Accessible.role: Accessible.Button
                Accessible.name: Ui.tr("Reset ") + row.title + Ui.tr(" shortcut")
                Accessible.onPressAction: if (!dis) tap()
                activeFocusOnTab: !dis
                Keys.onReturnPressed: tap()
                Keys.onSpacePressed: tap()
                onTap: row.reset()
            }
        }
    }

    Item {
        id: capture
        focus: row.armed
        onActiveFocusChanged: if (!activeFocus) row.finish()
        Keys.onPressed: event => {
            if (!row.recording) return
            event.accepted = true
            if (event.isAutoRepeat) return
            if (event.key === Qt.Key_Escape) { row.finish(); return }
            const modifiers = row.modifiers(event)
            row.recordError = ""
            if (event.key === Qt.Key_Backspace && !modifiers.length) { row.reset(); return }
            const key = row.keyName(event.key)
            if (key) row.accept(modifiers.concat([key]))
            else row.pressedKeys = modifiers
        }
        Keys.onReleased: event => {
            if (!row.recording) return
            event.accepted = true
            if (event.key === Qt.Key_Print) row.accept(row.modifiers(event).concat(["PrintScreen"]))
            else row.pressedKeys = row.modifiers(event)
        }
    }
}
