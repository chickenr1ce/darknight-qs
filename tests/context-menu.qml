import QtQuick
import QtTest
import qs.components
import qs.config

// Drives the real components/ContextMenu.qml: where the menu and its submenu
// open, what the input box covers while a menu hangs below a short card, and
// the keys. Wired into scripts/test-app-launcher.sh.
TestCase {
    id: root

    property var triggered: []
    property string typed: ""

    name: "ContextMenu"
    when: windowShown

    Window {
        id: idWindow

        width: 800
        height: 600
        visible: true

        // A card 60 px tall inside a 600 px window.
        Item {
            id: idCard

            y: 50
            width: 800
            height: 60

            ContextMenu {
                id: idMenu

                anchors.fill: parent

                windowRoom: 600
                items: [
                    root.item("open"),
                    root.item("off", { enabled: false }),
                    { kind: "separator", text: "" },
                    root.item("move", { submenu: [
                        { kind: "label", text: "Screen" },
                        root.item("one"), root.item("two"), root.item("three")
                    ] }),
                    root.item("close", { danger: true })
                ]
                onTriggered: item => root.triggered = root.triggered.concat(item.id)
                onTypedText: text => root.typed += text
            }
        }
    }

    function item(id: string, extra: var): var {
        return Object.assign({ kind: "item", id: id, text: id, enabled: true, submenu: [] }, extra ?? {});
    }

    function init(): void {
        root.triggered = [];
        root.typed = "";
        idCard.y = 50;
        idMenu.slideOffset = 0;
        idWindow.requestActivate();
        idMenu.openAt(100, 40);
        tryCompare(idMenu, "activeFocus", true);
        waitForRendering(idCard);
    }

    function cleanup(): void {
        idMenu.closeMenu();
    }

    function bottomEdge(): real {
        return idMenu.inputBox.y + idMenu.inputBox.height;
    }

    function keys(list: var): void {
        list.forEach(key => keyClick(key));
    }

    function test_hangsBelowTheCard(): void {
        compare(idMenu.inputBox.x, 100);
        compare(idMenu.inputBox.y, 40);
        verify(root.bottomEdge() > idCard.height);
    }

    function test_shiftsUpAtTheWindowBottom(): void {
        idMenu.openAt(100, 540);
        compare(root.bottomEdge(), 600 - 50 - Globals.menuMargin);
    }

    // Opened while the panel still slides in, 30 px above its place.
    function test_slideOffsetIsSettled(): void {
        idMenu.closeMenu();
        idCard.y = 20;
        idMenu.slideOffset = -30;
        idMenu.openAt(100, 540);
        compare(root.bottomEdge(), 600 - 50 - Globals.menuMargin);
    }

    function test_closedMenuClaimsNoInput(): void {
        idMenu.closeMenu();
        compare(idMenu.inputBox.width, 0);
        compare(idMenu.inputBox.height, 0);
    }

    function test_submenuJoinsInputBox(): void {
        const width = idMenu.inputBox.width;
        root.keys([Qt.Key_Down, Qt.Key_Down]);
        tryVerify(() => idMenu.inputBox.width === 2 * width + Globals.menuSubmenuGap);
        // The empty corner beside the lower submenu closes the menu.
        const box = idMenu.inputBox;
        mouseClick(box, box.width - 4, 4);
        compare(idMenu.opened, false);
    }

    function test_submenuFlipsLeft(): void {
        idMenu.openAt(700, 40);
        const right = idMenu.inputBox.x + idMenu.inputBox.width;
        compare(right, 800 - Globals.menuMargin);
        root.keys([Qt.Key_End, Qt.Key_Up]);
        tryVerify(() => idMenu.inputBox.x < right - Globals.menuWidth);
        compare(idMenu.inputBox.x + idMenu.inputBox.width, right);
    }

    function test_arrowsSkipInertRows(): void {
        root.keys([Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Return]);
        compare(root.triggered, ["close"]);
        compare(idMenu.opened, false);
    }

    function test_arrowsWrap(): void {
        root.keys([Qt.Key_Up, Qt.Key_Return]);
        compare(root.triggered, ["close"]);
    }

    function test_submenuKeys(): void {
        root.keys([Qt.Key_Down, Qt.Key_Down, Qt.Key_Right, Qt.Key_Down, Qt.Key_Return]);
        compare(root.triggered, ["two"]);
    }

    function test_escapeLeavesSubmenuFirst(): void {
        root.keys([Qt.Key_Down, Qt.Key_Down, Qt.Key_Return, Qt.Key_Escape]);
        compare(idMenu.opened, true);
        root.keys([Qt.Key_Escape]);
        compare(idMenu.opened, false);
        compare(root.triggered, []);
    }

    function test_typingClosesAndForwards(): void {
        root.keys([Qt.Key_Down]);
        keyClick("f");
        compare(root.typed, "f");
        compare(idMenu.opened, false);
    }
}
