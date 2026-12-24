import QtQuick

// Horizontal error shake, used as an item's transform: shake() runs through
// `offsets` and back to rest, one leg every stepMs.
Translate {
    id: root

    property var offsets: []
    property int stepMs: 0
    // How far along the legs the shake is; whole numbers are the offsets.
    property real leg: 0
    readonly property NumberAnimation animation: NumberAnimation {
        target: root
        property: "leg"
        from: 0
        to: root.offsets.length + 1
        duration: (root.offsets.length + 1) * root.stepMs
    }

    x: {
        const path = [0, ...root.offsets, 0, 0];
        const step = Math.floor(root.leg);
        return path[step] + (path[step + 1] - path[step]) * (root.leg - step);
    }

    function shake(): void {
        root.animation.restart();
    }
}
