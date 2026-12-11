import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components
import qs.services

// Bar readout for the laptop battery: glyph and percent, plus the time left
// while discharging with a known estimate. Hidden without a battery.
ModuleBox {
    id: root

    property string monitorName: ""
    property ShellScreen triggerScreen: null

    visible: BarVisibilityService.isVisible("battery") && Globals.onPrimaryMonitor(root.monitorName)

    onClicked: idBatteryTrigger.toggle();

    ToolTip {
        visible: idBatteryHover.hovered && root.visible && !BatteryService.panelState.visible
        delay: Globals.tooltipDelayMs
        text: BatteryService.tooltipText
    }

    HoverHandler {
        id: idBatteryHover
    }

    Row {
        id: idBatteryLabel

        Layout.alignment: Qt.AlignCenter
        spacing: 4

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: BatteryService.glyph
            size: Globals.fontPixelSize
            color: BatteryService.percent < 15 && BatteryService.stateKind === "discharging" ? Colors.danger : Colors.accent
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter

            textFormat: Text.PlainText
            text: BatteryService.barText
            color: Colors.accent

            font {
                family: Globals.fontFamily
                pixelSize: Globals.fontPixelSize
                weight: Font.DemiBold
            }
        }
    }

    PanelTrigger {
        id: idBatteryTrigger

        anchor: BatteryService.barAnchor
        panelState: BatteryService.panelState
        trigger: root
        triggerScreen: root.triggerScreen
        active: root.visible
    }
}
