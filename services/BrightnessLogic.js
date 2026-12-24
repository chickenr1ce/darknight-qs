.pragma library

// Sysfs backlight types, best first: a raw interface drives the panel directly,
// a platform or firmware interface goes through the vendor layer.
const TYPES = ["raw", "platform", "firmware"];

// Discovery output: "backlight <name> [<type>]" or "kbd <name>" per device.
// The best-ranked backlight wins; ties keep the listing order.
function parseDiscovery(text) {
    const devices = String(text).split("\n").map(line => line.trim().split(/\s+/)).filter(parts => parts.length >= 2);
    const backlights = devices.filter(parts => parts[0] === "backlight");
    const best = TYPES.map(type => backlights.find(parts => parts[2] === type)).find(Boolean) ?? backlights[0];
    return { backlight: best?.[1] ?? "", kbd: devices.find(parts => parts[0] === "kbd")?.[1] ?? "" };
}

// True when at least one device exists, so the module and the card show.
function anyDevice(screenName, kbdName) {
    return screenName !== "" || kbdName !== "";
}

function parseLevel(text) {
    return Math.max(0, parseInt(text, 10)) || 0;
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
