pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

ColumnLayout {
    id: root

    property string filter: ""
    property string forgetArmed: ""

    readonly property real forgetWidth: {
        const font = idActionFont.font;
        return font ? Math.max(idActionFont.advanceWidth(qsTr("Forget")), idActionFont.advanceWidth(qsTr("Confirm"))) + 2 * Globals.pillHPadding : 0;
    }

    readonly property bool powerRelevant: SettingsFilter.matches(root.filter, qsTr("Power"))
    readonly property bool discoverableRelevant: SettingsFilter.matches(root.filter, qsTr("Discoverable"))
    readonly property bool deviceNameRelevant: SettingsFilter.matches(root.filter, qsTr("Device name in bar"))
    readonly property bool pairedRelevant: SettingsFilter.matches(root.filter, qsTr("Paired devices"))
    readonly property bool anyPairedShown: {
        if (root.pairedRelevant)
            return true;
        const devices = BluetoothService.pairedDevices;
        for (let i = 0; i < devices.length; i++) {
            if (SettingsFilter.matches(root.filter, BluetoothService.label(devices[i])))
                return true;
        }
        return false;
    }

    spacing: Globals.spacing

    SettingsToggleRow {
        id: idPowerRow

        Layout.fillWidth: true

        visible: root.powerRelevant
        label: qsTr("Power")
        hint: !BluetoothService.available || BluetoothService.blocked
            ? BluetoothService.stateText
            : qsTr("Turn the Bluetooth adapter on or off. Right-clicking the bar icon does the same.")
        value: BluetoothService.enabled
        locked: !BluetoothService.available || BluetoothService.blocked
        onToggled: BluetoothService.toggleEnabled()
    }

    SettingsToggleRow {
        id: idDiscoverableRow

        Layout.fillWidth: true

        visible: root.discoverableRelevant
        label: qsTr("Discoverable")
        hint: qsTr("Let other devices find this computer while Bluetooth is on.")
        value: BluetoothService.discoverable
        locked: !BluetoothService.enabled
        onToggled: BluetoothService.setDiscoverable(!BluetoothService.discoverable)
    }

    SettingsToggleRow {
        id: idDeviceNameRow

        Layout.fillWidth: true

        visible: root.deviceNameRelevant
        label: qsTr("Device name in bar")
        hint: qsTr("Show the connected device's name beside the Bluetooth icon.")
        value: BluetoothService.showDeviceName
        onToggled: BluetoothService.setShowDeviceName(!BluetoothService.showDeviceName)
    }

    SectionLabel {
        id: idPairedLabel

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: root.anyPairedShown
        text: qsTr("Paired devices")
    }

    ColumnLayout {
        id: idPairedList

        Layout.fillWidth: true

        visible: root.anyPairedShown
        spacing: 0

        Repeater {
            id: idPairedRepeater

            model: BluetoothService.pairedDevices

            BluetoothDeviceRow {
                id: idPairedRow

                Layout.fillWidth: true

                required property var modelData

                readonly property bool armed: root.forgetArmed !== "" && idPairedRow.device !== null && root.forgetArmed === idPairedRow.device.address

                device: idPairedRow.modelData
                visible: root.pairedRelevant || SettingsFilter.matches(root.filter, idPairedRow.deviceLabel)
                actionText: idPairedRow.armed ? qsTr("Confirm") : qsTr("Forget")
                actionWidth: root.forgetWidth
                actionHighlighted: idPairedRow.armed
                actionColor: Colors.danger
                actionEnabled: !BluetoothService.busy(idPairedRow.device)
                onActivated: root.forgetOrArm(idPairedRow.device)
            }
        }
    }

    EmptyStateText {
        id: idPairedEmpty

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: root.pairedRelevant && BluetoothService.pairedDevices.length === 0
        text: qsTr("No paired devices. Pair one from the Bluetooth panel in the bar.")
    }

    Timer {
        id: idForgetDisarmTimer

        interval: Globals.forgetArmMs
        onTriggered: root.forgetArmed = ""
    }

    FontMetrics {
        id: idActionFont

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiPillSize
            weight: Font.Medium
        }
    }

    function forgetOrArm(device): void {
        if (!device)
            return;
        if (root.forgetArmed === device.address) {
            root.forgetArmed = "";
            idForgetDisarmTimer.stop();
            BluetoothService.forget(device);
            return;
        }
        root.forgetArmed = device.address;
        idForgetDisarmTimer.restart();
    }
}
