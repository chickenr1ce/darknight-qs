import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

// Glyph plus value, the shape every numeric bar module shares.
Row {
    id: root

    Layout.alignment: Qt.AlignCenter

    property string glyph: ""
    property color glyphColor: Colors.accent
    property string text: ""

    spacing: 4

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        text: root.glyph
        size: Globals.fontPixelSize
        color: root.glyphColor
    }

    BarText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
    }
}
