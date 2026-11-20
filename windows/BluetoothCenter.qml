pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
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
    readonly property real actionWidth: {
        const font = idActionFont.font;
        const labels = [qsTr("Connect"), qsTr("Disconnect"), qsTr("Pair"), qsTr("Cancel"), qsTr("Scan"), qsTr("Stop")];
        return font ? Math.max(...labels.map(label => idActionFont.advanceWidth(label))) + 2 * Globals.pillHPadding : 0;
    }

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
            id: idPowerSwitch

            Layout.alignment: Qt.AlignVCenter

            checked: BluetoothService.enabled
            disabled: !BluetoothService.available || BluetoothService.blocked
            accessibleName: qsTr("Bluetooth power")
            onToggled: BluetoothService.toggleEnabled()
        }
    }

    Item {
        id: idBluetoothBodySlot

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(idBluetoothBody.implicitHeight, root.bodyScrollMax)

        Flickable {
            id: idBluetoothFlickable

            anchors {
                fill: parent
                leftMargin: -Globals.listRowHInset
                rightMargin: -Globals.listRowHInset
            }

            contentWidth: width
            contentHeight: idBluetoothBody.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: ScrollBar { id: idBluetoothScrollBar }

            ColumnLayout {
                id: idBluetoothBody

                x: Globals.listRowHInset
                width: idBluetoothBodySlot.width

                spacing: Globals.listSpacing

                EmptyStateText {
                    id: idBluetoothState

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    visible: BluetoothService.stateText !== ""
                    text: BluetoothService.stateText
                }

                SectionLabel {
                    id: idPairedLabel

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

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
                        Layout.minimumWidth: 0
                        Layout.topMargin: Globals.listRowVPadding
                        Layout.bottomMargin: Globals.listRowVPadding

                        visible: BluetoothService.pairedDevices.length === 0
                        text: qsTr("No paired devices")
                    }
                }

                SectionDivider {
                    id: idAvailableSeparator

                    Layout.fillWidth: true

                    visible: BluetoothService.enabled
                }

                RowLayout {
                    id: idAvailableHeader

                    Layout.fillWidth: true

                    visible: BluetoothService.enabled
                    spacing: Globals.rowSpacing

                    SectionLabel {
                        id: idAvailableLabel

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0

                        text: qsTr("Available")
                    }

                    PillButton {
                        id: idScanButton

                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: root.actionWidth

                        highlighted: BluetoothService.discovering
                        text: BluetoothService.discovering ? qsTr("Stop") : qsTr("Scan")
                        accessibleName: BluetoothService.discovering ? qsTr("Stop scanning") : qsTr("Scan for devices")
                        onClicked: BluetoothService.setScanning(!BluetoothService.discovering)
                    }
                }

                ColumnLayout {
                    id: idAvailableList

                    Layout.fillWidth: true

                    visible: BluetoothService.enabled
                    spacing: 0

                    Repeater {
                        id: idAvailableRepeater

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
                        id: idAvailableEmpty

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.topMargin: Globals.listRowVPadding
                        Layout.bottomMargin: Globals.listRowVPadding

                        visible: BluetoothService.availableDevices.length === 0
                        text: BluetoothService.discovering ? qsTr("Searching for nearby devices…") : qsTr("Scan to find nearby devices")
                    }
                }
            }
        }

        SmoothWheel {
            id: idBluetoothSmoothWheel

            flickable: idBluetoothFlickable
        }
    }

    FontMetrics {
        id: idActionFont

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
