pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services
import "Json.js" as Json
import "MonitorLogic.js" as MonitorLogic

Singleton {
    id: root

    readonly property var screenNames: Globals.screensByPosition.map(screen => screen.name)

    property int workspacesPerMonitor: 5
    property var monitors: []
    property var monitorNames: []
    property bool monitorsLoaded: false
    property bool toggleSettling: false
    property bool settleGraceUsed: false
    property int toggleEpoch: 0
    property int pollEpoch: 0
    // { mode, position, scale } per output, captured just before it starts
    // mirroring and restored on extend and on re-enable.
    property var geometryMemory: ({})

    readonly property var enabledMonitors: root.monitors.filter(monitor => !monitor.disabled)
    readonly property bool multiMonitor: root.enabledMonitors.length > 1
    readonly property bool toggleBusy: idCommandProcess.running || root.toggleSettling

    readonly property int screenCount: Globals.screensByPosition.length

    readonly property var orderedMonitors: MonitorLogic.orderMonitors(Globals.primaryMonitor, root.screenNames)

    onScreenCountChanged: root.refreshMonitors()

    StateFile {
        id: idMonitorState

        name: "monitor-settings"
        onParsed: text => root.applySettings(text)
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshMonitors()
    }

    QueuedProcess {
        id: idMonitorsRun

        command: ["hyprctl", "monitors", "all", "-j"]
        prepare: root.startMonitorPoll
        onDone: root.applyMonitors(idMonitorsRun.text)
    }

    Process {
        id: idCommandProcess

        onExited: root.refreshMonitors()
    }

    Timer {
        id: idCommandWatchdog

        interval: 5000
        repeat: false
        onTriggered: {
            if (idCommandProcess.running) {
                idCommandProcess.running = false;
                root.toggleSettling = false;
                root.refreshMonitors();
                return;
            }
            if (!root.toggleSettling)
                return;
            if (!root.settleGraceUsed) {
                root.settleGraceUsed = true;
                idCommandWatchdog.restart();
                return;
            }
            root.toggleSettling = false;
            idMonitorsRun.running = false;
            root.refreshMonitors();
        }
    }

    function isValidPrimary(name: string): bool {
        return name === "" || root.screenNames.includes(name);
    }

    function setPrimary(name: string): void {
        Globals.primaryMonitorOverride = root.isValidPrimary(name) ? name : "";
        root.saveSettings();
    }

    function firstWorkspaceFor(monitorName: string): int {
        return MonitorLogic.firstWorkspaceFor(root.orderedMonitors, monitorName, root.workspacesPerMonitor);
    }

    function focusedScreen(): var {
        const names = Quickshell.screens.map(screen => screen.name);
        const name = MonitorLogic.pickScreenName(Hyprland.focusedMonitor?.name ?? "", Globals.primaryMonitor, names);
        return Quickshell.screens[names.indexOf(name)] ?? null;
    }

    function setWorkspacesPerMonitor(value): void {
        const next = MonitorLogic.clampWorkspacesPerMonitor(value, root.workspacesPerMonitor);
        if (next === root.workspacesPerMonitor)
            return;
        root.workspacesPerMonitor = next;
        root.saveSettings();
    }

    function monitorByName(name: string): var {
        return root.monitors.find(monitor => monitor.name === name) ?? null;
    }

    function rowState(name: string): var {
        return MonitorLogic.displayRowState(root.monitors, name);
    }

    function mirrorChoices(name: string): var {
        return MonitorLogic.eligibleSources(name, root.monitors);
    }

    function refreshMonitors(): void {
        idMonitorsRun.request();
    }

    // A drain bypasses refreshMonitors, so it re-checks the two-process
    // exclusion itself: hyprctl eval owns the compositor while it runs, and
    // its own exit requests the refresh that takes over.
    function startMonitorPoll(): bool {
        if (idCommandProcess.running)
            return false;
        root.pollEpoch = root.toggleEpoch;
        return true;
    }

    function applyMonitors(text: string): void {
        const parsed = Json.parse(text);
        root.monitorsLoaded = true;
        if (!Array.isArray(parsed))
            return;
        const list = MonitorLogic.monitorEntries(parsed);
        const names = list.map(monitor => monitor.name);
        if (JSON.stringify(list) !== JSON.stringify(root.monitors))
            root.monitors = list;
        if (JSON.stringify(names) !== JSON.stringify(root.monitorNames))
            root.monitorNames = names;
        if (root.pollEpoch === root.toggleEpoch)
            root.toggleSettling = false;
    }

    function runSpec(spec: string): void {
        root.toggleEpoch += 1;
        root.settleGraceUsed = false;
        root.toggleSettling = true;
        idCommandProcess.command = ["hyprctl", "eval", spec];
        idCommandProcess.running = true;
        idCommandWatchdog.restart();
    }

    function setEnabled(name: string, enabled: bool): void {
        if (root.toggleBusy)
            return;
        const monitor = root.monitorByName(name);
        if (!monitor)
            return;
        const spec = MonitorLogic.setEnabledSpec(name, monitor, enabled, root.multiMonitor, HyprlandDispatch.escapeLua, root.geometryMemory[name] ?? null);
        if (spec === null)
            return;
        if (enabled)
            delete root.geometryMemory[name];
        root.runSpec(spec);
    }

    // source "" ends the mirror. Returns "ok: requested" once the spec is sent, or an
    // "error: ..." line for IPC. The result is the request, not confirmed state.
    function setMirror(name: string, source: string): string {
        if (root.toggleBusy)
            return "error: a display change is in progress";
        const monitor = root.monitorByName(name);
        if (!monitor)
            return "error: unknown display " + name;
        const remembered = root.geometryMemory[name] ?? null;
        const spec = MonitorLogic.setMirrorSpec(name, monitor, source, root.monitors, HyprlandDispatch.escapeLua, remembered);
        if (spec === null)
            return "error: cannot mirror " + name + " onto " + (source === "" ? "its own layout" : source);
        if (source !== "" && monitor.mirrorOf === "" && remembered === null) {
            // Hyprland parks a mirrored output off-screen, so keep the layout it has now.
            root.geometryMemory[name] = { mode: monitor.mode, position: monitor.position, scale: monitor.scale };
        }
        if (source === "")
            delete root.geometryMemory[name];
        root.runSpec(spec);
        return "ok: requested";
    }

    IpcHandler {
        target: "display"

        function mirror(output: string, source: string): string {
            return root.setMirror(output, source);
        }

        function extend(output: string): string {
            return root.setMirror(output, "");
        }

        function list(): string {
            return JSON.stringify(root.monitors.map(monitor => ({
                name: monitor.name,
                disabled: monitor.disabled,
                mirrorOf: monitor.mirrorOf
            })));
        }
    }

    function applySettings(jsonText: string): void {
        const parsed = MonitorLogic.parseMonitorSettings(jsonText, root.workspacesPerMonitor);
        if (!parsed)
            return;
        if (parsed.primary !== null)
            Globals.primaryMonitorOverride = parsed.primary;
        root.workspacesPerMonitor = parsed.workspacesPerMonitor;
    }

    function saveSettings(): void {
        idMonitorState.saveJson({ primary: Globals.primaryMonitorOverride, workspacesPerMonitor: root.workspacesPerMonitor });
    }
}
