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
        Layout.fillWidth: true

        visible: idOsdSearch.shown
        label: idOsdSearch.text
        hint: qsTr("Show the volume level on screen when it changes.")
        value: AudioService.osdEnabled
        onToggled: AudioService.setOsdEnabled(!AudioService.osdEnabled)
    }

    HintText {
        Layout.fillWidth: true

        visible: idOutputsSearch.shown
        wrapMode: Text.WordWrap
        text: qsTr("Choose the outputs the dashboard and the bar show, and set their order.")
    }

    Repeater {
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

            UiText {
                id: idOutputLabel

                Layout.fillWidth: true

                elide: Text.ElideRight
                text: idOutputRow.outputLabel
            }

            IconButton {
                glyph: Icons.chevronUp
                disabled: idOutputRow.index === 0
                accessibleName: qsTr("Move %1 up").arg(idOutputRow.outputLabel)
                onClicked: AudioService.moveOutput(idOutputRow.modelData, -1)
            }

            IconButton {
                glyph: Icons.chevronDown
                disabled: idOutputRow.index === AudioService.sinkNodes.length - 1
                accessibleName: qsTr("Move %1 down").arg(idOutputRow.outputLabel)
                onClicked: AudioService.moveOutput(idOutputRow.modelData, 1)
            }

            ToggleSwitch {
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

    UiText {
        Layout.fillWidth: true

        visible: idOutputsSearch.shown && AudioService.sinkNodes.length === 0

        wrapMode: Text.WordWrap
        text: qsTr("No audio outputs detected")
        color: Colors.textSubtle
    }
}
