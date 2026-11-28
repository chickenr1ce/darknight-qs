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
        id: idCavaStyleDropdown

        Layout.fillWidth: true

        visible: idStyleSearch.shown
        options: CavaService.styleNames
        currentIndex: CavaService.styleMode
        accessibleName: idStyleSearch.text
        onSelected: index => CavaService.setStyleMode(index)
    }

    Rectangle {
        id: idCavaSectionDivider

        Layout.fillWidth: true
        Layout.preferredHeight: Globals.hairlineHeight

        visible: !root.filtering
        color: Colors.border
    }

    SettingsSliderRow {
        id: idCavaSensitivityRow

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
        id: idCavaAutoRow

        Layout.fillWidth: true

        visible: idAutoSensitivitySearch.shown
        spacing: Globals.rowSpacing

        Text {
            id: idCavaAutoLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: idAutoSensitivitySearch.text
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        ToggleSwitch {
            id: idCavaAutoSwitch

            Layout.alignment: Qt.AlignVCenter

            checked: CavaService.autoSensitivity
            accessibleName: idAutoSensitivitySearch.text
            onToggled: CavaService.autoSensitivity = !CavaService.autoSensitivity
        }
    }

    RowLayout {
        id: idCavaBarsRow

        Layout.fillWidth: true

        visible: idBarsSearch.shown
        spacing: Globals.rowSpacing

        Text {
            id: idCavaBarsLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: idBarsSearch.text
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        IconButton {
            id: idCavaBarsMinus

            Layout.alignment: Qt.AlignVCenter

            glyph: Icons.minus
            accessibleName: qsTr("Fewer bars")
            onClicked: CavaService.barCount = Math.max(CavaService.minBarCount, CavaService.barCount - 1)
        }

        Text {
            id: idCavaBarsValue

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: idCavaBarsMetrics.width

            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: CavaService.barCount
            color: Colors.textSubtle

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
                weight: Font.Medium
            }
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
            id: idCavaBarsPlus

            Layout.alignment: Qt.AlignVCenter

            glyph: Icons.plus
            accessibleName: qsTr("More bars")
            onClicked: CavaService.barCount = Math.min(CavaService.maxBarCount, CavaService.barCount + 1)
        }
    }

    SettingsSliderRow {
        id: idCavaMaxHeightRow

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
