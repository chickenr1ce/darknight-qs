.pragma library
.import "Json.js" as Json

function clampWorkspacesPerMonitor(value, fallback) {
    const count = Math.round(Number(value));
    return isNaN(count) ? fallback : Math.max(1, Math.min(20, count));
}

function parseMonitorSettings(text, fallbackCount) {
    const parsed = Json.parse(text);
    return parsed === null || typeof parsed !== "object" ? null : {
        primary: typeof parsed.primary === "string" ? parsed.primary : null,
        workspacesPerMonitor: clampWorkspacesPerMonitor(parsed.workspacesPerMonitor, fallbackCount)
    };
}

function orderMonitors(primary, screenNames) {
    const rest = screenNames.filter(name => name !== primary);
    return primary === "" ? rest : [primary, ...rest];
}

function firstWorkspaceFor(ordered, monitorName, perMonitor) {
    return Math.max(0, ordered.indexOf(monitorName)) * perMonitor + 1;
}

function pickScreenName(focusedName, primaryName, names) {
    return [focusedName, primaryName].find(name => names.includes(name)) ?? names[0] ?? "";
}

function modeFor(monitor) {
    const [width, height, refresh] = [monitor.width, monitor.height, monitor.refreshRate].map(value => Math.round(Number(value)));
    return width > 0 && height > 0 && refresh > 0 ? `${width}x${height}@${refresh}` : "preferred";
}

function positionFor(monitor) {
    const x = Math.round(Number(monitor.x));
    const y = Math.round(Number(monitor.y));
    return isNaN(x) || isNaN(y) ? "auto" : `${x}x${y}`;
}

function scaleFor(monitor) {
    return monitor.scale > 0 ? Number(monitor.scale) : 1;
}

// hyprctl reports a mirror source as a monitor id ("2"), while specs take names.
// raws is the full hyprctl list. A value matching no id is kept as it is.
function mirrorSourceName(mirrorOf, raws) {
    const source = mirrorSourceFor(mirrorOf);
    return raws.find(raw => raw && String(raw.id) === source && typeof raw.name === "string")?.name ?? source;
}

// "none" and a missing value both mean the display is not mirroring.
function mirrorSourceFor(mirrorOf) {
    return typeof mirrorOf !== "string" || mirrorOf === "none" ? "" : mirrorOf;
}

function isMirroring(monitor) {
    return mirrorSourceFor(monitor.mirrorOf) !== "";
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
    return raws.map(raw => monitorEntry(raw, raws)).filter(Boolean);
}

// Hyprland parks a mirrored output off-screen, so the geometry it reports while
// mirroring is not its layout. remembered is the { mode, position, scale } captured
// just before mirroring started, or null. Without one, a mirroring output gets
// mode "preferred" and position "auto"; otherwise the output keeps its own geometry.
function chooseGeometry(monitor, remembered) {
    const source = remembered || (isMirroring(monitor) ? { mode: "preferred", position: "auto", scale: 1 } : monitor);
    return { mode: source.mode, position: source.position, scale: source.scale };
}

function layoutFields(geometry) {
    return `mode = "${geometry.mode}", position = "${geometry.position}", scale = ${geometry.scale}`;
}

// output names are raw; escapeLua (HyprlandDispatch.escapeLua) is applied to every
// name that goes into a spec, so the spec and the validation share one convention.
function setEnabledSpec(name, monitor, enabled, multiMonitor, escapeLua, remembered) {
    if (!monitor || monitor.disabled === !enabled || (!enabled && !multiMonitor))
        return null;
    const output = escapeLua(name);
    if (!enabled)
        return `hl.monitor({ output = "${output}", disabled = true })`;
    const layout = layoutFields(chooseGeometry(monitor, remembered));
    // A display disabled while mirroring is brought back out of its mirror.
    const unmirror = remembered ? ", mirror = \"none\"" : "";
    return `hl.monitor({ output = "${output}", disabled = false${unmirror}, ${layout} })`;
}

// The names an output may mirror: enabled, not itself a mirror, not the output.
// An output that is already the source for another display gets none (no chains).
function eligibleSources(name, monitors) {
    const self = monitors.find(monitor => monitor.name === name);
    if (!self || self.disabled || mirroredBy(name, monitors) !== "")
        return [];
    return monitors
        .filter(other => other.name !== name && !other.disabled && !isMirroring(other))
        .map(other => other.name);
}

// The name of the display mirroring this one, or "".
function mirroredBy(name, monitors) {
    return monitors.find(other => other.name !== name && mirrorSourceFor(other.mirrorOf) === name)?.name ?? "";
}

// A mirroring display is not an independent display, so it does not count toward
// the last-display rule. A source that something mirrors is locked with its mirror.
function displayRowState(monitors, name) {
    const self = monitors.find(monitor => monitor.name === name);
    const independent = monitors.filter(monitor => !monitor.disabled && !isMirroring(monitor));
    return self ? {
        monitor: self,
        mirroredBy: mirroredBy(name, monitors),
        lastDisplay: independent.length <= 1 && independent.includes(self)
    } : null;
}

// source "" ends the mirror. monitors is the full list of entries. A source must be
// enabled and not a mirror itself, and the output must not already be a source for
// another display (no chains). A no-op returns null.
function setMirrorSpec(name, monitor, source, monitors, escapeLua, remembered) {
    if (!monitor || monitor.disabled || source === name || source === mirrorSourceFor(monitor.mirrorOf))
        return null;
    const output = escapeLua(name);
    const geometry = chooseGeometry(monitor, remembered);
    // mirror = "none" stops mirroring: Hyprland treats an unknown name as
    // stop-mirroring too, and "none" is the value this spec keeps for it.
    if (source === "")
        return `hl.monitor({ output = "${output}", mirror = "none", ${layoutFields(geometry)} })`;
    const found = monitors.find(other => other.name === source);
    if (!found || found.disabled || isMirroring(found) || mirroredBy(name, monitors) !== "")
        return null;
    return `hl.monitor({ output = "${output}", mirror = "${escapeLua(source)}", mode = "${geometry.mode}", scale = ${geometry.scale} })`;
}
