pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "weather"
    title: qsTr("Weather")

    SettingsLabel {
        id: idCitySearch

        section: root
        text: qsTr("City")
    }

    SettingsLabel {
        id: idLocationSearch

        section: root
        text: qsTr("Location")
    }

    function matchesLocation(): bool {
        return idCitySearch.shown || idLocationSearch.shown;
    }

    RowLayout {
        Layout.fillWidth: true

        visible: idCitySearch.shown
        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: idCitySearch.text
        }

        UiText {
            elide: Text.ElideRight
            text: WeatherService.locationName
            color: Colors.textSubtle
            font.weight: Font.Medium
        }
    }

    RowLayout {
        Layout.fillWidth: true

        visible: root.matchesLocation()
        spacing: Globals.rowSpacing

        InputField {
            id: idLocationInput

            Layout.fillWidth: true

            placeholder: qsTr("Search city…")
            onAccepted: root.runSearch()
        }

        PillButton {
            text: qsTr("Search")
            accessibleName: qsTr("Search city")
            onClicked: root.runSearch()
        }
    }

    HintText {
        Layout.fillWidth: true

        visible: root.matchesLocation() && WeatherService.searchBusy
        elide: Text.ElideRight
        text: qsTr("Searching…")
    }

    Repeater {
        model: WeatherService.locationResults

        delegate: RowLayout {
            id: idLocationEntryRow

            Layout.fillWidth: true

            required property var modelData
            required property int index

            visible: root.matchesLocation()
            spacing: Globals.rowSpacing

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: idLocationEntryRow.modelData.label
            }

            PillButton {
                text: qsTr("Select")
                accessibleName: qsTr("Use this city")
                onClicked: root.selectEntry(idLocationEntryRow.index)
            }
        }
    }

    HintText {
        Layout.fillWidth: true

        visible: root.matchesLocation() && WeatherService.locationSearched && !WeatherService.searchBusy && WeatherService.locationResults.length === 0
        elide: Text.ElideRight
        text: qsTr("No match")
    }

    function runSearch(): void {
        WeatherService.searchLocations(idLocationInput.text);
    }

    function selectEntry(index: int): void {
        WeatherService.selectLocation(index);
        idLocationInput.input.clear();
    }
}
