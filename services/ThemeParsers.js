.pragma library
.import "Json.js" as Json

// Portions ported from Omarchy's bin/omarchy-theme-color (MIT); see NOTICE.

const THEME_MAX_BYTES = 262144

const CONTROL_CHARS = /[\u0000-\u001f\u007f]/
const CONTROL_CHARS_GLOBAL = /[\u0000-\u001f\u007f]/g

const PALETTE_REQUIRED_KEYS = [
    "accent", "selection", "muted",
    "background", "dark_background", "darker_background", "lighter_background",
    "foreground", "dark_foreground", "light_foreground", "bright_foreground",
    "red", "yellow", "green", "cyan", "blue", "magenta",
    "bright_red", "bright_yellow", "bright_green", "bright_cyan",
    "bright_blue", "bright_magenta"
]

const PALETTE_OPTIONAL_KEYS = [
    "orange", "brown", "hyprland_active_border", "hyprland_inactive_border"
]

const PALETTE_BORDER_KEYS = [
    "hyprland_active_border", "hyprland_inactive_border"
]

function hasControlChars(text) {
    return CONTROL_CHARS.test(text);
}

function displaySafe(text) {
    return typeof text === "string" ? text.replace(CONTROL_CHARS_GLOBAL, "") : "";
}

function compareText(a, b) {
    return a < b ? -1 : (a > b ? 1 : 0);
}

// A theme name is concatenated into a filesystem path and used as a state key,
// so it must be exactly one plain path segment: non-empty, not a dot segment,
// and free of path separators, the catalog field delimiter, the characters a
// URL reads as fragment or query, and control characters.
function isValidThemeName(name) {
    return typeof name === "string" && name !== "" && name !== "." && name !== ".."
        && !/[/\\|#?]/.test(name) && !hasControlChars(name);
}

// Palette values reach QML as colors, where an eight-digit value is #aarrggbb.
// The two optional Hyprland border roles are the exception: they are consumed
// by scripts/render-theme.sh, which reads them as #rrggbbaa. Required roles
// (and orange and brown) are therefore restricted to opaque #rgb or #rrggbb,
// so a theme cannot hand QML an eight-digit value it would read in the wrong
// channel order. The border roles keep the full four-form allowance.
function isColorValue(value) {
    return typeof value === "string"
        && /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(value);
}

function isOpaqueColorValue(value) {
    return typeof value === "string"
        && /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(value);
}

function isValidMode(mode) {
    return mode === "dark" || mode === "light";
}

function themeMaxBytes() {
    return THEME_MAX_BYTES;
}

function parseTomlString(raw) {
    const text = raw.trim();
    if (text.length >= 2 && (text.charAt(0) === '"' || text.charAt(0) === "'")) {
        const end = text.indexOf(text.charAt(0), 1);
        if (end > 0)
            return text.slice(1, end);
    }
    const space = text.search(/\s/);
    return space < 0 ? text : text.slice(0, space);
}

const ANSI_KEYS = Array.from({ length: 16 }, (_, i) => "color" + i);

// Legacy short names mapped onto their canonical v4 role.
const LEGACY_SHORT_NAMES = {
    "background": "bg",
    "dark_background": "dark_bg",
    "darker_background": "darker_bg",
    "lighter_background": "lighter_bg",
    "foreground": "fg",
    "dark_foreground": "dark_fg",
    "light_foreground": "light_fg",
    "bright_foreground": "bright_fg"
};

// ANSI slots mapped onto the semantic roles, mirroring omarchy-theme-color.
const ANSI_ROLES = {
    "red": "color1",
    "green": "color2",
    "yellow": "color3",
    "blue": "color4",
    "magenta": "color5",
    "cyan": "color6",
    "bright_red": "color9",
    "bright_green": "color10",
    "bright_yellow": "color11",
    "bright_blue": "color12",
    "bright_magenta": "color13",
    "bright_cyan": "color14"
};

const COLOR_KEYS = PALETTE_REQUIRED_KEYS.concat(
    PALETTE_OPTIONAL_KEYS,
    ["selection_background", "selection_foreground", "cursor", "purple", "bright_purple"],
    ANSI_KEYS,
    Object.values(LEGACY_SHORT_NAMES)
);

// Normalize a palette value to lowercase `#rrggbb` or `#rrggbbaa`; an empty
// string means the value is not a hex color. Short forms expand so an ANSI
// source is comparable to a canonical key.
function normalizeColor(value) {
    const text = typeof value === "string" ? value.trim() : "";
    if (!isColorValue(text))
        return "";
    return (text.length > 5 ? text : text.replace(/[0-9a-f]/gi, "$&$&")).toLowerCase();
}

function rgbOf(hex) {
    return [1, 3, 5].map(index => parseInt(hex.slice(index, index + 2), 16));
}

// omarchy's mix: int(a*(1-t) + b*t + 0.5) per channel.
function mixColor(start, end, amount) {
    const a = normalizeColor(start);
    const b = normalizeColor(end);
    if (a === "" || b === "")
        return "";
    const channel = (from, to) => Math.floor(from * (1 - amount) + to * amount + 0.5).toString(16).padStart(2, "0");
    const to = rgbOf(b);
    return "#" + rgbOf(a).map((from, i) => channel(from, to[i])).join("");
}

// omarchy resolves light/dark from a six-digit #rrggbb background (382 is the
// midpoint of three 255-wide channels); any other form is dark. There is no
// `dark.mode` marker: dark is the default.
function luminanceMode(background) {
    if (typeof background !== "string" || !/^#[0-9a-fA-F]{6}$/.test(background))
        return "dark";
    const rgb = rgbOf(background.toLowerCase());
    return rgb[0] + rgb[1] + rgb[2] > 382 ? "light" : "dark";
}

// Resolve a colors.toml into the guaranteed v4 palette. A canonical file
// resolves to itself; a pre-semantic file (ANSI color0-color15 plus a few named
// roles) is filled in through omarchy-theme-color's cascade, so a theme omarchy
// v4 reads is a theme this shell reads. `modeHint`, when given, is the mode the
// catalog scan resolved (including the `light.mode` marker the parser cannot
// see) and takes precedence over a background's luminance.
function parseColors(tomlText, modeHint) {
    if (typeof tomlText !== "string")
        return null;
    const colors = {};
    const raw = {};
    for (const text of tomlText.split("\n")) {
        const line = text.trim();
        const eq = line.indexOf("=");
        if (eq <= 0 || line.charAt(0) === "#" || line.charAt(0) === "[")
            continue;
        const key = line.slice(0, eq).trim();
        raw[key] = parseTomlString(line.slice(eq + 1));
        const value = COLOR_KEYS.includes(key) ? normalizeColor(raw[key]) : "";
        if (value !== "")
            colors[key] = value;
    }
    const fill = (key, ...values) => {
        if (colors[key] === undefined)
            colors[key] = values.find(value => value !== undefined);
    };

    for (const canonical in LEGACY_SHORT_NAMES)
        fill(canonical, colors[LEGACY_SHORT_NAMES[canonical]]);
    fill("background", colors.color0);
    fill("foreground", colors.color7);
    // omarchy overwrites color0/color7 from the semantic key when it exists, so
    // derived roles read the canonical value rather than a stale ANSI slot.
    colors.color0 = colors.background;
    colors.color7 = colors.foreground;
    for (const role in ANSI_ROLES)
        fill(role, colors[ANSI_ROLES[role]]);
    fill("magenta", colors.purple);
    fill("bright_magenta", colors.bright_purple);
    fill("light_foreground", colors.foreground);
    fill("bright_foreground", colors.color15, colors.foreground);
    fill("lighter_background", colors.background);
    fill("dark_foreground", colors.color8, colors.foreground);
    fill("muted", colors.color8, colors.dark_foreground);
    fill("selection", colors.selection_background, colors.color8, colors.background);
    fill("orange", colors.yellow);
    fill("brown", mixColor(colors.orange, "#000000", 0.5));
    fill("dark_background", mixColor(colors.background, "#000000", 0.25));
    fill("darker_background", mixColor(colors.background, "#000000", 0.5));
    for (const hue of ["red", "yellow", "green", "cyan", "blue", "magenta"])
        fill("bright_" + hue, mixColor(colors[hue], "#ffffff", 0.2));

    // A theme whose color0 is its background (a light theme with no elevated
    // surface) leaves lighter_background identical to background, so every
    // surface and border token drawn from it vanishes. Step it toward the
    // foreground instead: darker on a light theme, lighter on a dark one.
    if (colors.lighter_background === colors.background) {
        const step = mixColor(colors.background, colors.foreground, 0.2);
        colors.lighter_background = step !== "" && step !== colors.background ? step : colors.dark_background;
    }

    if (!PALETTE_REQUIRED_KEYS.every(key => isOpaqueColorValue(colors[key])))
        return null;
    const palette = {};
    for (const key of PALETTE_REQUIRED_KEYS.concat(PALETTE_OPTIONAL_KEYS)) {
        if (isOpaqueColorValue(colors[key]) || (PALETTE_BORDER_KEYS.includes(key) && isColorValue(colors[key])))
            palette[key] = colors[key];
    }
    palette.mode = [raw.mode, raw.theme_type, modeHint].find(isValidMode)
        || luminanceMode(raw.background ?? raw.bg ?? raw.color0);
    return palette;
}

// No prototype, so a `__proto__` key in a saved map stays data.
function asPlainObject(value) {
    const plain = value && typeof value === "object" && !Array.isArray(value) ? value : {};
    return Object.assign(Object.create(null), plain);
}

// stat's `%f|%s`: hex mode and decimal size. Every digit is required, since an
// empty field would coerce to 0 and trust a truncated line.
function isTrustedStat(output) {
    const match = /^\s*([0-9a-fA-F]+)\s*\|\s*([0-9]+)\s*$/.exec(output);
    return match !== null && (parseInt(match[1], 16) & 0xF000) === 0x8000 && Number(match[2]) <= THEME_MAX_BYTES;
}

function parseBackgrounds(jsonText) {
    return asPlainObject(Json.object(jsonText));
}

const BACKGROUND_MAX_BYTES = 33554432

function backgroundMaxBytes() {
    return BACKGROUND_MAX_BYTES;
}

function backgroundName(file) {
    if (typeof file !== "string")
        return "";
    const base = file.trim().split(/[/\\]/).pop();
    const valid = /^[^.].*\.(jpe?g|png|webp|bmp)$/i.test(base)
        && !base.includes("..") && !base.includes("|") && !hasControlChars(base);
    return valid ? base : "";
}

function encodePath(path) {
    return typeof path === "string" ? path.split("/").map(encodeURIComponent).join("/") : "";
}

function parseBackgroundList(output, dir) {
    if (typeof output !== "string")
        return [];
    return output.split("\n").filter(name => name !== "" && backgroundName(name) === name).map(name => {
        const path = dir ? dir + "/" + name : name;
        return { name: name, path: path, url: "file://" + encodePath(path) };
    }).sort((a, b) => compareText(a.name, b.name));
}

// The background decisions ThemeService used to hold inline, kept pure: the
// caller passes the parsed list and the memory JSON in, so every branch is a
// value the tests can pin without a shell.

function backgroundEntry(entries, name) {
    return Array.isArray(entries) && entries.find(entry => entry.name === name) || null;
}

function currentBackgroundName(entries, remembered) {
    return (backgroundEntry(entries, remembered) || (entries || [])[0])?.name ?? "";
}

// A remembered name is trusted only when it is a string; the memory map has no
// prototype, so a `__proto__` theme key cannot resolve through Object.prototype.
function rememberedBackground(memoryJson, theme) {
    const saved = parseBackgrounds(memoryJson)[theme];
    return typeof saved === "string" ? saved : "";
}

// The returned message is the IPC reply `qs-theme background` prints, so the
// wording is contract; a refusal returns the memory JSON unchanged so the
// caller never rewrites a state file it did not change.
function selectBackground(memoryJson, theme, file, entries) {
    const refuse = reason => ({ message: "error: " + reason, memoryJson: memoryJson, path: "" });
    if (typeof theme !== "string" || theme === "")
        return refuse("no active theme");
    const name = backgroundName(file);
    if (name === "")
        return refuse("not a background image: " + displaySafe(file));
    const entry = backgroundEntry(entries, name);
    if (entry === null)
        return refuse("no background named " + displaySafe(name) + " in this theme");
    const updated = parseBackgrounds(memoryJson);
    updated[theme] = name;
    return { message: "ok: " + name, memoryJson: JSON.stringify(updated), path: entry.path };
}

// false means "no launch": the pick is already applied, so the caller closes
// the run instead of leaving it phantom-running.
function backgroundApplyNeeded(path, appliedPath) {
    return typeof path === "string" && path !== "" && path !== appliedPath;
}

// A scan result is applied only when it belongs to the directory the caller
// still considers current.
function backgroundScanCurrent(scanDir, dir) {
    return dir !== "" && scanDir === dir;
}

function displayName(name) {
    if (typeof name !== "string")
        return "";
    return name.split(/[-_]+/).filter(Boolean).map(word => word.charAt(0).toUpperCase() + word.slice(1)).join(" ");
}

// One scan record is `name|raw mode|<accent>|<magenta>|<foreground>|<surface>
// |<background>`. The name is one validated path segment, so it can hold no
// delimiter; the raw mode goes through parseTomlString and must resolve to a
// valid mode. The trailing roles become the entry's preview swatches, in the
// same order the dashboard strip reads them; each must be an opaque hex value,
// and an invalid one is dropped rather than emitting a colour the palette
// schema does not allow.
function parseCatalog(output, themeRoot) {
    if (typeof output !== "string")
        return [];
    const entries = [];
    for (const line of output.split("\n")) {
        const [name, rawMode, ...swatches] = line.split("|");
        const mode = parseTomlString(rawMode ?? "");
        if (!isValidMode(mode) || !isValidThemeName(name))
            continue;
        entries.push({
            name: name,
            displayName: displayName(name),
            dir: (themeRoot || "") + "/" + name,
            mode: mode,
            swatches: swatches.filter(isOpaqueColorValue).map(normalizeColor)
        });
    }
    return entries.sort((a, b) => compareText(a.displayName, b.displayName) || compareText(a.name, b.name));
}

// A selection file that parses to a JSON object is a saved selection even when
// it names no theme (the user removed the active theme). An empty, malformed, or
// non-object file is not, so ThemeService may fall back to its default theme
// rather than treat a corrupt file as a deliberate no-theme choice.
function isSelectionObject(jsonText) {
    return Json.object(jsonText) !== null;
}

function parseSelection(jsonText) {
    const parsed = Json.object(jsonText);
    return {
        theme: isValidThemeName(parsed?.theme) ? parsed.theme : "",
        backgrounds: asPlainObject(parsed?.backgrounds)
    };
}

function serializeSelection(theme, backgroundsJson) {
    return JSON.stringify({ "theme": theme, "backgrounds": parseBackgrounds(backgroundsJson) }) + "\n";
}

// The per-app target map is one boolean per known key. A key the file does not
// name reads as enabled, only an explicit false disables, and a key outside the
// known set is dropped, so a stale or renamed key can never leave a target off.
function parseTargets(jsonText, keys) {
    return targetMap(Json.object(jsonText), keys);
}

function targetMap(map, keys) {
    const out = {};
    for (const key of keys)
        out[key] = map?.[key] !== false;
    return out;
}

function serializeTargets(map, keys) {
    return JSON.stringify(targetMap(map, keys)) + "\n";
}
