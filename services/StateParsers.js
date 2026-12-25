.pragma library
.import "Json.js" as Json

function parseEventsCache(jsonText) {
    const parsed = Json.parse(jsonText);
    return parsed?.days ? parsed : { fetchedAt: "", days: {}, calendars: [] };
}

function isValidZoneName(name) {
    return /^[A-Za-z0-9_\-+\/]+$/.test(name);
}

// The distinct trimmed non-empty lines, in order.
function parseHiddenCalendars(text) {
    return [...new Set(text.split("\n").map(line => line.trim()).filter(Boolean))];
}

function parseZones(text, maxZones) {
    return parseHiddenCalendars(text).filter(isValidZoneName).slice(0, maxZones);
}

function parseZoneList(text) {
    const parsed = Json.parse(text);
    return Array.isArray(parsed) ? parsed : [];
}

// One `<zone>=<time>[ <diff>]` line per zone.
function parseZoneTimes(output) {
    const times = {};
    for (const line of output.split("\n")) {
        const match = /^([^=]+)=([^ ]*)(?: (.*))?$/.exec(line);
        if (match)
            times[match[1]] = { t: match[2], d: match[3] ?? null };
    }
    return times;
}

function sameStringList(a, b) {
    return a.length === b.length && a.every((item, i) => item === b[i]);
}

function pickTyped(parsed, type, keys) {
    if (parsed === null)
        return null;
    const out = {};
    for (const key of keys) {
        if (typeof parsed[key] === type)
            out[key] = parsed[key];
    }
    return out;
}

function parseCavaSettings(jsonText, limits) {
    const parsed = Json.object(jsonText);
    if (parsed === null)
        return null;
    const out = { autoSensitivity: parsed.autoSensitivity === true || parsed.autoSensitivity === 1 };
    for (const key of ["sensitivity", "barCount", "styleMode", "maxHeight"]) {
        const [min, max, fallback] = limits[key];
        const value = Math.round(Number(parsed[key]));
        out[key] = isNaN(value) ? fallback : Math.max(min, Math.min(max, value));
    }
    return out;
}

function parseAudioSettings(jsonText) {
    const parsed = Json.object(jsonText);
    const stringList = value => Array.isArray(value) ? value.filter(entry => typeof entry === "string") : [];
    return parsed && {
        hidden: stringList(parsed.hidden),
        order: stringList(parsed.order),
        osdEnabled: parsed.osdEnabled !== false
    };
}

function parseFontSettings(jsonText) {
    const parsed = Json.object(jsonText);
    return parsed && Object.assign(pickTyped(parsed, "string", ["uiFamily", "monoFamily", "iconFamily"]), pickTyped(parsed, "number", ["uiScale"]));
}

function parseBarMargins(jsonText) {
    return pickTyped(Json.object(jsonText), "number", ["topMargin", "sideMargin"]);
}

// The saved order without unknown or repeated keys; a key it does not place
// goes to its default section, at its default index.
function parseBarLayout(jsonText, keys, defaults) {
    const parsed = Json.object(jsonText) || defaults;
    const placed = new Set();
    const out = { left: [], right: [] };
    for (const section of ["left", "right"]) {
        for (const key of Array.isArray(parsed[section]) ? parsed[section] : []) {
            if (!keys.includes(key) || placed.has(key))
                continue;
            placed.add(key);
            out[section].push(key);
        }
    }
    if (parsed === defaults)
        return out;
    for (const key of keys.filter(key => !placed.has(key))) {
        const section = defaults.left.includes(key) ? "left" : "right";
        const at = defaults[section].indexOf(key);
        out[section].splice(at < 0 ? out[section].length : at, 0, key);
    }
    return out;
}

function parseVisibility(jsonText, moduleKeys) {
    const parsed = Json.object(jsonText);
    const out = {};
    for (const key of moduleKeys)
        out[key] = parsed?.[key] !== false;
    return out;
}

// The saved preference of every module, with `changes` on top.
function visibilityPreferences(moduleKeys, visible, changes) {
    const out = {};
    for (const key of moduleKeys)
        out[key] = (changes[key] ?? visible[key]) !== false;
    return out;
}

// The saved card, or "" when it is missing or not one of `keys`.
function parseDashboardCard(jsonText, keys) {
    const card = Json.object(jsonText)?.card;
    return keys.includes(card) ? card : "";
}

function parseNotificationSettings(jsonText) {
    const parsed = Json.object(jsonText);
    return parsed && { dnd: parsed.dnd === true };
}
