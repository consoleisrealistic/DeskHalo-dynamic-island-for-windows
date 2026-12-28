import QtQuick
import "."

// One page for the whole machine: a main graph, two small ones, then only the readings this PC really has.
Flickable {
    id: fl
    anchors.fill: parent
    contentHeight: col.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    readonly property bool live: root.st === "open" && root.page === "stats"
    onLiveChanged: { mon.watch(live || (root.st === "open" && root.page === "game")); mon.fast = live && !!game.name }
    readonly property var sn: mon.sens || ({})
    readonly property var g: mon.gpu
    readonly property bool hasg: g.length > 0
    readonly property color surf: "#161618"
    property bool why: false
    function has(v) { return v !== undefined && v !== null && v >= 0 }
    function heat(v, a, b) { return v >= b ? Ui.red : v >= a ? Ui.orange : Ui.fg }

    // [name, value, small print, colour]. A reading that is not there is left out and explained at the end.
    readonly property var cells: {
        const o = [], s = sn, gp = g
        if (mon.fps > 0) o.push(["FPS", mon.fps, mon.ft > 0 ? mon.ft.toFixed(1) + " ms" : game.name, mon.fps >= 60 ? Ui.green : mon.fps >= 30 ? Ui.orange : Ui.red])
        if (s.cput > 0) o.push(["CPU temperature", Math.round(s.cput) + "°C", "", heat(s.cput, 75, 90)])
        if (hasg) o.push(["GPU temperature", Math.round(gp[2]) + "°C", "", heat(gp[2], 75, 85)])
        if (s.ssdt > 0) o.push(["SSD temperature", Math.round(s.ssdt) + "°C", "", heat(s.ssdt, 60, 70)])
        if (s.cpuw > 0) o.push(["CPU power", s.cpuw.toFixed(1) + " W", "", Ui.fg])
        if (gp.length > 5 && gp[5] >= 0) o.push(["GPU power", Math.round(gp[5]) + " W", "", Ui.fg])
        if (gp.length > 6 && gp[6] >= 0) o.push(["GPU fan", Math.round(gp[6]) + "%", "", Ui.fg])
        if (hasg) o.push(["Video memory", gp[3].toFixed(1) + " GB", Ui.tr("of ") + gp[4].toFixed(0) + " GB", Ui.fg])
        o.push(["Disk read", Ui.rate(mon.rd), "", Ui.fg], ["Disk write", Ui.rate(mon.wr), "", Ui.fg])
        o.push(["Ping", mon.online && mon.ping >= 0 ? mon.ping + " ms" : Ui.tr("offline"), mon.loss > 0 ? mon.loss + Ui.tr("% lost") : "", !mon.online ? Ui.red : mon.ping > 120 || mon.loss > 5 ? Ui.orange : Ui.fg])
        if (has(s.wsig)) o.push(["Wi-Fi signal", Math.round(s.wsig) + "%", s.wrate > 0 ? Math.round(s.wrate) + " Mbps" : mon.ssid, s.wsig < 40 ? Ui.orange : Ui.fg])
        if (mon.bat >= 0) o.push(["Battery", mon.bat + "%", mon.plug ? Ui.tr("Charging") : mon.left, mon.bat <= 20 && !mon.plug ? Ui.red : Ui.fg])
        if (mon.health >= 0) o.push(["Battery health", mon.health + "%", "", mon.health < 60 ? Ui.orange : Ui.fg])
        o.push(["RAM free", Math.max(0, mon.ramt - mon.ramu).toFixed(1) + " GB", "", Ui.fg], ["Page file", Math.round(mon.swap) + "%", "", Ui.fg])
        o.push(["Processes", mon.count || "–", "", Ui.fg], ["Uptime", mon.age || "–", "", Ui.fg])
        return o
    }
    readonly property var gone: {
        const o = [], s = sn, gp = g
        if (!(s.cput > 0)) o.push(Ui.tr("CPU temperature: this PC does not expose it"))
        if (!(s.cpuw > 0)) o.push(Ui.tr("CPU power: no energy meter"))
        if (!hasg) o.push(Ui.tr("GPU readings: NVIDIA cards only"))
        else if (!(gp.length > 6 && gp[6] >= 0)) o.push(Ui.tr("GPU fan: stopped or passive"))
        if (!(s.ssdt > 0)) o.push(Ui.tr("SSD temperature: needs DeskHalo to run as admin"))
        if (!has(s.wsig)) o.push(Ui.tr("Wi-Fi signal: not on Wi-Fi"))
        return o
    }

    component Graph: Rectangle {
        id: gr
        property string t
        property string v
        property string u
        property color c: Ui.fg
        property var d: []
        property real cap: 100
        property bool main: false
        height: 148
        radius: 16
        color: fl.surf
        clip: true
        T { x: 16; y: 14; width: parent.width - 32; text: Ui.tr(gr.t); font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.dim }
        T { visible: gr.main; anchors.right: parent.right; anchors.rightMargin: 16; y: 15; width: Math.min(implicitWidth, 170); text: gr.u; color: Ui.dim; font.pixelSize: 12 }
        T { x: 16; y: gr.main ? 32 : 34; width: parent.width - 24; text: gr.v; font.pixelSize: gr.main ? 38 : 24; font.weight: Font.DemiBold; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14 }
        T { visible: !gr.main; x: 16; y: 64; width: parent.width - 24; text: gr.u; color: Ui.dim; font.pixelSize: 11 }
        Spark { x: 0; y: parent.height - height; width: parent.width; height: gr.main ? 68 : 54; d: gr.d; c: gr.c; cap: gr.cap }
    }
    component Head: T { x: 2; font.pixelSize: 13; font.weight: Font.DemiBold; color: Ui.dim; topPadding: 6 }

    Column {
        id: col
        width: fl.width
        spacing: 10

        Row {
            spacing: 10
            readonly property real sm: (fl.width - 300 - 20) / 2
            Graph { main: true; width: 300; t: "CPU"; v: Math.round(mon.cpu) + "%"; u: mon.freq > 0 ? (mon.freq / 1000).toFixed(2) + " GHz" : ""; c: mon.cpu > 90 ? Ui.red : Ui.green; d: mon.hc }
            Graph { width: parent.sm; t: "Memory"; v: Math.round(mon.ram) + "%"; u: mon.ramu.toFixed(1) + " / " + mon.ramt.toFixed(0) + " GB"; c: Ui.blue; d: mon.hr }
            Graph { visible: fl.hasg; width: parent.sm; t: "GPU"; v: fl.hasg ? Math.round(fl.g[1]) + "%" : ""; u: fl.hasg ? fl.g[0] : ""; c: "#bf5af2"; d: mon.hg }
            Graph { visible: !fl.hasg; width: parent.sm; t: "Network"; v: Ui.rate(mon.down); u: "↑ " + Ui.rate(mon.up); c: Ui.orange; d: mon.hn; cap: 0 }
        }
        Graph { visible: fl.hasg; width: fl.width; height: 96; t: "Network"; v: Ui.rate(mon.down); u: "↑ " + Ui.rate(mon.up); c: Ui.orange; d: mon.hn; cap: 0 }

        Rectangle {
            width: fl.width
            height: Math.ceil(fl.cells.length / 4) * 60 + 8
            radius: 16
            color: fl.surf
            Grid {
                x: 4
                y: 4
                columns: 4
                Repeater {
                    model: fl.cells.length
                    Item {
                        required property int index
                        readonly property var m: fl.cells[index] || ["", "", "", Ui.fg]
                        width: (fl.width - 8) / 4
                        height: 60
                        T { x: 12; y: 10; width: parent.width - 18; text: Ui.tr(parent.m[0]); font.pixelSize: 11; color: Ui.dim }
                        T { id: cv; x: 12; y: 27; text: parent.m[1]; font.pixelSize: 17; font.weight: Font.DemiBold; color: parent.m[3]; elide: Text.ElideNone }
                        T { anchors.baseline: cv.baseline; x: cv.x + cv.width + 6; width: parent.width - x - 6; text: parent.m[2] || ""; font.pixelSize: 11; color: Ui.dim }
                    }
                }
            }
        }

        Row {
            spacing: 8
            Rectangle {
                width: fl.width - acts.width - 8
                height: 36
                radius: 18
                color: fl.surf
                Btn { n: vol.mute || vol.v <= 0 ? "mute" : "vol"; s: 36; c: vol.mute ? Ui.red : Ui.fg; onTap: vol.tog() }
                Bar { x: 42; width: parent.width - 42 - 50; anchors.verticalCenter: parent.verticalCenter; v: vol.mute ? 0 : vol.v; onMoved: (v) => vol.set(v) }
                T { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: Math.round((vol.mute ? 0 : vol.v) * 100); color: Ui.dim; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
            Row {
                id: acts
                spacing: 6
                Chip { height: 36; t: vol.mic ? "Mic muted" : "Mute mic"; c: vol.mic ? Ui.red : Ui.fg; bg: fl.surf; onTap: vol.hush() }
                Chip { height: 36; t: game.name ? "Exit mode" : "Game mode"; bg: fl.surf; visible: game.manual || !game.name; onTap: game.flip() }
            }
        }

        Head { text: Ui.tr("Cores") + "  ·  " + mon.cores.length + Ui.tr(" threads") }
        Row {
            id: cr
            height: 44
            spacing: mon.cores.length > 16 ? 3 : 6
            Repeater {
                model: mon.cores.length
                Rectangle {
                    required property int index
                    readonly property real u: mon.cores[index] || 0
                    width: Math.max(4, (fl.width - cr.spacing * (mon.cores.length - 1)) / Math.max(1, mon.cores.length))
                    height: cr.height
                    radius: Math.min(6, width / 2)
                    color: fl.surf
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(parent.radius * 2, parent.height * parent.u / 100); radius: parent.radius; color: parent.u > 85 ? Ui.red : parent.u > 55 ? Ui.orange : "#5a5a62"; Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } } }
                }
            }
        }

        Head { text: Ui.tr("Drives"); visible: mon.drives.length > 0 }
        Rectangle {
            visible: mon.drives.length > 0
            width: fl.width
            height: mon.drives.length * 44 + 8
            radius: 16
            color: fl.surf
            Column {
                y: 4
                Repeater {
                    model: mon.drives.length
                    Item {
                        required property int index
                        readonly property var m: mon.drives[index] || ({ n: "", f: 0, p: 0 })
                        width: fl.width
                        height: 44
                        T { x: 16; width: 90; anchors.verticalCenter: parent.verticalCenter; text: parent.m.n; font.weight: Font.DemiBold }
                        Rectangle { x: 110; width: parent.width - 110 - 170; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: "#303035"; Rectangle { height: 6; radius: 3; width: Math.max(6, parent.width * parent.parent.m.p / 100); color: parent.parent.m.p > 90 ? Ui.red : "#d5d5da" } }
                        T { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: parent.m.f.toFixed(0) + Ui.tr(" GB free") + "  ·  " + Math.round(parent.m.p) + "%"; font.pixelSize: 12; color: Ui.dim; elide: Text.ElideNone }
                    }
                }
            }
        }

        Head { text: Ui.tr("Top processes") }
        Rectangle {
            width: fl.width
            height: 12 + Math.max(1, mon.procs.length) * 30
            radius: 16
            color: fl.surf
            T { x: 16; anchors.verticalCenter: parent.verticalCenter; visible: mon.procs.length === 0; text: Ui.tr("Sampling…"); color: Ui.dim }
            Column {
                y: 6
                Repeater {
                    model: mon.procs.length
                    Item {
                        required property int index
                        readonly property var m: mon.procs[index] || ({ n: "", c: 0, m: 0 })
                        width: fl.width
                        height: 30
                        T { x: 16; width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter; text: parent.m.n }
                        T { x: parent.width - 180; width: 60; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: parent.m.c.toFixed(1) + "%"; color: parent.m.c > 25 ? Ui.orange : Ui.fg }
                        T { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: parent.m.m >= 1024 ? (parent.m.m / 1024).toFixed(1) + " GB" : Math.round(parent.m.m) + " MB"; color: Ui.dim }
                    }
                }
            }
        }

        T {
            visible: fl.gone.length > 0
            width: fl.width
            wrapMode: Text.Wrap
            maximumLineCount: 8
            text: fl.why ? fl.gone.join("\n") : fl.gone.length + (fl.gone.length === 1 ? Ui.tr(" reading is not available on this PC") : Ui.tr(" readings are not available on this PC"))
            font.pixelSize: 12
            color: wm.containsMouse ? Ui.fg : Ui.faint
            MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fl.why = !fl.why }
        }
        Item { width: 1; height: 4 }
    }
}
