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
        id: idBatteryHeader

        title: qsTr("Battery")
        showBadge: false
    }

    ColumnLayout {
        id: idBatteryBody

        Layout.fillWidth: true
        spacing: Globals.listSpacing

        Repeater {
            id: idStatRepeater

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

                Text {
                    id: idStatLabel

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: idStatRow.modelData.label
                    color: Colors.textSubtle

                    font {
                        family: Globals.uiFontFamily
                        pixelSize: Globals.uiBodySize
                    }
                }

                Text {
                    id: idStatValue

                    textFormat: Text.PlainText
                    text: idStatRow.modelData.value
                    color: Colors.text

                    font {
                        family: Globals.uiFontFamily
                        pixelSize: Globals.uiBodySize
                        weight: Font.Medium
                    }
                }
            }
        }

        SectionDivider {
            id: idProfileSeparator

            Layout.fillWidth: true
        }

        SectionLabel {
            id: idProfileLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            text: qsTr("Power profile")
        }

        RowLayout {
            id: idProfileRow

            Layout.fillWidth: true

            spacing: Globals.spacing

            Repeater {
                id: idProfileRepeater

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
            id: idFastSeparator

            Layout.fillWidth: true
            visible: BatteryService.fastChargeSupported
        }

        ColumnLayout {
            id: idFastCharge

            Layout.fillWidth: true

            visible: BatteryService.fastChargeSupported
            spacing: Globals.spacing

            RowLayout {
                id: idFastRow

                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                Text {
                    id: idFastLabel

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: qsTr("Fast charge")
                    color: Colors.text

                    font {
                        family: Globals.uiFontFamily
                        pixelSize: Globals.uiBodySize
                    }
                }

                ToggleSwitch {
                    id: idFastSwitch

                    Layout.alignment: Qt.AlignVCenter

                    checked: BatteryService.fastChargeOn
                    disabled: !BatteryService.chargeWritable
                    accessibleName: qsTr("Fast charge")
                    onToggled: BatteryService.setFastCharge(!BatteryService.fastChargeOn)
                }
            }

            Text {
                id: idFastCaption

                Layout.fillWidth: true

                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                color: Colors.textSubtle
                text: !BatteryService.chargeWritable
                    ? qsTr("Needs a udev rule to be writable; see docs/user/battery.md")
                    : (BatteryService.longLifeActive
                        ? qsTr("Long life mode is on; turning this on switches to fast charging")
                        : qsTr("Faster charging, mostly below 80%"))

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiCaptionSize
                }
            }
        }
    }
}
