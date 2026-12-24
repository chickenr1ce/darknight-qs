pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

Card {
    id: root

    readonly property real sinkGlyphWidth: Math.max(idSinkGlyphHighMetrics.advanceWidth, idSinkGlyphMuteMetrics.advanceWidth)

    ColumnLayout {
        Layout.fillWidth: true

        spacing: Globals.listSpacing

        Repeater {
            model: AudioService.sinks

            delegate: RowLayout {
                id: idSinkRow

                Layout.fillWidth: true

                required property var modelData

                readonly property var sinkNode: modelData.node
                readonly property var sinkAudio: idSinkRow.sinkNode ? idSinkRow.sinkNode.audio : null
                readonly property bool sinkMuted: Boolean(idSinkRow.sinkAudio) && idSinkRow.sinkAudio.muted

                spacing: Globals.rowSpacing

                Icon {
                    Layout.preferredWidth: root.sinkGlyphWidth

                    text: idSinkRow.sinkMuted ? Icons.volumeMute : Icons.volumeHigh
                    size: Globals.uiBodySize
                    color: Colors.textSubtle
                }

                UiText {
                    Layout.preferredWidth: Globals.volumeLabelWidth

                    elide: Text.ElideRight
                    text: idSinkRow.modelData.label
                    color: idSinkRow.modelData.isDefault ? Colors.text : Colors.textSubtle
                }

                VolumeControl {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    node: idSinkRow.sinkNode
                    showMute: false
                    accessibleName: idSinkRow.modelData.label
                }
            }
        }

        UiText {
            Layout.fillWidth: true

            visible: AudioService.sinks.length === 0

            elide: Text.ElideRight
            text: qsTr("No outputs")
            color: Colors.textSubtle
        }
    }

    TextMetrics {
        id: idSinkGlyphHighMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.uiBodySize
        text: Icons.volumeHigh
    }

    TextMetrics {
        id: idSinkGlyphMuteMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.uiBodySize
        text: Icons.volumeMute
    }
}
