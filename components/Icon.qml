pragma ComponentBehavior: Bound

import QtQuick
import qs.config

// Icon-font glyph (qs.config Icons). Draws in the shared icon family so no
// glyph falls back to a foreign font; size and color are caller-controlled.
Text {
    id: root

    property int size: Globals.uiBodySize

    // Half of what the glyph draws past its advance; see docs/dev/qml-traps.md.
    readonly property real overhang: root.horizontalAlignment === Text.AlignHCenter && root.text !== ""
        ? Math.max(0, (root.contentWidth - idIconMetrics.advanceWidth) / 2) : 0

    leftPadding: -root.overhang
    rightPadding: root.overhang
    textFormat: Text.PlainText
    color: Colors.text
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter

    font {
        family: Globals.iconFontFamily
        pixelSize: root.size
    }

    TextMetrics {
        id: idIconMetrics

        font: root.font
        text: root.text
    }
}
