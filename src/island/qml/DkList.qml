pragma Singleton
import QtQuick

// Every desktop widget: id, name, icon, and the names of its looks in the order Desk.qml draws them.
QtObject {
    readonly property var kinds: [
        ["clock", "Clock", "timer", ["Spaced", "Big", "Card", "Two lines", "Analog", "Rings", "Side by side", "Flip", "Dots", "Stacked", "Words", "Orbit", "Neon", "Day ring", "Tape", "Terminal"]],
        ["world", "World clocks", "nearby", ["Faces", "List"]],
        ["wx", "Weather", "wx", ["Plain", "Card", "One line", "Tall", "Sky", "Dots", "Next hours", "Headline"]],
        ["media", "Now playing", "disc", ["Card", "Tall card", "Record", "Text", "Poster", "Cassette", "Lyrics", "Bars", "Polaroid"]],
        ["vis", "Visualizer", "ctl", ["Bars", "Circle", "Dots"]],
        ["photo", "Photo", "image", ["Card", "Circle", "Polaroid"]],
        ["sys", "System", "stats", ["Rings", "Bars", "Graphs", "Text", "Dots", "Lights", "Dials", "Big number"]],
        ["cal", "Calendar", "cal", ["Month", "This week", "Page", "Year in dots", "Big date", "Days"]],
        ["next", "Coming up", "bell", ["List", "Next one"]],
        ["todo", "Tasks", "todo", ["Card", "Text", "Next task"]],
        ["focus", "Focus timer", "hourglass", ["Ring", "Big"]],
        ["cd", "Countdown", "flag", ["Clock", "Ring", "Dots", "Big number"]],
        ["prog", "Time goes by", "stopwatch", ["Bars", "Rings", "Year", "Day bar"]],
        ["score", "Live score", "ball", ["Card", "Text"]],
        ["tick", "Markets", "up", ["List", "One at a time", "Text"]],
        ["git", "GitHub", "github", ["Grid", "Streak"]],
        ["dock", "Quick launch", "apps", ["Dock", "Grid"]],
        ["water", "Water", "drop", ["Bottle", "Glasses"]],
        ["stime", "Screen time", "time", ["Today", "This week", "Rings", "Big"]],
        ["bat", "Battery", "bat", ["Ring", "Battery", "Dots", "Water", "Bar"]],
        ["net", "Network", "wifi", ["Card", "Big", "Two-way"]],
        ["disk", "Drives", "folder", ["List", "Rings", "Text"]],
        ["greet", "Greeting", "sun", ["Light", "Serif", "Pill"]],
        ["quote", "Daily line", "notes", ["Text", "Card"]],
        ["note", "Sticky note", "pen", ["Yellow", "Pink", "Blue", "Black", "Mint", "Lilac", "Orange", "White"]],
        ["moon", "Moon", "moon", ["Tonight", "This week"]]
    ]
    readonly property var tints: ["", "#ffffff", "#ff5a4f", "#ff9f0a", "#ffd60a", "#4cd964", "#40c8e0", "#4c9dff", "#a78bfa", "#ff6fae"]
    // These draw their own fixed colours, so a colour choice would do nothing.
    readonly property var plain: ["note", "photo", "water", "git"]
    function entry(k) { return kinds.find(x => x[0] === k) || null }
    function name(k) { const e = entry(k); return e ? e[1] : k }
    function looks(k) { const e = entry(k); return e ? e[3] : [""] }
}
