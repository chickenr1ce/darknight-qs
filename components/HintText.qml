import QtQuick
import qs.components
import qs.config

// Muted caption: hints, status lines and empty states. Hides while empty.
UiText {
    id: root

    visible: root.text !== ""
    color: Colors.textSubtle
    font.pixelSize: Globals.uiCaptionSize
}
