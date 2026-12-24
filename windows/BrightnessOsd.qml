pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.config
import qs.services

// Backlight readout for whichever of the screen or keyboard changed last. Level
// changes from discovery or a poll wait until armed; writes the user made come
// through the adjusted signals and always show.
OsdWindow {
    id: root

    property bool showingScreen: true

    glyph: root.showingScreen ? Icons.brightness : Icons.keyboard
    fraction: root.showingScreen
        ? BrightnessService.fraction
        : (BrightnessService.kbdMax > 0 ? BrightnessService.kbdLevel / BrightnessService.kbdMax : 0)
    percentText: Math.round(root.fraction * 100) + "%"

    Connections {
        target: BrightnessService

        function onScreenLevelChanged(): void {
            root.changed(true, false);
        }

        function onKbdLevelChanged(): void {
            root.changed(false, false);
        }

        function onScreenAdjusted(): void {
            root.changed(true, true);
        }

        function onKbdAdjusted(): void {
            root.changed(false, true);
        }

        function onScreenNameChanged(): void {
            root.arm();
        }

        function onKbdNameChanged(): void {
            root.arm();
        }
    }

    function changed(screen: bool, byUser: bool): void {
        if (!byUser && !root.armed)
            return;
        root.showingScreen = screen;
        root.show();
    }
}
