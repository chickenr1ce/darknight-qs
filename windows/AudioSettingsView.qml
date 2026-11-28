pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "audio"
    title: qsTr("Audio")

    SettingsLabel {
        id: idOutputsSearch

        section: root
        text: qsTr("Audio outputs")
    }

    SettingsLabel {
        id: idOsdSearch

        section: root
        text: qsTr("Volume OSD")
    }

    SettingsToggleRow {
        id: idVolumeOsdRow

        Layout.fillWidth: true

        visible: idOsdSearch.shown
        label: idOsdSearch.text
        hint: qsTr("Show the volume level on screen when it changes.")
        value: AudioService.osdEnabled
        onToggled: AudioService.setOsdEnabled(!AudioService.osdEnabled)
    }

    Text {
        id: idAudioHint

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: idOutputsSearch.shown
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: qsTr("Choose the outputs the dashboard and the bar show, and set their order.")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Repeater {
        id: idAudioOutputs

        model: AudioService.sinkNodes

        delegate: RowLayout {
            id: idOutputRow

            Layout.fillWidth: true

            required property var modelData
            required property int index

            readonly property string outputLabel: AudioService.rawLabelFor(idOutputRow.modelData)
            readonly property bool outputShown: !AudioService.isHidden(idOutputRow.modelData)

            visible: idOutputsSearch.shown || idOutputNameSearch.shown
            spacing: Globals.rowSpacing

            Text {
                id: idOutputLabel

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter

                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: idOutputRow.outputLabel
                color: Colors.text

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiBodySize
                }
            }

            IconButton {
                id: idOutputMoveUp

                Layout.alignment: Qt.AlignVCenter

                glyph: Icons.chevronUp
                disabled: idOutputRow.index === 0
                accessibleName: qsTr("Move %1 up").arg(idOutputRow.outputLabel)
                onClicked: AudioService.moveOutput(idOutputRow.modelData, -1)
            }

            IconButton {
                id: idOutputMoveDown

                Layout.alignment: Qt.AlignVCenter

                glyph: Icons.chevronDown
                disabled: idOutputRow.index === AudioService.sinkNodes.length - 1
                accessibleName: qsTr("Move %1 down").arg(idOutputRow.outputLabel)
                onClicked: AudioService.moveOutput(idOutputRow.modelData, 1)
            }

            ToggleSwitch {
                id: idOutputShownSwitch

                Layout.alignment: Qt.AlignVCenter

                checked: idOutputRow.outputShown
                accessibleName: qsTr("Show %1 in dashboard").arg(idOutputRow.outputLabel)
                onToggled: AudioService.setHidden(idOutputRow.modelData, idOutputRow.outputShown)
            }

            SettingsLabel {
                id: idOutputNameSearch

                section: root
                text: idOutputRow.outputLabel
            }
        }
    }

    Text {
        id: idAudioEmpty

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: idOutputsSearch.shown && AudioService.sinkNodes.length === 0

        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: qsTr("No audio outputs detected")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiBodySize
        }
    }
}
