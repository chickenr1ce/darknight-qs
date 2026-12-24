pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services
import "WorkspaceLogic.js" as WorkspaceLogic

Singleton {
    id: root

    // Set by the view while the Workspaces tab is on screen; the refresh path
    // and the model rebuild only run then.
    property bool visibleTab: false
    property var model: []
    property bool rebuildPending: false

    readonly property string focusedMonitorName: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    readonly property var hyprMonitors: Hyprland.monitors?.values ?? []
    readonly property var hyprWorkspaces: Hyprland.workspaces?.values ?? []
    readonly property var hyprToplevels: Hyprland.toplevels?.values ?? []

    // Socket2 events that change geometry, stacking, the float/fullscreen
    // state, workspace membership, focus, urgency, or a window title.
    readonly property var layoutEvents: [
        "openwindow", "closewindow", "movewindow", "movewindowv2",
        "changefloatingmode", "fullscreen", "workspace", "workspacev2",
        "focusedmon", "moveworkspace", "moveworkspacev2", "activewindowv2",
        "urgent", "windowtitlev2"
    ]

    onVisibleTabChanged: {
        if (!root.visibleTab) {
            idWorkspacesRefreshTimer.stop();
            return;
        }
        root.refresh();
        root.rebuild();
    }

    Connections {
        target: Hyprland

        function onRawEvent(event): void {
            if (root.visibleTab && root.layoutEvents.includes(event.name))
                idWorkspacesRefreshTimer.restart();
        }

        function onActiveToplevelChanged(): void {
            root.scheduleRebuild();
        }

        function onFocusedMonitorChanged(): void {
            root.scheduleRebuild();
        }
    }

    // One restartable timer coalesces a burst of socket2 events into a single
    // Hyprland.refresh*() round trip.
    Timer {
        id: idWorkspacesRefreshTimer

        interval: Globals.workspacesRefreshMs
        onTriggered: root.refresh()
    }

    // lastIpcObject is a snapshot that only moves on a refresh, and a changed
    // snapshot does not reliably re-run a JS binding that reads it, so each
    // watched object drives an explicit, coalesced rebuild.
    Instantiator {
        model: root.visibleTab ? Hyprland.toplevels : null

        delegate: Connections {
            required property var modelData

            target: modelData
            function onLastIpcObjectChanged(): void {
                root.scheduleRebuild();
            }
        }
    }

    Instantiator {
        model: root.visibleTab ? Hyprland.monitors : null

        delegate: Connections {
            required property var modelData

            target: modelData
            function onActiveWorkspaceChanged(): void {
                root.scheduleRebuild();
            }
            function onFocusedChanged(): void {
                root.scheduleRebuild();
            }
        }
    }

    Instantiator {
        model: root.visibleTab ? Hyprland.workspaces : null

        delegate: Connections {
            required property var modelData

            target: modelData
            function onActiveChanged(): void {
                root.scheduleRebuild();
            }
            function onFocusedChanged(): void {
                root.scheduleRebuild();
            }
            function onUrgentChanged(): void {
                root.scheduleRebuild();
            }
        }
    }

    Connections {
        target: Hyprland.toplevels

        function onValuesChanged(): void {
            root.scheduleRebuild();
        }
    }

    Connections {
        target: Hyprland.monitors

        function onValuesChanged(): void {
            root.scheduleRebuild();
        }
    }

    Connections {
        target: Hyprland.workspaces

        function onValuesChanged(): void {
            root.scheduleRebuild();
        }
    }

    Connections {
        target: MonitorService

        function onEnabledMonitorsChanged(): void {
            root.scheduleRebuild();
        }
        function onMonitorsChanged(): void {
            root.scheduleRebuild();
        }
        function onOrderedMonitorsChanged(): void {
            root.scheduleRebuild();
        }
        function onWorkspacesPerMonitorChanged(): void {
            root.scheduleRebuild();
        }
    }

    function refresh(): void {
        Hyprland.refreshToplevels();
        Hyprland.refreshMonitors();
        Hyprland.refreshWorkspaces();
    }

    function scheduleRebuild(): void {
        if (!root.visibleTab || root.rebuildPending)
            return;
        root.rebuildPending = true;
        Qt.callLater(root.rebuild);
    }

    function rebuild(): void {
        root.rebuildPending = false;
        root.model = WorkspaceLogic.model(root.snapshot());
    }

    // --- one-line delegates into WorkspaceLogic ---
    function tileWidth(viewWidth, count, gap): real {
        return WorkspaceLogic.tileWidth(viewWidth, count, gap);
    }

    function dropTarget(point, tileRects): var {
        return WorkspaceLogic.dropTarget(point, tileRects);
    }

    function moveDecision(sourceId, targetId): int {
        return WorkspaceLogic.moveDecision(sourceId, targetId);
    }

    // --- model plumbing ---

    // Every live read the model needs, captured once as plain data. The rules
    // that turn it into the model live in WorkspaceLogic.
    function snapshot(): var {
        return Object.assign(root.monitorsSnapshot(), {
            toplevels: root.hyprToplevels.map(root.toplevelSnapshot),
            workspaces: root.hyprWorkspaces.map(workspace => ({ id: workspace.id, active: workspace.active })),
            focusedName: root.focusedMonitorName,
            focusedAddress: Hyprland.activeToplevel?.address ?? ""
        });
    }

    // The monitor half alone, for callers that need no window data.
    function monitorsSnapshot(): var {
        const names = MonitorService.orderedMonitors;
        const firstWorkspace = {};
        for (const name of names)
            firstWorkspace[name] = MonitorService.firstWorkspaceFor(name);
        return {
            monitorNames: names,
            enabledNames: MonitorService.enabledMonitors.map(monitor => monitor.name),
            monitors: root.hyprMonitors.map(WorkspaceLogic.monitorSnapshot),
            firstWorkspace: firstWorkspace,
            perMonitor: MonitorService.workspacesPerMonitor
        };
    }

    function toplevelSnapshot(top): var {
        const ipc = top.lastIpcObject ?? {};
        return {
            address: top.address,
            title: top.title,
            urgent: top.urgent,
            app: AppService.appNameForClass(ipc["class"]),
            icon: AppService.iconForClass(ipc["class"]),
            ipc: ipc
        };
    }

    // --- window menu ---
    function windowMenuItems(record): var {
        return WorkspaceLogic.windowMenuItems(record, root.windowMoveTargets(record));
    }

    function windowMoveTargets(record): var {
        const snapshot = root.monitorsSnapshot();
        const entries = WorkspaceLogic.monitorEntries(snapshot);
        return WorkspaceLogic.moveTargets(entries.map(entry => ({ name: entry.monitor.name })),
            entries.map(entry => ({ first: entry.first, count: snapshot.perMonitor })), record?.workspaceId ?? -1);
    }

    function runMenuItem(item, record): void {
        const action = WorkspaceLogic.menuAction(item);
        if (!record || action === "")
            return;
        if (action === "moveWindow")
            root.moveWindow(record.address, item.workspace);
        else
            root[action](action.startsWith("copy") ? record : record.address);
    }

    function copyWindowClass(record): void {
        AppService.copyText(record?.cls);
    }

    function copyWindowTitle(record): void {
        AppService.copyText(record?.title);
    }

    // --- dispatch actions ---
    function switchTo(id): void {
        // The dashboard stays open so the map shows the switch land.
        HyprlandDispatch.focusWorkspaceInPlace(id);
    }

    function focusWindow(address): void {
        if (!address)
            return;
        DashboardService.close();
        HyprlandFocus.focusAddress(String(address));
    }

    function windowChanged(): void {
        Hyprland.refreshToplevels();
        root.scheduleRebuild();
    }

    function moveWindow(address, id): void {
        if (HyprlandDispatch.moveWindowToWorkspace(address, id, false))
            root.windowChanged();
    }

    function toggleFloating(address): void {
        if (HyprlandDispatch.toggleFloating(address))
            root.windowChanged();
    }

    function toggleFullscreen(address): void {
        if (HyprlandDispatch.toggleFullscreen(address, "fullscreen"))
            root.windowChanged();
    }

    // Graceful close, the same call the Apps tab's Kill uses; nothing is
    // force-killed and an app may still prompt to save.
    function closeWindow(address): void {
        const target = WorkspaceLogic.normalizeAddress(address);
        if (target === "")
            return;
        root.hyprToplevels.find(top => WorkspaceLogic.normalizeAddress(top.address) === target)?.wayland?.close();
        root.windowChanged();
    }
}
