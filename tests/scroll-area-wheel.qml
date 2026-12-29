import QtQuick
import QtTest
import qs.components

// Drives the real components/ScrollArea.qml: a view that overflows keeps every
// wheel event, because one that leaks to its Flickable mid-gesture makes the
// view jump back to where the gesture began; a short view passes them on.
// TestCase cannot send a phased touchpad event, so those go to handleWheel
// directly. Wired into scripts/test-app-launcher.sh.
TestCase {
    id: root

    property int leaked: 0

    name: "ScrollAreaWheel"
    when: windowShown

    Window {
        id: idWindow

        width: 200
        height: 200
        visible: true

        MouseArea {
            anchors.fill: parent
            onWheel: root.leaked = root.leaked + 1

            ScrollArea {
                id: idArea

                anchors.fill: parent

                Column {
                    width: idArea.bodyWidth

                    Rectangle {
                        id: idBody

                        width: parent.width
                        height: 500
                    }
                }
            }
        }
    }

    function init(): void {
        idBody.height = 500;
        tryCompare(idArea.flickable, "contentHeight", 500);
        idArea.wheel.jumpTo(0);
        root.leaked = 0;
    }

    function touchpad(phase: int, delta: real): bool {
        const event = {
            phase: phase,
            angleDelta: Qt.point(0, delta * 8),
            pixelDelta: Qt.point(0, delta),
            accepted: false
        };
        idArea.wheel.handleWheel(event);
        return event.accepted;
    }

    function test_touchpadGestureIsKeptWhole(): void {
        verify(root.touchpad(Qt.ScrollBegin, 0), "an empty begin is kept");
        verify(root.touchpad(Qt.ScrollUpdate, -40), "a moving update is kept");
        compare(idArea.flickable.contentY, 40);
        verify(root.touchpad(Qt.ScrollUpdate, 60), "the update that reaches the edge is kept");
        verify(root.touchpad(Qt.ScrollUpdate, 20), "an update past the edge is kept");
        compare(idArea.flickable.contentY, 0);
        verify(root.touchpad(Qt.ScrollEnd, 0), "the end is kept");
    }

    function test_wheelAtEdgeIsKept(): void {
        mouseWheel(idArea, 50, 50, 0, 120);
        compare(root.leaked, 0);
        compare(idArea.flickable.contentY, 0);
    }

    function test_shortViewPassesWheelOn(): void {
        idBody.height = 100;
        tryCompare(idArea.flickable, "contentHeight", 100);
        mouseWheel(idArea, 50, 50, 0, -120);
        compare(root.leaked, 1);
        verify(!root.touchpad(Qt.ScrollUpdate, -20), "a short view keeps nothing");
    }
}
