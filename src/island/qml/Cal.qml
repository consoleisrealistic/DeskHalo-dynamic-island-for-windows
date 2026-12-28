import QtQuick
import "."

Item {
    id: r
    anchors.fill: parent
    property int off: 0
    readonly property date t: root.now
    readonly property date first: new Date(t.getFullYear(), t.getMonth() + off, 1)
    readonly property int lead: first.getDay()
    readonly property int span: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
    property int hv: 0
    Connections { target: hub; function onHolrev() { r.hv++ } }
    readonly property string hk: r.hv + "|" + cfg.hol + "|" + cfg.holcc + "|" + t.getDate()
    function dayof(d) { return Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(d.getFullYear(), 0, 1)) / 864e5) + 1 }
    // The ISO week, as in Windows: the week of the year's first Thursday is week 1.
    function weekof(d) { const th = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 3 - (d.getDay() + 6) % 7); return Math.ceil(dayof(th) / 7) }
    readonly property var hols: { r.hk; return hub.holmonth(first.getFullYear(), first.getMonth() + 1) }
    readonly property var next: { r.hk; return hub.holnext() }
    property string tip: ""
    // Month, the events of a day, or prayer times. The last two show up once they are in use.
    readonly property bool plans: cfg.wmeet && meet.linked
    readonly property var views: [["month", "Month"]].concat(plans ? [["day", "Agenda"]] : []).concat(cfg.wbday ? [["bday", "Birthdays"]] : []).concat(cfg.wpray ? [["pray", "Prayer"]] : [])
    property string view: "month"
    onViewsChanged: if (!views.some(v => v[0] === view)) view = "month"
    property date sel: new Date()
    readonly property var cakes: { bday.rows; return cfg.wbday ? bday.month(first.getFullYear(), first.getMonth() + 1) : ({}) }
    function wished() { if (bday.pick && cfg.wbday) view = "bday" }
    Component.onCompleted: wished()
    Connections { target: bday; function onChg() { r.wished() } }
    readonly property var busy: { meet.items; return plans && visible ? meet.month(first.getFullYear(), first.getMonth() + 1) : ({}) }
    readonly property var evs: { meet.items; return plans && view === "day" ? meet.dayof(sel.getFullYear(), sel.getMonth() + 1, sel.getDate()) : [] }
    function walk(d) { const x = new Date(sel); x.setDate(x.getDate() + d); sel = x }
    function clock(s) { return root.time(new Date(s * 1000)).replace(/^0/, "") }
    function hol(d) { for (let i = 0; i < hols.length; i++) if (hols[i].d === d) return hols[i].n; return "" }

    Rectangle {
        id: lc
        width: 212
        height: parent.height
        radius: 16
        color: "#0d0d0f"
        border.width: 1
        border.color: "#1e1e21"
        Rectangle { anchors.fill: parent; radius: 16; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, .27, .23, .10) } GradientStop { position: .6; color: "transparent" } } }
        Column {
            x: 18
            y: 16
            width: parent.width - 36
            spacing: 0
            T { text: Ui.fd(r.t, "dddd"); color: Ui.red; font.pixelSize: 13; font.weight: Font.Bold }
            T { text: r.t.getDate(); font.pixelSize: 66; font.weight: Font.DemiBold; font.letterSpacing: -2; height: 76 }
            T { text: Ui.fd(r.t, "MMMM yyyy"); color: Ui.dim; font.pixelSize: 12 }
        }
        Column {
            x: 18
            y: parent.height - 64 - 36
            width: parent.width - 36
            visible: cfg.hol && !!r.next.n
            spacing: 2
            T { text: r.next.days === 0 ? Ui.cap(Ui.tr("HOLIDAY TODAY")) : r.next.days === 1 ? Ui.cap(Ui.tr("HOLIDAY TOMORROW")) : Ui.cap(Ui.tr("HOLIDAY IN ")) + r.next.days + Ui.tr(" days"); color: Ui.orange; font.pixelSize: 11; font.weight: Font.DemiBold;  }
            T { width: parent.width; text: (r.next.n || "") + "  ·  " + (r.next.when || ""); elide: Text.ElideRight; font.pixelSize: 11; font.weight: Font.DemiBold }
        }
        Rectangle { x: 18; y: parent.height - 64; width: parent.width - 36; height: 1; color: "#1e1e21" }
        Row {
            x: 18
            y: parent.height - 50
            width: parent.width - 36
            T { width: parent.width * .62; text: root.time(r.t); font.pixelSize: 19; font.weight: Font.Bold; font.features: { "tnum": 1 } }
            Column {
                width: parent.width * .38
                T { anchors.right: parent.right; text: Ui.tr("Week ") + r.weekof(r.t); font.pixelSize: 11; font.weight: Font.Bold; color: Ui.fg }
                T { anchors.right: parent.right; text: Ui.tr("Day ") + r.dayof(r.t); font.pixelSize: 11; color: Ui.faint }
            }
        }
    }

    Rectangle {
        x: lc.width + 10
        width: parent.width - x
        height: parent.height
        radius: 16
        color: "#0d0d0f"
        border.width: 1
        border.color: "#1e1e21"
        readonly property real cw: (width - 24) / 7
        readonly property real chh: (height - 40 - 22) / 6
        T { x: 16; y: 12; width: parent.width - 120 - (tabs.visible ? tabs.width : 0); elide: Text.ElideRight; text: r.view === "bday" ? Ui.tr("Birthdays") : r.view === "pray" ? (pray.city || Ui.tr("Prayer times")) : r.view === "day" ? (r.sel.toDateString() === r.t.toDateString() ? Ui.tr("Today") : Ui.fd(r.sel, "ddd, d MMM")) : r.tip || Ui.fd(r.first, "MMMM yyyy"); color: r.tip && r.view === "month" ? Ui.orange : Ui.fg; font.pixelSize: 13; font.weight: Font.Bold }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 6
            y: 5
            visible: r.view === "month" || r.view === "day"
            Btn { n: "left"; s: 28; i: 12; c: Ui.dim; onTap: r.view === "day" ? r.walk(-1) : r.off-- }
            Btn { n: "reset"; s: 28; i: 12; c: Ui.dim; dis: r.view === "day" ? r.sel.toDateString() === r.t.toDateString() : r.off === 0; onTap: { if (r.view === "day") r.sel = new Date(); else r.off = 0 } }
            Btn { n: "right"; s: 28; i: 12; c: Ui.dim; onTap: r.view === "day" ? r.walk(1) : r.off++ }
        }
        Row {
            id: tabs
            visible: r.views.length > 1
            anchors.right: parent.right
            anchors.rightMargin: r.view === "pray" ? 10 : r.view === "bday" ? 46 : 96
            y: 7
            spacing: 2
            Repeater {
                model: r.views
                Rectangle {
                    id: vt
                    required property var modelData
                    readonly property bool on: r.view === modelData[0]
                    objectName: "cal_" + modelData[0]
                    width: vl.implicitWidth + 18; height: 24; radius: 12
                    color: on ? "#2a2a2e" : vm.containsMouse ? "#1e1e21" : "transparent"
                    Behavior on color { enabled: cfg.anim; ColorAnimation { duration: 140 } }
                    T { id: vl; anchors.centerIn: parent; text: Ui.tr(vt.modelData[1]); font.pixelSize: 11; font.weight: Font.DemiBold; color: vt.on ? Ui.fg : Ui.dim; elide: Text.ElideNone }
                    MouseArea { id: vm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.view = vt.modelData[0] }
                }
            }
        }
        Btn { visible: r.view === "bday"; objectName: "bdayAdd"; anchors.right: parent.right; anchors.rightMargin: 8; y: 4; s: 30; i: 14; n: "plus"; onTap: bd.item.add() }
        Loader { id: bd; x: 10; y: 42; width: parent.width - 20; height: parent.height - y - 10; active: r.view === "bday"; sourceComponent: Bdays {} }
        // One day
        ListView {
            id: dl
            visible: r.view === "day" && count > 0
            x: 10; y: 42
            width: parent.width - 20
            height: parent.height - y - 8
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: r.view === "day" ? r.evs : []
            delegate: Rectangle {
                id: ev
                required property var modelData
                readonly property bool now: !modelData.ad && modelData.s * 1000 <= r.t.getTime() && modelData.e * 1000 > r.t.getTime()
                readonly property bool past: modelData.e * 1000 <= r.t.getTime()
                width: dl.width
                height: 46
                radius: 12
                color: now ? Qt.alpha(Ui.blue, .16) : eh.hovered ? "#161618" : "transparent"
                opacity: past ? .5 : 1
                HoverHandler { id: eh }
                Rectangle { x: 8; y: 9; width: 3; height: 28; radius: 2; color: ev.now ? Ui.blue : ev.modelData.ad ? Ui.orange : "#5e7bff" }
                T { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 74; text: ev.modelData.ad ? Ui.tr("All day") : r.clock(ev.modelData.s); font.pixelSize: 12; color: Ui.dim; font.features: { "tnum": 1 } }
                T { x: 98; y: ev.modelData.who ? 6 : 15; width: parent.width - 98 - (jb.visible ? 74 : 12); text: ev.modelData.t; font.pixelSize: 13; font.weight: Font.DemiBold; textFormat: Text.PlainText }
                T { visible: !!ev.modelData.who; x: 98; y: 25; width: parent.width - 98 - (jb.visible ? 74 : 12); text: ev.modelData.who; font.pixelSize: 11; color: Ui.dim; textFormat: Text.PlainText }
                Chip { id: jb; visible: !!ev.modelData.url && !ev.past; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; height: 28; pad: 24; t: "Join"; sel: true; c: Ui.green; onTap: Qt.openUrlExternally(ev.modelData.url) }
            }
        }
        Column {
            visible: r.view === "day" && !r.evs.length
            anchors.centerIn: parent
            spacing: 4
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Nothing planned"); font.pixelSize: 14; font.weight: Font.DemiBold }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("A free day"); font.pixelSize: 12; color: Ui.dim }
        }
        // Prayer times
        Column {
            id: pc
            visible: r.view === "pray" && pray.rows.length > 0
            x: 10; y: 42
            width: parent.width - 20
            readonly property real rh: (parent.height - 50) / 6
            Repeater {
                model: pray.rows
                Rectangle {
                    id: pw
                    required property var modelData
                    // After Isha the next one is tomorrow's Fajr.
                    readonly property bool next: pray.next.tomorrow ? modelData.n === "Fajr" : modelData.at === pray.next.at
                    readonly property real at: next ? pray.next.at : modelData.at
                    width: pc.width
                    height: pc.rh
                    radius: 11
                    color: next ? Qt.alpha("#6fd6a8", .15) : "transparent"
                    opacity: next ? 1 : modelData.past || modelData.sun ? .5 : 1
                    Ico { x: 12; anchors.verticalCenter: parent.verticalCenter; n: pw.modelData.sun ? "sun" : ["Fajr", "Isha", "Maghrib"].includes(pw.modelData.n) ? "moon" : "pray"; s: 14; w: 1.9; c: pw.next ? "#6fd6a8" : Ui.dim }
                    T { x: 38; anchors.verticalCenter: parent.verticalCenter; text: Ui.tr(pw.modelData.n); font.pixelSize: 13; font.weight: pw.next ? Font.Bold : Font.DemiBold; elide: Text.ElideNone }
                    T { visible: pw.next; anchors.right: pt.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: { const m = Math.max(0, Math.ceil((pw.at - r.t.getTime() / 1000) / 60)); return Ui.tr("in ") + (m >= 60 ? Math.floor(m / 60) + Ui.tr(" h ") + m % 60 + Ui.tr(" min") : m + Ui.tr(" min")) } font.pixelSize: 11; color: "#6fd6a8"; elide: Text.ElideNone }
                    T { id: pt; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: r.clock(pw.at); font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideNone; font.features: { "tnum": 1 } }
                }
            }
        }
        Column {
            visible: r.view === "pray" && !pray.rows.length
            anchors.centerIn: parent
            spacing: 8
            T { anchors.horizontalCenter: parent.horizontalCenter; text: pray.city ? Ui.tr("The sun does not rise or set here today") : Ui.tr("Where are you?"); font.pixelSize: 14; font.weight: Font.DemiBold }
            T { visible: !pray.city; anchors.horizontalCenter: parent.horizontalCenter; text: Ui.tr("Prayer times depend on your city"); font.pixelSize: 12; color: Ui.dim }
            Chip { visible: !pray.city; anchors.horizontalCenter: parent.horizontalCenter; height: 32; t: wx.busy ? Ui.tr("Looking…") : Ui.tr("Find my city"); sel: true; c: "#f2f2f4"; onTap: pray.locate() }
        }
        Grid {
            id: g
            visible: r.view === "month"
            x: 12
            y: 38
            columns: 7
            property int last: 0
            Connections { target: r; function onOffChanged() { gx.from = (r.off > g.last ? 1 : -1) * 22; g.last = r.off; ga.restart() } }
            ParallelAnimation {
                id: ga
                NumberAnimation { id: gx; target: g; property: "x"; to: 12; duration: 380; easing.type: Easing.OutQuint }
                NumberAnimation { target: g; property: "opacity"; from: 0; to: 1; duration: 260 }
            }
            Repeater {
                model: 7
                T { width: g.parent.cw; height: 22; text: Ui.wd(index, false); color: Ui.faint; font.pixelSize: 11; font.weight: Font.DemiBold;  horizontalAlignment: Text.AlignHCenter }
            }
            Repeater {
                model: 42
                Item {
                    readonly property int d: index - r.lead + 1
                    readonly property bool ok: d >= 1 && d <= r.span
                    readonly property bool now: ok && r.off === 0 && d === r.t.getDate()
                    readonly property string hn: ok ? r.hol(d) : ""
                    width: g.parent.cw
                    height: g.parent.chh
                    Rectangle { anchors.centerIn: parent; width: Math.min(parent.width - 6, 40); height: parent.height - 4; radius: 8; color: Ui.red; visible: parent.now }
                    Rectangle { anchors.centerIn: parent; width: Math.min(parent.width - 6, 40); height: parent.height - 4; radius: 8; color: "#161618"; visible: parent.ok && !parent.now; opacity: cm.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                    T { anchors.centerIn: parent; visible: parent.ok; text: parent.d; font.pixelSize: 12; color: parent.now ? "#ffffff" : parent.hn ? Ui.orange : index % 7 === 0 || index % 7 === 6 ? Ui.dim : Ui.fg; font.weight: parent.now ? Font.Black : Font.DemiBold; font.features: { "tnum": 1 } }
                    Rectangle { visible: parent.ok && (r.busy[parent.d] || 0) > 0; x: parent.width / 2 + (parent.hn ? 3 : -2); y: parent.height / 2 + 9; width: 4; height: 4; radius: 2; color: parent.now ? "#ffffff" : "#7d95ff" }
                    Rectangle { visible: !!parent.hn; x: parent.width / 2 - ((r.busy[parent.d] || 0) > 0 ? 5 : 2); y: parent.height / 2 + 9; width: 4; height: 4; radius: 2; color: parent.now ? "#ffffff" : Ui.orange }
                    Ico { visible: parent.ok && !!r.cakes[parent.d]; x: parent.width / 2 + 9; y: 2; n: "cake"; s: 10; w: 2.2; c: parent.now ? "#ffffff" : "#ff9d7a" }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: (r.plans || !!r.cakes[parent.d]) && parent.ok ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (r.plans && parent.ok) { r.sel = new Date(r.first.getFullYear(), r.first.getMonth(), parent.d); r.view = "day" } else if (r.cakes[parent.d]) r.view = "bday"; readonly property string say: parent.ok ? [parent.hn, (r.cakes[parent.d] || []).join(", ")].filter(x => x).join(" · ") : ""; onContainsMouseChanged: if (containsMouse) r.tip = say ? say + " · " + parent.d + " " + Ui.fd(r.first, "MMM") : ""; else if (r.tip && say && r.tip.indexOf(say) === 0) r.tip = "" }
                }
            }
        }
    }
}
