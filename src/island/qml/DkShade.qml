import QtQuick
import QtQuick.Effects

// Keeps text without a card readable on any wallpaper.
MultiEffect {
    shadowEnabled: true
    shadowColor: "#000000"
    shadowOpacity: .55
    shadowBlur: .7
    shadowVerticalOffset: 2
    blurMax: 24
}
