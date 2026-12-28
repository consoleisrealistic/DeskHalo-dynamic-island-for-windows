pragma Singleton
import QtQuick

QtObject {
    readonly property var widgets: [
        ["clock", "Clock", "time", "#9bbcff"], ["seconds", "Clock + seconds", "time", "#9bbcff"],
        ["date", "Date", "cal", "#adb5fa"], ["eyes", "Idle eyes", "spark", "#f1a7c7"],
        ["weather", "Weather", "wx", "#ffd18a"], ["battery", "Battery", "bat", "#91e2ad"],
        ["cpu", "CPU", "stats", "#91e2ad"], ["ram", "Memory", "stats", "#bdb3fa"],
        ["network", "Network speed", "wifi", "#8edce4"], ["ping", "Ping", "stats", "#91e2ad"],
        ["fps", "FPS", "game", "#bdb3fa"], ["tasks", "Tasks", "todo", "#ffc897"],
        ["music", "Now playing", "play", "#eca5cf"], ["timer", "Timer", "timer", "#ffc275"],
        ["github", "GitHub streak", "github", "#69db91"], ["limits", "AI limits", "bot", "#e8a48a"], ["roll", "Rotate info", "sync", "#9abff1"],
        ["empty", "Empty", "minus", Ui.dim]
    ]
    readonly property var slots: [["idleleft", "Left"], ["idlecenter", "Center"], ["idleright", "Right"]]
    readonly property var visibility: [["Always", "always"], ["On hover", "hover"], ["Off hover", "away"]]
    readonly property var breaks: [
        ["voice", "Voice recording"], ["call", "Calls"], ["agent", "Agent activity"], ["media", "Now playing"],
        ["focus", "Focus session"], ["dl", "Downloads"], ["timer", "Timers"],
        ["flight", "Flights"], ["obs", "OBS recording"], ["score", "Live scores"], ["hud", "Gaming stats"]
    ]
    readonly property var defaults: ["eyes", "clock", "roll"]

    function info(key) { return widgets.find(w => w[0] === key) || widgets[widgets.length - 1] }
    function shown(when, hover) { return when === "hover" ? hover : when === "away" ? !hover : true }
    function list(raw) {
        try { const data = JSON.parse(raw); return Array.isArray(data) ? data : [] }
        catch (_) { return [] }
    }
    function activityOrder(raw) {
        const ids = breaks.map(row => row[0])
        const saved = list(raw).filter((key, index, all) => ids.includes(key) && all.indexOf(key) === index)
        return saved.concat(ids.filter(key => !saved.includes(key)))
    }
    function enabled(config, key) {
        return !config.idlecustom || !list(config.idleblocked).includes(key)
    }
    function activities(config, available) {
        return activityOrder(config.idlecustom ? config.idlepriority : "")
            .filter(key => available[key] && enabled(config, key))
    }
    function widthFor(value) { return Math.max(240, Math.min(450, value)) }
}
