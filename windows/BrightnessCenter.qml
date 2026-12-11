pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

PanelShell {
    id: root

    panel: BrightnessService.panelState
    geometryName: "brightness.panel"
    panelWidth: Globals.centerWidth

    PanelHeader {
        id: idBrightnessHeader

        title: qsTr("Brightness")
        showBadge: false
    }

    ColumnLayout {
        id: idBrightnessBody

        Layout.fillWidth: true
        spacing: Globals.listSpacing

        SectionLabel {
            id: idScreenLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            text: qsTr("Screen")
        }

        Slider {
            id: idScreenSlider

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            visible: BrightnessService.screenAvailable
            from: 0
            to: 1
            stepSize: 0.05
            value: BrightnessService.fraction
            accessibleName: qsTr("Screen brightness")
            onMoved: value => BrightnessService.setFraction(value)
        }

        Text {
            id: idScreenEmpty

            Layout.fillWidth: true
            visible: !BrightnessService.screenAvailable
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: qsTr("No screen backlight found")
            color: Colors.textSubtle

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        SectionDivider {
            id: idKbdSeparator

            Layout.fillWidth: true
            visible: BrightnessService.kbdAvailable
        }

        SectionLabel {
            id: idKbdLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            visible: BrightnessService.kbdAvailable
            text: qsTr("Keyboard")
        }

        Slider {
            id: idKbdSlider

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            visible: BrightnessService.kbdAvailable
            from: 0
            to: Math.max(1, BrightnessService.kbdMax)
            stepSize: 1
            value: BrightnessService.kbdLevel
            accessibleName: qsTr("Keyboard brightness")
            onMoved: value => BrightnessService.setKbdLevel(Math.round(value))
        }
    }
}
