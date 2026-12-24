pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Pipewire
import qs.components
import qs.services

// Volume readout, raised by PipeWire property changes from any source (bar
// wheel, media keys, wpctl, pavucontrol) rather than the volume IPC, so it never
// depends on a caller going through this shell. The screen is captured when it
// is raised and held while up, so a focus change mid-display does not move it.
OsdWindow {
    id: root

    readonly property var audioNode: AudioService.defaultSink?.audio ?? null

    muted: root.audioNode !== null && root.audioNode.muted
    glyph: AudioService.volumeGlyph(root.audioNode)
    fraction: AudioService.volumeFraction(AudioService.levelOf(AudioService.defaultSink))
    percentText: AudioService.percentText(AudioService.levelOf(AudioService.defaultSink)) + "%"
    widestPercent: "150%"

    onRaising: root.screen = MonitorService.focusedScreen()
    onAudioNodeChanged: root.arm()

    Connections {
        target: root.audioNode

        function onVolumesChanged(): void {
            root.handleAudioChange();
        }

        function onMutedChanged(): void {
            root.handleAudioChange();
        }
    }

    PwObjectTracker {
        objects: AudioService.defaultSink ? [AudioService.defaultSink] : []
    }

    Connections {
        target: AudioService

        function onOsdEnabledChanged(): void {
            if (!AudioService.osdEnabled)
                root.hide();
        }
    }

    function handleAudioChange(): void {
        if (AudioService.osdEnabled)
            root.notice();
    }
}
