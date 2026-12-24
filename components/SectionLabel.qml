import QtQuick
import qs.components
import qs.config

// Section heading inside a panel: an uppercase caption that sits below the
// panel title (PanelHeader) instead of competing with it. Callers pass the
// text in normal case; the font capitalises it.
UiText {
    id: root

    elide: Text.ElideRight
    color: Colors.textSubtle

    font {
        pixelSize: Globals.uiCaptionSize
        weight: Font.Medium
        letterSpacing: Globals.uiLetterSpacing
        capitalization: Font.AllUppercase
    }
}
