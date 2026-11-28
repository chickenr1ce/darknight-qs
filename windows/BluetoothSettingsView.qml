pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    property string forgetArmed: ""

    readonly property real forgetWidth: {
        const font = idActionFont.font;
        return font ? Math.max(idActionFont.advanceWidth(qsTr("Forget")), idActionFont.advanceWidth(qsTr("Confirm"))) + 2 * Globals.pillHPadding : 0;
    }
    readonly property var deviceLabels: BluetoothService.pairedDevices.map(device => BluetoothService.label(device))
    readonly property bool pairedRelevant: idPairedSearch.shown
    readonly property bool anyPairedShown: root.pairedRelevant || idDevicesSearch.shown

    key: "bluetooth"
    title: qsTr("Bluetooth")

    SettingsLabel {
        id: idPowerSearch

        section: root
        text: qsTr("Power")
    }

    SettingsLabel {
        id: idDiscoverableSearch

        section: root
        text: qsTr("Discoverable")
    }

    SettingsLabel {
        id: idDeviceNameSearch

        section: root
        text: qsTr("Device name in bar")
    }

    SettingsLabel {
        id: idPairedSearch

        section: root
        text: qsTr("Paired devices")
    }

    SettingsLabel {
        id: idDevicesSearch

        section: root
        items: root.deviceLabels
    }

    SettingsToggleRow {
        id: idPowerRow

        Layout.fillWidth: true

        visible: idPowerSearch.shown
        label: idPowerSearch.text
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

        visible: idDiscoverableSearch.shown
        label: idDiscoverableSearch.text
        hint: qsTr("Let other devices find this computer while Bluetooth is on.")
        value: BluetoothService.discoverable
        locked: !BluetoothService.enabled
        onToggled: BluetoothService.setDiscoverable(!BluetoothService.discoverable)
    }

    SettingsToggleRow {
        id: idDeviceNameRow

        Layout.fillWidth: true

        visible: idDeviceNameSearch.shown
        label: idDeviceNameSearch.text
        hint: qsTr("Show the connected device's name beside the Bluetooth icon.")
        value: BluetoothService.showDeviceName
        onToggled: BluetoothService.setShowDeviceName(!BluetoothService.showDeviceName)
    }

    SectionLabel {
        id: idPairedLabel

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: root.anyPairedShown
        text: idPairedSearch.text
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
                required property int index

                readonly property bool armed: root.forgetArmed !== "" && idPairedRow.device !== null && root.forgetArmed === idPairedRow.device.address

                device: idPairedRow.modelData
                visible: root.pairedRelevant || idDevicesSearch.shownAt(idPairedRow.index)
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
