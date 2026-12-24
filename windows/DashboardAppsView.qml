pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.components
import qs.config
import qs.dev
import qs.services

// Dashboard Apps tab: a search field over the launcher list. An empty query
// browses the pinned, recent and all-apps sections; a query shows one ranked
// list. The keyboard stays in the search field throughout.
Item {
    id: root

    property alias query: idSearch.text
    property alias menu: idMenu
    // True while the dashboard window is on screen, including its close slide,
    // so the rows (and the panel height) hold until the slide finishes.
    property bool windowShown: DashboardService.dashboardVisible
    // The row the menu belongs to, kept until the menu has closed.
    property var menuRow: null
    property bool menuPinned: false

    readonly property bool launcherActive: root.visible && root.windowShown
    readonly property bool querying: root.query.trim() !== ""
    readonly property AppList activeList: root.querying ? idResults : idBrowse

    implicitWidth: idLayout.implicitWidth
    implicitHeight: idLayout.implicitHeight

    onVisibleChanged: {
        if (root.visible)
            root.resetSearch();
        else
            idMenu.closeMenu();
    }
    // Reads the query itself: `querying` may not have caught up yet.
    onQueryChanged: (root.query.trim() !== "" ? idResults : idBrowse).toTop()
    onQueryingChanged: {
        root.registerLists();
        idBrowse.wheel.stop();
        idResults.wheel.stop();
    }

    Connections {
        target: DashboardService

        function onDashboardVisibleChanged(): void {
            if (DashboardService.dashboardVisible)
                root.resetSearch();
            else
                idMenu.closeMenu();
        }
    }

    // Two of these exist rather than one with a changing model, so the browse
    // rows survive a search and the first keystroke stays fast.
    component AppList: Item {
        id: idAppList

        property var rows: []
        property string highlight: ""
        // Counts launchable rows only, so it matches a row's `appIndex`.
        property int selectedIndex: 0
        readonly property int appCount: idAppList.rows.filter(row => row.kind !== "header").length
        readonly property var selectedRow: idAppList.rows.find(row => row.appIndex === idAppList.selectedIndex) ?? null
        property alias list: idList
        property alias wheel: idWheel

        signal activated(row: var, keep: bool)
        signal menuRequested(row: var, item: Item, x: real, y: real)

        onAppCountChanged: idAppList.move(0)

        ListView {
            id: idList

            anchors.fill: parent

            model: idAppList.rows
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            Controls.ScrollBar.vertical: ScrollBar {}

            delegate: Loader {
                id: idEntry

                required property var modelData

                width: ListView.view.width
                sourceComponent: idEntry.modelData.kind === "header" ? idHeader : idRow

                Component {
                    id: idHeader

                    Item {
                        implicitHeight: idTitle.implicitHeight + Globals.listSpacing

                        SectionLabel {
                            id: idTitle

                            anchors {
                                left: parent.left
                                leftMargin: Globals.cardHPadding
                                verticalCenter: parent.verticalCenter
                            }

                            text: root.sectionTitle(idEntry.modelData.key)
                        }

                        HintText {
                            anchors {
                                right: parent.right
                                rightMargin: Globals.cardHPadding + Globals.scrollbarWidth
                                verticalCenter: parent.verticalCenter
                            }

                            text: idEntry.modelData.key === "all" ? idEntry.modelData.count : ""
                            color: Colors.textFaint
                            font.weight: Font.Medium
                        }
                    }
                }

                Component {
                    id: idRow

                    AppRow {
                        id: idAppRow

                        row: idEntry.modelData
                        query: idAppList.highlight
                        selected: idAppRow.row.appIndex === idAppList.selectedIndex
                        onEntered: idAppList.selectedIndex = idAppRow.row.appIndex
                        onActivated: keep => idAppList.activated(idAppRow.row, keep)
                        onMenuRequested: (x, y) => idAppList.menuRequested(idAppRow.row, idAppRow, x, y)
                    }
                }
            }
        }

        SmoothWheel {
            id: idWheel

            flickable: idList
        }

        function toTop(): void {
            idAppList.selectedIndex = 0;
            idList.positionViewAtBeginning();
        }

        function move(delta: int): void {
            idAppList.selectedIndex = Math.max(0, Math.min(idAppList.selectedIndex + delta, idAppList.appCount - 1));
            if (delta !== 0)
                idAppList.revealSelected();
        }

        function revealSelected(): void {
            idWheel.stop();
            if (idAppList.selectedRow)
                idList.positionViewAtIndex(idAppList.selectedRow.rowIndex, ListView.Contain);
        }
    }

    ColumnLayout {
        id: idLayout

        anchors.fill: parent

        spacing: Globals.spacing

        InputField {
            id: idSearch

            Layout.fillWidth: true

            // The field is focused whenever the tab opens, so the hint stays until
            // the user types.
            holdPlaceholder: true
            placeholder: qsTr("Search apps…")
            onKeyPressed: event => root.handleKey(event)
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.activeList.list.contentHeight

            AppList {
                id: idBrowse

                anchors.fill: parent

                visible: !root.querying
                rows: root.launcherActive ? AppService.browseRows() : []
                onActivated: (row, keep) => root.activateRow(row, keep)
                onMenuRequested: (row, item, x, y) => root.openMenu(row, item, x, y)
            }

            AppList {
                id: idResults

                anchors.fill: parent

                visible: root.querying
                rows: root.launcherActive && root.querying ? AppService.resultRows(root.query) : []
                highlight: root.query
                onActivated: (row, keep) => root.activateRow(row, keep)
                onMenuRequested: (row, item, x, y) => root.openMenu(row, item, x, y)
            }
        }

        UiText {
            Layout.fillWidth: true

            visible: idBrowse.appCount === 0 && !root.querying
            text: qsTr("No apps found")
            color: Colors.textSubtle
        }

        ColumnLayout {
            Layout.fillWidth: true

            spacing: Globals.appsFooterGap

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Globals.hairlineHeight

                color: Colors.border
            }

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.spacing

                KeyHint {
                    Layout.fillWidth: false

                    key: "↵"
                    label: qsTr("Open")
                }

                KeyHint {
                    Layout.fillWidth: false

                    key: AppService.workspaceKeys()
                    label: qsTr("On workspace")
                }

                KeyHint {
                    Layout.fillWidth: false

                    key: "→"
                    label: qsTr("More")
                }

                HintText {
                    Layout.fillWidth: true

                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                    text: qsTr("hover a row for actions")
                    color: Colors.textFaint
                }
            }
        }
    }

    ContextMenu {
        id: idMenu

        anchors.fill: parent

        items: AppService.menuDescriptors(root.menuRow, root.menuPinned)
        header: {
            const record = root.menuRow?.record;
            return !record ? null : {
                image: AppService.iconFor(record),
                color: Colors.appColor(record.name),
                name: record.name,
                detail: record.genericName
            };
        }
        onClosed: {
            root.focusSearch();
            Qt.callLater(() => {
                if (!idMenu.opened)
                    root.menuRow = null;
            });
        }
        onTriggered: item => AppService.runMenuItem(item, root.menuRow)
        onTypedText: text => {
            idSearch.text += text;
            root.focusSearch();
        }
    }

    function sectionTitle(key: string): string {
        switch (key) {
        case "pinned":
            return qsTr("Pinned");
        case "recent":
            return qsTr("Recent");
        default:
            return qsTr("All apps");
        }
    }

    function activateRow(row: var, keep: bool): void {
        if (row?.kind === "run")
            AppService.runQuery(row.query);
        else if (row)
            AppService.launch(row.record, keep);
    }

    // Opens at a point inside `item`, the row or a part of it.
    function openMenu(row: var, item: Item, x: real, y: real): void {
        const point = item.mapToItem(root, x, y);
        root.menuPinned = row.record ? AppService.isPinned(row.record.id) : false;
        root.menuRow = row;
        idMenu.openAt(point.x, point.y);
    }

    function openMenuForSelection(): void {
        const appList = root.activeList;
        const row = appList.selectedRow;
        if (!row)
            return;
        appList.revealSelected();
        Qt.callLater(() => {
            const delegate = appList.list.itemAtIndex(row.rowIndex);
            if (delegate)
                root.openMenu(row, delegate, Globals.cardHPadding, delegate.height);
        });
    }

    function handleKey(event: var): void {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const appList = root.activeList;
        const record = appList.selectedRow?.record;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_Backtab:
            appList.move(-1);
            break;
        case Qt.Key_Down:
            appList.move(1);
            break;
        case Qt.Key_Tab:
            appList.move(event.modifiers & Qt.ShiftModifier ? -1 : 1);
            break;
        case Qt.Key_PageUp:
            appList.move(-5);
            break;
        case Qt.Key_PageDown:
            appList.move(5);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            root.activateRow(appList.selectedRow, (event.modifiers & Qt.AltModifier) !== 0);
            break;
        case Qt.Key_Menu:
            root.openMenuForSelection();
            break;
        case Qt.Key_Right:
            // Mid-text the key still moves the cursor.
            if (idSearch.input.cursorPosition !== idSearch.input.length)
                return;
            root.openMenuForSelection();
            break;
        default:
            if (!ctrl)
                return;
            if (event.key === Qt.Key_P) {
                if (record)
                    AppService.togglePin(record.id);
            } else if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
                const workspace = AppService.workspaceFor(event.key - Qt.Key_0);
                if (record && workspace >= 1)
                    AppService.launchOnWorkspace(record, workspace, false);
            } else {
                return;
            }
        }
        event.accepted = true;
    }

    function resetSearch(): void {
        idMenu.closeMenu();
        root.query = "";
        idBrowse.toTop();
        idResults.toTop();
        root.focusSearch();
    }

    // Only while Apps is the active tab: the view stays loaded behind the other
    // tabs, and grabbing focus there would steal it from Settings' search.
    function focusSearch(): void {
        if (DashboardService.activeTab === "apps")
            Qt.callLater(idSearch.focusInput);
    }

    function registerProbe(): void {
        root.registerLists();
        DevGeometry.register("dashboard.apps", root);
    }

    function registerLists(): void {
        DevGeometry.register("dashboard.apps.list", root.activeList.list);
        DevGeometry.register("dashboard.apps.browseList", idBrowse.list);
        DevGeometry.register("dashboard.apps.resultList", idResults.list);
    }

    // Timings for the `appsBench` dev IPC.
    function bench(): var {
        if (!root.launcherActive)
            return { found: false, reason: "launcher inactive" };
        const search = text => root.time(() => {
            root.query = text;
            root.activeList.list.forceLayout();
        });
        const snapshotMs = root.time(AppService.buildRecords);
        search("__bench__");
        return {
            found: true,
            snapshotMs: snapshotMs,
            emptyMs: search(""),
            stepsMs: ["f", "fi", "fir", "fire", "firef"].map(search),
            clearMs: search(""),
            runningMapMs: root.time(AppService.rebuildRunningMap)
        };
    }

    function time(work: var): int {
        const started = Date.now();
        work();
        return Date.now() - started;
    }
}
