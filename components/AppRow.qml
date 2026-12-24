pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

// One launcher result: artwork, name and running state, or the "Run …" row,
// which has no record. The action buttons replace the running state while the
// row is selected or hovered.
Item {
    id: root

    // A row of AppService.browseRows() or resultRows(); headers are not ours.
    required property var row
    property bool selected: false
    // The search text to highlight; empty while browsing.
    property string query: ""

    readonly property var record: root.row.record ?? null
    readonly property bool isRun: root.row.kind === "run"
    readonly property string name: root.record?.name ?? root.row.query ?? ""
    readonly property bool pinned: root.record !== null && AppService.isPinned(root.record.id)
    readonly property int runningCount: root.record ? AppService.runningCount(root.record) : 0
    readonly property real actionsWidth: 4 * (Globals.uiCaptionSize + 2 * Globals.iconButtonPadding)
        + Globals.hairlineHeight + 4 * Globals.listSpacing
    readonly property bool actionsActive: root.record !== null && (root.selected || idMouse.containsMouse)

    signal entered()
    signal activated(keep: bool)
    // `x` and `y` are where the menu should open, in this row's coordinates.
    signal menuRequested(x: real, y: real)

    implicitHeight: idContent.implicitHeight + 2 * Globals.cardPadding

    Accessible.role: Accessible.ListItem
    Accessible.name: root.name

    component RowAction: IconButton {
        glyphSize: Globals.uiCaptionSize
    }

    Rectangle {
        anchors.fill: parent

        visible: root.selected
        radius: Globals.cardRadius
        color: Colors.selection
    }

    Rectangle {
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            topMargin: Globals.cardPadding
            bottomMargin: Globals.cardPadding
        }

        visible: root.selected
        width: Globals.appRailWidth
        radius: Globals.appRailWidth / 2
        color: Colors.accent
    }

    RowLayout {
        id: idContent

        anchors {
            fill: parent
            leftMargin: Globals.cardHPadding
            rightMargin: Globals.cardHPadding + Globals.scrollbarWidth
            topMargin: Globals.cardPadding
            bottomMargin: Globals.cardPadding
        }

        spacing: Globals.rowSpacing

        AppIcon {
            source: root.record ? AppService.iconFor(root.record) : ""
            name: root.name
            glyph: root.isRun ? Icons.terminal : ""
            tileColor: root.isRun ? Colors.cardSecondary : Colors.appColor(root.name)
        }

        ColumnLayout {
            Layout.fillWidth: true

            spacing: 0

            UiText {
                Layout.fillWidth: true

                textFormat: root.query !== "" ? Text.StyledText : Text.PlainText
                elide: Text.ElideRight
                text: root.isRun ? AppService.escapeHtml(qsTr("Run “%1”").arg(root.name))
                    : root.query !== "" ? AppService.markup(root.name, root.query, Colors.accent) : root.name
            }

            HintText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: root.isRun ? qsTr("Run as a shell command") : root.record?.genericName ?? ""
            }
        }

        // As wide as the buttons, so the name keeps its room on hover.
        Item {
            id: idActionsSlot

            Layout.preferredWidth: root.actionsWidth

            visible: root.record !== null

            RowLayout {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                visible: !root.actionsActive
                spacing: Globals.listSpacing

                Rectangle {
                    Layout.preferredWidth: Globals.appDotSize
                    Layout.preferredHeight: Globals.appDotSize

                    visible: root.runningCount > 0
                    radius: Globals.appDotSize / 2
                    color: Colors.accent
                }

                HintText {
                    visible: root.runningCount > 0
                    text: root.runningCount

                    font {
                        weight: Font.Medium
                        features: ({ "tnum": 1 })
                    }
                }

                Icon {
                    visible: root.pinned
                    text: Icons.star
                    size: Globals.uiCaptionSize
                    color: Colors.accent
                }
            }
        }
    }

    MouseArea {
        id: idMouse

        anchors.fill: parent

        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onEntered: root.entered()
        onClicked: mouse => {
            root.entered();
            if (mouse.button === Qt.RightButton)
                root.menuRequested(mouse.x, mouse.y);
            else if (!root.actionsActive || mouse.x < idContent.x + idActionsSlot.x)
                root.activated(mouse.button === Qt.MiddleButton);
        }

        Loader {
            anchors {
                right: parent.right
                rightMargin: Globals.cardHPadding + Globals.scrollbarWidth
                verticalCenter: parent.verticalCenter
            }

            active: root.actionsActive
            sourceComponent: idActions
        }
    }

    Component {
        id: idActions

        RowLayout {
            spacing: Globals.listSpacing

            RowAction {
                glyph: Icons.focus
                disabled: root.runningCount === 0
                accessibleName: qsTr("Focus %1").arg(root.name)
                onClicked: AppService.focusWindows(root.record)
            }

            RowAction {
                id: idKill

                glyph: Icons.close
                disabled: root.runningCount === 0
                hoverColor: Colors.danger
                accessibleName: qsTr("Kill %1").arg(root.name)
                onClicked: AppService.killWindows(root.record)
                onHoveredChanged: idKillDelay.due = false

                Timer {
                    id: idKillDelay

                    property bool due: false

                    running: idKill.hovered
                    interval: Globals.tooltipDelayMs
                    onTriggered: idKillDelay.due = true
                }

                Rectangle {
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.top
                        bottomMargin: Globals.listSpacing
                    }

                    width: idKillTip.implicitWidth + 2 * Globals.pillHPadding
                    height: idKillTip.implicitHeight + 2 * Globals.pillVPadding
                    visible: idKillDelay.due && root.runningCount > 0
                    radius: Globals.pillRadius
                    color: Colors.panel
                    border.width: Globals.hairlineHeight
                    border.color: Colors.panelBorder

                    HintText {
                        id: idKillTip

                        anchors.centerIn: parent

                        color: Colors.text
                        text: root.runningCount === 1 ? qsTr("Kill %1 (1 window)").arg(root.name)
                            : qsTr("Kill %1 (%2 windows)").arg(root.name).arg(root.runningCount)
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: Globals.hairlineHeight
                Layout.preferredHeight: Globals.appInlineSeparatorHeight

                color: Colors.border
            }

            RowAction {
                glyph: root.pinned ? Icons.star : Icons.starOutline
                restColor: root.pinned ? Colors.accent : Colors.textSecondary
                accessibleName: (root.pinned ? qsTr("Unpin %1") : qsTr("Pin %1")).arg(root.name)
                onClicked: AppService.togglePin(root.record.id)
            }

            RowAction {
                id: idMore

                glyph: Icons.more
                accessibleName: qsTr("More actions for %1").arg(root.name)
                onClicked: {
                    const corner = idMore.mapToItem(root, 0, idMore.height);
                    root.menuRequested(corner.x, corner.y);
                }
            }
        }
    }
}
