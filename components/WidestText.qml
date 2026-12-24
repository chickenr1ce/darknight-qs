import QtQuick

// The width of the widest of several texts, for a slot that must not move when
// its text changes. Reading the font keeps it live when the family changes.
FontMetrics {
    id: root

    property var texts: []
    readonly property real widest: root.font ? Math.max(0, ...root.texts.map(text => root.advanceWidth(text))) : 0
}
