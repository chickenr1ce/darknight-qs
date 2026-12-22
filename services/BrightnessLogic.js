.pragma library

// Sysfs backlight types, best first: a raw interface drives the panel directly,
// a platform or firmware interface goes through the vendor layer.
function typeRank(type) {
    switch (type) {
    case "raw": return 0;
    case "platform": return 1;
    case "firmware": return 2;
    default: return 3;
    }
}

// Discovery output: "backlight <name> [<type>]" or "kbd <name>" per device.
// The best-ranked backlight wins; ties keep the listing order.
function parseDiscovery(text) {
    const found = { backlight: "", kbd: "" };
    const backlights = [];
    const lines = String(text).split("\n");
    for (let i = 0; i < lines.length; i++) {
        const parts = lines[i].trim().split(/\s+/);
        if (parts.length < 2 || parts[1] === "")
            continue;
        if (parts[0] === "backlight")
            backlights.push({ name: parts[1], rank: typeRank(parts[2] || "") });
        else if (parts[0] === "kbd" && found.kbd === "")
            found.kbd = parts[1];
    }
    let best = null;
    for (let i = 0; i < backlights.length; i++) {
        if (best === null || backlights[i].rank < best.rank)
            best = backlights[i];
    }
    found.backlight = best === null ? "" : best.name;
    return found;
}

// True when at least one device exists, so the module and the card show.
function anyDevice(screenName, kbdName) {
    return screenName !== "" || kbdName !== "";
}

function parseLevel(text) {
    const value = parseInt(String(text).trim(), 10);
    return isNaN(value) || value < 0 ? 0 : value;
}

function percentOf(level, max) {
    return max > 0 ? Math.round(level * 100 / max) : 0;
}

// The screen never goes fully dark: 1% is the floor.
function clampPercent(percent) {
    return Math.min(100, Math.max(1, Math.round(percent)));
}

// Lands on the next multiple of step, so the 1% floor steps up to 5%, not 6%.
function stepPercent(percent, direction, step) {
    const p = Math.round(percent);
    return clampPercent(direction > 0 ? Math.floor(p / step) * step + step : Math.ceil(p / step) * step - step);
}

// Raw level written to the backlight. The floor of 1 keeps a small max_brightness
// (under 100) from rounding the 1% floor down to a dark screen.
function rawLevelForPercent(percent, max) {
    if (max <= 0)
        return 0;
    return Math.max(1, Math.round(clampPercent(percent) * max / 100));
}

// Raw level one step away. A small max_brightness can round the next multiple
// back to the current level; move one raw level then, so a step never sticks.
function stepLevel(level, max, direction, step) {
    if (max <= 0)
        return 0;
    const next = rawLevelForPercent(stepPercent(percentOf(level, max), direction, step), max);
    if (next !== level)
        return next;
    return Math.min(max, Math.max(rawLevelForPercent(1, max), level + (direction > 0 ? 1 : -1)));
}

function clampLevel(level, max) {
    return Math.min(max, Math.max(0, Math.round(level)));
}

function kbdStep(level, max, direction) {
    return clampLevel(level + (direction > 0 ? 1 : -1), max);
}

// Wraps from the brightest level back to off.
function kbdCycle(level, max) {
    return max > 0 && level >= max ? 0 : clampLevel(level + 1, max);
}

// A sysfs read may only replace the shown level when no write is running and
// no write was made since the read was requested: FileView loads land
// asynchronously, so a read begun before a key press can arrive after it and
// would roll the optimistic level back (and the next step would start from
// the stale value).
function readIsCurrent(readSeq, writeSeq, writing) {
    return !writing && readSeq === writeSeq;
}
