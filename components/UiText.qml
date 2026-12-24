import QtQuick
import qs.config

// Reading-surface text: the UI family at body size, never rich text. Callers
// override only what differs.
Text {
    id: root

    textFormat: Text.PlainText
    color: Colors.text

    font {
        family: Globals.uiFontFamily
        pixelSize: Globals.uiBodySize
    }
}
