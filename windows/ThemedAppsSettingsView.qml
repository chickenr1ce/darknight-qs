pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "themed-apps"
    title: qsTr("Themed apps")

    Repeater {
        id: idThemedAppRows

        model: ThemeService.themeTargets

        delegate: SettingsToggleRow {
            id: idThemedApp

            Layout.fillWidth: true

            required property var modelData

            visible: idThemedAppSearch.shown
            label: idThemedAppSearch.text
            value: ThemeService.isThemeTargetEnabled(idThemedApp.modelData.key)
            onToggled: ThemeService.setThemeTargetEnabled(idThemedApp.modelData.key, !value)

            SettingsLabel {
                id: idThemedAppSearch

                section: root
                text: idThemedApp.modelData.title
            }
        }
    }
}
