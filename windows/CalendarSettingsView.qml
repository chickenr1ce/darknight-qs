pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

ColumnLayout {
    id: root

    property string filter: ""
    property bool showZones: true

    readonly property bool zonesRelevant: SettingsFilter.matches(root.filter, qsTr("World clock"))
        || SettingsFilter.matches(root.filter, qsTr("Zones"))
    readonly property bool feedsRelevant: SettingsFilter.matches(root.filter, qsTr("Feeds"))

    spacing: Globals.spacing

    WorldClockEditor {
        id: idZoneEditor

        Layout.fillWidth: true

        visible: root.showZones && root.zonesRelevant
    }

    Rectangle {
        id: idSectionDivider

        Layout.fillWidth: true
        Layout.preferredHeight: Globals.hairlineHeight

        visible: root.showZones && root.zonesRelevant && root.feedsRelevant
        color: Colors.border
    }

    Text {
        id: idSettingsHint

        Layout.fillWidth: true

        visible: root.feedsRelevant
        textFormat: Text.PlainText
        text: qsTr("Unticking a calendar repolls without it.")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Column {
        id: idSettingsList

        Layout.fillWidth: true

        visible: root.feedsRelevant
        spacing: Globals.listSpacing

        Repeater {
            model: CalendarService.eventCalendars

            RowLayout {
                required property string modelData

                width: idSettingsList.width

                spacing: Globals.rowSpacing

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: modelData
                    color: Colors.text

                    font {
                        family: Globals.uiFontFamily
                        pixelSize: Globals.uiBodySize
                    }
                }

                ToggleSwitch {
                    Layout.alignment: Qt.AlignVCenter

                    checked: !CalendarService.hiddenCalendars.includes(modelData)
                    accessibleName: qsTr("Show %1").arg(modelData)
                    onToggled: CalendarService.setCalendarHidden(modelData, checked)
                }
            }
        }
    }
}
