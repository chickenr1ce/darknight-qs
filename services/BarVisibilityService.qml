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
        createDir: true
        onParsed: text => root.applyVisibility(text)
    }

    function hasModule(key: string): bool {
        for (let i = 0; i < root.modules.length; i++) {
            if (root.modules[i].key === key)
                return true;
        }
        return false;
    }

    // Hardware-gated modules (battery, brightness, Wi-Fi) carry an `available` flag
    // bound to their service's detection; every other entry is always
    // available. An unavailable module is hidden everywhere, but its saved
    // preference is kept for the machine that has the hardware.
    function isAvailable(key: string): bool {
        for (let i = 0; i < root.modules.length; i++) {
            if (root.modules[i].key === key)
                return root.modules[i].available !== false;
        }
        return false;
    }

    function isVisible(key: string): bool {
        if (!root.hasModule(key)) {
            if (!root.warnedKeys[key]) {
                root.warnedKeys[key] = true;
                console.warn("BarVisibilityService: unknown module key \"" + key + "\"");
            }
            return false;
        }
        return root.isAvailable(key) && !(root.moduleVisible[key] === false);
    }

    function sameVisibility(a, b): bool {
        for (let i = 0; i < root.modules.length; i++) {
            const key = root.modules[i].key;
            if (!(a[key] === b[key]))
                return false;
        }
        return true;
    }

    function parseVisibility(jsonText: string): var {
        const keys = [];
        for (let i = 0; i < root.modules.length; i++)
            keys.push(root.modules[i].key);
        return StateParsers.parseVisibility(jsonText, keys);
    }

    function applyVisibility(jsonText: string): void {
        const next = root.parseVisibility(jsonText);
        if (root.sameVisibility(root.moduleVisible, next))
            return;
        root.moduleVisible = next;
    }

    function saveVisibility(): void {
        const payload = {};
        for (let i = 0; i < root.modules.length; i++) {
            const key = root.modules[i].key;
            payload[key] = !(root.moduleVisible[key] === false);
        }
        idVisibilityState.saveJson(payload);
    }

    function setVisible(key: string, visible: bool): void {
        if (!root.hasModule(key) || !root.isAvailable(key) || root.isVisible(key) === visible)
            return;
        const next = {};
        for (let i = 0; i < root.modules.length; i++) {
            const k = root.modules[i].key;
            next[k] = k === key ? visible : !(root.moduleVisible[k] === false);
        }
        root.moduleVisible = next;
    }
}
