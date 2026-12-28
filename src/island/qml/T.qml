import QtQuick
import "."

Text {
    color: Ui.fg
    font.pixelSize: 13
    font.features: { "tnum": 1 }
    elide: Text.ElideRight
    textFormat: Text.PlainText
    horizontalAlignment: Text.AlignLeft
}
