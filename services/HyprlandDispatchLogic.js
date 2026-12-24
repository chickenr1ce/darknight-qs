.pragma library

// The one owner of Hyprland's Lua IPC payloads. Hyprland >= 0.56 evaluates IPC
// dispatch as Lua, so the legacy dispatcher strings fail; every payload, the
// window-address rule, the string escaper, and the `hyprctl cursorpos` parse
// live here. Callers state an intent. A builder returns "" when its input
// cannot make a valid payload, and the caller then skips the dispatch.

// Hyprland's toplevel.address carries no 0x, but a window selector needs one.
// Anything that is not a hex address after normalising is rejected, so a stray
// quote or a bad class name cannot reach the dispatch string.
function selector(address) {
    const text = String(address ?? "").toLowerCase().replace(/^0x/, "");
    return /^[0-9a-f]+$/.test(text) ? "0x" + text : "";
}

// A workspace id as the integer a payload may carry; -1 when the value is not
// one, so a float, a NaN, or a quoted fragment cannot reach the Lua source.
function workspaceId(value) {
    const id = coordinate(value);
    return id >= 1 ? id : -1;
}

// A pointer coordinate may be negative on a monitor left of or above the
// origin, but it is still a whole number.
function coordinate(value) {
    const n = typeof value === "boolean" || value === null ? NaN : Number(value);
    return Number.isInteger(n) ? n : NaN;
}

// `body` gets the normalised window selector; no selector, no payload.
function forWindow(address, body) {
    const target = selector(address);
    return target === "" ? "" : body(`window = "address:${target}"`);
}

function escapeLua(value) {
    return String(value ?? "")
        .replace(/\\/g, "\\\\").replace(/"/g, "\\\"")
        .replace(/\n/g, "\\n").replace(/\r/g, "\\r").replace(/\0/g, "\\0");
}

function focusWorkspace(id) {
    const workspace = workspaceId(id);
    return workspace < 1 ? "" : `hl.dsp.focus({ workspace = ${workspace} })`;
}

// One expression, since the IPC wraps it as `return hl.dispatch(<expr>)`; the
// why is in docs/dev/CODING_STANDARDS.md.
function focusWorkspaceInPlace(id) {
    const workspace = workspaceId(id);
    if (workspace < 1)
        return "";
    return "(function() "
        + "local home = hl.get_monitor_at_cursor(); "
        + "local warps = hl.get_config(\"cursor.no_warps\") == true; "
        + "hl.config({ cursor = { no_warps = true } }); "
        + "local ok, err = pcall(function() "
        + `hl.dispatch(hl.dsp.focus({ workspace = ${workspace} })); `
        + "if home then hl.dispatch(hl.dsp.focus({ monitor = home.name })) end "
        + "end); "
        + "hl.config({ cursor = { no_warps = warps } }); "
        + "if not ok then error(err) end; "
        + "return hl.dsp.no_op() end)()";
}

function focusWindow(address) {
    return forWindow(address, target => `hl.dsp.focus({ ${target} })`);
}

// Confirmed on Hyprland 0.56.2 with `hyprctl dispatch` against an unfocused
// window: it moved to workspace 9 while the active workspace and focus stayed
// put. The confirmed call is:
//   hl.dsp.window.move({ workspace = N, follow = false, window = "address:0x<hex>" })
function moveWindowToWorkspace(address, id, follow) {
    const workspace = workspaceId(id);
    return workspace < 1 ? "" : forWindow(address, target =>
        `hl.dsp.window.move({ workspace = ${workspace}, follow = ${follow === true}, ${target} })`);
}

// Confirmed on Hyprland 0.56.2 with `hyprctl dispatch` against an unfocused
// window, by address: it toggled floating and left the active workspace and
// focus alone. The confirmed call is:
//   hl.dsp.window.float({ action = "toggle", window = "address:0x<hex>" })
function toggleFloating(address) {
    return forWindow(address, target => `hl.dsp.window.float({ action = "toggle", ${target} })`);
}

// Confirmed on Hyprland 0.56.2 with `hyprctl dispatch` against an unfocused
// window, by address: it toggled fullscreen and left the active workspace
// alone, but Hyprland moves focus to the fullscreened window. The confirmed
// call is:
//   hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = "address:0x<hex>" })
function toggleFullscreen(address, mode) {
    return forWindow(address, target =>
        `hl.dsp.window.fullscreen({ mode = "${mode === "maximized" ? "maximized" : "fullscreen"}", action = "toggle", ${target} })`);
}

function execOnWorkspace(command, id) {
    const workspace = workspaceId(id);
    const text = escapeLua(command);
    return workspace < 1 || text === "" ? "" : `hl.dsp.exec_cmd("${text}", { workspace = ${workspace} })`;
}

function moveCursor(x, y) {
    const pointX = coordinate(x);
    const pointY = coordinate(y);
    return isNaN(pointX) || isNaN(pointY) ? "" : `hl.dsp.cursor.move({ x = ${pointX}, y = ${pointY} })`;
}

// `hyprctl cursorpos` prints "x, y"; anything else is unparseable and the
// caller leaves the cursor where it is.
function parseCursorPos(text) {
    const match = /^\s*(-?\d+)\s*,\s*(-?\d+)\s*$/.exec(text);
    return match && { x: Number(match[1]), y: Number(match[2]) };
}

// The seam: a test sets `impl` to record a payload instead of dispatching it.
// An empty payload never reaches either path.
function deliver(payload, impl, live) {
    const send = [impl, live].find(sink => typeof sink === "function");
    if (typeof payload !== "string" || payload === "" || !send)
        return false;
    send(payload);
    return true;
}
