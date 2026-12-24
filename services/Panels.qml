pragma Singleton

import QtQuick
import Quickshell
import qs.services

Singleton {
    id: root

    readonly property var panels: [CalendarService, NotificationServer, CavaService, PowerService, TrayMenuService, AudioService, BluetoothService, BatteryService, BrightnessService, WifiService]
        .map(service => service.panelState)
    readonly property bool anyOpen: root.panels.some(panel => panel.visible)

    function closeOtherPanels(target): void {
        root.panels.filter(panel => panel !== target).forEach(panel => panel.visible = false);
    }

    function closeAll(): void {
        root.closeOtherPanels(null);
    }

    function toggleAt(panel, screen, centerX: real): void {
        root.closeOtherPanels(panel);
        panel.toggleAt(screen, centerX);
    }

    function openAt(panel, screen, centerX: real): void {
        root.closeOtherPanels(panel);
        panel.openAt(screen, centerX);
    }
}
