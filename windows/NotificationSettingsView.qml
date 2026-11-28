pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "notifications"
    title: qsTr("Notifications")

    SettingsLabel {
        id: idDndSearch

        section: root
        text: qsTr("Do not disturb")
    }

    SettingsLabel {
        id: idDndAliasSearch

        section: root
        text: qsTr("DND")
    }

    SettingsToggleRow {
        id: idDndRow

        Layout.fillWidth: true

        visible: idDndSearch.shown || idDndAliasSearch.shown
        label: idDndSearch.text
        hint: qsTr("Mirrors the notification center; toasts stay quiet while on.")
        value: NotificationServer.dndEnabled
        onToggled: NotificationServer.toggleDnd()
    }
}
