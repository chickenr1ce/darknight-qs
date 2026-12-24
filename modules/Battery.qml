import QtQuick
import QtQuick.Controls
import qs.config
import qs.components
import qs.services

// Bar readout for the laptop battery: glyph and percent, plus the time left
// while discharging with a known estimate. Hidden without a battery.
PanelModule {
    id: root

    moduleKey: "battery"
    service: BatteryService

    onClicked: root.togglePanel()

    ToolTip {
        visible: idBatteryHover.hovered && root.visible && !BatteryService.panelState.visible
        delay: Globals.tooltipDelayMs
        text: BatteryService.tooltipText
    }

    HoverHandler {
        id: idBatteryHover
    }

    BarReadout {
        glyph: BatteryService.glyph
        glyphColor: BatteryService.percent < 15 && BatteryService.stateKind === "discharging" ? Colors.danger : Colors.accent
        text: BatteryService.barText
    }
}
