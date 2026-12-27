import QtQuick
import Quickshell
import qs.config
import qs.services

// Hover readout below a bar module, in the panel style. Hides while the module's
// own panel is open or a module is being dragged.
PopupWindow {
    id: root

    required property PanelModule module
    property string text: ""
    // Replay the entrance on the text when it changes, for discrete values only.
    property bool animateSwap: false

    property bool armed: false
    readonly property bool shown: root.armed && root.module.isHovered && root.module.visible && root.text !== "" && !(root.module.service?.panelState?.visible ?? false) && !BarLayoutService.dragging
    readonly property int animMs: Globals.reducedMotion ? 0 : Globals.hoverMs

    visible: root.shown
    implicitWidth: idTooltipText.implicitWidth + 2 * Globals.pillHPadding
    implicitHeight: idTooltipText.implicitHeight + 2 * Globals.pillVPadding
    color: "transparent"

    onTextChanged: {
        if (root.animateSwap)
            idTooltipSwapAnimation.restart();
    }

    mask: Region {
        width: 0
        height: 0
    }

    anchor {
        item: root.module
        edges: Edges.Bottom | Edges.Left
        gravity: Edges.Bottom | Edges.Right
        adjustment: PopupAdjustment.Slide
        rect {
            x: root.module.width / 2 - root.implicitWidth / 2
            y: root.module.height + Globals.panelTopGap
            width: root.implicitWidth
            height: 1
        }
    }

    Connections {
        target: root.module

        function onIsHoveredChanged(): void {
            idTooltipDelayTimer.stop();
            root.armed = false;
            if (root.module.isHovered)
                idTooltipDelayTimer.start();
        }
    }

    Timer {
        id: idTooltipDelayTimer

        interval: Globals.tooltipDelayMs
        onTriggered: root.armed = true
    }

    ParallelAnimation {
        id: idTooltipSwapAnimation

        NumberAnimation {
            target: idTooltipText
            property: "opacity"
            from: 0
            to: 1
            duration: root.animMs
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: idTooltipSlider
            property: "y"
            from: 8
            to: 0
            duration: root.animMs
            easing.type: Easing.OutCubic
        }
    }

    Item {
        anchors.fill: parent
        opacity: root.shown ? 1 : 0

        transform: Translate {
            y: root.shown ? 0 : 4

            Behavior on y {
                NumberAnimation {
                    duration: root.animMs
                    easing.type: Easing.OutCubic
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: root.animMs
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
            id: idTooltipSlider

            width: parent.width
            height: parent.height

            UiText {
                id: idTooltipText

                anchors.centerIn: parent
                text: root.text
                font.weight: Font.DemiBold
            }
        }
    }
}
