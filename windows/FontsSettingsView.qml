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

    SettingsLabel {
        id: idScaleSearch

        section: root
        text: qsTr("Interface scale")
    }

    RowLayout {
        Layout.fillWidth: true

        visible: idScaleSearch.shown
        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            Layout.preferredHeight: idScaleDropdown.triggerHeight

            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: idScaleSearch.text
        }

        Dropdown {
            id: idScaleDropdown

            options: FontService.scales.map(scale => qsTr("%1%").arg(Math.round(scale * 100)))
            currentIndex: FontService.scales.indexOf(Globals.uiScale)
            accessibleName: idScaleSearch.text
            onSelected: index => FontService.setScale(FontService.scales[index])
        }
    }

    HintText {
        Layout.fillWidth: true

        visible: idScaleSearch.shown
        wrapMode: Text.WordWrap
        text: qsTr("Resizes text and controls in panels, menus, notifications, and the lock screen. The bar keeps its size.")
    }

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
