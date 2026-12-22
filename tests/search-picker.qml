import QtQuick
import QtTest
import qs.components

// Drives the real components/SearchPickerRow.qml: opening it focuses the
// search field, closing or picking hands focus back, and a long value never
// pushes the button out of the row. Wired into scripts/test-fonts.sh.
TestCase {
    id: root

    name: "SearchPicker"
    when: windowShown

    Window {
        id: idWindow

        width: 500
        height: 400
        visible: true

        TextInput {
            id: idOuterSearch

            focus: true
        }

        SearchPickerRow {
            id: idPicker

            y: 40
            width: 480
            label: "Keyboard layout"
            value: "Hungarian (QWERTZ, 102-key, comma, no dead keys) · hu(102_qwertz_comma_nodead)"
            options: ["German · de", "EurKEY (US) · eu"]
        }
    }

    function init(): void {
        idWindow.requestActivate();
        idOuterSearch.forceActiveFocus();
        tryCompare(idOuterSearch, "activeFocus", true);
        idPicker.toggle();
    }

    function test_openFocusesSearch(): void {
        compare(idOuterSearch.activeFocus, false);
        verify(idWindow.activeFocusItem !== null);
        idWindow.activeFocusItem.text = "eu";
        compare(idPicker.results, ["EurKEY (US) · eu"]);
        idPicker.toggle();
        compare(idOuterSearch.activeFocus, true);
        compare(idPicker.query, "");
    }

    function test_hidingDropsFocus(): void {
        const field = idWindow.activeFocusItem;
        idPicker.visible = false;
        compare(field.activeFocus, false);
        idPicker.visible = true;
        idPicker.toggle();
    }

    function test_longValueKeepsButtonInside(): void {
        const row = idPicker.children[0];
        const button = row.children[2];
        verify(row.children[0].width >= row.children[0].implicitWidth);
        verify(button.x + button.width <= idPicker.width);
        idPicker.toggle();
    }
}
