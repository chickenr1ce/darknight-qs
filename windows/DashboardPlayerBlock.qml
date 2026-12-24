pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.components
import qs.config
import qs.services

Card {
    id: root

    readonly property MprisPlayer player: MprisPlayers.activePlayer
    readonly property bool hasPlayer: root.player !== null
    readonly property bool playing: root.player?.playbackState === MprisPlaybackState.Playing
    readonly property int loopState: root.player?.loopState ?? MprisLoopState.None
    readonly property bool shuffling: root.player?.shuffle ?? false
    readonly property real position: root.player?.position ?? 0
    readonly property real length: root.player?.length ?? 0
    readonly property real timeLabelWidth: idPlayerTimeMetrics.advanceWidth
    readonly property string artUrl: root.player?.trackArtUrl || ""

    RowLayout {
        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        CoverArtButton {
            source: root.artUrl
            accessibleName: qsTr("Focus Spotify")
            enabled: root.hasPlayer
            onClicked: {
                DashboardService.close();
                HyprlandFocus.focusByTokens(["spotify"]);
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0

            spacing: Globals.listSpacing

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    spacing: 0

                    UiText {
                        id: idPlayerTrack

                        Layout.fillWidth: true

                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: root.player?.trackTitle || qsTr("Nothing playing")
                        font.weight: Font.DemiBold
                    }

                    UiText {
                        id: idPlayerArtist

                        Layout.fillWidth: true

                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: root.player?.trackArtist ?? ""
                        color: Colors.textSubtle
                        font.pixelSize: Globals.uiCaptionSize
                    }
                }

                RowLayout {
                    visible: SpotifyService.hasDevices

                    spacing: Globals.listSpacing

                    Repeater {
                        model: SpotifyService.devices

                        delegate: PillButton {
                            id: idPlayerDeviceChip

                            required property var modelData

                            disabled: modelData.isRestricted
                            subtle: true
                            highlighted: modelData.isActive || modelData.id === SpotifyService.pendingDeviceId
                            maxLabelWidth: Globals.playerDeviceLabelWidth
                            text: modelData.name
                            accessibleName: modelData.name
                            onClicked: SpotifyService.transferTo(modelData.id)
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                UiText {
                    Layout.preferredWidth: root.timeLabelWidth

                    text: MprisPlayers.formatTime(root.position)
                    color: Colors.textSubtle
                    font.pixelSize: Globals.uiCaptionSize
                    font.features: ({ "tnum": 1 })
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.eventDotSize

                    radius: Globals.eventDotSize / 2
                    color: Colors.cardSecondary

                    Rectangle {
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                        }

                        width: parent.width * MprisPlayers.progress
                        height: parent.height

                        radius: parent.radius
                        color: Colors.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.hasPlayer && root.player.canSeek && MprisPlayers.hasProgress
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MprisPlayers.seekTo(mouse.x / width)
                    }
                }

                UiText {
                    Layout.preferredWidth: root.timeLabelWidth

                    horizontalAlignment: Text.AlignRight
                    text: MprisPlayers.formatTime(root.length)
                    color: Colors.textSubtle
                    font.pixelSize: Globals.uiCaptionSize
                    font.features: ({ "tnum": 1 })
                }
            }

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                PillButton {
                    ghost: true
                    subtle: true
                    disabled: !root.player?.shuffleSupported
                    highlighted: root.shuffling
                    icon: Icons.shuffle
                    accessibleName: qsTr("Shuffle")
                    onClicked: MprisPlayers.toggleShuffle()
                }

                Item {
                    Layout.fillWidth: true
                }

                RowLayout {
                    spacing: Globals.rowSpacing

                    PillButton {
                        ghost: true
                        disabled: !MprisPlayers.canPrevious
                        icon: Icons.skipPrevious
                        accessibleName: qsTr("Previous")
                        onClicked: MprisPlayers.previous()
                    }

                    PillButton {
                        ghost: true
                        disabled: !MprisPlayers.canPlayPause
                        highlighted: true
                        icon: root.playing ? Icons.pause : Icons.play
                        accessibleName: root.playing ? qsTr("Pause") : qsTr("Play")
                        onClicked: MprisPlayers.playPause()
                    }

                    PillButton {
                        ghost: true
                        disabled: !MprisPlayers.canNext
                        icon: Icons.skipNext
                        accessibleName: qsTr("Next")
                        onClicked: MprisPlayers.next()
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                PillButton {
                    ghost: true
                    subtle: true
                    disabled: !root.player?.loopSupported
                    highlighted: root.loopState !== MprisLoopState.None
                    icon: root.loopState === MprisLoopState.Track ? Icons.repeatOnce : Icons.repeat
                    accessibleName: qsTr("Repeat")
                    onClicked: MprisPlayers.cycleRepeat()
                }
            }
        }
    }

    TextMetrics {
        id: idPlayerTimeMetrics

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
            features: ({ "tnum": 1 })
        }

        text: "00:00"
    }
}
