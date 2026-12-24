import QtQuick
import qs.config
import qs.components
import qs.services

// Bar readout for the screen backlight. Without a screen backlight it shows the
// keyboard backlight instead, so keyboard-only machines still get a module.
PanelModule {
    id: root

    readonly property bool showScreen: BrightnessService.screenAvailable
    readonly property real shownFraction: root.showScreen ? BrightnessService.fraction
        : (BrightnessService.kbdMax > 0 ? BrightnessService.kbdLevel / BrightnessService.kbdMax : 0)

    moduleKey: "brightness"
    service: BrightnessService
    available: BrightnessService.available

    onClicked: root.togglePanel()

    onWheelMoved: wheel => {
        const dir = Math.sign(wheel.angleDelta.y);
        if (dir === 0)
            return;
        if (root.showScreen)
            BrightnessService.step(dir);
        else
            BrightnessService.kbdStep(dir);
    }

    BarReadout {
        glyph: Icons.brightness
        text: Math.round(root.shownFraction * 100) + "%"
    }
}
