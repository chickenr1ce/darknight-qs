.pragma library

function clampWorkspacesPerMonitor(value, fallback) {
    const count = Math.round(Number(value));
    if (isNaN(count))
        return fallback;
    return Math.max(1, Math.min(20, count));
}

function parseMonitorSettings(text, fallbackCount) {
    let parsed = null;
    try {
        parsed = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (!parsed || typeof parsed !== "object")
        return null;
    return {
        primary: typeof parsed.primary === "string" ? parsed.primary : null,
        workspacesPerMonitor: clampWorkspacesPerMonitor(parsed.workspacesPerMonitor, fallbackCount)
    };
}

function orderMonitors(primary, screenNames) {
    const ordered = [];
    if (primary !== "")
        ordered.push(primary);
    for (let i = 0; i < screenNames.length; i++) {
        if (screenNames[i] !== primary)
            ordered.push(screenNames[i]);
    }
    return ordered;
}

function firstWorkspaceFor(ordered, monitorName, perMonitor) {
    const index = ordered.indexOf(monitorName);
    if (index === -1)
        return 1;
    return index * perMonitor + 1;
}

function pickScreenName(focusedName, primaryName, names) {
    if (names.indexOf(focusedName) !== -1)
        return focusedName;
    if (names.indexOf(primaryName) !== -1)
        return primaryName;
    return names.length > 0 ? names[0] : "";
}

function modeFor(monitor) {
    const width = Math.round(Number(monitor.width));
    const height = Math.round(Number(monitor.height));
    const refresh = Math.round(Number(monitor.refreshRate));
    if (!(width > 0) || !(height > 0) || !(refresh > 0))
        return "preferred";
    return width + "x" + height + "@" + refresh;
}

function positionFor(monitor) {
    const x = Math.round(Number(monitor.x));
    const y = Math.round(Number(monitor.y));
    if (isNaN(x) || isNaN(y))
        return "auto";
    return x + "x" + y;
}

function scaleFor(monitor) {
    const scale = Number(monitor.scale);
    return scale > 0 ? scale : 1;
}

// hyprctl reports a mirror source as a monitor id ("2"), while specs take names.
// raws is the full hyprctl list. A value matching no id is kept as it is.
function mirrorSourceName(mirrorOf, raws) {
    const source = mirrorSourceFor(mirrorOf);
    if (source === "")
        return "";
    for (let i = 0; i < raws.length; i++) {
        if (raws[i] && String(raws[i].id) === source && typeof raws[i].name === "string")
            return raws[i].name;
    }
    return source;
}

// "none" and a missing value both mean the display is not mirroring.
function mirrorSourceFor(mirrorOf) {
    if (typeof mirrorOf !== "string" || mirrorOf === "none")
        return "";
    return mirrorOf;
}

// One entry per hyprctl monitor, with mirrorOf already normalised to a name.
function monitorEntry(raw, raws) {
    if (!raw || typeof raw.name !== "string" || raw.name === "")
        return null;
    return {
        name: raw.name,
        description: typeof raw.description === "string" ? raw.description : "",
        model: typeof raw.model === "string" ? raw.model : "",
        disabled: raw.disabled === true,
        mirrorOf: mirrorSourceName(raw.mirrorOf, raws || []),
        mode: modeFor(raw),
        position: positionFor(raw),
        scale: scaleFor(raw)
    };
}

// Entries for a whole hyprctl list; items without a name are dropped.
function monitorEntries(raws) {
    const entries = [];
    for (let i = 0; i < raws.length; i++) {
        const entry = monitorEntry(raws[i], raws);
        if (entry !== null)
            entries.push(entry);
    }
    return entries;
}

// Hyprland parks a mirrored output off-screen, so the geometry it reports while
// mirroring is not its layout. remembered is the { mode, position, scale } captured
// just before mirroring started, or null. Without one, a mirroring output gets
// mode "preferred" and position "auto"; otherwise the output keeps its own geometry.
function chooseGeometry(monitor, remembered) {
    if (remembered)
        return { mode: remembered.mode, position: remembered.position, scale: remembered.scale };
    if (mirrorSourceFor(monitor.mirrorOf) !== "")
        return { mode: "preferred", position: "auto", scale: 1 };
    return { mode: monitor.mode, position: monitor.position, scale: monitor.scale };
}

// output names are raw; escapeLua (HyprlandDispatch.escapeLua) is applied to every
// name that goes into a spec, so the spec and the validation share one convention.
function setEnabledSpec(name, monitor, enabled, multiMonitor, escapeLua, remembered) {
    if (!monitor)
        return null;
    if (monitor.disabled === !enabled)
        return null;
    if (!enabled && !multiMonitor)
        return null;
    const output = escapeLua(name);
    if (!enabled)
        return "hl.monitor({ output = \"" + output + "\", disabled = true })";
    const geometry = chooseGeometry(monitor, remembered);
    // A display disabled while mirroring is brought back out of its mirror.
    const unmirror = remembered ? ", mirror = \"none\"" : "";
    return "hl.monitor({ output = \"" + output + "\", disabled = false" + unmirror
        + ", mode = \"" + geometry.mode + "\", position = \"" + geometry.position + "\", scale = " + geometry.scale + " })";
}

// The names an output may mirror: enabled, not itself a mirror, not the output.
// An output that is already the source for another display gets none (no chains).
function eligibleSources(name, monitors) {
    let self = null;
    for (let i = 0; i < monitors.length; i++) {
        if (monitors[i].name === name)
            self = monitors[i];
        else if (mirrorSourceFor(monitors[i].mirrorOf) === name)
            return [];
    }
    if (!self || self.disabled)
        return [];
    const names = [];
    for (let i = 0; i < monitors.length; i++) {
        const other = monitors[i];
        if (other.name !== name && !other.disabled && mirrorSourceFor(other.mirrorOf) === "")
            names.push(other.name);
    }
    return names;
}

// The name of the display mirroring this one, or "".
function mirroredBy(name, monitors) {
    for (let i = 0; i < monitors.length; i++) {
        if (monitors[i].name !== name && mirrorSourceFor(monitors[i].mirrorOf) === name)
            return monitors[i].name;
    }
    return "";
}

// A mirroring display is not an independent display, so it does not count toward
// the last-display rule. A source that something mirrors is locked with its mirror.
function displayRowState(monitors, name) {
    let self = null;
    let independent = 0;
    for (let i = 0; i < monitors.length; i++) {
        const entry = monitors[i];
        if (entry.name === name)
            self = entry;
        if (!entry.disabled && mirrorSourceFor(entry.mirrorOf) === "")
            independent += 1;
    }
    if (!self)
        return null;
    const counted = !self.disabled && mirrorSourceFor(self.mirrorOf) === "";
    return {
        monitor: self,
        mirroredBy: mirroredBy(name, monitors),
        lastDisplay: counted && independent <= 1
    };
}

// source "" ends the mirror. monitors is the full list of entries. A source must be
// enabled and not a mirror itself, and the output must not already be a source for
// another display (no chains). A no-op returns null.
function setMirrorSpec(name, monitor, source, monitors, escapeLua, remembered) {
    if (!monitor || monitor.disabled)
        return null;
    if (source === name)
        return null;
    if (source === mirrorSourceFor(monitor.mirrorOf))
        return null;
    const output = escapeLua(name);
    const geometry = chooseGeometry(monitor, remembered);
    if (source === "") {
        // mirror = "none" stops mirroring: Hyprland treats an unknown name as
        // stop-mirroring too, and "none" is the value this spec keeps for it.
        return "hl.monitor({ output = \"" + output + "\", mirror = \"none\", mode = \"" + geometry.mode
            + "\", position = \"" + geometry.position + "\", scale = " + geometry.scale + " })";
    }
    let found = null;
    for (let i = 0; i < monitors.length; i++) {
        if (monitors[i].name === source)
            found = monitors[i];
        else if (mirrorSourceFor(monitors[i].mirrorOf) === name)
            return null;
    }
    if (!found || found.disabled || mirrorSourceFor(found.mirrorOf) !== "")
        return null;
    return "hl.monitor({ output = \"" + output + "\", mirror = \"" + escapeLua(source)
        + "\", mode = \"" + geometry.mode + "\", scale = " + geometry.scale + " })";
}
