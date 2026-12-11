.pragma library

// UPowerDeviceState values (Quickshell.Services.UPower): 0 unknown, 1 charging,
// 2 discharging, 3 empty, 4 fully charged, 5 pending charge, 6 pending discharge.
// Reduced to a kind the UI reasons about: unknown, charging, discharging, full,
// empty, idle (plugged in but not charging).
function stateKind(state) {
    switch (state) {
    case 1: return "charging";
    case 2: return "discharging";
    case 6: return "discharging";
    case 3: return "empty";
    case 4: return "full";
    case 5: return "idle";
    default: return "unknown";
    }
}

function stateLabel(kind) {
    switch (kind) {
    case "charging": return "Charging";
    case "discharging": return "Discharging";
    case "full": return "Fully charged";
    case "empty": return "Empty";
    case "idle": return "Not charging";
    default: return "Unknown";
    }
}

// UPower reports the level through Quickshell as a 0-1 fraction.
function percentOf(fraction) {
    const value = Number(fraction);
    if (isNaN(value))
        return 0;
    return Math.min(100, Math.max(0, Math.round(value * 100)));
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
    const value = kind === "discharging" ? Number(toEmpty) : (kind === "charging" ? Number(toFull) : 0);
    return isNaN(value) || value < 0 ? 0 : Math.round(value);
}

// Compact "2:10" for the bar; "" when unknown.
function formatCompact(seconds) {
    if (!(seconds > 0))
        return "";
    const minutes = Math.max(1, Math.round(seconds / 60));
    const mm = minutes % 60;
    return Math.floor(minutes / 60) + ":" + (mm < 10 ? "0" : "") + mm;
}

// "2 h 10 min", "45 min" for the panel and tooltip; "" when unknown.
function formatLong(seconds) {
    if (!(seconds > 0))
        return "";
    const minutes = Math.max(1, Math.round(seconds / 60));
    const h = Math.floor(minutes / 60);
    const m = minutes % 60;
    if (h === 0)
        return m + " min";
    return m === 0 ? h + " h" : h + " h " + m + " min";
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

function profileName(value) {
    switch (value) {
    case 0: return "power-saver";
    case 1: return "balanced";
    case 2: return "performance";
    default: return "";
    }
}

function profileValue(name) {
    switch (String(name)) {
    case "power-saver": return 0;
    case "balanced": return 1;
    case "performance": return 2;
    default: return -1;
    }
}

function profileLabel(value) {
    switch (value) {
    case 0: return "Power saver";
    case 1: return "Balanced";
    case 2: return "Performance";
    default: return "";
    }
}

// Only profiles the daemon offers; performance is absent without
// hasPerformanceProfile.
function profileOptions(hasPerformance) {
    const out = [0, 1];
    if (hasPerformance)
        out.push(2);
    return out;
}

// --- fast charge (sysfs charge_types) ---

// "Fast [Standard] Long_Life": the bracketed word is the active one.
function parseChargeTypes(text) {
    const result = { options: [], active: "" };
    const tokens = String(text).trim().split(/\s+/);
    for (let i = 0; i < tokens.length; i++) {
        let token = tokens[i];
        if (token === "")
            continue;
        if (token.charAt(0) === "[" && token.charAt(token.length - 1) === "]") {
            token = token.slice(1, -1);
            result.active = token;
        }
        result.options.push(token);
    }
    return result;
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
    const lines = String(text).split("\n");
    for (let i = 0; i < lines.length; i++) {
        const match = /^(\S+)\s+([wr])\s+(.*)$/.exec(lines[i].trim());
        if (!match)
            continue;
        const parsed = parseChargeTypes(match[3]);
        if (fastChargeSupported(parsed))
            return { name: match[1], writable: match[2] === "w", parsed: parsed };
    }
    return { name: "", writable: false, parsed: { options: [], active: "" } };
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
