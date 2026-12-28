pragma Singleton
import QtQuick

QtObject {
    readonly property var palettes: [
        ["Black", "#000000", "#000000", "#9696a2"],
        ["Graphite", "#161618", "#161618", "#a8a8b3"],
        ["Midnight", "#0c1120", "#0c1120", "#8db5ff"],
        ["Plum", "#150d1c", "#150d1c", "#d498ec"],
        ["Glass", "#111114", "#111114", "#c5d4e9"],
        ["Liquid", "#131326", "#131326", "#b9a4ff"],
        ["Borealis", "#193a43", "#0b1724", "#6aefd3"],
        ["Lavender Haze", "#302248", "#16152b", "#c5a4ff"],
        ["Cinder", "#422720", "#1d1419", "#ffab86"],
        ["Glacier", "#223b55", "#0e182a", "#a5dfff"],
        ["Juniper", "#263b2b", "#101d19", "#a4daa2"],
        ["Rose Quartz", "#44273a", "#201522", "#ffb3d0"],
        ["Deep Sea", "#163d52", "#0d1c32", "#68d6f8"],
        ["Honeycomb", "#453721", "#201b15", "#f7d17d"],
        ["Indigo Ink", "#252956", "#15162e", "#b1b7ff"],
        ["Nocturne", "#311f43", "#16111f", "#e8a8fb"],
        ["Matcha", "#343e26", "#171f14", "#cbeb9d"],
        ["Copper", "#40302b", "#241819", "#efa882"],
        ["Slate Blue", "#303d4f", "#171e29", "#b9cde9"],
        ["Mulberry", "#42233c", "#22152a", "#f6a2df"],
        ["Saffron", "#483322", "#241918", "#ffc078"],
        ["Lagoon", "#1c4141", "#112322", "#80e4db"],
        ["Blue Hour", "#2a375c", "#181d38", "#a9bfff"],
        ["Silver Smoke", "#3a3c43", "#1a1b23", "#e0e5ef"],
        ["Orchid", "#3a2b50", "#1e1930", "#e5beff"],
        ["Emberberry", "#472c3b", "#241924", "#ff9f9d"],
        ["Carbon Mint", "#223631", "#121c1d", "#9ef1c7"],
        ["Marine Glass", "#24404f", "#14232e", "#9bd9f6"],
        ["Album art", "#33333c", "#17171b", "#c9c9d4"]
    ]
    readonly property int albumIndex: 28
    // The colours of the song's cover, brought down to where white text reads well. Without a song it is a plain grey.
    readonly property var album: {
        const plain = palettes[albumIndex]
        if (typeof media === "undefined" || !media || !media.has || !media.art) return plain
        const p = media.pal, a = Qt.color(p.length ? p[0] : media.accent), b = Qt.color(p.length > 1 ? p[1] : media.accent), c = media.accent
        const calm = (x, l) => x.hsvSaturation < .1 ? Qt.hsla(0, 0, l, 1) : Qt.hsla(x.hslHue, Math.min(.46, Math.max(.2, x.hslSaturation)), l, 1)
        return [plain[0], calm(a, .2), calm(b, .095), c.hsvSaturation < .1 ? "#dcdce4" : Qt.hsla(c.hslHue, Math.min(.9, Math.max(.5, c.hslSaturation)), .78, 1)]
    }
    function get(index) { return index === albumIndex ? album : palettes[index] || palettes[0] }
}
