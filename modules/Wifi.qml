import QtQuick
import QtQuick.Controls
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

    ToolTip {
        visible: idWifiHover.hovered && root.visible
        delay: Globals.tooltipDelayMs
        text: WifiService.tooltipText
    }

    HoverHandler {
        id: idWifiHover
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
