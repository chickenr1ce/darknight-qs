import QtQuick
import QtTest
import qs.components

// Drives the real components/SettingsDropdownRow.qml: the label stays beside the
// closed dropdown when the list opens. Wired into scripts/test-settings.sh.
TestCase {
    id: root

    property int picked: -1

    name: "SettingsDropdown"
    when: windowShown
    width: 400
    height: 200
    visible: true

    SettingsDropdownRow {
        id: idRow

        width: 400
        height: idRow.implicitHeight
        label: "Dashboard card"
        options: ["Petri dish", "Volume"]
        currentIndex: 0
        onSelected: index => root.picked = index
    }

    function test_label_stays_put_when_opened(): void {
        const label = Array.from(idRow.children).find(item => item.text === "Dashboard card");
        const dropdown = Array.from(idRow.children).find(item => item.triggerHeight !== undefined);
        const closedHeight = idRow.height;
        waitForRendering(idRow);
        compare(label.y + label.height / 2, dropdown.triggerHeight / 2, "level with the closed dropdown");
        mouseClick(dropdown, dropdown.width / 2, dropdown.triggerHeight / 2);
        tryVerify(() => idRow.height > closedHeight, 1000, "the list opens");
        waitForRendering(idRow);
        compare(label.y + label.height / 2, dropdown.triggerHeight / 2, "and still level once it is open");
        mouseClick(dropdown, dropdown.width / 2, dropdown.height - dropdown.triggerHeight / 2);
        compare(root.picked, 1, "a pick reports its index");
    }
}
