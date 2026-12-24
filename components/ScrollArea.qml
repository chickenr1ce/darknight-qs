import QtQuick
import QtQuick.Controls as Controls
import qs.components
import qs.config

// Vertical scroll container with the shared bar and wheel behaviour. Put one
// column inside and size it with `width: <area>.bodyWidth`; the area is as tall
// as that column, up to maxHeight.
Item {
    id: root

    default property alias content: idFlickable.flickableData
    property alias flickable: idFlickable
    property alias wheel: idWheel
    property real maxHeight: Infinity
    // Space kept free for the scroll bar.
    property real gutter: Globals.scrollbarWidth
    // How far the view reaches past its own left and right edges, so row washes
    // are not clipped.
    property real overhang: 0

    readonly property real bodyHeight: idFlickable.contentHeight
    readonly property real bodyWidth: root.width - root.gutter

    signal wheelStarted()

    implicitHeight: Math.min(root.bodyHeight, root.maxHeight)

    Flickable {
        id: idFlickable

        anchors {
            fill: parent
            leftMargin: -root.overhang
            rightMargin: -root.overhang
        }

        contentWidth: idFlickable.width
        contentHeight: idFlickable.contentItem.childrenRect.height
        clip: true
        interactive: idFlickable.contentHeight > idFlickable.height
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: ScrollBar {}
    }

    SmoothWheel {
        id: idWheel

        flickable: idFlickable
        onWheelStarted: root.wheelStarted()
    }

    // Scrolls the least that brings `item`, a child of the column, into view.
    function reveal(item: Item): void {
        idWheel.stop();
        const top = item.y;
        const bottom = item.y + item.height;
        if (top < idFlickable.contentY)
            idFlickable.contentY = top;
        else if (bottom > idFlickable.contentY + idFlickable.height)
            idFlickable.contentY = bottom - idFlickable.height;
    }
}
