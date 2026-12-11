pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services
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
    // Geometry captured just before a display starts mirroring, keyed by output
    // name: { mode, position, scale }. Restored on extend and on re-enable.
    // Geometry captured before mirroring, keyed by output name, stored as JSON so the
    // property stays typed.
    property string geometryMemoryJson: "{}"

    readonly property var enabledMonitors: root.monitors.filter(monitor => !monitor.disabled)
    readonly property bool multiMonitor: root.enabledMonitors.length > 1
    readonly property bool toggleBusy: idCommandProcess.running || root.toggleSettling

    readonly property int screenCount: Globals.screensByPosition.length

    readonly property var orderedMonitors: MonitorLogic.orderMonitors(Globals.primaryMonitor, root.screenNames)

    onScreenCountChanged: root.refreshMonitors()

    StateFile {
        id: idMonitorState

        name: "monitor-settings"
        createDir: true
        onParsed: text => root.applySettings(text)
    }

    Timer {
        id: idMonitorsTimer

        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshMonitors()
    }

    Process {
        id: idMonitorsProcess

        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: idMonitorsCollector
        onExited: code => idMonitorsRun.finished(code === 0)
    }

    CoalescedRun {
        id: idMonitorsRun

        process: idMonitorsProcess

        starter: root.startMonitorPoll
    }

    StdioCollector {
        id: idMonitorsCollector

        onStreamFinished: root.applyMonitors(idMonitorsCollector.text)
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
            idMonitorsProcess.running = false;
            root.refreshMonitors();
        }
    }

    function isValidPrimary(name: string): bool {
        return name === "" || root.screenNames.indexOf(name) !== -1;
    }

    function setPrimary(name: string): void {
        const next = root.isValidPrimary(name) ? name : "";
        if (next !== Globals.primaryMonitorOverride)
            Globals.primaryMonitorOverride = next;
        root.saveSettings();
    }

    function firstWorkspaceFor(monitorName: string): int {
        return MonitorLogic.firstWorkspaceFor(root.orderedMonitors, monitorName, root.workspacesPerMonitor);
    }

    function focusedScreen(): var {
        const screens = Quickshell.screens;
        const names = [];
        for (let i = 0; i < screens.length; i++)
            names.push(screens[i].name);
        const name = MonitorLogic.pickScreenName(Hyprland.focusedMonitor?.name ?? "", Globals.primaryMonitor, names);
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === name)
                return screens[i];
        }
        return null;
    }

    function clampWorkspacesPerMonitor(value, fallback: int): int {
        return MonitorLogic.clampWorkspacesPerMonitor(value, fallback);
    }

    function setWorkspacesPerMonitor(value): void {
        const next = root.clampWorkspacesPerMonitor(value, root.workspacesPerMonitor);
        if (next === root.workspacesPerMonitor)
            return;
        root.workspacesPerMonitor = next;
        root.saveSettings();
    }

    function monitorByName(name: string): var {
        for (let i = 0; i < root.monitors.length; i++) {
            if (root.monitors[i].name === name)
                return root.monitors[i];
        }
        return null;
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
        idMonitorsProcess.running = true;
        return true;
    }

    function applyMonitors(text: string): void {
        let parsed = null;
        try
        {
            parsed = JSON.parse(text);
        }
        catch (e)
        {
            parsed = null;
        }
        root.monitorsLoaded = true;
        if (!Array.isArray(parsed))
            return;
        const list = [];
        for (let i = 0; i < parsed.length; i++) {
            const entry = MonitorLogic.monitorEntry(parsed[i]);
            if (entry !== null)
                list.push(entry);
        }
        const names = [];
        for (let i = 0; i < list.length; i++)
            names.push(list[i].name);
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
        const remembered = root.rememberedGeometry(name);
        const spec = MonitorLogic.setEnabledSpec(name, monitor, enabled, root.multiMonitor, HyprlandDispatch.escapeLua, remembered);
        if (spec === null)
            return;
        if (enabled)
            root.forgetGeometry(name);
        root.runSpec(spec);
    }

    function rememberedGeometry(name: string): var {
        return JSON.parse(root.geometryMemoryJson)[name] ?? null;
    }

    function forgetGeometry(name: string): void {
        const memory = JSON.parse(root.geometryMemoryJson);
        if (!(name in memory))
            return;
        delete memory[name];
        root.geometryMemoryJson = JSON.stringify(memory);
    }

    // source "" ends the mirror. Returns "ok: requested" once the spec is sent, or an
    // "error: ..." line for IPC. The result is the request, not confirmed state.
    function setMirror(name: string, source: string): string {
        if (root.toggleBusy)
            return "error: a display change is in progress";
        const monitor = root.monitorByName(name);
        if (!monitor)
            return "error: unknown display " + name;
        const remembered = root.rememberedGeometry(name);
        const spec = MonitorLogic.setMirrorSpec(name, monitor, source, root.monitors, HyprlandDispatch.escapeLua, remembered);
        if (spec === null)
            return "error: cannot mirror " + name + " onto " + (source === "" ? "its own layout" : source);
        if (source !== "" && monitor.mirrorOf === "" && remembered === null) {
            // Hyprland parks a mirrored output off-screen, so keep the layout it has now.
            const memory = JSON.parse(root.geometryMemoryJson);
            memory[name] = { mode: monitor.mode, position: monitor.position, scale: monitor.scale };
            root.geometryMemoryJson = JSON.stringify(memory);
        }
        if (source === "")
            root.forgetGeometry(name);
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
        if (parsed.primary !== null && parsed.primary !== Globals.primaryMonitorOverride)
            Globals.primaryMonitorOverride = parsed.primary;
        if (parsed.workspacesPerMonitor !== root.workspacesPerMonitor)
            root.workspacesPerMonitor = parsed.workspacesPerMonitor;
    }

    function saveSettings(): void {
        const payload = {};
        payload["primary"] = Globals.primaryMonitorOverride;
        payload["workspacesPerMonitor"] = root.workspacesPerMonitor;
        idMonitorState.saveJson(payload);
    }
}
