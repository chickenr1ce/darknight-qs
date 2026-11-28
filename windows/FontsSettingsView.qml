pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "fonts"
    title: qsTr("Fonts")

    Repeater {
        id: idFontRoles

        model: FontService.roles

        delegate: FontPickerRow {
            id: idFontRole

            Layout.fillWidth: true

            required property var modelData

            visible: idFontRoleSearch.shown
            label: idFontRoleSearch.text
            hint: idFontRole.modelData.hint
            value: FontService.familyFor(idFontRole.modelData.key)
            families: FontService.familiesFor(idFontRole.modelData.key)
            onSelected: family => FontService.setFamily(idFontRole.modelData.key, family)

            SettingsLabel {
                id: idFontRoleSearch

                section: root
                text: idFontRole.modelData.label
            }
        }
    }
}
