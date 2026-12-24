import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import "ContextMenuLogic.js" as ContextMenuLogic

// One ContextMenu entry: an item, a section label or a separator. The slot for
// the check mark exists only while some item of the same list carries one.
Item {
    id: root

    required property var entry
    property bool active: false
    property bool indicatorSlot: false

    readonly property bool isItem: root.entry.kind === "item"
    readonly property bool isLabel: root.entry.kind === "label"
    readonly property bool isSeparator: root.entry.kind === "separator"

    signal entered()
    signal clicked()

    implicitWidth: idRow.implicitWidth + 2 * Globals.pillHPadding + Globals.scrollbarWidth
    implicitHeight: root.isSeparator ? Globals.menuSeparatorHeight
        : root.isLabel ? Globals.menuLabelHeight : Globals.menuItemHeight

    opacity: root.entry.enabled !== false ? 1 : 0.4

    Rectangle {
        anchors.fill: parent

        visible: root.isItem
        radius: Globals.pillRadius
        color: Colors.selection
        opacity: root.active ? 1 : 0

        Behavior on opacity {
            HoverFade {}
        }
    }

    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Globals.cardPadding
            rightMargin: Globals.cardPadding
        }

        visible: root.isSeparator
        height: Globals.hairlineHeight
        color: Colors.border
    }

    RowLayout {
        id: idRow

        anchors {
            fill: parent
            leftMargin: Globals.pillHPadding
            rightMargin: Globals.pillHPadding + Globals.scrollbarWidth
        }

        visible: !root.isSeparator
        spacing: Globals.rowSpacing

        Icon {
            Layout.preferredWidth: Globals.menuGlyphWidth

            visible: root.isItem && root.indicatorSlot
            size: Globals.uiCaptionSize
            color: root.active ? Colors.accent : Colors.textSubtle
            text: !root.entry.checked ? "" : root.entry.check === "radio" ? Icons.circle : Icons.check
        }

        Item {
            Layout.preferredWidth: Globals.menuGlyphWidth
            Layout.preferredHeight: Globals.menuGlyphWidth

            visible: root.isItem

            Icon {
                anchors.centerIn: parent

                visible: !root.entry.image
                text: root.entry.glyph || ""
                color: root.entry.danger ? Colors.danger : root.active ? Colors.accent : Colors.textSubtle
            }

            Image {
                anchors.fill: parent

                source: root.entry.image || ""
                sourceSize.width: Globals.menuGlyphWidth
                sourceSize.height: Globals.menuGlyphWidth
                fillMode: Image.PreserveAspectFit
            }
        }

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.isLabel ? root.entry.text.toUpperCase() : root.entry.text
            color: root.entry.danger ? Colors.danger : root.isLabel ? Colors.textSubtle : Colors.text

            font {
                pixelSize: root.isLabel ? Globals.uiCaptionSize : Globals.uiBodySize
                weight: root.isLabel ? Font.Medium : Font.Normal
                letterSpacing: root.isLabel ? Globals.uiLetterSpacing : 0
            }
        }

        HintText {
            visible: root.isItem && !idChevron.visible && text !== ""
            text: root.entry.hint || ""
            font.family: Globals.fontFamily
        }

        Icon {
            id: idChevron

            visible: root.isItem && ContextMenuLogic.hasSubmenu(root.entry)
            text: Icons.chevronRight
            size: Globals.uiCaptionSize
            color: Colors.textSubtle
        }
    }

    MouseArea {
        anchors.fill: parent

        enabled: ContextMenuLogic.isActionable(root.entry)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.entered()
        onClicked: root.clicked()
    }
}
