pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.components
import qs.config
import qs.services

// Shared volume row: optional mute button, slider, and reserved-width percent.
// Driven by a PwNode; a null node or null audio stays laid out with the
// controls disabled, so a row never reflows as the graph reconnects.
// `trailingMute` moves the mute button after the value, and `dimmed` greys the
// slider without disabling it, for a muted stream that stays adjustable.
RowLayout {
    id: root

    property PwNode node: null
    property bool showMute: true
    property bool micGlyphs: false
    property bool trailingMute: false
    property bool dimmed: false
    property string accessibleName: ""

    readonly property var audioNode: root.node?.audio ?? null
    readonly property bool hasAudio: root.audioNode !== null
    readonly property int percent: AudioService.percentForVolume(AudioService.levelOf(root.node))
    readonly property string muteGlyph: AudioService.volumeGlyph(root.audioNode, root.micGlyphs)
    readonly property string muteAccessibleName: root.accessibleName === "" ? qsTr("Toggle mute")
        : qsTr("Mute") + " " + root.accessibleName
    readonly property real muteSlotWidth: Math.max(Globals.uiBodySize, idMuteGlyphs.widest) + 2 * Globals.iconButtonPadding
    // The slider track, inset by the handle radius, so a meter can line up with it.
    readonly property real trackX: idVolumeSlider.x + idVolumeSlider.handleRadius
    readonly property real trackWidth: Math.max(0, idVolumeSlider.width - 2 * idVolumeSlider.handleRadius)

    spacing: Globals.rowSpacing

    IconButton {
        Layout.preferredWidth: root.muteSlotWidth

        visible: root.showMute && !root.trailingMute
        disabled: !root.hasAudio
        glyph: root.muteGlyph
        accessibleName: root.muteAccessibleName
        onClicked: AudioService.toggleMute(root.node)
    }

    Slider {
        id: idVolumeSlider

        Layout.fillWidth: true

        from: 0
        to: 100
        stepSize: 1
        value: root.percent
        disabled: !root.hasAudio
        dimmed: root.dimmed
        accessibleName: root.accessibleName
        onMoved: value => AudioService.setVolume(root.node, value)
    }

    UiText {
        Layout.preferredWidth: Globals.volumeValueWidth

        horizontalAlignment: Text.AlignRight
        text: AudioService.percentText(AudioService.levelOf(root.node)) + "%"
        color: Colors.textSubtle

        font {
            pixelSize: Globals.uiCaptionSize
            weight: Font.Medium
            features: ({ "tnum": 1 })
        }
    }

    IconButton {
        Layout.preferredWidth: root.muteSlotWidth

        visible: root.showMute && root.trailingMute
        disabled: !root.hasAudio
        glyph: root.muteGlyph
        accessibleName: root.muteAccessibleName
        onClicked: AudioService.toggleMute(root.node)
    }

    WidestText {
        id: idMuteGlyphs

        texts: root.micGlyphs ? [Icons.mic, Icons.micOff] : [Icons.volumeHigh, Icons.volumeMute, Icons.volumeOff]

        font {
            family: Globals.iconFontFamily
            pixelSize: Globals.uiBodySize
        }
    }
}
