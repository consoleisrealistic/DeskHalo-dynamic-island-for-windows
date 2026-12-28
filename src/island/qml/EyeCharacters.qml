pragma Singleton
import QtQuick

QtObject {
    readonly property var choices: [
        { id: "classic", label: Ui.tr("Classic"), fill: "#ffffff", pupil: "#050508", accent: "#b8c3d7" },
        { id: "mochi", label: Ui.tr("Mochi"), fill: "#ffe2f0", pupil: "#63294a", accent: "#f88fbd" },
        { id: "cat", label: Ui.tr("Midnight Cat"), fill: "#ffdc88", pupil: "#2b182b", accent: "#c797f5" },
        { id: "bunny", label: Ui.tr("Cloud Bunny"), fill: "#e9faff", pupil: "#244463", accent: "#f9accd" },
        { id: "frog", label: Ui.tr("Pond Frog"), fill: "#e3fab9", pupil: "#1c4632", accent: "#8fda82" },
        { id: "sleepy", label: Ui.tr("Sleepy Moon"), fill: "#d9d8ff", pupil: "#41376c", accent: "#ffd785" },
        { id: "robot", label: Ui.tr("Pocket Bot"), fill: "#9befff", pupil: "#144660", accent: "#63d3f8" },
        { id: "star", label: Ui.tr("Stardust"), fill: "#fceca2", pupil: "#a66727", accent: "#8f8cf7" },
        { id: "fox", label: Ui.tr("Peach Fox"), fill: "#ffe6bc", pupil: "#662e32", accent: "#ff985b" },
        { id: "ghost", label: Ui.tr("Little Boo"), fill: "#e2f5ff", pupil: "#41567e", accent: "#a4c5ff" }
    ]
    function get(id) { return choices.find(character => character.id === id) || choices[0] }
}
