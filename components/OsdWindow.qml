pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.config

// Transient bottom-centre readout: glyph, level bar and percent. show() raises
// it and holds it for Globals.osdHoldMs; notice() does the same but only once
// armed, so property changes during startup discovery stay silent.
//
// Click-through: an empty mask Region and a hidden window mean it never
// intercepts input.
// qmllint disable uncreatable-type
PanelWindow {
    id: root

    property string glyph: ""
    property real fraction: 0
    property string percentText: ""
    property string widestPercent: "100%"
    property bool muted: false

    property bool shown: false
    property bool fading: false
    property bool armed: false

    // Emitted when it goes from fully hidden to shown, before it maps.
    signal raising()

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: root.shown || root.fading

    anchors.bottom: true
    margins.bottom: Globals.osdBottomMargin

    implicitWidth: Globals.osdWidth
    implicitHeight: Globals.osdHeight

    mask: Region {}

    // A Top layer is not drawn over a solitary fullscreen game. ADR 0017 has the why.
    WlrLayershell.layer: WlrLayer.Overlay

    Component.onCompleted: root.arm()

    Timer {
        id: idOsdArmTimer

        interval: Globals.osdArmMs
        onTriggered: root.armed = true
    }

    Timer {
        id: idOsdHideTimer

        interval: Globals.osdHoldMs
        onTriggered: {
            root.shown = false;
            root.fading = !Globals.reducedMotion;
        }
    }

    Card {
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
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Globals.rowSpacing

            Icon {
                text: root.glyph
                size: Globals.uiIconSize
                color: root.muted ? Colors.textSecondary : Colors.accent
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Globals.osdBarHeight

                radius: Globals.pillRadius
                color: Colors.border
                opacity: root.muted ? 0.5 : 1

                Rectangle {
                    width: parent.width * root.fraction
                    height: parent.height
                    radius: Globals.pillRadius
                    color: Colors.accent
                }
            }

            UiText {
                id: idOsdPercent

                Layout.minimumWidth: idOsdPercentWidth.widest

                horizontalAlignment: Text.AlignRight
                text: root.percentText
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
        }
    }

    WidestText {
        id: idOsdPercentWidth

        font: idOsdPercent.font
        texts: [root.widestPercent]
    }

    function arm(): void {
        root.armed = false;
        idOsdArmTimer.restart();
    }

    function show(): void {
        if (!root.shown) {
            if (!root.fading)
                root.raising();
            root.fading = false;
            root.shown = true;
        }
        idOsdHideTimer.restart();
    }

    function notice(): void {
        if (root.armed)
            root.show();
    }

    function hide(): void {
        root.shown = false;
        root.fading = false;
        idOsdHideTimer.stop();
    }
}
