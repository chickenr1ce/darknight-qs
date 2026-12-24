pragma Singleton

import QtQuick
import Quickshell
import qs.services
import "StateParsers.js" as StateParsers

Singleton {
    id: root

    readonly property var modules: [
        { key: "clock", title: qsTr("Clock") },
        { key: "workspaces", title: qsTr("Workspaces") },
        { key: "tray", title: qsTr("Tray") },
        { key: "cava", title: qsTr("Cava") },
        { key: "media", title: qsTr("Media") },
        { key: "audio", title: qsTr("Audio") },
        { key: "battery", title: qsTr("Battery"), available: BatteryService.available },
        { key: "brightness", title: qsTr("Brightness"), available: BrightnessService.available },
        { key: "wifi", title: qsTr("Wi-Fi"), available: WifiService.available },
        { key: "bluetooth", title: qsTr("Bluetooth") },
        { key: "notifications", title: qsTr("Notifications") },
        { key: "power", title: qsTr("Power") }
    ]

    property var moduleVisible: ({})
    readonly property var warnedKeys: ({})

    onModuleVisibleChanged: root.saveVisibility()

    StateFile {
        id: idVisibilityState

        name: "bar-visibility"
        onParsed: text => root.applyVisibility(text)
    }

    function moduleFor(key: string): var {
        return root.modules.find(module => module.key === key) ?? null;
    }

    function hasModule(key: string): bool {
        return root.moduleFor(key) !== null;
    }

    // Hardware-gated modules (battery, brightness, Wi-Fi) carry an `available` flag
    // bound to their service's detection; every other entry is always
    // available. An unavailable module is hidden everywhere, but its saved
    // preference is kept for the machine that has the hardware.
    function isAvailable(key: string): bool {
        const module = root.moduleFor(key);
        return module !== null && module.available !== false;
    }

    function isVisible(key: string): bool {
        if (!root.hasModule(key)) {
            if (!root.warnedKeys[key]) {
                root.warnedKeys[key] = true;
                console.warn("BarVisibilityService: unknown module key \"" + key + "\"");
            }
            return false;
        }
        return root.isAvailable(key) && root.moduleVisible[key] !== false;
    }

    function preferences(changes): var {
        return StateParsers.visibilityPreferences(root.modules.map(module => module.key), root.moduleVisible, changes);
    }

    function applyVisibility(jsonText: string): void {
        const next = StateParsers.parseVisibility(jsonText, root.modules.map(module => module.key));
        if (root.modules.some(module => root.moduleVisible[module.key] !== next[module.key]))
            root.moduleVisible = next;
    }

    function saveVisibility(): void {
        idVisibilityState.saveJson(root.preferences({}));
    }

    function setVisible(key: string, visible: bool): void {
        if (root.isAvailable(key) && root.isVisible(key) !== visible)
            root.moduleVisible = root.preferences({ [key]: visible });
    }
}
