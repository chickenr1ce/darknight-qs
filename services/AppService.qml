pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services
import "AppLogic.js" as AppLogic

Singleton {
    id: root

    readonly property string defaultTerminal: "kitty -e"
    readonly property string terminalCommand: String(root.state.terminal || "").trim() || root.defaultTerminal
    readonly property var terminalPrefix: AppLogic.terminalArgv(root.terminalCommand)

    property var state: ({})

    property var iconCache: ({})

    readonly property var entries: root.buildRecords()

    readonly property var toplevels: Hyprland.toplevels?.values ?? []

    readonly property var toplevelClassLists: root.toplevels.map(HyprlandFocus.classSources)

    property int runningMapRevision: 0

    readonly property var runningMap: root.runningMapRevision >= 0
        ? AppLogic.runningCounts(root.entries, root.toplevelClassLists)
        : {}

    readonly property var pinned: root.state.pinned || []
    readonly property var hidden: root.state.hidden || []
    readonly property var recent: root.state.recent || []

    readonly property var visibleEntries: AppLogic.visibleEntries(root.entries, root.hidden)

    readonly property var hiddenEntries: AppLogic.resolveHidden(root.entries, root.hidden).map(hidden => {
        const entry = hidden.entry ?? DesktopEntries.byId(hidden.id);
        return { id: hidden.id, name: entry?.name ?? hidden.id, source: root.iconForName(entry?.icon) };
    })

    onStateChanged: root.saveState()
    onEntriesChanged: root.iconCache = ({})

    StateFile {
        id: idAppState

        name: "app-launcher"
        onParsed: text => root.applyState(text)
    }

    function buildRecords(): var {
        return AppLogic.makeRecords(DesktopEntries.applications.values.filter(Boolean).map(entry => ({
            id: entry.id,
            name: entry.name,
            genericName: entry.genericName,
            keywords: entry.keywords,
            icon: entry.icon,
            startupClass: entry.startupClass,
            runInTerminal: entry.runInTerminal,
            command: entry.command,
            actions: entry.actions,
            entry: entry
        })));
    }

    function rebuildRunningMap(): var {
        root.runningMapRevision = root.runningMapRevision + 1;
        return root.runningMap;
    }

    function iconFor(record): string {
        return root.iconForName(record?.icon);
    }

    function iconForName(name): string {
        if (!name)
            return "";
        return root.iconCache[name] ?? (root.iconCache[name] = Quickshell.iconPath(name, true));
    }

    function entryForClass(cls): DesktopEntry {
        const name = String(cls ?? "").trim();
        return name === "" ? null : DesktopEntries.heuristicLookup(name);
    }

    function iconForClass(cls): string {
        return root.iconForName(root.entryForClass(cls)?.icon);
    }

    function appNameForClass(cls): string {
        return root.entryForClass(cls)?.name || String(cls ?? "").trim();
    }

    // Every launch path ends here: it counts as recent and closes the dashboard.
    function launched(record, keepOpen): void {
        root.recordLaunch(record.id);
        if (!keepOpen)
            DashboardService.close();
    }

    function argvFor(record): var {
        return (record.runInTerminal ? root.terminalPrefix : []).concat(record.command || []);
    }

    function launch(record, keepOpen): void {
        if (!record?.entry)
            return;
        if (record.runInTerminal)
            Quickshell.execDetached(root.argvFor(record));
        else
            record.entry.execute();
        root.launched(record, keepOpen);
    }

    function launchKeep(record): void {
        root.launch(record, true);
    }

    function launchAction(record, index): void {
        const action = record?.entry?.actions?.[index];
        if (!action)
            return;
        action.execute();
        root.launched(record, false);
    }

    function totalWorkspaces(): int {
        return MonitorService.workspacesPerMonitor * Math.max(1, MonitorService.enabledMonitors.length);
    }

    function workspaceFor(n): int {
        return AppLogic.workspaceFor(n, root.totalWorkspaces());
    }

    function workspaceKeys(): string {
        return AppLogic.workspaceKeys(root.totalWorkspaces());
    }

    function workspaceSnapshot(): var {
        const anchorName = DashboardService.anchorScreen?.name ?? "";
        const names = MonitorService.orderedMonitors;
        return {
            orderedNames: names,
            enabledNames: MonitorService.enabledMonitors.map(monitor => monitor.name),
            firstWorkspaces: names.concat([anchorName]).map(name => ({ name: name, first: MonitorService.firstWorkspaceFor(name) })),
            hyprMonitors: (Hyprland.monitors?.values ?? []).map(monitor => ({
                name: monitor.name,
                activeWorkspaceId: monitor.activeWorkspace?.id ?? -1
            })),
            toplevelWorkspaceIds: root.toplevels.map(toplevel => toplevel.workspace?.id ?? null),
            perMonitor: MonitorService.workspacesPerMonitor,
            anchorName: anchorName
        };
    }

    function launchOnWorkspace(record, workspace, keepOpen): void {
        if (!record || workspace < 1)
            return;
        const command = AppLogic.shellCommand(root.argvFor(record));
        if (command !== "" && HyprlandDispatch.execOnWorkspace(command, workspace))
            root.launched(record, keepOpen);
    }

    function copyCommand(record): void {
        root.copyText((record?.command || []).join(" "));
    }

    function copyText(text): void {
        if (text)
            Quickshell.execDetached(["wl-copy", text]);
    }

    function runQuery(text): void {
        const command = (text || "").trim();
        if (command === "")
            return;
        Quickshell.execDetached(root.terminalPrefix.concat(["sh", "-c", command]));
        DashboardService.close();
    }

    function recordLaunch(id): void {
        if (id)
            root.setState({ recent: AppLogic.recordLaunch(root.recent, id, 8) });
    }

    function isPinned(id): bool {
        return root.pinned.includes(id);
    }

    function togglePin(id): void {
        if (id)
            root.setState({ pinned: AppLogic.togglePin(root.pinned, id) });
    }

    function hide(id): void {
        if (id)
            root.setState({ hidden: AppLogic.hide(root.hidden, id) });
    }

    function unhide(id): void {
        if (id)
            root.setState({ hidden: AppLogic.unhide(root.hidden, id) });
    }

    function windowsFor(record): var {
        return AppLogic.windowIndexesFor(record?.keys, root.toplevelClassLists).map(index => root.toplevels[index]);
    }

    function runningCount(record): int {
        return root.runningMap[record?.id] ?? 0;
    }

    function focusWindows(record): void {
        const windows = root.windowsFor(record);
        const target = windows.find(window => window.activated) ?? windows[0];
        if (!target)
            return;
        DashboardService.close();
        HyprlandFocus.focusAddress(target.address);
    }

    function killWindows(record): void {
        root.windowsFor(record).forEach(window => window.wayland?.close());
    }

    function setState(changes): void {
        root.state = Object.assign({}, root.state, changes);
    }

    function setTerminal(value): void {
        root.setState({ terminal: String(value ?? "").trim() });
    }

    function rank(query): var {
        return AppLogic.rank(root.visibleEntries, query);
    }

    function markup(name, query, color): string {
        return AppLogic.markup(name, query, color);
    }

    function escapeHtml(text): string {
        return AppLogic.escapeHtml(text);
    }

    function sections(query): var {
        return AppLogic.sections(root.visibleEntries, root.pinned, root.recent, query);
    }

    function browseRows(): var {
        return AppLogic.browseRows(root.visibleEntries, root.pinned, root.recent);
    }

    function resultRows(query): var {
        return AppLogic.resultRows(root.visibleEntries, root.pinned, root.recent, query);
    }

    function withGlyph(item): var {
        item.glyph = Icons[AppLogic.menuGlyphKey(item)] || "";
        return item;
    }

    function menuDescriptors(row, pinned): var {
        if (!row)
            return [];
        const items = AppLogic.menuItems(row.record, pinned, row.kind === "run",
            root.runningCount(row.record), AppLogic.workspaceMenu(root.workspaceSnapshot()));
        for (const item of items.filter(item => item.kind === "item")) {
            root.withGlyph(item).submenu.forEach(root.withGlyph);
            item.image = root.iconForName(item.image);
        }
        return items;
    }

    function runMenuItem(item, row): void {
        const action = AppLogic.menuAction(item, row);
        if (action)
            root[action.op].apply(root, action.args);
    }

    function applyState(jsonText): void {
        root.state = AppLogic.parseState(jsonText);
    }

    // Reads `state` itself: the lists bound to it still hold the old value when
    // onStateChanged runs.
    function saveState(): void {
        idAppState.saveJson({
            pinned: root.state.pinned || [],
            hidden: root.state.hidden || [],
            recent: root.state.recent || [],
            terminal: root.state.terminal || ""
        });
    }
}
