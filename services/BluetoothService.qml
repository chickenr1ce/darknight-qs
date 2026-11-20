pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.config
import qs.services
import "BluetoothLogic.js" as BluetoothLogic

Singleton {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool available: root.adapter !== null
    readonly property bool enabled: root.available && root.adapter.enabled
    readonly property bool blocked: root.available && root.adapter.state === BluetoothAdapterState.Blocked
    readonly property bool discovering: root.available && root.adapter.discovering
    readonly property bool discoverable: root.available && root.adapter.discoverable

    readonly property var devices: root.available && root.adapter.devices ? root.adapter.devices.values : []
    readonly property var pairedOrder: BluetoothLogic.pairedDevices(root.devices)
    readonly property var availableOrder: BluetoothLogic.availableDevices(root.devices)
    readonly property var connectedDevices: BluetoothLogic.connectedDevices(root.devices)

    readonly property string barGlyph: Icons[BluetoothLogic.barGlyphKey(root.available, root.enabled, root.connectedDevices.length)]
    readonly property string barLabel: root.enabled ? BluetoothLogic.barLabel(root.connectedDevices) : ""
    readonly property string stateText: {
        if (!root.available)
            return qsTr("No Bluetooth adapter found");
        if (root.blocked)
            return qsTr("Bluetooth is blocked by rfkill");
        if (!root.enabled)
            return qsTr("Bluetooth is off");
        return "";
    }

    readonly property PanelState panelState: idPanelState
    readonly property BarAnchor barAnchor: idBarAnchor

    property bool showDeviceName: true
    property bool scanRequested: false
    property string pendingPair: ""
    property var pairedDevices: []
    property var availableDevices: []

    readonly property bool pendingActive: !BluetoothLogic.pendingStale(root.deviceAt(root.pendingPair))

    Component.onCompleted: root.syncLists()
    onShowDeviceNameChanged: root.persist()
    onPairedOrderChanged: root.syncLists()
    onAvailableOrderChanged: root.syncLists()
    onPendingActiveChanged: {
        if (!root.pendingActive)
            root.pendingPair = "";
    }
    onEnabledChanged: {
        if (!root.enabled)
            root.scanRequested = false;
    }
    onDiscoveringChanged: {
        if (!root.discovering)
            root.scanRequested = false;
    }

    PanelState {
        id: idPanelState

        onVisibleChanged: {
            if (!idPanelState.visible)
                root.stopOwnedScan();
        }
    }

    BarAnchor {
        id: idBarAnchor
    }

    Timer {
        id: idPairStartTimer

        interval: Globals.pairStartMs
        onTriggered: {
            if (BluetoothLogic.pendingStale(root.deviceAt(root.pendingPair)))
                root.pendingPair = "";
        }
    }

    StateFile {
        id: idBluetoothState

        name: "bluetooth"
        createDir: true
        onParsed: text => root.applySettings(text)
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): string {
            return idBarAnchor.requestToggle() ? "ok" : "error: bluetooth module is hidden";
        }

        function close(): void {
            idPanelState.closeFromOutside();
        }

        function power(): string {
            const step = BluetoothLogic.powerStep(root.available, root.blocked, root.enabled);
            if (step.error !== "")
                return step.error;
            root.setEnabled(step.next);
            return step.next ? "on" : "off";
        }

        function status(): string {
            const payload = {};
            payload["available"] = root.available;
            payload["enabled"] = root.enabled;
            payload["discovering"] = root.discovering;
            payload["connected"] = root.connectedDevices.map(device => root.label(device));
            payload["paired"] = root.pairedDevices.map(device => root.label(device));
            return JSON.stringify(payload);
        }
    }

    function applySettings(jsonText: string): void {
        const parsed = BluetoothLogic.parseSettings(jsonText);
        root.showDeviceName = parsed.showDeviceName;
    }

    function persist(): void {
        const payload = {};
        payload["showDeviceName"] = root.showDeviceName;
        idBluetoothState.saveJson(payload);
    }

    function setShowDeviceName(show: bool): void {
        root.showDeviceName = show;
    }

    function setEnabled(on: bool): void {
        if (!root.available || root.blocked || root.adapter.enabled === on)
            return;
        root.adapter.enabled = on;
    }

    function toggleEnabled(): void {
        if (root.available)
            root.setEnabled(!root.adapter.enabled);
    }

    function setDiscoverable(on: bool): void {
        if (!root.enabled || root.adapter.discoverable === on)
            return;
        root.adapter.discoverable = on;
    }

    function setScanning(on: bool): void {
        if (!root.enabled) {
            root.scanRequested = false;
            return;
        }
        root.applyScan(BluetoothLogic.scanStep(on, root.adapter.discovering, root.scanRequested));
    }

    function stopOwnedScan(): void {
        if (root.enabled)
            root.applyScan(BluetoothLogic.closeStep(root.adapter.discovering, root.scanRequested));
    }

    function applyScan(step): void {
        root.scanRequested = step.owned;
        if (step.discovering !== null)
            root.adapter.discovering = step.discovering;
    }

    function deviceAt(address: string): var {
        if (address === "")
            return null;
        return root.devices.find(device => Boolean(device) && device.address === address) ?? null;
    }

    function syncLists(): void {
        if (!BluetoothLogic.sameDevices(root.pairedDevices, root.pairedOrder))
            root.pairedDevices = root.pairedOrder;
        if (!BluetoothLogic.sameDevices(root.availableDevices, root.availableOrder))
            root.availableDevices = root.availableOrder;
        root.finishPairs();
    }

    function transition(device): string {
        if (!device)
            return "";
        if (device.state === BluetoothDeviceState.Connecting)
            return "connecting";
        if (device.state === BluetoothDeviceState.Disconnecting)
            return "disconnecting";
        return "";
    }

    function busy(device): bool {
        return Boolean(device) && (device.pairing || root.transition(device) !== "");
    }

    function label(device): string {
        return BluetoothLogic.label(device);
    }

    function statusText(device): string {
        return BluetoothLogic.statusText(device, root.transition(device));
    }

    function actionText(device): string {
        return BluetoothLogic.actionText(device);
    }

    function activate(device): void {
        if (!device)
            return;
        if (device.pairing)
            root.cancelPair(device);
        else if (!device.paired)
            root.pair(device);
        else
            root.toggleConnection(device);
    }

    function glyphFor(device): string {
        return Icons[BluetoothLogic.glyphKey(device)];
    }

    function toggleConnection(device): void {
        if (!device || root.busy(device))
            return;
        if (device.connected)
            device.disconnect();
        else
            device.connect();
    }

    function pair(device): void {
        if (!device || device.paired || device.pairing)
            return;
        root.pendingPair = device.address;
        device.pair();
        idPairStartTimer.restart();
    }

    function cancelPair(device): void {
        if (!device)
            return;
        if (root.pendingPair === device.address)
            root.pendingPair = "";
        if (device.pairing)
            device.cancelPair();
    }

    function forget(device): void {
        if (!device)
            return;
        if (root.pendingPair === device.address)
            root.pendingPair = "";
        device.forget();
    }

    function finishPairs(): void {
        const device = BluetoothLogic.pairToFinish(root.pendingPair, root.pairedDevices);
        if (!device)
            return;
        root.pendingPair = "";
        device.trusted = true;
        if (!device.connected)
            device.connect();
    }
}
