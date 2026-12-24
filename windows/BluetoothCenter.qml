pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.dev
import qs.services

PanelShell {
    id: root

    readonly property int bodyScrollMax: Math.max(0,
        Globals.centerMaxHeight - 2 * Globals.panelPadding
        - idBluetoothHeader.implicitHeight - Globals.spacing)
    readonly property real actionWidth: idActionLabels.widest + 2 * Globals.pillHPadding

    panel: BluetoothService.panelState
    geometryName: "bluetooth.panel"
    panelWidth: Globals.centerWidth

    Component.onCompleted: DevGeometry.register("bluetooth.card", idBluetoothBody)
    Component.onDestruction: DevGeometry.unregister("bluetooth.card")

    PanelHeader {
        id: idBluetoothHeader

        title: qsTr("Bluetooth")
        showBadge: false
        titleClickable: true
        titleAccessibleName: qsTr("Open Bluetooth settings")
        onTitleClicked: root.openSettings()

        ToggleSwitch {
            checked: BluetoothService.enabled
            disabled: !BluetoothService.available || BluetoothService.blocked
            accessibleName: qsTr("Bluetooth power")
            onToggled: BluetoothService.toggleEnabled()
        }
    }

    ScrollArea {
        id: idBluetoothScroll

        Layout.fillWidth: true

        maxHeight: root.bodyScrollMax
        overhang: Globals.listRowHInset

        ColumnLayout {
            id: idBluetoothBody

            x: Globals.listRowHInset
            width: idBluetoothScroll.width

            spacing: Globals.listSpacing

            EmptyStateText {
                id: idBluetoothState

                Layout.fillWidth: true

                visible: BluetoothService.stateText !== ""
                text: BluetoothService.stateText
            }

            SectionLabel {
                id: idPairedLabel

                Layout.fillWidth: true

                visible: BluetoothService.enabled
                text: qsTr("Devices")
            }

            ColumnLayout {
                id: idPairedList

                Layout.fillWidth: true

                visible: BluetoothService.enabled
                spacing: 0

                Repeater {
                    id: idPairedRepeater

                    model: BluetoothService.enabled ? BluetoothService.pairedDevices : []

                    BluetoothDeviceRow {
                        id: idPairedRow

                        Layout.fillWidth: true

                        required property var modelData

                        device: idPairedRow.modelData
                        actionWidth: root.actionWidth
                        onActivated: BluetoothService.activate(idPairedRow.device)
                    }
                }

                EmptyStateText {
                    id: idPairedEmpty

                    Layout.fillWidth: true
                    Layout.topMargin: Globals.listRowVPadding
                    Layout.bottomMargin: Globals.listRowVPadding

                    visible: BluetoothService.pairedDevices.length === 0
                    text: qsTr("No paired devices")
                }
            }

            SectionDivider {
                Layout.fillWidth: true

                visible: BluetoothService.enabled
            }

            RowLayout {
                Layout.fillWidth: true

                visible: BluetoothService.enabled
                spacing: Globals.rowSpacing

                SectionLabel {
                    Layout.fillWidth: true

                    text: qsTr("Available")
                }

                PillButton {
                    Layout.preferredWidth: root.actionWidth

                    highlighted: BluetoothService.discovering
                    text: BluetoothService.discovering ? qsTr("Stop") : qsTr("Scan")
                    accessibleName: BluetoothService.discovering ? qsTr("Stop scanning") : qsTr("Scan for devices")
                    onClicked: BluetoothService.setScanning(!BluetoothService.discovering)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true

                visible: BluetoothService.enabled
                spacing: 0

                Repeater {
                    model: BluetoothService.enabled ? BluetoothService.availableDevices : []

                    BluetoothDeviceRow {
                        id: idAvailableRow

                        Layout.fillWidth: true

                        required property var modelData

                        device: idAvailableRow.modelData
                        actionWidth: root.actionWidth
                        onActivated: BluetoothService.activate(idAvailableRow.device)
                    }
                }

                EmptyStateText {
                    Layout.fillWidth: true
                    Layout.topMargin: Globals.listRowVPadding
                    Layout.bottomMargin: Globals.listRowVPadding

                    visible: BluetoothService.availableDevices.length === 0
                    text: BluetoothService.discovering ? qsTr("Searching for nearby devices…") : qsTr("Scan to find nearby devices")
                }
            }
        }
    }

    WidestText {
        id: idActionLabels

        texts: [qsTr("Connect"), qsTr("Disconnect"), qsTr("Pair"), qsTr("Cancel"), qsTr("Scan"), qsTr("Stop")]

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiPillSize
            weight: Font.Medium
        }
    }

    function openSettings(): void {
        const screen = BluetoothService.panelState.anchorScreen;
        BluetoothService.panelState.closeFromOutside();
        if (screen)
            DashboardService.openSettingsAt(screen, screen.width / 2, "bluetooth");
        else
            DashboardService.openSettings("bluetooth");
    }
}
