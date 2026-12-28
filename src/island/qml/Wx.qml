import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: r
    anchors.fill: parent
    readonly property bool f: cfg.wxf
    readonly property var hrs: wx.hours.slice(0, 6)
    readonly property var dys: wx.days.slice(0, 5)
    readonly property real hmin: Math.min.apply(null, hrs.map(x => x.t).concat([99]))
    readonly property real hmax: Math.max.apply(null, hrs.map(x => x.t).concat([-99]))
    readonly property real dmin: Math.min.apply(null, dys.map(x => x.lo).concat([99]))
    readonly property real dmax: Math.max.apply(null, dys.map(x => x.hi).concat([-99]))
    readonly property color line: "#1e1e21"
    readonly property color surf: "#0d0d0f"
    readonly property color tint: wx.code >= 51 ? "#64d2ff" : wx.code < 3 && wx.day ? "#ffd60a" : "#c7c7cc"
    property bool seek: false

    function tc(t) { return t >= 32 ? "#ff6b4a" : t >= 26 ? "#ffb340" : t >= 18 ? "#ffd60a" : t >= 10 ? "#64d2ff" : "#5e9bff" }

    component Card: Rectangle {
        radius: 16
        color: r.surf
        border.width: 1
        border.color: r.line
    }
    component Lbl: T { font.pixelSize: 11; font.weight: Font.Bold; color: Ui.faint;  }

    property string how: ""
    Column {
        anchors.centerIn: parent
        visible: !wx.ok
        spacing: 10
        Ico { anchors.horizontalCenter: parent.horizontalCenter; n: "wcloud"; s: 30; c: Ui.faint }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: wx.busy ? Ui.tr("Loading weather…") : wx.msg === "No city set" || !wx.msg ? Ui.tr("Where are you?") : wx.msg; color: Ui.dim; font.pixelSize: 13; font.weight: Font.DemiBold }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            visible: !wx.busy
            Chip { t: "Use my location"; sel: true; onTap: { r.how = "loc"; wx.auto() } }
            Chip { t: "Type a city"; onTap: { r.seek = true; root.kb = true; ci.forceActiveFocus() } }
        }
    }

    Item {
        id: head
        width: parent.width
        height: 30
        visible: wx.ok || r.seek
        Row {
            visible: !r.seek
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            T { text: wx.busy && r.how === "loc" ? Ui.tr("Finding where you are…") : wx.city.split(",")[0]; font.pixelSize: 15; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            T { text: wx.city.split(",").slice(1).join(",").trim(); font.pixelSize: 11; color: Ui.faint; anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle {
            visible: r.seek
            width: 260
            height: 30
            radius: 10
            color: r.surf
            border.width: 1
            border.color: "#3a3a40"
            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; n: "search"; s: 12; w: 2; c: Ui.dim }
            TextInput {
                id: ci
                x: 28
                width: parent.width - 36 - 62
                anchors.verticalCenter: parent.verticalCenter
                color: Ui.fg
                font.pixelSize: 12
                clip: true
                function look() { if (!text.trim()) return; wx.find(text); text = ""; r.seek = false }
                onActiveFocusChanged: if (activeFocus) root.kb = true
                onAccepted: look()
                Keys.onEscapePressed: { text = ""; r.seek = false }
                T { visible: !ci.text; text: Ui.tr("City name"); color: Ui.faint; font.pixelSize: 12 }
            }
            Chip { objectName: "wxFind"; anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; height: 24; pad: 20; fs: 11; t: "Find"; sel: ci.text.trim() !== ""; c: sel ? "#f2f2f4" : Ui.dim; bg: "#26262a"; onTap: ci.look() }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Rectangle {
                width: 74
                height: 28
                radius: 8
                color: r.surf
                border.width: 1
                border.color: r.line
                Row {
                    anchors.centerIn: parent
                    spacing: 2
                    Repeater {
                        model: [[false, "°C"], [true, "°F"]]
                        Rectangle {
                            required property var modelData
                            width: 34
                            height: 22
                            radius: 6
                            color: r.f === modelData[0] ? "#f2f2f4" : "transparent"
                            T { anchors.centerIn: parent; text: Ui.tr(modelData[1]); font.pixelSize: 11; font.weight: Font.Bold; color: r.f === parent.modelData[0] ? "#0d0d0f" : Ui.dim }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.wxf = parent.modelData[0] }
                        }
                    }
                }
            }
            Chip { t: r.seek ? Ui.tr("Cancel") : Ui.tr("Change city"); height: 28; onTap: { r.seek = !r.seek; if (r.seek) { root.kb = true; ci.forceActiveFocus() } } }
            Btn { n: "pin"; s: 28; i: 13; c: wx.busy && r.how === "loc" ? Ui.blue : Ui.dim; sel: wx.busy && r.how === "loc"; hi: "#0a84ff"; onTap: { r.how = "loc"; wx.auto() } }
            Btn { n: "redo"; s: 28; i: 13; c: wx.busy && r.how !== "loc" ? Ui.blue : Ui.dim; onTap: { r.how = "ref"; wx.refresh() } }
        }
    }

    Row {
        y: 40
        width: parent.width
        height: parent.height - y
        spacing: 10
        visible: wx.ok

        Card {
            id: now
            width: 186
            height: parent.height
            Rectangle { anchors.fill: parent; radius: 16; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(r.tint.r, r.tint.g, r.tint.b, .10) } GradientStop { position: .6; color: "transparent" } } }
            Ico { x: 16; y: 14; n: Ui.wxi(wx.code, wx.day); s: 34; w: 1.4; c: r.tint }
            T { x: 14; y: 54; text: Ui.deg(wx.temp, r.f); font.pixelSize: 44; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            T { x: 16; y: 108; text: Ui.wxt(wx.code); font.pixelSize: 13; font.weight: Font.DemiBold }
            T {
                x: 16
                y: 128
                width: parent.width - 28
                text: (r.dys.length ? "H " + Ui.deg(r.dys[0].hi, r.f) + "  L " + Ui.deg(r.dys[0].lo, r.f) + "  ·  " : "") + Ui.tr("Feels ") + Ui.deg(wx.feel, r.f)
                font.pixelSize: 11
                color: Ui.dim
                elide: Text.ElideRight
            }
            Rectangle { x: 16; y: parent.height - 52; width: parent.width - 32; height: 1; color: r.line }
            Column {
                x: 16
                y: parent.height - 42
                spacing: 3
                T { width: Math.min(implicitWidth, parent.parent.width - 32); text: Ui.local || !cfg.h24 ? "↑ " + wx.rise + "   ↓ " + wx.dusk : Ui.tr("Sunrise ") + wx.rise + Ui.tr("  ·  Sunset ") + wx.dusk; font.pixelSize: 11; color: Ui.faint }
                T { text: wx.busy ? Ui.tr("Updating…") : Ui.tr("Updated just now"); font.pixelSize: 11; color: Ui.faint }
            }
        }

        Card {
            id: hc
            width: parent.width - now.width - days.width - 20
            height: parent.height
            Lbl { x: 14; y: 12; text: Ui.cap(Ui.tr("HOURLY")) }
            Row {
                id: hr
                x: 10
                y: 30
                width: parent.width - 20
                Repeater {
                    model: r.hrs
                    Item {
                        required property var modelData
                        required property int index
                        width: hr.width / Math.max(1, r.hrs.length)
                        height: 52
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: index === 0 ? Ui.tr("Now") : modelData.h; font.pixelSize: 11; font.weight: index === 0 ? Font.Bold : Font.Normal; color: index === 0 ? Ui.fg : Ui.dim }
                        Ico { anchors.horizontalCenter: parent.horizontalCenter; y: 16; n: Ui.wxi(modelData.c, true); s: 15; w: 1.6; c: modelData.c >= 51 ? "#64d2ff" : Ui.fg }
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 36; text: Ui.deg(modelData.t, r.f); font.pixelSize: 11; font.weight: Font.DemiBold }
                    }
                }
            }
            Item {
                id: ch
                x: 10
                y: 88
                width: parent.width - 20
                height: parent.height - y - 58
                readonly property real step: width / Math.max(1, r.hrs.length)
                function py(t) { return r.hmax === r.hmin ? height / 2 : 6 + (height - 12) * (1 - (t - r.hmin) / (r.hmax - r.hmin)) }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillGradient: LinearGradient { y1: 0; y2: ch.height; GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .14) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
                        startX: ch.step / 2
                        startY: ch.height
                        PathPolyline { path: [Qt.point(ch.step / 2, ch.height)].concat(r.hrs.map((x, i) => Qt.point(ch.step * (i + .5), ch.py(x.t)))).concat([Qt.point(ch.step * (r.hrs.length - .5), ch.height)]) }
                    }
                    ShapePath {
                        strokeWidth: 2
                        strokeColor: "#e5e5ea"
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        startX: ch.step / 2
                        startY: r.hrs.length ? ch.py(r.hrs[0].t) : 0
                        PathPolyline { path: r.hrs.map((x, i) => Qt.point(ch.step * (i + .5), ch.py(x.t))) }
                    }
                }
                Repeater {
                    model: r.hrs
                    Rectangle {
                        required property var modelData
                        required property int index
                        x: ch.step * (index + .5) - 3.5
                        y: ch.py(modelData.t) - 3.5
                        width: 7
                        height: 7
                        radius: 3.5
                        color: index === 0 ? "#ffffff" : "#0d0d0f"
                        border.width: 1.6
                        border.color: "#e5e5ea"
                    }
                }
            }
            Rectangle { x: 14; y: parent.height - 50; width: parent.width - 28; height: 1; color: r.line }
            Row {
                x: 14
                y: parent.height - 40
                width: parent.width - 28
                Repeater {
                    model: [["drop", "Humidity", wx.hum + "%"], ["wfog", "Wind", Math.round(r.f ? wx.wind * .621 : wx.wind) + (r.f ? " mph" : " km/h")], ["wrain", "Rain", wx.pop + "%"]]
                    Row {
                        required property var modelData
                        width: parent.width / 3
                        spacing: 7
                        Ico { n: modelData[0]; s: 15; w: 1.8; c: Ui.dim; anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            T { text: Ui.tr(modelData[1]); font.pixelSize: 11; color: Ui.faint }
                            T { text: modelData[2]; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                    }
                }
            }
        }

        Card {
            id: days
            width: 200
            height: parent.height
            Lbl { x: 14; y: 12; text: "5-DAY" }
            Column {
                x: 12
                y: 32
                width: parent.width - 24
                spacing: 0
                Repeater {
                    model: r.dys
                    Item {
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: (days.height - 40) / Math.max(5, r.dys.length)
                        T { width: 40; anchors.verticalCenter: parent.verticalCenter; text: index === 0 ? Ui.tr("Today") : modelData.d; font.pixelSize: 11; font.weight: index === 0 ? Font.Bold : Font.DemiBold }
                        Ico { x: 42; anchors.verticalCenter: parent.verticalCenter; n: Ui.wxi(modelData.c, true); s: 14; w: 1.6; c: modelData.c >= 51 ? "#64d2ff" : Ui.fg }
                        T { x: 62; width: 26; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: Ui.deg(modelData.lo, r.f); font.pixelSize: 11; color: Ui.dim; font.features: { "tnum": 1 } }
                        Rectangle {
                            id: tr
                            x: 94
                            width: parent.width - 94 - 32
                            height: 4
                            radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#1e1e21"
                            readonly property real span: Math.max(1, r.dmax - r.dmin)
                            Rectangle {
                                x: tr.width * (modelData.lo - r.dmin) / tr.span
                                width: Math.max(6, tr.width * (modelData.hi - modelData.lo) / tr.span)
                                height: parent.height
                                radius: 2
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: r.tc(modelData.lo) } GradientStop { position: 1; color: r.tc(modelData.hi) } }
                            }
                            Rectangle {
                                visible: index === 0
                                x: tr.width * (wx.temp - r.dmin) / tr.span - 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 6
                                radius: 3
                                color: "#ffffff"
                                border.width: 1.5
                                border.color: "#0d0d0f"
                            }
                        }
                        T { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: Ui.deg(modelData.hi, r.f); font.pixelSize: 11; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    }
                }
            }
        }
    }
}
