import QtQuick
import QtTest
import qs.config
import qs.services
import "../windows"

// Drives the real windows/DashboardCardSlot.qml and its cards: the right-click
// picker, clicks on the dish, the saved choice, and when the dish runs. Wired into
// scripts/test-dashboard-card.sh.
TestCase {
    id: root

    name: "DashboardCard"
    when: windowShown

    Window {
        id: idWindow

        width: 600
        height: 400
        visible: true

        DashboardCardSlot {
            id: idSlot

            x: 100
            y: 200
            width: 460
            height: 155
            menuHost: idWindow.contentItem
            focusHome: idPanelCard
            menuSideInset: 40
        }

        Item {
            id: idPanelCard
        }

        TextInput {
            id: idOtherTabField
        }
    }

    function dish() {
        return root.find(idSlot, item => item.cells !== undefined);
    }

    function menu() {
        return root.find(idWindow.contentItem, item => item.openAt !== undefined);
    }

    function find(item, matches) {
        if (matches(item))
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = root.find(item.children[i], matches);
            if (found !== null)
                return found;
        }
        return null;
    }

    function init(): void {
        Globals.reducedMotion = true;
        DashboardService.dashboardVisible = true;
        DashboardService.activeTab = "dashboard";
        idSlot.visible = true;
        DashboardService.cardKey = "petri";
        idWindow.requestActivate();
        wait(0);
    }

    function openPicker(): void {
        mouseClick(idSlot, 50, 50, Qt.RightButton);
        verify(root.menu().opened, "a right click opens the picker");
        tryCompare(root.menu(), "activeFocus", true);
    }

    function cleanup(): void {
        root.menu().closeMenu();
    }

    function test_right_click_picks_a_card(): void {
        verify(root.dish() !== null, "the dish is the shown card");
        root.openPicker();
        compare(root.menu().anchor, Qt.point(110, 250), "it opens at the pointer");
        keyClick(Qt.Key_Down);
        keyClick(Qt.Key_Down);
        keyClick(Qt.Key_Return);
        compare(DashboardService.cardKey, "volume");
        compare(root.dish(), null, "the dish is gone once another card is picked");
        root.openPicker();
    }

    function test_menu_closes(): void {
        root.openPicker();
        keyClick(Qt.Key_Escape);
        verify(!root.menu().opened, "Escape closes it");
        tryVerify(() => idPanelCard.activeFocus, 1000, "focus goes back into the panel");
        root.openPicker();
        mouseClick(idWindow.contentItem, 60, 10);
        verify(!root.menu().opened, "so does a click outside the card");
        root.openPicker();
        DashboardService.dashboardVisible = false;
        verify(!root.menu().opened, "so does closing the dashboard");
    }

    function test_tab_switch_keeps_the_new_focus(): void {
        root.openPicker();
        DashboardService.activeTab = "apps";
        idOtherTabField.forceActiveFocus();
        idSlot.visible = false;
        verify(!root.menu().opened, "a tab switch closes the picker");
        wait(20);
        verify(idOtherTabField.activeFocus, "and leaves the other tab's focus alone");
    }

    function test_tab_switch_without_a_field_keeps_escape(): void {
        root.openPicker();
        DashboardService.activeTab = "performance";
        idSlot.visible = false;
        tryVerify(() => idPanelCard.activeFocus, 1000, "the panel gets the focus back");
    }

    // The real services/DashboardService.qml over a stub state file.
    function test_choice_is_remembered(): void {
        const file = StateFiles.byName["dashboard-card"];
        DashboardService.setCard("volume");
        const saved = file.saved;
        DashboardService.cardKey = "petri";
        file.parsed(saved);
        compare(DashboardService.cardKey, "volume", "what a pick saves is what a load restores");
        file.parsed('{"card":"gone"}');
        compare(DashboardService.cardKey, "volume", "an unknown card changes nothing");
        DashboardService.setCard("gone");
        compare(DashboardService.cardKey, "volume", "nor does picking one");
        compare(file.saved, saved, "or saving it");
    }

    function test_junction_radius_data(): var {
        return [
            { tag: "high", value: 40, want: 32 },
            { tag: "low", value: -3, want: 0 },
            { tag: "rounds", value: 7.5, want: 8 },
            { tag: "zero", value: 0, want: 0 },
            { tag: "numeric text", value: "20", want: 20 },
            { tag: "text keeps", value: "nope", want: 16 },
            { tag: "missing keeps", value: undefined, want: 16 },
            { tag: "null", value: null, want: 0 },
            { tag: "empty", value: "", want: 0 },
            { tag: "whitespace", value: "  ", want: 0 },
            { tag: "infinite", value: Infinity, want: 32 },
            { tag: "negative infinite", value: -Infinity, want: 0 }
        ];
    }

    function test_junction_radius(row): void {
        DashboardService.junctionRadius = 16;
        DashboardService.setJunctionRadius(row.value);
        compare(DashboardService.junctionRadius, row.want);
    }

    function test_junction_radius_is_remembered(): void {
        const file = StateFiles.byName["dashboard-junction"];
        DashboardService.setJunctionRadius(20);
        const saved = file.saved;
        DashboardService.setJunctionRadius(5);
        file.parsed(saved);
        compare(DashboardService.junctionRadius, 20, "what the slider saves is what a load restores");
        file.parsed("{nope");
        compare(DashboardService.junctionRadius, 20, "a broken file changes nothing");
    }

    function test_menu_stays_inside_the_inset(): void {
        mouseClick(idSlot, 455, 50, Qt.RightButton);
        const box = root.menu().inputBox;
        compare(box.mapToItem(idWindow.contentItem, box.width, 0).x, 600 - 40 - Globals.menuMargin);
    }

    function test_left_click_drops_cells(): void {
        const dish = root.dish();
        verify(dish.columns > 0 && dish.rows > 0);
        compare(dish.cells.length, dish.columns * dish.rows);
        dish.cells = dish.cells.map(() => 0);
        mouseClick(idSlot, 230, 77);
        verify(dish.cells.some(cell => cell > 0), "a click adds cells");
        verify(!root.menu().opened, "and leaves the picker closed");
    }

    function test_second_click_on_a_cell(): void {
        const dish = root.dish();
        for (let i = 0; i < 2; i++) {
            dish.cells = dish.cells.map(() => 0);
            mouseClick(idSlot, 230, 77);
            verify(dish.cells.some(cell => cell > 0), "every click drops a patch");
        }
    }

    function test_drag_drops_once_per_cell(): void {
        const dish = root.dish();
        mousePress(idSlot, 230, 77);
        const pressed = dish.cells;
        mouseMove(idSlot, 230, 77.4);
        compare(dish.cells, pressed, "moving within a cell adds nothing");
        dish.cells = dish.cells.map(() => 0);
        mouseMove(idSlot, 300, 77);
        verify(dish.cells.some(cell => cell > 0), "a new cell gets a patch");
        mouseRelease(idSlot, 300, 77);
    }

    function test_dish_runs_only_while_shown(): void {
        const dish = root.dish();
        const still = dish.cells;
        wait(100);
        compare(dish.cells, still, "reduced motion holds the dish still");
        Globals.reducedMotion = false;
        tryVerify(() => dish.cells.join() !== still.join(), 1000, "it runs while shown");
        DashboardService.dashboardVisible = false;
        const paused = dish.cells;
        wait(100);
        compare(dish.cells, paused, "it pauses while the dashboard is closed");
        idSlot.visible = false;
        DashboardService.dashboardVisible = true;
        wait(100);
        compare(dish.cells, paused, "and while another tab shows");
    }
}
