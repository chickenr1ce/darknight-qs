import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    moduleKey: "audio"
    service: AudioService

    readonly property PwNode defaultSink: Pipewire.defaultAudioSink
    readonly property int swapAnimMs: Globals.reducedMotion ? 0 : Globals.hoverMs
    readonly property string currentOutputName: root.defaultSink ? AudioService.rawLabelFor(root.defaultSink) : qsTr("No output")

    readonly property var audioNode: root.defaultSink ? (root.defaultSink.audio ?? null) : null
    readonly property string volumeGlyph: AudioService.volumeGlyph(root.audioNode)
    readonly property string volumeText: root.audioNode === null ? "" : AudioService.percentText(AudioService.levelOf(root.defaultSink)) + "%"

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton)
            root.togglePanel();
        else
            cycleAudioSink();
    }

    onWheelMoved: wheel => {
        if (wheel.angleDelta.y === 0)
            return;
        AudioService.stepVolume(root.defaultSink, wheel.angleDelta.y > 0 ? 1 : -1);
    }

    onVolumeTextChanged: idAudioLabelSwapAnimation.restart()

    function cycleAudioSink(): void {
        const sinks = AudioService.sinks;
        const nextIndex = AudioService.nextSinkIndex(sinks);
        if (nextIndex < 0)
            return;
        const next = sinks[nextIndex];
        AudioService.setDefaultSink(next.node);
        if (!idAudioNotifyProcess.running) {
            idAudioNotifyProcess.command = ["notify-send", "Audio Switched", `Output: ${next.label}`];
            idAudioNotifyProcess.running = true;
        }
    }

    BarReadout {
        id: idAudioLabel

        glyph: root.volumeGlyph
        text: root.volumeText
    }

    PwObjectTracker {
        objects: [root.defaultSink]
    }

    ParallelAnimation {
        id: idAudioLabelSwapAnimation

        NumberAnimation {
            target: idAudioLabel
            property: "opacity"
            from: 0
            to: 1
            duration: root.swapAnimMs
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: idAudioLabel
            property: "scale"
            from: 0.93
            to: 1
            duration: root.swapAnimMs
            easing.type: Easing.OutCubic
        }
    }

    BarTooltip {
        module: root
        text: root.currentOutputName
        animateSwap: true
    }

    Process {
        id: idAudioNotifyProcess
    }
}
