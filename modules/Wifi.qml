import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    moduleKey: "wifi"
    service: WifiService
    reservedGlyphs: [Icons.wifiOff, Icons.wifiStrength4]
    maxWidth: Globals.wifiLabelMaxWidth

    onClicked: mouse => mouse.button === Qt.LeftButton ? root.togglePanel() : WifiService.toggleEnabled()

    BarTooltip {
        module: root
        text: WifiService.tooltipText
    }

    Icon {
        text: WifiService.barGlyph
        size: Globals.fontPixelSize
        color: !WifiService.enabled ? Colors.textSecondary : (WifiService.connected ? Colors.accent : Colors.textSubtle)
    }

    BarText {
        Layout.fillWidth: true

        visible: text !== ""
        elide: Text.ElideRight
        text: WifiService.barLabel
    }
}
