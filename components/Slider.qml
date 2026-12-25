pragma ComponentBehavior: Bound

import QtQuick
import qs.config

Item {
    id: root

    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property bool disabled: false
    property bool dimmed: false
    property string accessibleName: ""

    signal moved(real value)

    readonly property real ratio: root.to <= root.from ? 0
        : Math.max(0, Math.min(1, (root.value - root.from) / (root.to - root.from)))
    readonly property real trackLength: Math.max(0, root.width - 2 * root.handleRadius)
    readonly property int trackHeight: Globals.px(4)
    readonly property int handleSize: 2 * root.handleRadius
    readonly property int handleRadius: Globals.px(6)

    implicitWidth: Globals.px(120)
    implicitHeight: Globals.px(18)
    opacity: root.disabled || root.dimmed ? 0.45 : 1
    activeFocusOnTab: !root.disabled

    Accessible.role: Accessible.Slider
    Accessible.name: root.accessibleName

    Keys.onLeftPressed: root.stepBy(-1)
    Keys.onDownPressed: root.stepBy(-1)
    Keys.onRightPressed: root.stepBy(1)
    Keys.onUpPressed: root.stepBy(1)

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.handleRadius
        width: root.trackLength
        height: root.trackHeight

        radius: root.trackHeight / 2
        color: Colors.cardSecondary
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.handleRadius
        width: root.trackLength * root.ratio
        height: root.trackHeight

        radius: root.trackHeight / 2
        color: Colors.accent
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.trackLength * root.ratio
        width: root.handleSize
        height: root.handleSize

        radius: root.handleRadius
        color: Colors.text
        border.width: root.activeFocus ? 1 : 0
        border.color: Colors.accent
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.disabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: mouse => root.setFromX(mouse.x)
        onPositionChanged: mouse => {
            if (pressed)
                root.setFromX(mouse.x);
        }
    }

    function setFromX(px: real): void {
        if (root.trackLength > 0)
            root.moveTo(Math.round((root.from + (px - root.handleRadius) / root.trackLength * (root.to - root.from)) / root.stepSize) * root.stepSize);
    }

    function stepBy(direction: int): void {
        if (!root.disabled)
            root.moveTo(root.value + direction * root.stepSize);
    }

    function moveTo(target: real): void {
        const next = Math.max(root.from, Math.min(root.to, target));
        if (next !== root.value)
            root.moved(next);
    }
}
