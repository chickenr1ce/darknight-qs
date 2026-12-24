pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

PanelShell {
    id: root

    panel: PowerService.panelState
    geometryName: "power.panel"

    PowerKeys {
        id: idPowerKeys

        active: root.panelVisible
    }

    PanelHeader {
        id: idPowerHeader

        title: qsTr("Power")
        showBadge: false
    }

    UiText {
        Layout.fillWidth: true
        Layout.minimumHeight: idPowerHostMetrics.height

        elide: Text.ElideRight
        maximumLineCount: 1
        text: PowerService.headerSub
        color: Colors.textSubtle
        font.pixelSize: Globals.uiCaptionSize
    }

    TextMetrics {
        id: idPowerHostMetrics

        text: "Mq"

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    ColumnLayout {
        Layout.fillWidth: true

        spacing: 0

        Repeater {
            id: idPowerRepeater

            model: PowerService.actions

            delegate: PowerActionRow {
                Layout.fillWidth: true
                Layout.preferredHeight: implicitHeight

                required property var modelData
                required property int index

                label: modelData.label
                glyph: modelData.glyph
                hint: modelData.hint
                armed: PowerService.isArmed(modelData.id)
                separator: index < PowerService.actions.length - 1

                onActivated: PowerService.arm(modelData.id)
            }
        }
    }

    RowLayout {
        id: idPowerFooter

        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        UiText {
            id: idPowerQuestion

            Layout.fillWidth: true

            elide: Text.ElideRight
            text: PowerService.question
            color: Colors.textSubtle

            onTextChanged: idQuestionSwap.restart()
        }

        PillButton {
            id: idPowerCancel

            disabled: PowerService.armedAction === ""
            text: qsTr("Cancel")
            onClicked: PowerService.cancel()
        }

        PillButton {
            id: idPowerConfirm

            disabled: PowerService.armedAction === ""
            highlighted: PowerService.armedAction !== ""
            text: qsTr("Confirm")
            onClicked: PowerService.confirmArmed()
        }

        SequentialAnimation {
            id: idQuestionSwap

            NumberAnimation {
                target: idPowerQuestion
                property: "opacity"
                to: 0
                duration: Math.round(Globals.hoverMs / 2)
                easing.type: Easing.OutQuad
            }

            NumberAnimation {
                target: idPowerQuestion
                property: "opacity"
                to: 1
                duration: Math.round(Globals.hoverMs / 2)
                easing.type: Easing.OutQuad
            }
        }
    }
}
