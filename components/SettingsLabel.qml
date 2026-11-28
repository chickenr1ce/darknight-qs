import QtQuick
import qs.services

QtObject {
    id: root

    property var section: null
    property string text: ""
    property var items: []

    readonly property var texts: (root.text === "" ? [] : [root.text]).concat(root.items).filter(label => label !== "")
    readonly property bool shown: root.section === null || !root.section.filtering
        || root.texts.some(label => SettingsFilter.matches(root.section.filter, label))

    function shownAt(index: int): bool {
        return root.section === null || !root.section.filtering
            || SettingsFilter.matches(root.section.filter, root.items[index] ?? "");
    }

    Component.onCompleted: {
        if (root.section)
            root.section.addLabel(root);
    }

    Component.onDestruction: {
        if (root.section)
            root.section.removeLabel(root);
    }
}
