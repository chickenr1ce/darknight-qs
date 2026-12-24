pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import "ContextMenuLogic.js" as ContextMenuLogic

// One menu surface of the ContextMenu: an optional header over a scrollable
// column of rows. It fits its widest row between Globals.menuWidth and
// Globals.menuMaxWidth and never grows past maxHeight.
Rectangle {
    id: root

    property var entries: []
    // { image, color, name, detail } or null.
    property var header: null
    property int activeIndex: -1
    property real maxHeight: Infinity

    readonly property real headerHeight: root.header ? Globals.menuHeaderHeight : 0

    signal hovered(index: int)
    signal picked(index: int)

    width: Math.min(Globals.menuMaxWidth, Math.max(Globals.menuWidth, idRows.implicitWidth + 2 * Globals.menuMargin))
    height: Math.min(root.maxHeight, root.headerHeight + idRows.implicitHeight + 2 * Globals.menuMargin)

    radius: Globals.cardRadius
    color: Colors.background
    border.width: Globals.hairlineHeight
    border.color: Colors.border

    Behavior on opacity {
        HoverFade {}
    }

    RowLayout {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Globals.menuMargin
        }

        height: root.headerHeight
        visible: root.header !== null
        spacing: Globals.rowSpacing

        AppIcon {
            size: Globals.menuHeaderHeight - 2 * Globals.fieldPadding
            source: root.header?.image ?? ""
            name: root.header?.name ?? ""
            tileColor: root.header?.color ?? Colors.cardSecondary
        }

        ColumnLayout {
            Layout.fillWidth: true

            spacing: 0

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: root.header?.name ?? ""
                font.weight: Font.DemiBold
            }

            HintText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: root.header?.detail ?? ""
            }
        }
    }

    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            margins: Globals.menuMargin
        }

        y: Globals.menuMargin + root.headerHeight - height
        visible: root.header !== null
        height: Globals.hairlineHeight
        color: Colors.border
    }

    ScrollArea {
        id: idList

        anchors {
            fill: parent
            margins: Globals.menuMargin
            topMargin: Globals.menuMargin + root.headerHeight
        }

        ColumnLayout {
            id: idRows

            width: idList.width
            spacing: 0

            Repeater {
                id: idRepeater

                model: root.entries

                delegate: MenuRow {
                    id: idMenuRow

                    Layout.fillWidth: true

                    required property var modelData
                    required property int index

                    entry: idMenuRow.modelData
                    active: root.activeIndex === idMenuRow.index
                    indicatorSlot: ContextMenuLogic.hasIndicator(root.entries)
                    onEntered: root.hovered(idMenuRow.index)
                    onClicked: root.picked(idMenuRow.index)
                }
            }
        }
    }

    function rowAt(index: int): Item {
        return idRepeater.itemAt(index);
    }

    function reveal(index: int): void {
        const row = root.rowAt(index);
        if (row)
            idList.reveal(row);
    }
}
