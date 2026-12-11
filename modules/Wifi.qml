import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components
import qs.services

ModuleBox {
    id: root

    property string monitorName: ""
    property ShellScreen triggerScreen: null

    visible: BarVisibilityService.isVisible("wifi") && Globals.onPrimaryMonitor(root.monitorName)

    minWidth: 2 * root.horizontalPadding + Math.max(idWifiOffMetrics.advanceWidth, idWifiStrengthMetrics.advanceWidth)
    maxWidth: Globals.wifiLabelMaxWidth

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton)
            WifiService.toggleEnabled();
        else
            idWifiTrigger.toggle();
    }

    ToolTip {
        visible: idWifiHover.hovered && root.visible
        delay: Globals.tooltipDelayMs
        text: WifiService.tooltipText
    }

    TextMetrics {
        id: idWifiOffMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.fontPixelSize
        text: Icons.wifiOff
    }

    TextMetrics {
        id: idWifiStrengthMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.fontPixelSize
        text: Icons.wifiStrength4
    }

    HoverHandler {
        id: idWifiHover
    }

    Icon {
        id: idWifiGlyph

        Layout.alignment: Qt.AlignVCenter

        text: WifiService.barGlyph
        size: Globals.fontPixelSize
        color: !WifiService.enabled ? Colors.textSecondary : (WifiService.connected ? Colors.accent : Colors.textSubtle)
    }

    Text {
        id: idWifiLabel

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignVCenter

        visible: WifiService.barLabel !== ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: WifiService.barLabel
        color: Colors.accent

        font {
            family: Globals.fontFamily
            pixelSize: Globals.fontPixelSize
            weight: Font.DemiBold
        }
    }

    PanelTrigger {
        id: idWifiTrigger

        anchor: WifiService.barAnchor
        panelState: WifiService.panelState
        trigger: root
        triggerScreen: root.triggerScreen
        active: root.visible
    }
}
