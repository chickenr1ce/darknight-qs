pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.services

// Transient backlight readout. Raised by screen or keyboard level changes and by
// user adjustments, and shows whichever device changed last.
// Click-through: an empty mask Region means it never intercepts input.
// Arms like VolumeOsd: changes during startup discovery do not raise it.
// qmllint disable uncreatable-type
PanelWindow {
    id: root

    property bool shown: false
    property bool fading: false
    property bool armed: false
    property bool showingScreen: true

    readonly property real levelFraction: root.showingScreen
        ? BrightnessService.fraction
        : (BrightnessService.kbdMax > 0 ? BrightnessService.kbdLevel / BrightnessService.kbdMax : 0)
    readonly property string percentText: Math.round(root.levelFraction * 100) + "%"

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.shown || root.fading

    anchors {
        bottom: true
    }

    margins {
        bottom: Globals.osdBottomMargin
    }

    implicitWidth: Globals.osdWidth
    implicitHeight: Globals.osdHeight

    mask: Region {}

    function arm(): void {
        root.armed = false;
        idBrightnessOsdArmTimer.restart();
    }

    function show(screen: bool): void {
        root.showingScreen = screen;
        root.shown = true;
        idBrightnessOsdHideTimer.restart();
    }

    // Level changes from discovery or a poll are ignored until armed. Writes
    // the user made go through the adjusted signals, which always show.
    function handleChange(screen: bool): void {
        if (!root.armed)
            return;
        root.show(screen);
    }

    function beginFade(): void {
        root.shown = false;
        if (!Globals.reducedMotion)
            root.fading = true;
    }

    Component.onCompleted: root.arm()

    Connections {
        target: BrightnessService

        function onScreenLevelChanged(): void {
            root.handleChange(true);
        }

        function onKbdLevelChanged(): void {
            root.handleChange(false);
        }

        function onScreenAdjusted(): void {
            root.show(true);
        }

        function onKbdAdjusted(): void {
            root.show(false);
        }

        function onScreenNameChanged(): void {
            root.arm();
        }

        function onKbdNameChanged(): void {
            root.arm();
        }
    }

    Timer {
        id: idBrightnessOsdArmTimer

        interval: Globals.osdArmMs
        onTriggered: root.armed = true
    }

    Timer {
        id: idBrightnessOsdHideTimer

        interval: Globals.osdHoldMs
        onTriggered: root.beginFade()
    }

    Card {
        id: idBrightnessOsdCard

        anchors.fill: parent
        opacity: root.shown ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Globals.reducedMotion ? 0 : Globals.toastMs
                easing.type: Easing.OutCubic

                onRunningChanged: {
                    if (!running && !root.shown)
                        root.fading = false;
                }
            }
        }

        RowLayout {
            id: idBrightnessOsdRow

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Globals.rowSpacing

            Icon {
                id: idBrightnessOsdGlyph

                Layout.alignment: Qt.AlignVCenter

                text: root.showingScreen ? Icons.brightness : Icons.keyboard
                size: Globals.uiIconSize
                color: Colors.accent
            }

            Rectangle {
                id: idBrightnessOsdBar

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: Globals.osdBarHeight
                Layout.alignment: Qt.AlignVCenter

                radius: Globals.pillRadius
                color: Colors.border

                Rectangle {
                    id: idBrightnessOsdBarFill

                    anchors {
                        left: parent.left
                        top: parent.top
                        bottom: parent.bottom
                    }

                    width: parent.width * root.levelFraction
                    radius: Globals.pillRadius
                    color: Colors.accent
                }
            }

            Text {
                id: idBrightnessOsdPercent

                Layout.minimumWidth: idBrightnessOsdMetrics.advanceWidth
                Layout.alignment: Qt.AlignVCenter

                horizontalAlignment: Text.AlignRight
                textFormat: Text.PlainText
                text: root.percentText
                color: Colors.text

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiBodySize
                    weight: Font.DemiBold
                    features: ({ "tnum": 1 })
                }
            }
        }
    }

    TextMetrics {
        id: idBrightnessOsdMetrics

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiBodySize
            weight: Font.DemiBold
            features: ({ "tnum": 1 })
        }

        text: "100%"
    }
}
