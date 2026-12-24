pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.components
import qs.config
import qs.dev
import qs.services

PanelShell {
    id: root

    readonly property string defaultSinkKey: AudioService.defaultSink ? AudioService.keyFor(AudioService.defaultSink) : ""
    readonly property string defaultSourceKey: AudioService.defaultSource ? AudioService.keyFor(AudioService.defaultSource) : ""
    readonly property string inputUsageText: {
        const names = AudioService.captureAppNames(idInputLinks.linkGroups);
        return names.length === 0 ? "" : qsTr("In use by %1").arg(names.join(", "));
    }
    readonly property string streamCountText: {
        const count = AudioService.appStreams.length;
        return count === 0 ? "" : count === 1 ? qsTr("1 stream") : qsTr("%1 streams").arg(count);
    }
    readonly property real appsFixedHeight: Array.from(idAudioBody.children)
        .filter(child => child !== idAppsSlot && child.visible)
        .reduce((total, child) => total + child.implicitHeight + idAudioBody.spacing, 0)
    readonly property int appsScrollMax: Math.max(0,
        Globals.centerMaxHeight - 2 * Globals.panelPadding
        - idAudioHeader.implicitHeight - Globals.spacing - root.appsFixedHeight)

    panel: AudioService.panelState
    geometryName: "audio.panel"
    panelWidth: Globals.centerWidth

    Component.onCompleted: DevGeometry.register("audio.card", idAudioBody)
    Component.onDestruction: DevGeometry.unregister("audio.card")

    PanelHeader {
        id: idAudioHeader

        title: qsTr("Sound")
        showBadge: false

        IconButton {
            glyph: Icons.openExternal
            accessibleName: qsTr("Open pavucontrol")
            onClicked: {
                Quickshell.execDetached(["pavucontrol"]);
                AudioService.panelState.closeFromOutside();
            }
        }
    }

    ColumnLayout {
        id: idAudioBody

        Layout.fillWidth: true

        spacing: Globals.listSpacing

        SectionLabel {
            id: idOutputLabel

            Layout.fillWidth: true

            text: qsTr("Output")
        }

        Dropdown {
            Layout.fillWidth: true

            options: AudioService.sinks.map(entry => entry.label)
            currentIndex: AudioService.indexOfKey(AudioService.sinks, root.defaultSinkKey)
            accessibleName: qsTr("Output device")
            onSelected: index => {
                const entry = AudioService.sinks[index];
                if (entry)
                    AudioService.setDefaultSink(entry.node);
            }
        }

        VolumeControl {
            Layout.fillWidth: true
            Layout.minimumWidth: 0

            node: AudioService.defaultSink
            trailingMute: true
            accessibleName: qsTr("Output volume")
        }

        SectionDivider {
            Layout.fillWidth: true
        }

        RowLayout {
            id: idInputHeader

            Layout.fillWidth: true

            spacing: Globals.rowSpacing

            SectionLabel {
                id: idInputLabel

                Layout.fillWidth: true

                text: qsTr("Input")
            }

            UiText {
                Layout.maximumWidth: Math.max(0, idInputHeader.width - idInputLabel.implicitWidth - Globals.rowSpacing)

                elide: Text.ElideRight
                text: root.inputUsageText
                color: Colors.textSubtle
                font.pixelSize: Globals.uiCaptionSize
            }
        }

        Dropdown {
            Layout.fillWidth: true

            options: AudioService.sources.map(entry => entry.label)
            currentIndex: AudioService.indexOfKey(AudioService.sources, root.defaultSourceKey)
            accessibleName: qsTr("Input device")
            onSelected: index => {
                const entry = AudioService.sources[index];
                if (entry)
                    AudioService.setDefaultSource(entry.node);
            }
        }

        VolumeControl {
            id: idInputVolume

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            node: AudioService.defaultSource
            micGlyphs: true
            trailingMute: true
            accessibleName: qsTr("Input volume")
        }

        Item {
            Layout.fillWidth: true

            implicitHeight: Globals.meterHeight

            Rectangle {
                id: idInputMeterTrack

                x: idInputVolume.x + idInputVolume.trackX
                y: 0
                width: idInputVolume.trackWidth
                height: Globals.meterHeight

                radius: Globals.pillRadius
                color: Colors.border

                Rectangle {
                    width: parent.width * Math.min(1, Math.max(0, idInputPeak.peak || 0))
                    height: parent.height

                    radius: parent.radius
                    color: Colors.accent
                }
            }
        }

        SectionDivider {
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true

            spacing: Globals.rowSpacing

            SectionLabel {
                Layout.fillWidth: true

                text: qsTr("Apps")
            }

            UiText {
                text: root.streamCountText
                color: Colors.textSubtle
                font.pixelSize: Globals.uiCaptionSize
            }
        }

        ScrollArea {
            id: idAppsSlot

            Layout.fillWidth: true
            Layout.maximumHeight: root.appsScrollMax

            maxHeight: root.appsScrollMax

            Column {
                id: idAppsColumn

                width: idAppsSlot.bodyWidth

                spacing: Globals.listSpacing

                Repeater {
                    model: AudioService.appStreams

                    RowLayout {
                        id: idStreamRow

                        required property var modelData

                        readonly property string appName: AudioService.appName(idStreamRow.modelData)
                        readonly property bool muted: idStreamRow.modelData.audio?.muted ?? false

                        width: idAppsColumn.width
                        spacing: Globals.rowSpacing

                        AppIcon {
                            size: Globals.mixerIconSize
                            name: idStreamRow.appName
                            source: AppService.iconForName(AudioService.appIconName(idStreamRow.modelData))
                        }

                        ColumnLayout {
                            Layout.preferredWidth: Globals.mixerLabelWidth

                            spacing: 0

                            UiText {
                                Layout.fillWidth: true

                                elide: Text.ElideRight
                                text: idStreamRow.appName
                                color: idStreamRow.muted ? Colors.textFaint : Colors.text
                            }

                            UiText {
                                Layout.fillWidth: true

                                elide: Text.ElideRight
                                text: AudioService.streamTitle(idStreamRow.modelData)
                                color: Colors.textFaint
                                font.pixelSize: Globals.uiCaptionSize
                            }
                        }

                        VolumeControl {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0

                            node: idStreamRow.modelData
                            trailingMute: true
                            dimmed: idStreamRow.muted
                            accessibleName: idStreamRow.appName
                        }
                    }
                }

                UiText {
                    id: idAppsEmpty

                    width: idAppsColumn.width

                    visible: AudioService.appStreams.length === 0
                    text: qsTr("Nothing is playing")
                    color: Colors.textSubtle
                }
            }
        }
    }

    PwNodeLinkTracker {
        id: idInputLinks

        // Quickshell 0.3.2 PwNodeLinkTracker::updateLinks returns instead of
        // continuing on a monitor target, so a briefly stale caption is accepted.
        node: AudioService.defaultSource
    }

    PwNodePeakMonitor {
        id: idInputPeak

        node: AudioService.defaultSource
        enabled: AudioService.panelState.visible
    }
}
