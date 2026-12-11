pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.config
import qs.services
import "WifiLogic.js" as WifiLogic

// The only file that imports Quickshell.Networking. Everything the rest of the
// shell sees is plain data or a live WifiNetwork handed to a helper below; the
// PSK never leaves connect().
Singleton {
    id: root

    readonly property var wifiDevice: root.findWifiDevice()
    readonly property bool available: root.wifiDevice !== null
    readonly property bool hardwareBlocked: Networking.wifiHardwareEnabled === false
    readonly property bool enabled: root.available && Networking.wifiEnabled && !root.hardwareBlocked

    // Live WifiNetwork objects in display order. Like Bluetooth, the list is
    // reassigned only when the set or order changes, so a delegate keyed on a
    // network survives signal updates and keeps its focus and typed password.
    property var networkList: []
    readonly property var networks: root.networkList
    readonly property var connectedNetwork: root.networks.find(network => network.connected) ?? null
    readonly property string connectingName: root.networks.find(network => root.isConnecting(network))?.name ?? ""

    readonly property bool connected: connectedNetwork !== null
    readonly property string ssid: connectedNetwork ? connectedNetwork.name : ""
    readonly property real signalStrength: connectedNetwork ? connectedNetwork.signalStrength : 0

    readonly property string barGlyph: Icons[WifiLogic.glyphKey({
        available: root.available,
        enabled: root.enabled,
        connected: root.connected,
        signalStrength: root.signalStrength
    })]
    // Per machine (state file): a narrow laptop bar can drop the network name
    // and keep only the glyph; the name stays in the tooltip and the panel.
    property bool showNameInBar: true
    readonly property string barLabel: root.enabled && root.showNameInBar ? WifiLogic.barLabel(root.ssid) : ""
    readonly property string statusText: WifiLogic.statusText(root.statusView())
    readonly property string tooltipText: WifiLogic.tooltipText(root.statusView())

    // Last failed connect, cleared when the next connect starts. failureCount
    // ticks on every failure so the centre can react to a repeat of the same one.
    property string failedName: ""
    property string failedKey
    property string failureText: ""
    property int failureCount: 0

    property bool scanRequested: false

    readonly property PanelState panelState: idPanelState

    readonly property BarAnchor barAnchor: idBarAnchor

    function findWifiDevice(): var {
        const devices = Networking.devices.values;
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].type === DeviceType.Wifi)
                return devices[i];
        }
        return null;
    }

    function statusView(): var {
        return {
            available: root.available,
            enabled: root.enabled,
            connecting: root.connectingName,
            connected: root.connected,
            ssid: root.ssid,
            signalStrength: root.signalStrength,
            networkCount: root.networks.length
        };
    }

    function securityKey(security: int): string {
        switch (security) {
        case WifiSecurityType.Open:
            return "open";
        case WifiSecurityType.Owe:
            return "owe";
        case WifiSecurityType.StaticWep:
            return "staticWep";
        case WifiSecurityType.DynamicWep:
            return "dynamicWep";
        case WifiSecurityType.Leap:
            return "leap";
        case WifiSecurityType.WpaPsk:
            return "wpaPsk";
        case WifiSecurityType.Wpa2Psk:
            return "wpa2Psk";
        case WifiSecurityType.Sae:
            return "sae";
        case WifiSecurityType.WpaEap:
            return "wpaEap";
        case WifiSecurityType.Wpa2Eap:
            return "wpa2Eap";
        case WifiSecurityType.Wpa3SuiteB192:
            return "wpa3SuiteB192";
        default:
            return "unknown";
        }
    }

    function failureKey(reason: int): string {
        switch (reason) {
        case ConnectionFailReason.NoSecrets:
            return "noSecrets";
        case ConnectionFailReason.WifiClientDisconnected:
            return "wifiClientDisconnected";
        case ConnectionFailReason.WifiClientFailed:
            return "wifiClientFailed";
        case ConnectionFailReason.WifiAuthTimeout:
            return "wifiAuthTimeout";
        case ConnectionFailReason.WifiNetworkLost:
            return "wifiNetworkLost";
        default:
            return "unknown";
        }
    }

    // Read helpers for a live WifiNetwork. Rows call these instead of reading
    // enum-typed properties themselves.
    function isSecured(network: var): bool {
        return WifiLogic.isSecured(root.securityKey(network.security));
    }

    function securityLabel(network: var): string {
        return WifiLogic.securityLabel(root.securityKey(network.security));
    }

    function signalPercent(network: var): int {
        return WifiLogic.signalPercent(network.signalStrength);
    }

    function isConnecting(network: var): bool {
        return network.state === ConnectionState.Connecting;
    }

    // What Connect should do for this network: "none", "password" or "enterprise".
    function promptFor(network: var): string {
        return WifiLogic.promptDecision({
            security: root.securityKey(network.security),
            known: Boolean(network.known),
            connected: Boolean(network.connected),
            failedKey: root.failedName === network.name ? root.failedKey : ""
        });
    }

    // Rebuild the sorted list only when its order actually changed.
    function refreshNetworks(): void {
        const live = root.wifiDevice ? WifiLogic.sorted(root.wifiDevice.networks.values) : [];
        if (!WifiLogic.sameOrder(root.networkList, live))
            root.networkList = live;
    }

    function setEnabled(on: bool): void {
        if (!root.available || Networking.wifiEnabled === on)
            return;
        Networking.wifiEnabled = on;
    }

    function toggleEnabled(): void {
        root.setEnabled(!Networking.wifiEnabled);
    }

    // Ask the radio for a fresh scan. Only a scan this service started is
    // stopped later, so a scan someone else owns is left alone.
    function scan(): void {
        if (!root.enabled || !root.wifiDevice)
            return;
        if (root.wifiDevice.scannerEnabled)
            return;
        root.wifiDevice.scannerEnabled = true;
        root.scanRequested = true;
    }

    function stopOwnedScan(): void {
        if (root.scanRequested && root.wifiDevice)
            root.wifiDevice.scannerEnabled = false;
        root.scanRequested = false;
    }

    function setScanning(on: bool): void {
        if (on)
            root.scan();
        else
            root.stopOwnedScan();
    }

    // Scan only while the radio is on and the panel is open.
    function syncScan(): void {
        root.setScanning(idPanelState.visible && root.enabled);
    }

    // Only the PSK argument carries a secret. It goes straight into
    // connectWithPsk and is not stored or logged.
    function connect(network: var, psk: string): void {
        if (!network)
            return;
        root.failedName = "";
        root.failedKey = "";
        root.failureText = "";
        if (psk && root.isSecured(network))
            network.connectWithPsk(psk);
        else
            network.connect();
    }

    function forget(network: var): void {
        if (network)
            network.forget();
    }

    function disconnect(): void {
        if (root.connectedNetwork)
            root.connectedNetwork.disconnect();
    }

    onEnabledChanged: root.syncScan()

    onWifiDeviceChanged: {
        root.refreshNetworks();
        root.syncScan();
    }

    Component.onCompleted: root.refreshNetworks()

    StateFile {
        id: idWifiSettings

        name: "wifi-settings"
        createDir: true
        onParsed: text => root.applySettings(text)
    }

    PanelState {
        id: idPanelState

        onVisibleChanged: root.syncScan()
    }

    BarAnchor {
        id: idBarAnchor
    }

    // connectionFailed and the per-network properties live on each Network, not
    // on the device, so attach one Connections per known network. Any change that
    // can move a network in the sort order refreshes the list.
    Instantiator {
        model: root.wifiDevice ? root.wifiDevice.networks.values : []

        onObjectAdded: Qt.callLater(root.refreshNetworks)
        onObjectRemoved: Qt.callLater(root.refreshNetworks)

        delegate: Connections {
            required property var modelData

            target: modelData

            function onConnectionFailed(reason: int): void {
                root.failedName = modelData.name;
                root.failedKey = root.failureKey(reason);
                root.failureText = WifiLogic.failureText(root.failedKey);
                root.failureCount += 1;
            }

            function onConnectedChanged(): void {
                root.refreshNetworks();
            }

            function onKnownChanged(): void {
                root.refreshNetworks();
            }

            function onSignalStrengthChanged(): void {
                root.refreshNetworks();
            }
        }
    }

    IpcHandler {
        target: "wifi"

        function toggle(): string {
            return idBarAnchor.requestToggle() ? "ok" : "error: wifi module is hidden";
        }

        function close(): void {
            idPanelState.closeFromOutside();
        }

        function status(): string {
            return JSON.stringify(WifiLogic.statusPayload(root.statusView()));
        }
    }

    function applySettings(jsonText: string): void {
        const parsed = WifiLogic.parseSettings(jsonText);
        if (parsed !== null && parsed.showNameInBar !== undefined)
            root.showNameInBar = parsed.showNameInBar;
    }

    function setShowNameInBar(on: bool): void {
        if (root.showNameInBar === on)
            return;
        root.showNameInBar = on;
        idWifiSettings.saveJson({ showNameInBar: on });
    }
}
