pragma Singleton
import QtQuick

QtObject {
    readonly property var defaults: ["media", "actions", "volume"]
    readonly property var widgets: [
        ["ask", "Ask AI"], ["agents", "AI Agents"], ["time", "Screen Time"], ["meet", "Meetings"],
        ["wx", "Weather"], ["ctl", "Controls"], ["apps", "Apps"],
        ["timer", "Timers"], ["conv", "Converter"], ["speed", "Speed Test"], ["shot", "Screenshots"],
        ["phone", "Phone"], ["clip", "Clipboard"], ["shelf", "Shelf"], ["notes", "Notes"], ["prompt", "Teleprompter"],
        ["stats", "System"], ["cal", "Calendar"], ["feed", "Notifications"], ["live", "Live"], ["github", "GitHub"], ["wins", "Windows"], ["codes", "Authenticator"], ["song", "Song finder"], ["pet", "Pet"], ["find", "Search"],
        ["todo", "Tasks"], ["rem", "Reminders"], ["water", "Water"]
    ]
    readonly property var cards: [["media", "Now playing"], ["actions", "Quick controls"], ["volume", "Volume"]].concat(widgets)
    function icon(key) {
        if (key === "media") return "play"
        if (key === "actions") return "ctl"
        if (key === "volume") return "vol"
        return key
    }
    function title(key) {
        var entry = cards.find(card => card[0] === key)
        return entry ? entry[1] : ""
    }
    function read(text, fallback) {
        try {
            var list = JSON.parse(text)
            return Array.isArray(list) ? list : fallback
        } catch (_) { return fallback }
    }
    function home(text) {
        return read(text, defaults).map(key => key === "game" ? "stats" : key).filter((key, index, list) =>
            typeof key === "string" && list.indexOf(key) === index &&
            (title(key) || /^app:.+\.(exe|lnk|appref-ms)$/i.test(key))).slice(0, 80)
    }
    function tabs(text) {
        var keys = widgets.slice(0, 26).map(widget => widget[0])
        var order = read(text, [])
        // Search always comes last, also in an order saved before.
        return order.filter((key, index) => key !== "find" && keys.includes(key) && order.indexOf(key) === index)
                    .concat(keys.filter(key => key !== "find" && !order.includes(key)), ["find"])
    }
    // With "All pages" on, each page can sit in the bar, in All pages, or in both.
    readonly property var daily: ["ask", "timer", "clip", "notes", "ctl", "feed", "stats"]
    function spots(text) {
        try {
            const m = JSON.parse(text)
            return m && typeof m === "object" && !Array.isArray(m) ? m : ({})
        } catch (_) { return ({}) }
    }
    function spot(text, key) {
        const v = spots(text)[key]
        return ["bar", "grid", "both"].includes(v) ? v : daily.includes(key) ? "both" : "grid"
    }
    function place(text, key, where) {
        const m = Object.assign({}, spots(text))
        m[key] = where
        return JSON.stringify(m)
    }
    function barTabs(config, meetingsLinked) {
        const all = visibleTabs(config, meetingsLinked)
        return config.tabgrid ? all.filter(key => spot(config.tabspots, key) !== "grid") : all
    }
    function gridTabs(config, meetingsLinked) {
        return visibleTabs(config, meetingsLinked).filter(key => spot(config.tabspots, key) !== "bar")
    }
    function visibleTabs(config, meetingsLinked) {
        return tabs(config.widgetorder).filter(key => config["w" + key] && (key !== "meet" || meetingsLinked))
    }
    function reorderVisibleTabs(text, visibleTabs, index, step) {
        const reordered = move(visibleTabs, index, step)
        let next = 0
        return tabs(text).map(key => visibleTabs.includes(key) ? reordered[next++] : key)
    }
    function move(list, index, step) {
        var result = list.slice()
        var to = index + step
        if (index < 0 || to < 0 || to >= list.length) return result
        result.splice(to, 0, result.splice(index, 1)[0])
        return result
    }
}
