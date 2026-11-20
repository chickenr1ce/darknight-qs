import QtQuick
import qs.config

Text {
    id: root

    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    color: Colors.textSubtle

    font {
        family: Globals.uiFontFamily
        pixelSize: Globals.uiBodySize
    }
}
