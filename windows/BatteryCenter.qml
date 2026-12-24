pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

PanelShell {
    id: root

    panel: BatteryService.panelState
    geometryName: "battery.panel"
    panelWidth: Globals.centerWidth

    PanelHeader {
        title: qsTr("Battery")
        showBadge: false
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Globals.listSpacing

        Repeater {
            model: [
                { label: qsTr("Level"), value: BatteryService.percent + "%" },
                { label: qsTr("State"), value: BatteryService.stateText },
                { label: BatteryService.timeLabel, value: BatteryService.timeText },
                { label: qsTr("Rate"), value: BatteryService.rateText }
            ]

            RowLayout {
                id: idStatRow

                Layout.fillWidth: true

                required property var modelData

                visible: idStatRow.modelData.value !== ""
                spacing: Globals.rowSpacing

                UiText {
                    Layout.fillWidth: true

                    elide: Text.ElideRight
                    text: idStatRow.modelData.label
                    color: Colors.textSubtle
                }

                UiText {
                    text: idStatRow.modelData.value
                    font.weight: Font.Medium
                }
            }
        }

        SectionDivider {
            Layout.fillWidth: true
        }

        SectionLabel {
            Layout.fillWidth: true

            text: qsTr("Power profile")
        }

        RowLayout {
            Layout.fillWidth: true

            spacing: Globals.spacing

            Repeater {
                model: BatteryService.profileOptions

                PillButton {
                    id: idProfileButton

                    Layout.fillWidth: true

                    required property int modelData

                    text: idProfileButton.modelData === 0 ? qsTr("Power saver") : (idProfileButton.modelData === 1 ? qsTr("Balanced") : qsTr("Performance"))
                    highlighted: BatteryService.profile === idProfileButton.modelData
                    onClicked: BatteryService.setProfile(idProfileButton.modelData)
                }
            }
        }

        SectionDivider {
            Layout.fillWidth: true
            visible: BatteryService.fastChargeSupported
        }

        ColumnLayout {
            Layout.fillWidth: true

            visible: BatteryService.fastChargeSupported
            spacing: Globals.spacing

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                UiText {
                    Layout.fillWidth: true

                    elide: Text.ElideRight
                    text: qsTr("Fast charge")
                }

                ToggleSwitch {
                    checked: BatteryService.fastChargeOn
                    disabled: !BatteryService.chargeWritable
                    accessibleName: qsTr("Fast charge")
                    onToggled: BatteryService.setFastCharge(!BatteryService.fastChargeOn)
                }
            }

            UiText {
                Layout.fillWidth: true

                wrapMode: Text.WordWrap
                color: Colors.textSubtle
                text: !BatteryService.chargeWritable
                    ? qsTr("Needs a udev rule to be writable; see docs/user/battery.md")
                    : (BatteryService.longLifeActive
                        ? qsTr("Long life mode is on; turning this on switches to fast charging")
                        : qsTr("Faster charging, mostly below 80%"))
                font.pixelSize: Globals.uiCaptionSize
            }
        }
    }
}
