.pragma library
.import "Json.js" as Json
.import "MenuLogic.js" as Menu

const ENTRY_KEY_STOPLIST = ["app", "desktop", "client", "gui", "handler", "launcher", "bin", "main"];

function str(value) {
    return String(value ?? "");
}

function normalizeKey(value) {
    return str(value).toLowerCase().trim();
}

function lowerName(entry) {
    return entry?.nameLower ?? str(entry?.name).toLowerCase();
}

function compareNames(a, b) {
    const an = lowerName(a);
    const bn = lowerName(b);
    return an < bn ? -1 : (an > bn ? 1 : 0);
}

function listText(value) {
    return typeof value?.join === "function" ? value.join(" ") : str(value);
}

function listValues(value) {
    return value && typeof value !== "string" ? Array.from(value, String) : [];
}

function makeRecords(list) {
    return (list || []).filter(Boolean).map(item => {
        const id = str(item.id);
        const name = str(item.name);
        const genericName = str(item.genericName);
        return {
            id: id,
            name: name,
            nameLower: name.toLowerCase(),
            genericName: genericName,
            meta: `${genericName} ${listText(item.keywords)} ${id}`.toLowerCase(),
            icon: str(item.icon),
            keys: entryKeys({ id: id, startupClass: item.startupClass }),
            runInTerminal: item.runInTerminal === true,
            command: listValues(item.command),
            actions: Array.from(item.actions || [], (action, i) => ({
                name: str(action?.name),
                icon: str(action?.icon),
                index: action?.index ?? i
            })),
            entry: item.entry || null
        };
    }).sort(compareNames);
}

function subsequence(text, query) {
    let j = 0;
    for (let i = 0; i < text.length && j < query.length; i++) {
        if (text[i] === query[j])
            j++;
    }
    return j === query.length;
}

function score(entry, query) {
    const name = lowerName(entry);
    if (!entry || query === "")
        return 0;
    if (name.startsWith(query))
        return 100 - name.length * 0.1;
    if (name.split(/[\s\-+.]/).some(word => word.startsWith(query)))
        return 80;
    if (name.includes(query))
        return 60;
    if (subsequence(name, query))
        return 40;
    const meta = entry.meta ?? `${str(entry.genericName)} ${listText(entry.keywords)} ${str(entry.id)}`.toLowerCase();
    return meta.includes(query) ? 25 : 0;
}

function rank(entries, query) {
    const list = entries || [];
    const q = normalizeKey(query);
    if (q === "")
        return list.slice().sort(compareNames);
    return list.map(entry => ({ entry: entry, score: score(entry, q) }))
        .filter(scored => scored.score > 0)
        .sort((a, b) => b.score - a.score || compareNames(a.entry, b.entry))
        .map(scored => scored.entry);
}

// The [start, end) spans of name that query matched: one substring, else the
// characters of a subsequence with neighbours merged.
function matchRanges(name, query) {
    const q = normalizeKey(query);
    const text = str(name).toLowerCase();
    if (q === "")
        return [];
    const at = text.indexOf(q);
    if (at !== -1)
        return [[at, at + q.length]];
    const ranges = [];
    let j = 0;
    for (let i = 0; i < text.length && j < q.length; i++) {
        if (text[i] !== q[j])
            continue;
        const last = ranges[ranges.length - 1];
        if (last && last[1] === i)
            last[1]++;
        else
            ranges.push([i, i + 1]);
        j++;
    }
    return j < q.length ? [] : ranges;
}

function escapeHtml(text) {
    return str(text).replace(/&/g, "&amp;").replace(/</g, "&lt;")
        .replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

function markup(name, query, color) {
    const text = str(name);
    let out = "";
    let pos = 0;
    for (const [start, end] of matchRanges(text, query)) {
        out += `${escapeHtml(text.slice(pos, start))}<font color="${color}">${escapeHtml(text.slice(start, end))}</font>`;
        pos = end;
    }
    return out + escapeHtml(text.slice(pos));
}

function shellQuote(arg) {
    return `'${str(arg).replace(/'/g, "'\\''")}'`;
}

function shellCommand(argv) {
    return Array.from(argv || [], shellQuote).join(" ");
}

function terminalArgv(value) {
    const text = str(value).trim();
    return text === "" ? [] : text.split(/\s+/);
}

function stringList(value) {
    return Array.isArray(value) ? [...new Set(value.filter(item => typeof item === "string" && item !== ""))] : [];
}

function parseState(jsonText) {
    const parsed = Json.object(jsonText) || {};
    return {
        pinned: stringList(parsed.pinned),
        hidden: stringList(parsed.hidden),
        recent: stringList(parsed.recent).slice(0, 8),
        terminal: typeof parsed.terminal === "string" ? parsed.terminal : ""
    };
}

function indexById(entries) {
    const byId = Object.create(null);
    for (const entry of entries || [])
        byId[entry.id] = entry;
    return byId;
}

function visibleEntries(entries, hiddenIds) {
    const ids = hiddenIds || [];
    const list = entries || [];
    return ids.length === 0 ? list : list.filter(entry => !ids.includes(entry.id));
}

function resolveHidden(entries, hiddenIds) {
    const byId = indexById(entries);
    return (hiddenIds || []).map(id => ({ id: id, entry: byId[id] || null }));
}

function recordLaunch(recent, id, cap) {
    const list = recent || [];
    return (id ? [id, ...unhide(list, id)] : list).slice(0, cap >= 0 ? cap : 8);
}

function togglePin(pinned, id) {
    const list = pinned || [];
    return list.includes(id) ? unhide(list, id) : list.concat([id]);
}

function hide(hiddenIds, id) {
    const list = hiddenIds || [];
    return !id || list.includes(id) ? list.slice() : list.concat([id]);
}

function unhide(hiddenIds, id) {
    return (hiddenIds || []).filter(other => other !== id);
}

function entryKeys(entry) {
    if (!entry)
        return [];
    const id = normalizeKey(entry.id);
    const keys = [normalizeKey(entry.startupClass), id];
    const last = id.slice(id.lastIndexOf(".") + 1);
    if (id.includes(".") && last.length >= 3 && !/^[0-9]+$/.test(last) && !ENTRY_KEY_STOPLIST.includes(last))
        keys.push(last);
    return stringList(keys);
}

function classMatches(source, key) {
    const parts = value => str(value).split(/[^a-z0-9]+/).filter(Boolean);
    const sourceParts = parts(source);
    const keyParts = parts(key);
    if (sourceParts.length === 0 || keyParts.length === 0)
        return false;
    if (keyParts.length === 1)
        return sourceParts.includes(keyParts[0]);
    return sourceParts[sourceParts.length - 1] === keyParts[keyParts.length - 1];
}

function windowMatches(keys, classSources) {
    const wanted = (keys || []).map(normalizeKey);
    return (classSources || []).map(normalizeKey).some(source => source !== "" && wanted.includes(source));
}

function windowIndexesFor(keys, toplevelClassLists) {
    return Array.from((toplevelClassLists || []).keys()).filter(i => windowMatches(keys, toplevelClassLists[i]));
}

function runningCounts(records, toplevelClassLists) {
    const byKey = Object.create(null);
    for (const record of records || []) {
        for (const key of stringList((record.keys || []).map(normalizeKey)))
            (byKey[key] = byKey[key] || []).push(record.id);
    }
    const out = Object.create(null);
    for (const sources of toplevelClassLists || []) {
        const hit = new Set();
        for (const source of sources || [])
            (byKey[normalizeKey(source)] || []).forEach(id => hit.add(id));
        hit.forEach(id => out[id] = (out[id] || 0) + 1);
    }
    return out;
}

function menuItems(entry, pinned, isRun, runningCount, workspaceItems) {
    const item = (id, text, extra) => Menu.item("item", Object.assign({ id: id, text: text }, extra));
    if (isRun)
        return [item("run", qsTr("Run"), { hint: "↵" }), item("copy-command", qsTr("Copy command"))];
    const spaces = workspaceItems || [];
    const actions = entry?.actions || [];
    const items = [item("open", qsTr("Open"), { hint: "↵" })];
    if (spaces.length > 0)
        items.push(item("open-workspace", qsTr("Open on workspace"), { submenu: spaces }));
    items.push(item("open-keep", qsTr("Open, keep dashboard"), { hint: qsTr("middle") }));
    if (runningCount > 0)
        items.push(item("focus-window", qsTr("Focus window (%1 open)").arg(runningCount)));
    if (actions.length > 0)
        items.push(Menu.separator(), Menu.label(qsTr("Actions")));
    actions.forEach((action, i) => items.push(item("action:" + i, str(action?.name), {
        image: str(action?.icon),
        actionIndex: action?.index ?? i
    })));
    items.push(
        Menu.separator(),
        item(pinned ? "unpin" : "pin", pinned ? qsTr("Unpin") : qsTr("Pin"), { hint: "Ctrl+P" }),
        item("hide", qsTr("Hide from launcher")),
        Menu.separator(),
        item("copy-command", qsTr("Copy launch command"))
    );
    if (runningCount > 0)
        items.push(Menu.separator(), item("kill", qsTr("Kill %1").arg(str(entry?.name)), { danger: true }));
    return items;
}

const MENU_GLYPHS = {
    "open": "open",
    "open-keep": "openInApp",
    "pin": "starOutline",
    "unpin": "star",
    "hide": "eyeOff",
    "copy-command": "copy",
    "run": "terminal",
    "focus-window": "focus",
    "kill": "close",
    "open-workspace": "workspace",
    "workspace-new": "plus"
};

function menuGlyphKey(item) {
    if (item?.id === "workspace")
        return item.current ? "circle" : (item.occupied ? "circleOutline" : "");
    return MENU_GLYPHS[item?.id] || "";
}

function menuAction(item, row) {
    if (!item || !row)
        return null;
    const record = row.record;
    switch (item.id) {
    case "open":
        return { op: "launch", args: [record, false] };
    case "open-keep":
        return { op: "launchKeep", args: [record] };
    case "workspace":
    case "workspace-new":
        return { op: "launchOnWorkspace", args: [record, item.workspace, false] };
    case "pin":
    case "unpin":
        return { op: "togglePin", args: [record.id] };
    case "hide":
        return { op: "hide", args: [record.id] };
    case "run":
        return { op: "runQuery", args: [row.query] };
    case "focus-window":
        return { op: "focusWindows", args: [record] };
    case "kill":
        return { op: "killWindows", args: [record] };
    case "copy-command":
        return row.kind === "run" ? { op: "copyText", args: [row.query] } : { op: "copyCommand", args: [record] };
    }
    return item.id.startsWith("action:") ? { op: "launchAction", args: [record, item.actionIndex] } : null;
}

function workspaceFor(n, totalWorkspaces) {
    const key = Math.round(Number(n));
    const workspace = key === 0 ? 10 : key;
    return key >= 0 && key <= 9 && workspace <= Math.round(Number(totalWorkspaces)) ? workspace : -1;
}

function workspaceKeys(totalWorkspaces) {
    const total = Math.round(Number(totalWorkspaces)) || 1;
    return total >= 10 ? qsTr("ctrl 1–9, 0") : qsTr("ctrl 1–%1").arg(Math.max(1, total));
}

function firstEmptyWorkspace(firstWorkspace, perMonitor, occupiedIds) {
    const first = Math.round(Number(firstWorkspace));
    const occupied = occupiedIds || [];
    for (let id = first; first >= 1 && id < first + Math.round(Number(perMonitor)); id++) {
        if (!occupied.includes(id))
            return id;
    }
    return -1;
}

// The "Open on workspace" submenu: every enabled monitor's block, the anchor
// monitor's first, then the anchor's first empty workspace.
function workspaceMenu(snapshot) {
    const source = snapshot || {};
    const count = Math.round(Number(source.perMonitor));
    const names = source.orderedNames || [];
    if (!(count >= 1))
        return [];
    const occupied = source.toplevelWorkspaceIds || [];
    let enabled = names.filter(name => (source.enabledNames || []).includes(name));
    if (enabled.length === 0)
        enabled = [source.anchorName || names[0]].filter(Boolean);
    const anchor = enabled.includes(source.anchorName) ? source.anchorName : enabled[0];
    const items = [];
    let empty = -1;
    for (const name of [anchor, ...enabled.filter(other => other !== anchor)]) {
        const first = Math.round(Number((source.firstWorkspaces || []).find(entry => entry?.name === name)?.first));
        const active = (source.hyprMonitors || []).find(entry => entry?.name === name)?.activeWorkspaceId;
        if (!(first >= 1))
            continue;
        if (name === anchor)
            empty = firstEmptyWorkspace(first, count, occupied);
        items.push(Menu.label(name));
        for (let workspace = first; workspace < first + count; workspace++) {
            const current = workspace === active;
            items.push(Menu.item("item", {
                id: "workspace",
                text: (current ? qsTr("Workspace %1 (current)") : qsTr("Workspace %1")).arg(workspace),
                hint: workspace <= 10 ? qsTr("ctrl %1").arg(workspace % 10) : "",
                workspace: workspace,
                current: current,
                occupied: occupied.includes(workspace)
            }));
        }
    }
    if (empty !== -1)
        items.push(Menu.separator(), Menu.item("item", { id: "workspace-new", text: qsTr("New empty workspace"), workspace: empty }));
    return items;
}

function sections(entries, pinnedIds, recentIds, query) {
    const list = entries || [];
    const section = (key, items) => ({ key: key, count: items.length, items: items });
    if (normalizeKey(query) !== "")
        return [section("results", rank(list, query))];
    const byId = indexById(list);
    const pins = pinnedIds || [];
    const resolve = ids => ids.map(id => byId[id]).filter(Boolean);
    return [
        section("pinned", resolve(pins)),
        section("recent", resolve((recentIds || []).filter(id => !pins.includes(id))).slice(0, 4)),
        section("all", list)
    ];
}

function sectionRows(sections, runQuery) {
    const rows = [];
    let appIndex = 0;
    const push = row => rows.push(Object.assign(row, { rowIndex: rows.length }));
    for (const section of sections || []) {
        if (section.key !== "results" && section.items.length > 0)
            push({ kind: "header", key: section.key, count: section.count, appIndex: -1 });
        section.items.forEach(record => push({ kind: "app", record: record, appIndex: appIndex++ }));
    }
    if (runQuery !== "" && appIndex === 0)
        push({ kind: "run", query: runQuery, appIndex: 0 });
    return rows;
}

function browseRows(entries, pinnedIds, recentIds) {
    return sectionRows(sections(entries, pinnedIds, recentIds, ""), "");
}

function resultRows(entries, pinnedIds, recentIds, query) {
    const trimmed = str(query).trim();
    return trimmed === "" ? [] : sectionRows(sections(entries, pinnedIds, recentIds, query), trimmed);
}
