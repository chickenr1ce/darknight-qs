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
        title: qsTr("Brightness")
        showBadge: false
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Globals.listSpacing

        SectionLabel {
            Layout.fillWidth: true

            text: qsTr("Screen")
        }

        Slider {
            Layout.fillWidth: true

            visible: BrightnessService.screenAvailable
            from: 0
            to: 1
            stepSize: 0.05
            value: BrightnessService.fraction
            accessibleName: qsTr("Screen brightness")
            onMoved: value => BrightnessService.setFraction(value)
        }

        UiText {
            Layout.fillWidth: true
            visible: !BrightnessService.screenAvailable
            wrapMode: Text.WordWrap
            text: qsTr("No screen backlight found")
            color: Colors.textSubtle
        }

        SectionDivider {
            Layout.fillWidth: true
            visible: BrightnessService.kbdAvailable
        }

        SectionLabel {
            Layout.fillWidth: true

            visible: BrightnessService.kbdAvailable
            text: qsTr("Keyboard")
        }

        Slider {
            Layout.fillWidth: true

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
