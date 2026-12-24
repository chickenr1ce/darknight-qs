pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "SpotifyLogic.js" as SpotifyLogic

// Spotify Connect device state for the dashboard player block. The token and
// every Web API call live in scripts/spotify-connect.py; this singleton only
// owns the list the block renders and the poll that keeps it fresh while the
// dashboard is open. A missing token is a normal state, not an error.
Singleton {
    id: root

    readonly property string scriptPath: Quickshell.shellDir + "/scripts/spotify-connect.py"
    readonly property int pollMs: 10000

    property var devices: []
    property string activeDeviceId: ""
    property bool authMissing: false
    property string lastError: ""
    property string pendingDeviceId: ""

    readonly property bool hasDevices: root.devices.length > 0

    Timer {
        interval: root.pollMs
        running: DashboardService.dashboardVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshDevices()
    }

    QueuedProcess {
        id: idDevicesRun

        command: ["python3", root.scriptPath, "devices"]
        onDone: ok => {
            const parsed = root.parseResult(ok, idDevicesRun.text, qsTr("Spotify device list unavailable"));
            if (parsed) {
                root.authMissing = false;
                root.lastError = "";
                root.devices = parsed.devices;
                root.activeDeviceId = parsed.activeId;
            } else if (root.authMissing) {
                root.devices = [];
                root.activeDeviceId = "";
            }
        }
    }

    // A second pick while a switch runs is dropped, not queued.
    Process {
        id: idTransferProcess

        command: root.pendingDeviceId === "" ? [] : ["python3", root.scriptPath, "transfer", "--device-id", root.pendingDeviceId, "--play"]
        stdout: StdioCollector { id: idTransferCollector }
        onExited: code => root.applyTransferResult(code === 0, idTransferCollector.text)
    }

    function refreshDevices(): void {
        idDevicesRun.request();
    }

    function transferTo(deviceId: string): void {
        if (deviceId === "" || idTransferProcess.running)
            return;
        root.pendingDeviceId = deviceId;
        idTransferProcess.running = true;
    }

    // The parsed response, or null after recording why there is none.
    function parseResult(ok: bool, text: string, fallbackError: string): var {
        const parsed = SpotifyLogic.parseResponse(text);
        if (ok && parsed.ok)
            return parsed;
        root.authMissing = parsed.error === "auth_missing";
        root.lastError = parsed.message !== "" ? parsed.message : fallbackError;
        return null;
    }

    function applyTransferResult(ok: bool, text: string): void {
        root.pendingDeviceId = "";
        if (root.parseResult(ok, text, qsTr("Spotify device switch failed")))
            root.refreshDevices();
        else
            console.warn("spotify: device switch failed: " + root.lastError);
    }
}
