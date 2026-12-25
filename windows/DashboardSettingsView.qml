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

    SettingsLabel {
        id: idCardSearch

        section: root
        text: qsTr("Dashboard card")
    }

    SettingsDropdownRow {
        Layout.fillWidth: true

        visible: idCardSearch.shown
        label: idCardSearch.text
        options: DashboardService.cards.map(card => card.title)
        currentIndex: DashboardService.cards.findIndex(card => card.key === DashboardService.cardKey)
        onSelected: index => DashboardService.setCard(DashboardService.cards[index].key)
    }

    HintText {
        Layout.fillWidth: true

        visible: idCardSearch.shown
        wrapMode: Text.WordWrap
        text: qsTr("Fills the bottom right of the dashboard. Right-clicking the card switches it too.")
    }

    SettingsSliderRow {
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
