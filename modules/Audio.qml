import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    property bool tooltipArmed: false

    moduleKey: "audio"
    service: AudioService

    readonly property PwNode defaultSink: Pipewire.defaultAudioSink
    readonly property bool tooltipShown: root.isHovered && root.tooltipArmed && !AudioService.panelState.visible && !BarLayoutService.dragging
    readonly property int tooltipAnimMs: Globals.reducedMotion ? 0 : Globals.hoverMs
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

    onIsHoveredChanged: {
        idAudioTooltipDelayTimer.stop();
        root.tooltipArmed = false;
        if (root.isHovered)
            idAudioTooltipDelayTimer.start();
    }

    onCurrentOutputNameChanged: idTipSwapAnimation.restart()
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

    Timer {
        id: idAudioTooltipDelayTimer

        interval: Globals.tooltipDelayMs
        onTriggered: root.tooltipArmed = true
    }

    ParallelAnimation {
        id: idAudioLabelSwapAnimation

        NumberAnimation {
            target: idAudioLabel
            property: "opacity"
            from: 0
            to: 1
            duration: root.tooltipAnimMs
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: idAudioLabel
            property: "scale"
            from: 0.93
            to: 1
            duration: root.tooltipAnimMs
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: idTipSwapAnimation

        NumberAnimation {
            target: idAudioTooltipText
            property: "opacity"
            from: 0
            to: 1
            duration: root.tooltipAnimMs
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: idAudioTooltipSlider
            property: "y"
            from: 8
            to: 0
            duration: root.tooltipAnimMs
            easing.type: Easing.OutCubic
        }
    }

    PopupWindow {
        id: idAudioTooltip

        visible: root.tooltipShown
        implicitWidth: idAudioTooltipText.implicitWidth + 2 * Globals.pillHPadding
        implicitHeight: idAudioTooltipText.implicitHeight + 2 * Globals.pillVPadding
        color: "transparent"

        mask: Region {
            width: 0
            height: 0
        }

        anchor {
            item: root
            edges: Edges.Bottom | Edges.Left
            gravity: Edges.Bottom | Edges.Right
            adjustment: PopupAdjustment.Slide
            rect {
                x: root.width / 2 - idAudioTooltip.implicitWidth / 2
                y: root.height + Globals.panelTopGap
                width: idAudioTooltip.implicitWidth
                height: 1
            }
        }

        Item {
            anchors.fill: parent
            opacity: root.tooltipShown ? 1 : 0

            transform: Translate {
                y: root.tooltipShown ? 0 : 4

                Behavior on y {
                    NumberAnimation {
                        duration: root.tooltipAnimMs
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: root.tooltipAnimMs
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Globals.radius
                color: Colors.panel
                border.width: Globals.hairlineHeight
                border.color: Colors.panelBorder
            }

            Item {
                id: idAudioTooltipSlider

                width: parent.width
                height: parent.height

                UiText {
                    id: idAudioTooltipText

                    anchors.centerIn: parent
                    text: root.currentOutputName
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Process {
        id: idAudioNotifyProcess
    }
}
