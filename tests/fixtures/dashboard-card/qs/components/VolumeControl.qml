import QtQuick

// The real one binds Pipewire, which does not load offscreen.
Item {
    id: root

    property QtObject node: null
    property bool showMute: true
    property string accessibleName: ""
}
