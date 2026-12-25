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
        model: FontService.roles

        delegate: SearchPickerRow {
            id: idFontRole

            Layout.fillWidth: true

            required property var modelData

            visible: idFontRoleSearch.shown
            label: idFontRoleSearch.text
            hint: idFontRole.modelData.hint
            value: FontService.familyFor(idFontRole.modelData.key)
            placeholder: qsTr("Search fonts…")
            accessibleName: qsTr("Choose %1 font").arg(idFontRoleSearch.text)
            options: FontService.familiesFor(idFontRole.modelData.key)
            onExpandedChanged: {
                if (idFontRole.expanded)
                    FontService.refresh();
            }
            onSelected: family => FontService.setFamily(idFontRole.modelData.key, family)

            SettingsLabel {
                id: idFontRoleSearch

                section: root
                text: idFontRole.modelData.label
            }
        }
    }
}
