.pragma library

// UPowerDeviceState values (Quickshell.Services.UPower): 0 unknown, 1 charging,
// 2 discharging, 3 empty, 4 fully charged, 5 pending charge, 6 pending discharge.
// Reduced to a kind the UI reasons about: unknown, charging, discharging, full,
// empty, idle (plugged in but not charging).
const KINDS = ["unknown", "charging", "discharging", "empty", "full", "idle", "discharging"];

const STATE_LABELS = {
    charging: "Charging",
    discharging: "Discharging",
    full: "Fully charged",
    empty: "Empty",
    idle: "Not charging"
};

function stateKind(state) {
    return KINDS[state] ?? "unknown";
}

function stateLabel(kind) {
    return STATE_LABELS[kind] ?? "Unknown";
}

// UPower reports the level through Quickshell as a 0-1 fraction.
function percentOf(fraction) {
    return Math.min(100, Math.max(0, Math.round(Number(fraction) * 100))) || 0;
}

// Name of the Icons property for the level: an alert glyph under 10%, then a
// ten-percent bucket, the full battery at 100%. The charging family has the
// same buckets.
function glyphKey(percent, charging) {
    const bucket = Math.floor(Math.min(100, Math.max(0, percent)) / 10) * 10;
    if (charging)
        return "batteryCharging" + (bucket < 10 ? 10 : bucket);
    if (bucket >= 100)
        return "battery";
    return bucket < 10 ? "batteryAlert" : "battery" + bucket;
}

// Seconds that matter for the current state: time to empty while discharging,
// time to full while charging; 0 means unknown (UPower reports 0 until it has
// an estimate) or not applicable.
function timeSeconds(kind, toEmpty, toFull) {
    const value = kind === "discharging" ? toEmpty : (kind === "charging" ? toFull : 0);
    return Math.max(0, Math.round(Number(value))) || 0;
}

// Compact "2:10" for the bar; "" when unknown.
function formatCompact(seconds) {
    if (!(seconds > 0))
        return "";
    const minutes = Math.max(1, Math.round(seconds / 60));
    return Math.floor(minutes / 60) + ":" + String(minutes % 60).padStart(2, "0");
}

// "2 h 10 min", "45 min" for the panel and tooltip; "" when unknown.
function formatLong(seconds) {
    if (!(seconds > 0))
        return "";
    const minutes = Math.max(1, Math.round(seconds / 60));
    const h = Math.floor(minutes / 60);
    const m = minutes % 60;
    return [h > 0 ? h + " h" : "", m > 0 ? m + " min" : ""].filter(Boolean).join(" ");
}

// Bar text: "68%", or "68% 2:10" while discharging with a known estimate.
function barText(percent, kind, seconds) {
    const compact = kind === "discharging" ? formatCompact(seconds) : "";
    return compact === "" ? percent + "%" : percent + "% " + compact;
}

function timeLabel(kind) {
    return kind === "charging" ? "Time to full" : "Time left";
}

// Panel value for the time row: "" hides the row (nothing to estimate).
function timeText(kind, seconds) {
    if (kind !== "charging" && kind !== "discharging")
        return "";
    const text = formatLong(seconds);
    return text === "" ? "Calculating…" : text;
}

// Watts drawn or supplied; sign dropped because the state says the direction.
function formatRate(watts) {
    const value = Math.abs(Number(watts));
    if (isNaN(value) || value < 0.05)
        return "";
    return value.toFixed(1) + " W";
}

function tooltipText(percent, kind, seconds, watts) {
    const lines = [percent + "% " + stateLabel(kind).toLowerCase()];
    const time = timeText(kind, seconds);
    if (time !== "")
        lines.push(timeLabel(kind) + ": " + time);
    const rate = formatRate(watts);
    if (rate !== "")
        lines.push((kind === "charging" ? "Charging at " : "Drawing ") + rate);
    return lines.join("\n");
}

// --- power profiles (PowerProfile enum: 0 power-saver, 1 balanced, 2 performance) ---

const PROFILES = ["power-saver", "balanced", "performance"];

function profileName(value) {
    return PROFILES[value] ?? "";
}

function profileValue(name) {
    return PROFILES.indexOf(String(name));
}

// Only profiles the daemon offers; performance is absent without
// hasPerformanceProfile.
function profileOptions(hasPerformance) {
    return hasPerformance ? [0, 1, 2] : [0, 1];
}

// --- fast charge (sysfs charge_types) ---

// "Fast [Standard] Long_Life": the bracketed word is the active one.
function parseChargeTypes(text) {
    const tokens = String(text).trim().split(/\s+/).filter(Boolean);
    const active = tokens.find(token => /^\[.*\]$/.test(token)) ?? "";
    return { options: tokens.map(token => token === active ? token.slice(1, -1) : token), active: active.slice(1, -1) };
}

function fastChargeSupported(parsed) {
    return parsed.options.indexOf("Fast") >= 0;
}

function fastChargeOn(parsed) {
    return parsed.active === "Fast";
}

// Long_Life (conservation mode) shows the toggle off; turning it on replaces it.
function fastChargeValue(on) {
    return on ? "Fast" : "Standard";
}

// Probe output, one line per battery with charge_types:
// "<name> <w|r> <charge_types text>". The first battery listing Fast wins.
function parseProbe(text) {
    for (const line of String(text).split("\n")) {
        const match = /^\s*(\S+)\s+([wr])\s+(.*)$/.exec(line);
        const parsed = parseChargeTypes(match?.[3] ?? "");
        if (fastChargeSupported(parsed))
            return { name: match[1], writable: match[2] === "w", parsed: parsed };
    }
    return { name: "", writable: false, parsed: parseChargeTypes("") };
}

// A sysfs read may only replace the shown state when no write is running and
// none was made since the read was requested; see BrightnessLogic.readIsCurrent.
function readIsCurrent(readSeq, writeSeq, writing) {
    return !writing && readSeq === writeSeq;
}

function statusJson(percent, kind, seconds, watts, profile, chargeType) {
    return JSON.stringify({
        percent: percent,
        state: kind,
        timeSeconds: seconds,
        rateW: Math.round(Math.abs(Number(watts) || 0) * 10) / 10,
        profile: profileName(profile),
        chargeType: chargeType
    });
}
