pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "dashboard"
    title: qsTr("Dashboard")

    SettingsLabel {
        id: idSeamSearch

        section: root
        text: qsTr("Seam radius")
    }

    SettingsSliderRow {
        id: idJunctionRadiusRow

        Layout.fillWidth: true

        visible: idSeamSearch.shown
        label: idSeamSearch.text
        hint: qsTr("Softens the inside corners where the dashboard meets the bar; 0 leaves them sharp.")
        from: 0
        to: Globals.junctionRadiusMax
        stepSize: 1
        value: DashboardService.junctionRadius
        onMoved: newValue => DashboardService.setJunctionRadius(newValue)
    }
}
