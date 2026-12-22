import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "keyboard"
    title: qsTr("Keyboard")

    SettingsLabel {
        id: idLayoutSearch

        section: root
        text: qsTr("Keyboard layout")
    }

    SettingsLabel {
        id: idResetSearch

        section: root
        text: qsTr("Use the Hyprland config layout")
    }

    SearchPickerRow {
        id: idLayoutPicker

        Layout.fillWidth: true

        visible: idLayoutSearch.shown
        label: idLayoutSearch.text
        hint: qsTr("Applies to every keyboard at once and stays after a restart.")
        placeholder: qsTr("Search by language or code…")
        accessibleName: qsTr("Choose the keyboard layout")
        value: KeyboardService.currentLabel
        options: KeyboardService.labels
        onSelected: option => KeyboardService.pickLabel(option)
    }

    SettingsActionRow {
        id: idResetRow

        Layout.fillWidth: true

        visible: idLayoutSearch.shown || idResetSearch.shown
        label: idResetSearch.text
        hint: KeyboardService.configLabel
        actionText: qsTr("Reset")
        disabled: !KeyboardService.overridden
        onTriggered: KeyboardService.reset()
    }
}
