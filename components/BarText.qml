import QtQuick
import qs.config

// Bar label: the module font, accent colour, never rich text.
Text {
    id: root

    textFormat: Text.PlainText
    color: Colors.accent

    font {
        family: Globals.fontFamily
        pixelSize: Globals.fontPixelSize
        weight: Font.DemiBold
    }
}
