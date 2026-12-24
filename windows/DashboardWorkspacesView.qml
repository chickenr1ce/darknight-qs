pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.dev
import qs.services

// Dashboard Workspaces tab, design 1a: one non-wrapping row of workspace maps
// per enabled monitor, each map drawing its windows at their real positions.
// Clicks switch, a drag moves a window, right click opens its menu, and middle
// click closes it; the dashboard stays open for all of them.
Item {
    id: root

    property alias menu: idMenu
    readonly property bool tabVisible: root.visible && DashboardService.dashboardVisible

    // Follows WorkspaceService.model except during a drag: title and urgency
    // updates arrive constantly, and a rebuild would destroy the pressed
    // delegate mid-gesture.
    property var shownModel: []

    // The hovered window's record. It can outlive its delegate: a middle-click
    // close destroys that without an exit event.
    property var hoveredWindow: null

    // The dragged window while a drag runs: { address, sourceId, color, width,
    // height }; the ghost follows ghostPosition.
    property var drag: null
    property point ghostPosition: Qt.point(0, 0)
    // The workspace a drop would move to, or -1.
    property int dropId: -1

    // The window the menu belongs to, copied when it opens so that a model
    // rebuild cannot pull the data out from under it.
    property var menuWindow: null

    implicitWidth: idLayout.implicitWidth
    implicitHeight: idLayout.implicitHeight

    // A tab switch or a dashboard close must not leave a ghost or an open menu
    // behind, and must not commit a move the pointer never completed.
    onTabVisibleChanged: {
        if (root.tabVisible)
            return;
        root.clearDrag();
        idMenu.closeMenu();
    }

    Binding {
        target: WorkspaceService
        property: "visibleTab"
        value: root.tabVisible
    }

    Binding {
        target: root
        property: "shownModel"
        value: WorkspaceService.model
        when: root.drag === null
        restoreMode: Binding.RestoreNone
    }

    Connections {
        target: WorkspaceService

        function onModelChanged(): void {
            if (!root.inModel(root.menuWindow))
                idMenu.closeMenu();
            if (!root.inModel(root.hoveredWindow))
                root.hoveredWindow = null;
        }
    }

    ColumnLayout {
        id: idLayout

        anchors.fill: parent

        spacing: Globals.spacing

        ScrollArea {
            id: idScroll

            Layout.fillWidth: true
            Layout.fillHeight: true

            gutter: Globals.scrollbarGutter

            Column {
                width: idScroll.bodyWidth
                spacing: Globals.spacing

                Repeater {
                    id: idMonitors

                    model: root.shownModel

                    delegate: Column {
                        id: idMonitor

                        required property var modelData

                        readonly property var monitor: idMonitor.modelData.monitor
                        readonly property alias maps: idMaps

                        width: parent.width
                        spacing: Globals.listSpacing

                        RowLayout {
                            width: parent.width
                            spacing: Globals.rowSpacing

                            Caption {
                                text: idMonitor.monitor.name
                                color: Colors.text
                            }

                            HintText {
                                text: Math.round(idMonitor.monitor.logicalWidth) + "×" + Math.round(idMonitor.monitor.logicalHeight)
                                color: Colors.textFaint
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Globals.hairlineHeight

                                color: Colors.border
                            }

                            Caption {
                                visible: MonitorService.multiMonitor && idMonitor.monitor.focused
                                text: qsTr("focused")
                                color: Colors.accent
                            }
                        }

                        Row {
                            id: idTileRow

                            width: parent.width
                            spacing: Globals.rowSpacing

                            Repeater {
                                id: idMaps

                                model: idMonitor.modelData.tiles

                                delegate: Column {
                                    id: idTile

                                    required property var modelData

                                    readonly property bool compact: idTile.width < Globals.workspaceTileCompactWidth
                                    readonly property bool current: idTile.modelData.state === "current"
                                    readonly property color numberColor: idTile.current ? Colors.accent : Colors.text
                                    readonly property alias map: idMap

                                    width: WorkspaceService.tileWidth(idTileRow.width, idMonitor.modelData.tiles.length, Globals.rowSpacing)
                                    spacing: Globals.listSpacing

                                    Rectangle {
                                        id: idMap

                                        readonly property bool dropTarget: root.dropId === idTile.modelData.id

                                        width: parent.width
                                        height: idMonitor.monitor.logicalWidth <= 0 ? width
                                            : width * idMonitor.monitor.logicalHeight / idMonitor.monitor.logicalWidth

                                        radius: Globals.cardRadius
                                        color: idMap.dropTarget ? Colors.accentDim
                                            : idTile.modelData.empty ? "transparent" : Colors.backgroundSecondary
                                        border.width: idTile.current ? Globals.workspaceTileCurrentBorderWidth : Globals.hairlineHeight
                                        border.color: idMap.dropTarget || idTile.current ? Colors.accent
                                            : idTile.modelData.state !== "shown" ? Colors.border
                                            : Colors.mixInto(Colors.border, Colors.accent, Globals.workspaceTileShownBorderMix)

                                        // On press, not release: the background has no drag, so
                                        // nothing waits for the button to lift.
                                        MouseArea {
                                            anchors.fill: parent

                                            cursorShape: Qt.PointingHandCursor
                                            onPressed: WorkspaceService.switchTo(idTile.modelData.id)
                                        }

                                        Icon {
                                            anchors.centerIn: parent

                                            visible: idTile.modelData.empty
                                            text: Icons.plus
                                            size: Globals.uiCaptionSize
                                            color: Colors.textFaint
                                        }

                                        Repeater {
                                            model: idTile.modelData.windows

                                            delegate: WorkspaceWindow {
                                                id: idWindow

                                                required property var modelData

                                                readonly property var rect: idWindow.modelData.rect
                                                readonly property real gap: idWindow.modelData.fullscreen ? 0 : Globals.workspaceWindowGap

                                                x: Math.round(idWindow.rect.x * idMap.width + idWindow.gap)
                                                y: Math.round(idWindow.rect.y * idMap.height + idWindow.gap)
                                                width: Math.max(0, idWindow.rect.width * idMap.width - 2 * idWindow.gap)
                                                height: Math.max(0, idWindow.rect.height * idMap.height - 2 * idWindow.gap)

                                                record: idWindow.modelData
                                                onHoveredChanged: {
                                                    if (idWindow.hovered)
                                                        root.hoveredWindow = idWindow.record;
                                                    else if (root.hoveredWindow?.address === idWindow.record.address)
                                                        root.hoveredWindow = null;
                                                }
                                                onClicked: (button, x, y) => {
                                                    if (button === Qt.MiddleButton)
                                                        WorkspaceService.closeWindow(idWindow.record.address);
                                                    else if (button === Qt.RightButton)
                                                        root.openMenu(idWindow.record, idTile.modelData.id, idWindow.mapToItem(root, x, y));
                                                    else
                                                        WorkspaceService.switchTo(idTile.modelData.id);
                                                }
                                                onDragStarted: root.drag = {
                                                    address: idWindow.record.address,
                                                    sourceId: idTile.modelData.id,
                                                    color: idWindow.appColor,
                                                    width: idWindow.width,
                                                    height: idWindow.height
                                                }
                                                onDragMoved: (grab, x, y) => {
                                                    if (!root.drag)
                                                        return;
                                                    root.ghostPosition = idWindow.mapToItem(root, x - grab.x, y - grab.y);
                                                    root.updateDropId(idWindow.mapToItem(root, x, y));
                                                }
                                                onDropped: root.drop()
                                                onDragCanceled: root.clearDrag()
                                            }
                                        }
                                    }

                                    RowLayout {
                                        width: parent.width
                                        spacing: Globals.listSpacing

                                        // Centred alone under a map too narrow for its caption.
                                        Caption {
                                            Layout.fillWidth: idTile.compact

                                            horizontalAlignment: idTile.compact ? Text.AlignHCenter : Text.AlignLeft
                                            text: idTile.modelData.id
                                            font.letterSpacing: 0
                                            color: idTile.numberColor
                                        }

                                        HintText {
                                            Layout.fillWidth: true

                                            visible: !idTile.compact
                                            elide: Text.ElideRight
                                            text: idTile.modelData.caption
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: Globals.appDotSize
                                            Layout.preferredHeight: Globals.appDotSize

                                            visible: !idTile.compact && idTile.modelData.urgent
                                            radius: Globals.appDotSize / 2
                                            color: Colors.danger
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Globals.hairlineHeight

            color: Colors.border
        }

        // One fixed line whatever it says, so hovering never reflows the maps.
        HintText {
            id: idStatus

            Layout.fillWidth: true
            Layout.preferredHeight: idStatusMetrics.height

            elide: Text.ElideRight
            text: root.hoveredWindow ? root.hoveredWindow.app + " — " + root.hoveredWindow.title
                : qsTr("Click a workspace or a window to switch. Drag a window onto another workspace to move it.")
        }
    }

    FontMetrics {
        id: idStatusMetrics

        font: idStatus.font
    }

    // The ghost of the dragged window, above the rows so no map clips it.
    Rectangle {
        x: root.ghostPosition.x
        y: root.ghostPosition.y
        width: root.drag?.width ?? 0
        height: root.drag?.height ?? 0
        visible: root.drag !== null
        radius: Globals.radius
        color: Colors.mixInto(Colors.backgroundSecondary, root.drag?.color ?? Colors.accent, Globals.workspaceWindowFillMix)
        border.width: Globals.hairlineHeight
        border.color: Colors.accent
        opacity: 0.85
    }

    ContextMenu {
        id: idMenu

        anchors.fill: parent

        items: root.menuWindow ? WorkspaceService.windowMenuItems(root.menuWindow) : []
        header: {
            const record = root.menuWindow;
            return !record ? null : {
                image: record.icon,
                color: Colors.appColor(record.cls),
                name: record.app || record.cls || record.title,
                detail: record.app || record.cls ? record.title : ""
            };
        }
        onClosed: Qt.callLater(() => {
            if (!idMenu.opened)
                root.menuWindow = null;
        })
        onTriggered: item => WorkspaceService.runMenuItem(item, root.menuWindow)
    }

    function openMenu(record: var, workspaceId: int, point: point): void {
        root.menuWindow = Object.assign({}, record, { workspaceId: workspaceId });
        idMenu.openAt(point.x, point.y);
    }

    // The source workspace is not a drop target: no highlight on a move that
    // would be a no-op.
    function updateDropId(point: point): void {
        const rects = [];
        for (let i = 0; i < idMonitors.count; i++) {
            const maps = idMonitors.itemAt(i).maps;
            for (let k = 0; k < maps.count; k++) {
                const tile = maps.itemAt(k);
                const corner = tile.map.mapToItem(root, 0, 0);
                rects.push({ id: tile.modelData.id, x: corner.x, y: corner.y, width: tile.map.width, height: tile.map.height });
            }
        }
        root.dropId = WorkspaceService.moveDecision(root.drag.sourceId, WorkspaceService.dropTarget(point, rects));
    }

    function drop(): void {
        if (!root.drag)
            return;
        const address = root.drag.address;
        const target = root.dropId;
        root.clearDrag();
        if (target >= 1)
            WorkspaceService.moveWindow(address, target);
    }

    function clearDrag(): void {
        root.drag = null;
        root.dropId = -1;
    }

    function inModel(record: var): bool {
        return record !== null && WorkspaceService.model.some(monitor => monitor.tiles.some(tile =>
            tile.windows.some(window => window.address === record.address)));
    }

    function registerProbe(): void {
        DevGeometry.register("dashboard.workspaces", root);
    }
}
