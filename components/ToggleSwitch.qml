pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.config

Item {
    id: root

    property bool checked: false
    property bool disabled: false
    // Inert but undimmed: keeps its real state colour (ADR 0016).
    property bool locked: false
    property string accessibleName: ""

    readonly property bool inert: root.disabled || root.locked
    readonly property bool hovered: idSwitchMouseArea.containsMouse
    readonly property int motionMs: Globals.reducedMotion ? 0 : Globals.hoverMs

    signal toggled()

    implicitWidth: Globals.switchWidth
    implicitHeight: Globals.switchHeight
    opacity: root.disabled ? Globals.disabledOpacity : 1
    scale: idSwitchPress.scale
    activeFocusOnTab: !root.disabled

    Accessible.role: Accessible.CheckBox
    Accessible.name: root.accessibleName
    Accessible.checked: root.checked
    Accessible.checkable: true
    Accessible.onToggleAction: root.activate()
    Accessible.onPressAction: root.activate()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true;
            root.activate();
        }
    }

    Rectangle {
        id: idSwitchTrack

        anchors.fill: parent

        radius: height / 2
        color: root.checked ? Colors.accent : Colors.cardSecondary
        border.width: root.activeFocus ? Globals.armedEdgeWidth : Globals.hairlineHeight
        border.color: root.activeFocus ? Colors.text : (root.checked || (root.hovered && !root.inert) ? Colors.accent : Colors.border)

        Behavior on color {
            ColorAnimation {
                duration: root.motionMs
                easing.type: Easing.OutQuad
            }
        }
    }

    Rectangle {
        id: idSwitchKnob

        anchors.verticalCenter: parent.verticalCenter

        x: root.checked ? root.width - width - Globals.switchKnobInset : Globals.switchKnobInset
        width: root.height - 2 * Globals.switchKnobInset
        height: width
        radius: width / 2
        color: root.checked ? Colors.onAccent : (root.hovered && !root.inert ? Colors.text : Colors.textSubtle)

        Behavior on x {
            NumberAnimation {
                duration: root.motionMs
                easing.type: Easing.OutCubic
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: root.motionMs
                easing.type: Easing.OutQuad
            }
        }
    }

    PressScale {
        id: idSwitchPress

        pressed: idSwitchMouseArea.containsPress
        pressedScale: Globals.pressScalePill
    }

    MouseArea {
        id: idSwitchMouseArea

        anchors.fill: parent

        enabled: !root.inert
        hoverEnabled: true
        cursorShape: root.inert ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: root.activate()
    }

    function activate(): void {
        if (!root.inert)
            root.toggled();
    }
}
