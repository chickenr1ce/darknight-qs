pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

Card {
    id: root

    ColumnLayout {
        Layout.fillWidth: true

        spacing: Globals.listSpacing

        Repeater {
            model: [qsTr("CPU"), qsTr("GPU"), qsTr("RAM")]

            delegate: RowLayout {
                id: idUsageRow

                Layout.fillWidth: true

                required property string modelData
                required property int index

                readonly property real percent: index === 0 ? SystemMonitor.cpuUsagePercent : (index === 1 ? SystemMonitor.gpuUsagePercent : SystemMonitor.ramUsagePercent)
                readonly property real tempC: index === 0 ? SystemMonitor.cpuTempC : (index === 1 ? SystemMonitor.gpuTempC : 0)
                readonly property string detail: index === 2 ? SystemMonitor.ramUsedText : (idUsageRow.tempC > 0 ? Math.round(idUsageRow.tempC) + "°C" : "")

                spacing: Globals.rowSpacing

                UiText {
                    id: idUsageLabel

                    Layout.preferredWidth: Globals.agendaTimeWidth

                    elide: Text.ElideRight
                    text: idUsageRow.modelData
                    color: Colors.textSubtle
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.eventDotSize

                    radius: Globals.eventDotSize / 2
                    color: Colors.cardSecondary

                    Rectangle {
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                        }

                        width: parent.width * idUsageRow.percent / 100
                        height: parent.height

                        radius: parent.radius
                        color: Colors.accent
                    }
                }

                UiText {
                    Layout.preferredWidth: Globals.usageDetailWidth

                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: idUsageRow.detail
                    color: idUsageRow.tempC >= 85 ? Colors.danger : (idUsageRow.tempC >= 75 ? Colors.warning : Colors.textSubtle)
                    font.pixelSize: Globals.uiCaptionSize
                    font.features: ({ "tnum": 1 })
                }

                UiText {
                    id: idUsageValue

                    Layout.preferredWidth: Globals.volumeValueWidth

                    horizontalAlignment: Text.AlignRight
                    text: Math.round(idUsageRow.percent) + "%"

                    font {
                        pixelSize: Globals.uiCaptionSize
                        weight: Font.Medium
                        features: ({ "tnum": 1 })
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Globals.hairlineHeight

            color: Colors.border
        }

        RowLayout {
            Layout.fillWidth: true

            spacing: Globals.rowSpacing

            Rectangle {
                Layout.preferredWidth: Globals.eventDotSize
                Layout.preferredHeight: Globals.eventDotSize

                radius: Globals.eventDotSize / 2
                color: Colors.accent
            }

            UiText {
                text: qsTr("NET")
                color: Colors.textSubtle
            }

            Item {
                Layout.fillWidth: true
            }

            UiText {
                text: "↓ " + SystemMonitor.netRxText

                font {
                    pixelSize: Globals.uiCaptionSize
                    weight: Font.Medium
                    features: ({ "tnum": 1 })
                }
            }

            UiText {
                text: "↑ " + SystemMonitor.netTxText

                font {
                    pixelSize: Globals.uiCaptionSize
                    weight: Font.Medium
                    features: ({ "tnum": 1 })
                }
            }
        }
    }
}
