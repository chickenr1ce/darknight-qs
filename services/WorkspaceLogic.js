.pragma library
.import "MenuLogic.js" as Menu

const ROTATED_TRANSFORMS = [1, 3, 5, 7];

function number(value, fallback) {
    const n = Number(value);
    return isFinite(n) ? n : fallback;
}

function whole(value, fallback) {
    return Math.round(number(value, fallback));
}

function str(value) {
    return String(value ?? "");
}

function clamp01(value) {
    return Math.max(0, Math.min(1, value));
}

// Hyprland's toplevel.address carries no 0x, but a window selector needs one.
// services/HyprlandDispatchLogic.js owns the selector rule that prepends it;
// this normal form is only the comparison key for a window's own address.
function normalizeAddress(value) {
    return str(value).toLowerCase().replace(/^0x/, "");
}

function logicalSize(monitor) {
    const scale = number(monitor?.scale, 1) || 1;
    const width = number(monitor?.width, 0) / scale;
    const height = number(monitor?.height, 0) / scale;
    return ROTATED_TRANSFORMS.includes(number(monitor?.transform, 0))
        ? { width: height, height: width } : { width: width, height: height };
}

// Hyprland IPC sends `at` and `size` as two-element arrays: [x, y], [w, h].
function relativeRect(at, size, monitor) {
    const logical = logicalSize(monitor);
    if (logical.width <= 0 || logical.height <= 0)
        return { x: 0, y: 0, width: 0, height: 0 };
    const left = (number(at?.[0], 0) - number(monitor?.x, 0)) / logical.width;
    const top = (number(at?.[1], 0) - number(monitor?.y, 0)) / logical.height;
    const x = clamp01(left);
    const y = clamp01(top);
    return {
        x: x,
        y: y,
        width: Math.max(0, clamp01(left + number(size?.[0], 0) / logical.width) - x),
        height: Math.max(0, clamp01(top + number(size?.[1], 0) / logical.height) - y)
    };
}

// The workspace id under a drop point, in one shared coordinate space, or -1
// for a gap or outside every map.
function dropTarget(point, tileRects) {
    const hit = (tileRects || []).find(rect => rect && point
        && point.x >= rect.x && point.x < rect.x + rect.width
        && point.y >= rect.y && point.y < rect.y + rect.height);
    return whole(hit?.id, -1);
}

// A drop on the source workspace, or outside every map, is a no-op (-1);
// otherwise the workspace id to move the window to.
function moveDecision(sourceId, targetId) {
    const target = whole(targetId, -1);
    return target < 1 || target === whole(sourceId, -1) ? -1 : target;
}

function tileWidth(viewWidth, count, gap) {
    const n = whole(count, 0);
    return n < 1 ? 0 : (number(viewWidth, 0) - (n - 1) * number(gap, 0)) / n;
}

// The window menu's "Move to workspace" submenu: one label per enabled
// monitor, then one item per workspace in that monitor's block. The window's
// own workspace is shown but inert, so the menu cannot move a window onto the
// workspace it already sits on. `blocks` pairs with `monitors` by index.
function moveTargets(monitors, blocks, currentId) {
    const out = [];
    (monitors || []).forEach((monitor, i) => {
        const block = blocks?.[i];
        const first = whole(block?.first, 0);
        const count = whole(block?.count, 0);
        if (!monitor?.name || monitor.disabled === true || first < 1 || count < 1)
            return;
        out.push(Menu.label(str(monitor.name)));
        for (let workspace = first; workspace < first + count; workspace++) {
            const isCurrent = workspace === whole(currentId, -1);
            out.push(Menu.item("item", {
                id: "move-workspace",
                text: (isCurrent ? qsTr("Workspace %1 (current)") : qsTr("Workspace %1")).arg(workspace),
                workspace: workspace,
                current: isCurrent,
                enabled: !isCurrent
            }));
        }
    });
    return out;
}

// The move submenu is worth showing only when it holds a workspace the window
// could actually move to; labels, or its own inert workspace, offer no choice.
function windowMenuItems(window, moveTargetsList) {
    const item = (id, text, extra) => Menu.item("item", Object.assign({ id: id, text: text }, extra));
    const targets = moveTargetsList || [];
    const move = targets.some(target => target?.kind === "item" && target.enabled !== false)
        ? [item("move", qsTr("Move to workspace"), { submenu: targets })] : [];
    return [
        item("focus", qsTr("Focus window"), { hint: "↵" }),
        ...move,
        item("toggle-floating", window?.floating === true ? qsTr("Tile") : qsTr("Float")),
        item("toggle-fullscreen", window?.fullscreen === true ? qsTr("Exit fullscreen") : qsTr("Fullscreen")),
        Menu.separator(),
        item("copy-class", qsTr("Copy window class")),
        item("copy-title", qsTr("Copy window title")),
        Menu.separator(),
        item("close", qsTr("Close window"), { danger: true })
    ];
}

const MENU_ACTIONS = {
    "focus": "focusWindow",
    "move-workspace": "moveWindow",
    "toggle-floating": "toggleFloating",
    "toggle-fullscreen": "toggleFullscreen",
    "copy-class": "copyWindowClass",
    "copy-title": "copyWindowTitle",
    "close": "closeWindow"
};

function menuAction(item) {
    return item?.kind === "item" && MENU_ACTIONS[item.id] || "";
}

// Tiled first, then floating, then fullscreen, so the last drawn sits on top.
function sortWindows(windows) {
    const fullscreen = window => window?.fullscreen === true;
    const floating = window => window?.floating === true && !fullscreen(window);
    return [
        ...windows.filter(window => !fullscreen(window) && !floating(window)),
        ...windows.filter(floating),
        ...windows.filter(fullscreen)
    ];
}

// The desktop entry's app name, else the window class.
function appName(window) {
    return str(window?.app || window?.cls);
}

function caption(windows) {
    const names = new Set((windows || []).map(appName).filter(Boolean));
    return names.size === 0 ? qsTr("Empty") : [...names].join(", ");
}

function inBlocks(workspaceId, blocks) {
    const id = whole(workspaceId, -1);
    return id >= 1 && (blocks || []).some(block => {
        const first = whole(block?.first, 0);
        return id >= first && id < first + whole(block?.count, 0);
    });
}

function monitorSnapshot(source) {
    const monitor = source || {};
    const out = {
        name: str(monitor.name),
        x: number(monitor.x, 0),
        y: number(monitor.y, 0),
        width: number(monitor.width, 0),
        height: number(monitor.height, 0),
        scale: number(monitor.scale, 1) || 1,
        transform: number(monitor.lastIpcObject?.transform, 0),
        activeId: whole(monitor.activeWorkspace?.id, -1),
        focused: monitor.focused === true
    };
    const logical = logicalSize(out);
    out.logicalWidth = logical.width;
    out.logicalHeight = logical.height;
    return out;
}

// --- the workspace model from one plain snapshot ---
//
// WorkspaceService builds the snapshot from the live singletons; every rule
// that decides what the dashboard draws lives here, so the whole assembly runs
// under node against literal monitors and toplevels.

// Enabled monitors in ordered-monitor order, each paired with the first
// workspace of its block. A monitor that is disabled, or that Hyprland does
// not report, is left out.
function monitorEntries(snapshot) {
    const monitors = snapshot?.monitors || [];
    const enabledNames = snapshot?.enabledNames || [];
    return (snapshot?.monitorNames || []).filter(name => enabledNames.includes(name)).map(name => ({
        monitor: monitors.find(monitor => monitor?.name === name),
        first: number(snapshot.firstWorkspace?.[name], 1)
    })).filter(entry => entry.monitor);
}

// The windows that sit in one of the monitor blocks, flattened from the
// snapshot. A special workspace (negative id) or a named workspace outside the
// blocks is excluded, and a toplevel with no IPC snapshot yet is skipped.
function windowEntries(toplevels, blocks) {
    return (toplevels || []).filter(top => inBlocks(top?.ipc?.workspace?.id, blocks)).map(top => {
        const ipc = top.ipc;
        return {
            address: normalizeAddress(top.address),
            cls: str(ipc["class"]),
            title: str(ipc.title ?? top.title),
            app: str(top.app),
            icon: str(top.icon),
            at: ipc.at,
            size: ipc.size,
            floating: ipc.floating === true,
            // Hyprland reports a mode: 0 none, 1 maximized, 2 fullscreen,
            // 3 both. Maximized keeps its real (work-area) geometry.
            fullscreen: ipc.fullscreen === true || Number(ipc.fullscreen) >= 2,
            urgent: top.urgent === true,
            workspaceId: ipc.workspace.id
        };
    });
}

// The whole dashboard model: one block per enabled monitor, one tile per
// workspace in its block, and the windows that belong to each tile.
function model(snapshot) {
    const data = snapshot || {};
    const entries = monitorEntries(data);
    const blocks = entries.map(entry => ({ first: entry.first, count: data.perMonitor }));
    const windows = windowEntries(data.toplevels, blocks);
    const activeIds = (data.workspaces || [])
        .filter(workspace => workspace?.active === true)
        .map(workspace => workspace.id);
    return monitorBlocks(entries, data.perMonitor, windows, activeIds, data.focusedName, data.focusedAddress);
}

function monitorBlocks(entries, perMonitor, windows, activeIds, focusedName, focusedAddress) {
    return (entries || []).filter(Boolean).map(entry => ({
        monitor: entry.monitor,
        tiles: monitorTiles(entry.monitor, entry.first, perMonitor, windows, activeIds, focusedName, focusedAddress)
    }));
}

function monitorTiles(monitor, firstId, count, windows, activeIds, focusedMonitorName, focusedAddress) {
    const address = normalizeAddress(focusedAddress);
    const currentId = monitor?.name && monitor.name === focusedMonitorName ? whole(monitor.activeId, -1) : -1;
    const tiles = [];
    for (let k = 0; k < whole(count, 0); k++) {
        const id = whole(firstId, 0) + k;
        const onWorkspace = (windows || []).filter(window => window && whole(window.workspaceId, -1) === id);
        const mapped = sortWindows(onWorkspace).map(window => {
            const windowAddress = normalizeAddress(window.address);
            return {
                address: windowAddress,
                cls: str(window.cls),
                app: appName(window),
                title: str(window.title),
                icon: str(window.icon),
                rect: relativeRect(window.at, window.size, monitor),
                floating: window.floating === true,
                fullscreen: window.fullscreen === true,
                focused: windowAddress !== "" && windowAddress === address,
                urgent: window.urgent === true
            };
        });
        tiles.push({
            id: id,
            state: id === currentId ? "current" : ((activeIds || []).includes(id) ? "shown" : "normal"),
            empty: mapped.length === 0,
            urgent: mapped.some(window => window.urgent),
            caption: caption(mapped),
            windows: mapped
        });
    }
    return tiles;
}
