import QtQuick
import qs.components
import qs.config

// One window on a workspace map, tinted by its app. A MouseArea rather than a
// DragHandler, so hover, press and drag share one item: left clicks or drags,
// the other buttons only click.
Rectangle {
    id: root

    // A window record of WorkspaceService.model.
    required property var record

    readonly property color appColor: Colors.appColor(root.record.cls)
    readonly property alias hovered: idInput.containsMouse
    readonly property bool fitsIcon: Math.min(root.width, root.height)
        >= Globals.workspaceWindowIconSize + 2 * Globals.workspaceWindowIconMargin

    signal clicked(button: int, x: real, y: real)
    // Fires once per press, so a drag the host aborts cannot restart itself.
    signal dragStarted()
    // `grab` is the pressed point, `x` and `y` the pointer, all in this item's
    // coordinates.
    signal dragMoved(grab: point, x: real, y: real)
    signal dropped()
    signal dragCanceled()

    radius: Globals.radius
    color: Colors.mixInto(Colors.backgroundSecondary, root.appColor, Globals.workspaceWindowFillMix)
    border.width: Globals.hairlineHeight
    border.color: root.record.focused ? Colors.accent
        : Colors.mixInto(Colors.backgroundSecondary, root.appColor, Globals.workspaceWindowBorderMix)

    AppIcon {
        anchors.centerIn: parent

        visible: root.fitsIcon
        name: root.record.cls
        source: root.record.icon
        size: Globals.workspaceWindowIconSize
        tileColor: root.appColor
    }

    Rectangle {
        anchors {
            top: parent.top
            right: parent.right
            margins: Globals.hairlineHeight
        }

        visible: root.record.urgent
        width: Globals.appDotSize
        height: Globals.appDotSize
        radius: Globals.appDotSize / 2
        color: Colors.danger
    }

    MouseArea {
        id: idInput

        property bool dragging: false
        property point grab: Qt.point(0, 0)

        anchors.fill: parent

        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            idInput.dragging = false;
            idInput.grab = Qt.point(mouse.x, mouse.y);
        }
        onPositionChanged: mouse => {
            if (!(idInput.pressedButtons & Qt.LeftButton))
                return;
            const moved = Math.max(Math.abs(mouse.x - idInput.grab.x), Math.abs(mouse.y - idInput.grab.y));
            if (!idInput.dragging) {
                if (moved < Globals.workspaceDragThreshold)
                    return;
                idInput.dragging = true;
                root.dragStarted();
            }
            root.dragMoved(idInput.grab, mouse.x, mouse.y);
        }
        onReleased: {
            if (idInput.dragging)
                root.dropped();
        }
        // `dragging` stays set after a drop, so the drop is not also a click.
        onClicked: mouse => {
            if (!idInput.dragging)
                root.clicked(mouse.button, mouse.x, mouse.y);
        }
        onCanceled: {
            if (idInput.dragging)
                root.dragCanceled();
            idInput.dragging = false;
        }
    }
}
