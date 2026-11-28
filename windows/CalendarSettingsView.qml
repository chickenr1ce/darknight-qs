pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    property bool showZones: true

    readonly property bool zonesRelevant: idWorldClockSearch.shown || idZonesSearch.shown

    key: "calendar"
    title: qsTr("Calendar")

    SettingsLabel {
        id: idWorldClockSearch

        section: root
        text: qsTr("World clock")
    }

    SettingsLabel {
        id: idZonesSearch

        section: root
        text: qsTr("Zones")
    }

    SettingsLabel {
        id: idFeedsSearch

        section: root
        text: qsTr("Feeds")
    }

    WorldClockEditor {
        id: idZoneEditor

        Layout.fillWidth: true

        visible: root.showZones && root.zonesRelevant
    }

    Rectangle {
        id: idSectionDivider

        Layout.fillWidth: true
        Layout.preferredHeight: Globals.hairlineHeight

        visible: root.showZones && root.zonesRelevant && idFeedsSearch.shown
        color: Colors.border
    }

    Text {
        id: idSettingsHint

        Layout.fillWidth: true

        visible: idFeedsSearch.shown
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

        visible: idFeedsSearch.shown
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
