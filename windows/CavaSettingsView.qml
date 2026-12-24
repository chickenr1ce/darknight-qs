pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "cava"
    title: qsTr("Cava")

    SettingsLabel {
        id: idStyleSearch

        section: root
        text: qsTr("Style")
    }

    SettingsLabel {
        id: idSensitivitySearch

        section: root
        text: qsTr("Sensitivity")
    }

    SettingsLabel {
        id: idAutoSensitivitySearch

        section: root
        text: qsTr("Auto sensitivity")
    }

    SettingsLabel {
        id: idBarsSearch

        section: root
        text: qsTr("Bars")
    }

    SettingsLabel {
        id: idMaxHeightSearch

        section: root
        text: qsTr("Max height")
    }

    Dropdown {
        Layout.fillWidth: true

        visible: idStyleSearch.shown
        options: CavaService.styleNames
        currentIndex: CavaService.styleMode
        accessibleName: idStyleSearch.text
        onSelected: index => CavaService.setStyleMode(index)
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Globals.hairlineHeight

        visible: !root.filtering
        color: Colors.border
    }

    SettingsSliderRow {
        Layout.fillWidth: true

        visible: idSensitivitySearch.shown
        label: idSensitivitySearch.text
        from: CavaService.minSensitivity
        to: CavaService.maxSensitivity
        stepSize: 50
        value: CavaService.sensitivity
        disabled: CavaService.autoSensitivity
        onMoved: newValue => CavaService.sensitivity = Math.round(newValue)
    }

    RowLayout {
        Layout.fillWidth: true

        visible: idAutoSensitivitySearch.shown
        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: idAutoSensitivitySearch.text
        }

        ToggleSwitch {
            checked: CavaService.autoSensitivity
            accessibleName: idAutoSensitivitySearch.text
            onToggled: CavaService.autoSensitivity = !CavaService.autoSensitivity
        }
    }

    RowLayout {
        Layout.fillWidth: true

        visible: idBarsSearch.shown
        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: idBarsSearch.text
        }

        IconButton {
            glyph: Icons.minus
            accessibleName: qsTr("Fewer bars")
            onClicked: CavaService.barCount = Math.max(CavaService.minBarCount, CavaService.barCount - 1)
        }

        UiText {
            Layout.preferredWidth: idCavaBarsMetrics.width

            horizontalAlignment: Text.AlignHCenter
            text: CavaService.barCount
            color: Colors.textSubtle
            font.weight: Font.Medium
        }

        TextMetrics {
            id: idCavaBarsMetrics

            text: "32"

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
                weight: Font.Medium
            }
        }

        IconButton {
            glyph: Icons.plus
            accessibleName: qsTr("More bars")
            onClicked: CavaService.barCount = Math.min(CavaService.maxBarCount, CavaService.barCount + 1)
        }
    }

    SettingsSliderRow {
        Layout.fillWidth: true

        visible: idMaxHeightSearch.shown
        label: idMaxHeightSearch.text
        from: CavaService.minMaxHeight
        to: CavaService.maxMaxHeight
        stepSize: 1
        value: CavaService.maxHeight
        onMoved: newValue => CavaService.maxHeight = Math.round(newValue)
    }
}
