import QtQuick

// Keeps what the real service saves, and lets the test feed a load.
QtObject {
    id: root

    property string name: ""
    property string saved: ""

    signal parsed(string text)

    Component.onCompleted: StateFiles.register(root)

    function saveJson(payload): void {
        root.saved = JSON.stringify(payload);
    }
}
