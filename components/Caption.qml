import QtQuick
import qs.components
import qs.config

// Small spaced label naming the value or block next to it.
UiText {
    id: root

    elide: Text.ElideRight
    color: Colors.textSubtle

    font {
        pixelSize: Globals.uiCaptionSize
        weight: Font.Medium
        letterSpacing: Globals.uiLetterSpacing
    }
}
