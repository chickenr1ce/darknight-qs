pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "layout"
    title: qsTr("Layout")

    SettingsLabel {
        id: idBarVisibilitySearch

        section: root
        text: qsTr("Bar visibility")
    }

    SettingsLabel {
        id: idResetSearch

        section: root
        text: qsTr("Reset bar order")
    }

    Repeater {
        id: idModuleRows

        model: BarVisibilityService.modules

        delegate: SettingsToggleRow {
            id: idModuleRow

            Layout.fillWidth: true

            required property var modelData

            visible: BarVisibilityService.isAvailable(idModuleRow.modelData.key) && (idBarVisibilitySearch.shown || idModuleSearch.shown)
            label: idModuleSearch.text
            value: BarVisibilityService.isVisible(idModuleRow.modelData.key)
            onToggled: BarVisibilityService.setVisible(idModuleRow.modelData.key, !value)

            SettingsLabel {
                id: idModuleSearch

                section: root
                text: idModuleRow.modelData.title
            }
        }
    }

    RowLayout {
        id: idResetRow

        Layout.fillWidth: true

        visible: idBarVisibilitySearch.shown || idResetSearch.shown
        spacing: Globals.rowSpacing

        Text {
            id: idResetLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: idResetSearch.text
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        PillButton {
            id: idResetButton

            Layout.alignment: Qt.AlignVCenter

            text: qsTr("Reset")
            accessibleName: idResetSearch.text
            disabled: BarLayoutService.isDefaultOrder
            onClicked: BarLayoutService.reset()
        }
    }

    Repeater {
        id: idMarginRows

        model: BarMarginService.rows

        delegate: SettingsSliderRow {
            id: idMarginRow

            Layout.fillWidth: true

            required property var modelData

            visible: idMarginSearch.shown
            label: idMarginSearch.text
            hint: idMarginRow.modelData.hint
            from: 0
            to: idMarginRow.modelData.max
            stepSize: 1
            value: BarMarginService.valueFor(idMarginRow.modelData.key)
            onMoved: newValue => BarMarginService.setMargin(idMarginRow.modelData.key, newValue)

            SettingsLabel {
                id: idMarginSearch

                section: root
                text: idMarginRow.modelData.label
            }
        }
    }
}
