import QtQuick
import QtQuick.Shapes
import "."

// The authenticator: one list, the account above, its code large below, and a small clock that runs out.
Item {
    id: r
    anchors.fill: parent
    readonly property bool on: root.st === "open" && root.page === "codes"
    readonly property color blue: "#8ab4f8"
    readonly property color red: "#ff7b72"
    // What is open over the list: key, edit, bin, or nothing.
    property string pane: ""
    property bool menu: false
    property var it: ({})
    readonly property string over: !otp.open ? "" : otp.key.qr ? "qr" : otp.key.ask ? "pass" : otp.found.length ? "found" : pane
    readonly property var list: { const q = find.text.trim().toLowerCase(); return q ? otp.rows.filter(x => (x.n + " " + x.a).toLowerCase().includes(q)) : otp.rows }
    onOnChanged: { otp.seen(on); menu = false; if (!on) { pane = ""; root.kb = false } }
    Component.onCompleted: otp.seen(on)
    Component.onDestruction: if (otp) otp.seen(false)
    function nice(c) { return c.length === 6 ? c.slice(0, 3) + " " + c.slice(3) : c.length === 8 ? c.slice(0, 4) + " " + c.slice(4) : c }
    function edit(x) { it = x; pane = "edit" }
    function back() { if (over === "qr") { otp.unkey(); return } const p = over === pane; otp.cancel(); if (p) pane = "" }
    Connections { target: otp; function onChg() { if (!otp.open) { r.pane = ""; r.menu = false } } }

    component Input: Column {
        id: inp
        property alias text: ti.text
        property alias input: ti
        property string label
        property string hint
        property bool secret: false
        signal done()
        spacing: 6
        T { text: Ui.tr(inp.label); font.pixelSize: 12; font.weight: Font.DemiBold; color: ti.activeFocus ? r.blue : Ui.dim }
        Rectangle {
            width: inp.width; height: 42; radius: 12
            color: "#161618"
            border.width: ti.activeFocus ? 1.5 : 1; border.color: ti.activeFocus ? r.blue : "#2c2c31"
            TextInput {
                id: ti
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: Ui.fg; font.pixelSize: 14; clip: true; selectByMouse: true; selectionColor: Ui.blue
                echoMode: inp.secret ? TextInput.Password : TextInput.Normal
                onActiveFocusChanged: if (activeFocus) { root.kb = true; otp.touch() }
                onAccepted: inp.done()
                Keys.onEscapePressed: r.back()
                T { visible: !ti.text; anchors.verticalCenter: parent.verticalCenter; width: parent.width; text: Ui.tr(inp.hint); color: Ui.faint; font.pixelSize: 14 }
            }
        }
    }
    component Big: Chip { height: 38; pad: 44; fs: 13; sel: true; c: "#a8c7fa" }
    component Line: Rectangle {
        id: ln
        property string n
        property string t
        signal tap()
        width: parent ? parent.width : 0; height: 44
        color: lm.containsMouse ? "#2d2d32" : "transparent"
        radius: 12
        Ico { x: 14; anchors.verticalCenter: parent.verticalCenter; n: ln.n; s: 17; c: Ui.fg }
        T { x: 44; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54; text: Ui.tr(ln.t); font.pixelSize: 13; font.weight: Font.Medium }
        MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { r.menu = false; ln.tap() } }
    }
    // The clock: a full circle that empties as the code gets old.
    component Pie: Shape {
        id: pi
        property real v: 1
        property color c: r.blue
        property real sv: v
        // It runs down smoothly, and jumps back up when a new code comes.
        Behavior on sv { enabled: cfg.anim && pi.v < pi.sv; NumberAnimation { duration: 1000 } }
        width: 22; height: 22
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.alpha(pi.c, .22); strokeColor: "transparent"
            PathAngleArc { centerX: pi.width / 2; centerY: pi.height / 2; radiusX: pi.width / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            fillColor: pi.c; strokeColor: "transparent"
            startX: pi.width / 2; startY: pi.height / 2
            PathAngleArc { moveToStart: false; centerX: pi.width / 2; centerY: pi.height / 2; radiusX: pi.width / 2; radiusY: radiusX; startAngle: -90 + 360 * (1 - pi.sv); sweepAngle: 360 * Math.min(.9999, pi.sv) }
        }
    }

    // Locked
    Column {
        visible: !otp.open
        anchors.centerIn: parent
        spacing: 12
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "lock"; s: 40; w: 1.5; c: r.blue }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Your codes are locked"); font.pixelSize: 18; font.weight: Font.Bold; elide: Text.ElideNone }
        T { visible: text !== ""; anchors.horizontalCenter: parent.horizontalCenter; width: 420; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; font.pixelSize: 12; color: Ui.orange; text: otp.msg }
        Big { objectName: "codesOpen"; anchors.horizontalCenter: parent.horizontalCenter; t: otp.busy === "hello" ? "Waiting for Windows Hello…" : "Unlock"; onTap: otp.unlock() }
    }

    // The list
    Item {
        anchors.fill: parent
        visible: otp.open
        opacity: r.over === "" ? 1 : 0
        enabled: r.over === ""
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Rectangle {
            id: bar
            visible: otp.rows.length > 0
            width: parent.width - 50; height: 40; radius: 20; color: "#1c1c20"
            Ico { x: 15; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 16; c: Ui.dim }
            TextInput {
                id: find
                anchors.fill: parent; anchors.leftMargin: 44; anchors.rightMargin: 84
                verticalAlignment: TextInput.AlignVCenter; color: Ui.fg; font.pixelSize: 14; clip: true; selectionColor: Ui.blue
                onActiveFocusChanged: if (activeFocus) root.kb = true
                onTextChanged: otp.touch()
                onAccepted: if (r.list.length) otp.copy(r.list[0].id)
                T { visible: !find.text; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr("Search"); font.pixelSize: 14; color: Ui.dim }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                Btn { objectName: "codesLock"; n: "lock"; s: 32; i: 15; c: Ui.dim; onTap: otp.lock() }
                Btn { objectName: "codesMore"; n: "more"; s: 32; i: 16; c: Ui.dim; onTap: r.menu = !r.menu }
            }
        }

        ListView {
            id: lv
            y: 48
            width: parent.width; height: parent.height - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: r.list.length
            footer: Item { width: 1; height: 8 }
            onContentYChanged: otp.touch()
            delegate: Item {
                id: cd
                required property int index
                readonly property var x_: r.list[index] || ({ id: "", n: "", a: "", p: 30, k: "totp", d: 6 })
                readonly property var c: otp.codes[x_.id] || ({ c: "", n: "", left: 0 })
                readonly property bool hotp: x_.k === "hotp"
                readonly property bool soon: !hotp && c.left <= 5
                readonly property bool shut: cfg.codeshide && !ch.hovered
                readonly property bool done: otp.copied === x_.id
                readonly property color tone: soon ? r.red : r.blue
                width: lv.width; height: 82
                HoverHandler { id: ch }
                Rectangle { anchors.fill: parent; anchors.bottomMargin: 1; radius: 16; color: cm.pressed ? "#232328" : ch.hovered ? "#18181b" : "transparent"; Behavior on color { ColorAnimation { duration: 120 } } }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: (e) => { if (e.button === Qt.RightButton) r.edit(cd.x_); else otp.copy(cd.x_.id) } }
                T { x: 16; y: 11; width: parent.width - 150; text: cd.x_.n && cd.x_.a ? cd.x_.n + ": " + cd.x_.a : cd.x_.n || cd.x_.a; font.pixelSize: 14; color: "#d0d0d6" }
                T {
                    id: num
                    x: 16; y: 31
                    text: cd.shut ? "••• •••" : r.nice(cd.c.c)
                    font.pixelSize: 34; font.weight: Font.Medium; font.letterSpacing: 1.5; elide: Text.ElideNone
                    color: cd.tone
                    Behavior on color { ColorAnimation { duration: 260 } }
                    onTextChanged: if (cfg.anim && r.on) roll.restart()
                    NumberAnimation { id: roll; target: num; property: "opacity"; from: .15; to: 1; duration: 420; easing.type: Easing.OutCubic }
                }
                T { anchors.left: num.right; anchors.leftMargin: 16; y: 47; text: Ui.tr("Copied"); font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.green; elide: Text.ElideNone; opacity: cd.done ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 16; y: 39
                    spacing: 9
                    visible: !cd.hotp
                    T { anchors.verticalCenter: parent.verticalCenter; text: Math.ceil(cd.c.left) + " s"; font.pixelSize: 14; font.weight: Font.DemiBold; color: cd.tone; elide: Text.ElideNone }
                    Pie { anchors.verticalCenter: parent.verticalCenter; v: cd.c.left / cd.x_.p; c: cd.tone }
                }
                Btn { visible: cd.hotp; anchors.right: parent.right; anchors.rightMargin: 10; y: 33; n: "sync"; s: 34; i: 16; c: r.blue; onTap: otp.next(cd.x_.id) }
                Btn { objectName: "codeEdit"; opacity: ch.hovered ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 120 } } anchors.right: parent.right; anchors.rightMargin: 11; y: 5; s: 30; i: 14; n: "pen"; c: Ui.dim; onTap: r.edit(cd.x_) }
                Rectangle { visible: cd.index < r.list.length - 1; x: 16; width: parent.width - 32; height: 1; anchors.bottom: parent.bottom; color: "#232327" }
            }
        }
        T { visible: otp.rows.length > 0 && !r.list.length; anchors.centerIn: lv; text: Ui.tr("No account with that name"); color: Ui.dim }

        // Nothing here yet: the two ways in, nothing else.
        Column {
            visible: !otp.rows.length
            anchors.centerIn: parent
            width: 340
            spacing: 10
            Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "codes"; s: 42; w: 1.4; c: r.blue }
            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ui.tr("Add your first code"); font.pixelSize: 19; font.weight: Font.Bold }
            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; lineHeight: 1.15; text: otp.msg || Ui.tr("Use the QR code or the setup key the site gives you"); color: otp.bad ? Ui.orange : Ui.dim; font.pixelSize: 13 }
            Item { width: 1; height: 4 }
            Repeater {
                model: [["scan", "Scan a QR code", "firstScan"], ["keyboard", "Enter a setup key", "firstKey"]]
                Rectangle {
                    id: fw
                    required property var modelData
                    required property int index
                    objectName: modelData[2]
                    signal tap()
                    onTap: index === 0 ? otp.scan() : r.pane = "key"
                    width: 340; height: 50; radius: 16
                    color: fm.containsMouse ? "#2a2a2f" : "#1c1c20"
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Ico { x: 18; anchors.verticalCenter: parent.verticalCenter; n: fw.modelData[0]; s: 19; c: r.blue }
                    T { x: 52; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(fw.index === 0 && otp.busy === "scan" ? "Looking at your screen…" : fw.modelData[1]); font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideNone }
                    MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fw.tap() }
                }
            }
            Chip { anchors.horizontalCenter: parent.horizontalCenter; height: 32; bg: "transparent"; c: r.blue; t: "Import a file"; onTap: otp.pick() }
        }

        Rectangle { visible: ms.visible; anchors.bottom: parent.bottom; width: parent.width; height: 46; radius: 16; color: "#1f1f23" }
        T { id: ms; visible: otp.msg !== "" && otp.rows.length > 0; anchors.bottom: parent.bottom; anchors.bottomMargin: 15; x: 16; width: parent.width - 32; text: otp.msg; color: otp.bad ? Ui.orange : Ui.fg; font.pixelSize: 12; font.weight: Font.DemiBold }

        // Add, and what else there is
        MouseArea { anchors.fill: parent; enabled: r.menu; visible: r.menu; onClicked: r.menu = false }
        Rectangle {
            id: mn
            readonly property bool up: r.menu
            x: parent.width - width - 50; y: 46
            width: 250; height: mc.height + 12; radius: 18
            color: "#1f1f23"; border.width: 1; border.color: "#34343a"
            opacity: up ? 1 : 0; visible: opacity > 0
            scale: .94 + .06 * opacity
            transformOrigin: Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Column {
                id: mc
                x: 6; y: 6; width: parent.width - 12
                Line { objectName: "menuFile"; n: "image"; t: "Import a file"; onTap: otp.pick() }
                Line { objectName: "menuBackup"; n: "save"; t: "Make a backup"; onTap: otp.backup() }
                Line { objectName: "codesBin"; n: "trash"; t: "Deleted codes"; onTap: r.pane = "bin" }
            }
        }
        property bool plus: false
        id: pg
        MouseArea { anchors.fill: parent; enabled: pg.plus; visible: pg.plus; onClicked: pg.plus = false }
        Rectangle {
            x: parent.width - width; y: 46
            width: 230; height: 100; radius: 18
            color: "#1f1f23"; border.width: 1; border.color: "#34343a"
            opacity: pg.plus ? 1 : 0; visible: opacity > 0
            scale: .92 + .08 * opacity
            transformOrigin: Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Column {
                x: 6; y: 6; width: parent.width - 12
                Line { objectName: "plusScan"; n: "scan"; t: "Scan a QR code"; onTap: { pg.plus = false; otp.scan() } }
                Line { objectName: "plusKey"; n: "keyboard"; t: "Enter a setup key"; onTap: { pg.plus = false; r.pane = "key" } }
            }
        }
        // Beside the search, so it never covers a clock.
        Rectangle {
            id: fab
            objectName: "codesAdd"
            signal tap()
            onTap: { r.menu = false; pg.plus = !pg.plus }
            visible: otp.rows.length > 0
            anchors.right: parent.right
            width: 40; height: 40; radius: 20
            color: pm.containsMouse ? "#c2d7fb" : "#a8c7fa"
            scale: pm.pressed ? .92 : 1
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on scale { NumberAnimation { duration: 100 } }
            Ico { anchors.centerIn: parent; n: otp.busy === "scan" ? "scan" : "plus"; s: 19; w: 2.4; c: "#062e6f"; rotation: pg.plus ? 45 : 0; Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fab.tap() }
        }
    }

    // One thing at a time over the list
    Item {
        id: ov
        property string what: ""
        Connections { target: r; function onOverChanged() { if (r.over !== "") ov.what = r.over } }
        anchors.fill: parent
        opacity: r.over !== "" ? 1 : 0
        visible: opacity > 0
        enabled: r.over !== ""
        Behavior on opacity { NumberAnimation { duration: 200 } }
        transform: Translate { x: (1 - ov.opacity) * 24 }
        Row {
            spacing: 8
            Btn { objectName: "codesBack"; n: "left"; s: 38; i: 16; onTap: r.back() }
            T { height: 38; verticalAlignment: Text.AlignVCenter; font.pixelSize: 17; font.weight: Font.Bold; elide: Text.ElideNone
                text: Ui.tr(({ key: "Enter a setup key", edit: "Edit account", bin: "Deleted codes", qr: "Move to your phone", pass: otp.key.ask === "import" ? "Open the backup" : "Make a backup", found: "Add this account?" })[ov.what] || "") }
        }
        T { anchors.bottom: parent.bottom; anchors.bottomMargin: 12; x: 16; width: parent.width - 170; wrapMode: Text.WordWrap; text: otp.msg; color: otp.bad ? Ui.orange : Ui.green; font.pixelSize: 12; font.weight: Font.DemiBold }

        // A key by hand
        Item {
            visible: ov.what === "key"
            anchors.fill: parent
            onVisibleChanged: if (visible) { sn.text = ""; sa.text = ""; sk.text = ""; ks.k = "totp"; ks.open = false; sn.input.forceActiveFocus() }
            Column {
                x: 16; y: 54; width: parent.width - 32; spacing: 14
                Row {
                    width: parent.width; spacing: 12
                    Input { id: sn; objectName: "codeSite"; width: (parent.width - 12) / 2; label: "Site"; hint: "GitHub"; onDone: sa.input.forceActiveFocus() }
                    Input { id: sa; width: (parent.width - 12) / 2; label: "Account"; hint: "you@mail.com"; onDone: sk.input.forceActiveFocus() }
                }
                Input { id: sk; objectName: "codeKey"; width: parent.width; label: "Your key"; hint: "The long key from the site"; onDone: ad.tap() }
                Row {
                    id: ks
                    property string k: "totp"
                    property bool open: false
                    spacing: 6
                    T { height: 30; verticalAlignment: Text.AlignVCenter; rightPadding: 6; text: Ui.tr("Type of key"); font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                    Chip { visible: !ks.open; height: 30; pad: 24; t: "Time based"; bg: "#1c1c20"; onTap: ks.open = true }
                    Repeater { model: ks.open ? [["Time based", "totp"], ["Counter based", "hotp"], ["Steam", "steam"]] : []; Chip { required property var modelData; height: 30; pad: 24; t: modelData[0]; bg: "#1c1c20"; c: "#f2f2f4"; sel: ks.k === modelData[1]; onTap: ks.k = modelData[1] } }
                }
            }
            Big { id: ad; objectName: "codeSave"; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6; t: "Add"; onTap: if (otp.add({ s: sk.text, n: sn.text, a: sa.text, k: ks.k }) && !otp.found.length) r.pane = "" }
        }

        // What a scan found
        Item {
            visible: ov.what === "found"
            anchors.fill: parent
            ListView {
                x: 16; y: 54; width: parent.width - 32; height: parent.height - 116
                clip: true; spacing: 8
                model: otp.found
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 60; radius: 16; color: "#1c1c20"
                    T { x: 18; y: 12; width: parent.width - 150; text: modelData.n || modelData.a; font.pixelSize: 15; font.weight: Font.DemiBold }
                    T { x: 18; y: 34; width: parent.width - 150; text: modelData.n ? modelData.a : ""; font.pixelSize: 12; color: Ui.dim }
                    T { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; visible: modelData.dup; text: Ui.tr("Already here"); font.pixelSize: 12; color: Ui.dim }
                }
            }
            Big { objectName: "codeKeep"; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6; t: "Add"; onTap: { otp.keep(); r.pane = "" } }
        }

        // Change one
        Item {
            id: ei
            visible: ov.what === "edit"
            anchors.fill: parent
            property bool sure: false
            property string id_: r.it.id || ""
            onId_Changed: fill()
            onVisibleChanged: if (visible) fill()
            function fill() { en.text = r.it.n || ""; ea.text = r.it.a || ""; sure = false }
            Column {
                x: 16; y: 54; width: parent.width - 32; spacing: 14
                Row {
                    width: parent.width; spacing: 12
                    Input { id: en; objectName: "editName"; width: (parent.width - 12) / 2; label: "Site"; hint: "GitHub"; onDone: sv.tap() }
                    Input { id: ea; width: (parent.width - 12) / 2; label: "Account"; hint: "you@mail.com"; onDone: sv.tap() }
                }
                Rectangle {
                    width: parent.width; height: el.height + 12; radius: 18; color: "#161618"
                    Column {
                        id: el
                        x: 6; y: 6; width: parent.width - 12
                        readonly property var now: otp.rows.find(x => x.id === r.it.id) || ({})
                        Line { objectName: "codeFav"; n: el.now.fav ? "starf" : "star"; t: el.now.fav ? "Remove from the top" : "Keep at the top"; onTap: otp.edit(r.it.id, { fav: !el.now.fav }) }
                        Line { objectName: "codeReveal"; n: "phone"; t: "Show the QR code and key"; onTap: otp.reveal(r.it.id) }
                        Line { objectName: "codeDelete"; n: "trash"; t: ei.sure ? "Press again to delete" : "Delete"; onTap: { if (!ei.sure) { ei.sure = true; return } otp.remove(r.it.id); r.pane = "" } }
                    }
                }
                T { visible: ei.sure; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: Ui.orange; text: Ui.tr("Turn off two-step sign-in on the site first, or you may lose access") }
            }
            Big { id: sv; objectName: "editSave"; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6; t: "Save"; onTap: { otp.edit(r.it.id, { n: en.text, a: ea.text }); r.pane = "" } }
        }

        // The QR code of one account
        Item {
            visible: ov.what === "qr"
            anchors.fill: parent
            Rectangle { x: 16; y: 62; width: 216; height: 216; radius: 20; color: "#ffffff"; Image { anchors.fill: parent; anchors.margins: 12; source: otp.key.qr || ""; sourceSize.width: 420; smooth: true } }
            Column {
                x: 254; y: 68; width: parent.width - x - 16; spacing: 12
                T { width: parent.width; text: Ui.tr("Scan this with the authenticator app on your phone"); wrapMode: Text.WordWrap; font.pixelSize: 14; font.weight: Font.DemiBold; lineHeight: 1.15 }
                TextEdit { width: parent.width; text: otp.key.s || ""; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; color: r.blue; selectionColor: Ui.blue; font.family: "Consolas"; font.pixelSize: 14 }
                T { width: parent.width; text: Ui.tr("Anyone who sees this can make your codes. It hides by itself in a minute"); wrapMode: Text.WordWrap; font.pixelSize: 12; color: Ui.orange; lineHeight: 1.15 }
            }
        }

        // The password of a backup
        Item {
            id: pp
            visible: ov.what === "pass"
            anchors.fill: parent
            readonly property bool out: otp.key.ask !== "import"
            onVisibleChanged: { p1.text = ""; p2.text = ""; if (visible) p1.input.forceActiveFocus() }
            Column {
                x: 16; y: 54; width: parent.width - 32; spacing: 14
                Input { id: p1; objectName: "pw1"; width: parent.width; secret: true; label: pp.out ? "Choose a password" : "Password"; hint: ""; onDone: go.tap() }
                Input { id: p2; objectName: "pw2"; visible: pp.out; width: parent.width; secret: true; label: "The same password again"; hint: ""; onDone: go.tap() }
                T { width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.15; font.pixelSize: 12; color: pp.out && p2.text !== "" && p1.text !== p2.text ? Ui.orange : Ui.dim; text: !pp.out ? "" : p2.text !== "" && p1.text !== p2.text ? Ui.tr("The two passwords are different") : Ui.tr("Keep it safe. Without it nobody can open the backup, not even you") }
            }
            Big { id: go; objectName: "pwGo"; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6; t: otp.busy ? "…" : pp.out ? "Save backup" : "Open"; onTap: if (p1.text && (!pp.out || p1.text === p2.text)) otp.password(p1.text) }
        }

        // Deleted
        Item {
            visible: ov.what === "bin"
            anchors.fill: parent
            T { visible: !otp.bin.length; anchors.centerIn: parent; text: Ui.tr("Nothing here. Deleted codes stay for 7 days"); color: Ui.dim; font.pixelSize: 13 }
            ListView {
                x: 16; y: 54; width: parent.width - 32; height: parent.height - 64
                clip: true; spacing: 8
                model: otp.bin
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 60; radius: 16; color: "#1c1c20"
                    T { x: 18; y: 12; width: parent.width - 270; text: modelData.n || modelData.a; font.pixelSize: 14; font.weight: Font.DemiBold }
                    T { x: 18; y: 33; width: parent.width - 270; text: modelData.days + (modelData.days === 1 ? Ui.tr(" day left") : Ui.tr(" days left")); font.pixelSize: 12; color: Ui.dim }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Chip { objectName: "binBack"; height: 32; t: "Restore"; bg: "#2d2d32"; c: r.blue; onTap: otp.restore(modelData.id) }
                        Chip { height: 32; t: "Delete for good"; bg: "transparent"; c: r.red; onTap: otp.purge(modelData.id) }
                    }
                }
            }
        }
    }
}
