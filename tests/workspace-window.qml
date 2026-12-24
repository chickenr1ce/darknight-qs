import QtQuick
import QtTest
import qs.components

// The click and drag contract of a window on the workspace map. Wired into
// scripts/test-app-launcher.sh, which has the fixture it needs.
Item {
    id: root

    property string events

    width: 400
    height: 200

    WorkspaceWindow {
        id: idWindow

        width: 100
        height: 60
        record: ({ address: "a", cls: "kitty", icon: "", focused: false, urgent: false })
        onClicked: button => root.events += `click${button} `
        onDragStarted: root.events += "start "
        onDragMoved: root.events += "move "
        onDropped: root.events += "drop "
    }

    TestCase {
        name: "WorkspaceWindow"
        when: windowShown

        function init(): void {
            root.events = "";
        }

        function test_click(): void {
            mouseClick(idWindow, 20, 20, Qt.MiddleButton);
            compare(root.events, `click${Qt.MiddleButton} `);
        }

        function test_smallMoveStaysAClick(): void {
            mousePress(idWindow, 20, 20);
            mouseMove(idWindow, 22, 20, -1, Qt.LeftButton);
            mouseRelease(idWindow, 22, 20);
            compare(root.events, `click${Qt.LeftButton} `);
        }

        // The host aborts a drag by ignoring later moves, so a second start in
        // the same press would revive it and move the window.
        function test_dragStartsOncePerPress(): void {
            for (let press = 0; press < 2; press++) {
                root.events = "";
                mousePress(idWindow, 20, 20);
                mouseMove(idWindow, 60, 20, -1, Qt.LeftButton);
                mouseMove(idWindow, 21, 20, -1, Qt.LeftButton);
                mouseMove(idWindow, 200, 20, -1, Qt.LeftButton);
                mouseRelease(idWindow, 200, 20);
                compare(root.events, "start move move move drop ");
            }
        }
    }
}
