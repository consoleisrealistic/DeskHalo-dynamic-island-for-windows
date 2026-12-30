import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property bool live: root.st === "open" && root.page === "game"
    readonly property bool hasg: mon.gpu.length > 0
    onLiveChanged: { mon.watch(live || (root.st === "open" && root.page === "stats")); mon.fast = live }

    component Tile: Rectangle {
        property string t
        property string v
        property string u
        property color c: Ui.fg
        property var d: null
        width: (r.width - 24) / 4
        height: 84
        radius: 16
        color: Ui.card
        T { x: 12; y: 9; text: Ui.tr(parent.t); color: Ui.dim; font.pixelSize: 11; font.weight: Font.DemiBold }
        T { anchors.right: parent.right; anchors.rightMargin: 12; y: 9; width: 64; horizontalAlignment: Text.AlignRight; text: parent.u; color: Ui.dim; font.pixelSize: 11 }
        T { x: 12; y: 24; width: parent.width - 24; text: parent.v; font.pixelSize: 19; font.weight: Font.DemiBold; color: parent.c }
        Spark { x: 12; y: 50; width: parent.width - 24; height: 26; visible: parent.d !== null; d: parent.d || []; c: parent.c }
    }

    Row {
        spacing: 8
        Tile { t: "CPU"; v: Math.round(mon.cpu) + "%"; u: mon.freq > 0 ? (mon.freq / 1000).toFixed(1) + " GHz" : ""; c: mon.cpu > 90 ? Ui.red : Ui.green; d: mon.hc }
        Tile { t: "GPU"; v: r.hasg ? Math.round(mon.gpu[1]) + "%" : "n/a"; u: r.hasg ? Math.round(mon.gpu[2]) + "°C" : ""; c: r.hasg && mon.gpu[2] >= 85 ? Ui.red : "#bf5af2"; d: mon.hg }
        Tile { t: "RAM"; v: Math.round(mon.ram) + "%"; u: mon.ramu.toFixed(1) + " GB"; c: Ui.blue; d: mon.hr }
        Tile { t: "VRAM"; v: r.hasg ? mon.gpu[3].toFixed(1) + " GB" : "n/a"; u: r.hasg ? "of " + mon.gpu[4].toFixed(0) : ""; c: Ui.orange
            Bar { x: 12; y: 58; width: parent.width - 24; live: false; visible: r.hasg; v: r.hasg ? mon.gpu[3] / Math.max(.1, mon.gpu[4]) : 0; c: Ui.orange; glide: 400 }
        }
    }
    Row {
        y: 92
        spacing: 8
        Tile { t: "PING"; v: mon.online && mon.ping >= 0 ? mon.ping + " ms" : "offline"; u: mon.loss + "% loss"; c: !mon.online ? Ui.red : mon.ping > 120 || mon.loss > 5 ? Ui.orange : Ui.green
            T { x: 12; y: 54; width: parent.width - 24; text: mon.ssid; color: Ui.dim; font.pixelSize: 11 }
        }
        Tile { t: "NETWORK"; v: Ui.rate(mon.down); u: "down"; c: Ui.fg
            T { x: 12; y: 54; width: parent.width - 24; text: "↑ " + Ui.rate(mon.up); color: Ui.dim; font.pixelSize: 11 }
        }
        Tile { t: "BATTERY"; v: mon.bat < 0 ? "AC" : mon.bat + "%"; u: mon.plug ? "charging" : ""; c: mon.bat >= 0 && mon.bat <= 20 && !mon.plug ? Ui.red : Ui.green
            T { x: 12; y: 54; width: parent.width - 24; text: mon.left; color: Ui.dim; font.pixelSize: 11 }
        }
        Tile { t: "OUTPUT"; v: Math.round((vol.mute ? 0 : vol.v) * 100) + "%"; c: vol.mute ? Ui.red : Ui.fg
            T { x: 12; y: 54; width: parent.width - 24; text: vol.name || Ui.tr("Default device"); color: Ui.dim; font.pixelSize: 11 }
        }
    }
    readonly property var sn: mon.sens || ({})
    Row {
        y: 184
        spacing: 8
        Tile { t: "FPS"; v: mon.fps > 0 ? mon.fps : "--"; u: mon.ft > 0 ? mon.ft.toFixed(1) + " ms" : ""; c: mon.fps >= 60 ? Ui.green : mon.fps >= 30 ? Ui.orange : mon.fps > 0 ? Ui.red : Ui.dim
            T { x: 12; y: 54; width: parent.width - 24; text: game.name || Ui.tr("No game running"); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideRight }
        }
        Tile { t: "CPU TEMP"; v: r.sn.cput > 0 ? Math.round(r.sn.cput) + "°C" : "--"; u: r.sn.cpuw > 0 ? r.sn.cpuw.toFixed(0) + " W" : ""; c: r.sn.cput >= 90 ? Ui.red : r.sn.cput >= 75 ? Ui.orange : Ui.green
            T { x: 12; y: 54; width: parent.width - 24; text: r.sn.cput > 0 ? Ui.tr("Thermal zone") : Ui.tr("Not exposed on this PC"); color: Ui.dim; font.pixelSize: 11 }
        }
        Tile { t: "GPU POWER"; v: r.hasg && mon.gpu[5] >= 0 ? Math.round(mon.gpu[5]) + " W" : "--"; u: r.hasg && mon.gpu[6] >= 0 ? "fan " + Math.round(mon.gpu[6]) + "%" : ""; c: "#bf5af2"
            T { x: 12; y: 54; width: parent.width - 24; text: r.hasg ? mon.gpu[0] : Ui.tr("NVIDIA only"); color: Ui.dim; font.pixelSize: 11; elide: Text.ElideRight }
        }
        Tile { t: "DISK"; v: Ui.rate(mon.rd); u: "read"; c: Ui.blue
            T { x: 12; y: 54; width: parent.width - 24; text: "write " + Ui.rate(mon.wr); color: Ui.dim; font.pixelSize: 11 }
        }
    }
    Rectangle {
        y: 278
        width: parent.width - 224
        height: 34
        radius: 17
        color: Ui.card
        Btn { n: vol.mute || vol.v <= 0 ? "mute" : "vol"; s: 34; c: vol.mute ? Ui.red : Ui.fg; onTap: vol.tog() }
        Bar { x: 38; width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter; v: vol.mute ? 0 : vol.v; onMoved: (v) => vol.set(v) }
    }
    Row {
        y: 280
        anchors.right: parent.right
        spacing: 6
        Chip { t: vol.mic ? Ui.tr("Mic muted") : Ui.tr("Mute mic"); c: vol.mic ? Ui.red : Ui.fg; bg: vol.mic ? "#3a1210" : Ui.card; onTap: vol.hush() }
        Chip { t: game.name ? Ui.tr("Exit mode") : Ui.tr("Game mode"); c: game.name ? Ui.orange : Ui.green; bg: Ui.card; visible: game.manual || !game.name; onTap: game.flip() }
    }
    T {
        y: 322
        width: parent.width
        text: game.name ? Ui.tr("Playing ") + game.name + (hub.feed.length ? "   ·   " + hub.feed[0].a + ": " + hub.feed[0].t : "") : Ui.tr("No game running. Detection is ") + (cfg.gauto ? "on" : "off") + "."
        color: Ui.dim
        font.pixelSize: 11
    }
}
