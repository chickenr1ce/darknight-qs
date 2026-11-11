#!/usr/bin/env bash
# Headless logic gate for the panel architecture (review #07, Q4).
#
# A full QML boot needs a compositor, so this gate does not boot one.
# Instead it checks two things that run anywhere:
#   1. structural assertions over the QML: the one-panel rule, the monitor
#      policy, the invoke path, and the cava formula each live in exactly
#      one place, so the mesh cannot silently grow back;
#   2. python oracles mirroring the pure QML helpers that still live inline
#      (anchor clamp, debounce, focus queue bound to timers) at their boundary
#      values. Each oracle cites its QML source; change the source and update
#      the mirror in the same commit. Pure logic in a .pragma library JS file
#      (ThemeParsers.js, StateParsers.js, and the per-service *Logic.js
#      modules) runs for real under node through tests/qmljs.js instead of a
#      mirror.
#
# Section index: grep -n '^# --- ' scripts/test-panel-logic.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "panel-logic FAIL: $*" >&2; exit 1; }

# --- 1. one-panel rule lives in services/Panels.qml only ---
# The registry holds the five services' PanelState instances and iterates
# that list: it closes every non-target entry and derives anyOpen from the
# list. A return to pairwise visibility toggles, or any module or window
# writing a panel's visibility, means the mesh is growing back.
PANELS="$ROOT/services/Panels.qml"
for entry in CalendarService NotificationServer CavaService PowerService TrayMenuService; do
    grep -q "$entry.panelState" "$PANELS" \
        || fail "Panels does not hold $entry.panelState in its list"
done
# The per-service panel API is gone: the four visibility aliases, the eight
# toggle/open entry points, and the four outside-close wrappers no longer
# exist, so the registry and PanelShell own the mesh.
DEAD_PANEL_API="$(grep -rn --include='*.qml' -E '(calendarVisible|centerVisible|cavaVisible|powerVisible)|toggle(Calendar|Center|Cava|Power)At|open(Calendar|Center|Cava|Power)At|close(Calendar|Center|Cava|Power)FromOutside' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" "$ROOT/dev" || true)"
test -z "$DEAD_PANEL_API" \
    || fail "deleted per-service panel API is back: $DEAD_PANEL_API"
if grep -q 'PowerService\.cancel' "$PANELS"; then
    fail "Panels still cancels PowerService; power resets from its own panel visibility"
fi
# The registry is the only writer of a panel's PanelState visibility.
if grep -rn --include='*.qml' -E 'panelState\.visible[[:space:]]*=' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" | grep -v 'services/Panels.qml' | grep -q .; then
    fail "a module, window, or sibling service writes a panel's PanelState visibility directly"
fi
# The per-service debounce alias and the uncalled plain toggles stay dead.
for dead in calendarLastOutsideCloseAt centerLastOutsideCloseAt cavaLastOutsideCloseAt powerLastOutsideCloseAt dashboardLastOutsideCloseAt; do
    if grep -rn --include='*.qml' "$dead" "$ROOT/services" | grep -q .; then
        fail "$dead is back; PanelState owns the debounce stamp"
    fi
done
for dead in 'function toggleCalendar(' 'function toggleCenter(' 'function toggleCava(' 'function togglePower(' 'function toggleDashboard('; do
    if grep -rn --include='*.qml' "$dead" "$ROOT/services" | grep -q .; then
        fail "dead wrapper ${dead} is back"
    fi
done

# --- 2. monitor policy is data in Globals, composed in modules ---
# The primary resolves at runtime from Quickshell.screens plus a persisted
# override; no source hardcodes DP-1 and no module branches on the name.
grep -q 'monitorName === "DP-1"' "$ROOT/shell.qml" \
    && fail "shell.qml still gates modules by monitor name directly"
if grep -q '"DP-1"' "$ROOT/config/Globals.qml"; then
    fail "Globals still hardcodes DP-1; resolve the primary from the screens"
fi
# Workspaces assigns each monitor a contiguous block from MonitorService; no
# name literal and no fixed count.
if grep -q '"DP-2"' "$ROOT/modules/Workspaces.qml"; then
    fail "Workspaces still hardcodes DP-2; use MonitorService.firstWorkspaceFor"
fi

# --- 3. one focus module, thin call sites ---
# Hyprland's Lua IPC leaves lastIpcObject empty, so class matching must also
# read the Wayland appId or nothing ever matches.
grep -q 'toplevel.wayland.appId' "$ROOT/services/HyprlandFocus.qml" \
    || fail "HyprlandFocus class matching does not read the Wayland appId"
# A panel closing restores the previously focused window, so a focus request
# must wait for the close to finish or the restore overrides it.
grep -q 'PanelGrab.closing' "$ROOT/services/HyprlandFocus.qml" \
    || fail "HyprlandFocus does not wait for a closing panel before focusing"
grep -q 'readonly property bool closing' "$ROOT/services/PanelGrab.qml" \
    || fail "PanelGrab does not expose the closing state"
if grep -rn --include='*.qml' 'lastIpcObject' "$ROOT/modules/Tray.qml" "$ROOT/services/NotificationServer.qml" "$ROOT/windows/DashboardPlayerBlock.qml" | grep -q .; then
    fail "matcher logic leaked back into a call site"
fi
# A panel's settle delay is a Globals token, not a per-call literal.
grep -q 'panelSettleMs' "$ROOT/config/Globals.qml" \
    || fail "Globals has no panelSettleMs"

# --- 3b. module siblings resolve only through a self-import ---
# qmllint resolves same-directory siblings, the runtime does not when the
# directory is a qmldir module: every service file that names a sibling
# type must import qs.services, and every sibling component must be in qmldir.
for svc in CalendarService NotificationServer CavaService Panels PowerService SettingsService BarVisibilityService HyprlandFocus PanelGrab; do
    grep -q '^import qs.services' "$ROOT/services/$svc.qml" \
        || fail "$svc.qml is missing its qs.services self-import"
done
grep -q '^PanelState 1.0 PanelState.qml' "$ROOT/services/qmldir" \
    || fail "PanelState is not registered in services/qmldir"
grep -q '^singleton PowerService 1.0 PowerService.qml' "$ROOT/services/qmldir" \
    || fail "PowerService is not registered in services/qmldir"

# --- 3c. one owner of the Hyprland Lua IPC payloads ---
# Hyprland >= 0.56 evaluates IPC as Lua. Every payload is a Lua string, the
# window-address rule, the escaper, and the cursorpos parse live in
# services/HyprlandDispatchLogic.js, and only services/HyprlandDispatch.qml
# calls the live dispatcher. A comment naming the API is not a payload.
DLOGIC="$ROOT/services/HyprlandDispatchLogic.js"
DISPATCH="$ROOT/services/HyprlandDispatch.qml"
test -f "$DLOGIC" \
    || fail "services/HyprlandDispatchLogic.js is missing"
grep -q '^\.pragma library' "$DLOGIC" \
    || fail "HyprlandDispatchLogic.js is not a .pragma library"
test -f "$DISPATCH" \
    || fail "services/HyprlandDispatch.qml is missing"
grep -q '^singleton HyprlandDispatch 1.0 HyprlandDispatch.qml' "$ROOT/services/qmldir" \
    || fail "HyprlandDispatch is not registered in services/qmldir"
RAW_PAYLOAD="$(grep -rn 'hl\.dsp\|Hyprland\.dispatch' \
    --include='*.qml' --include='*.js' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" \
    "$ROOT/components" "$ROOT/config" "$ROOT/dev" \
    | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' \
    | grep -v "services/HyprlandDispatchLogic.js:" \
    | grep -v "services/HyprlandDispatch.qml:" || true)"
test -z "$RAW_PAYLOAD" \
    || fail "a raw Lua IPC payload or live Hyprland.dispatch outside the dispatch module: $RAW_PAYLOAD"

# The module's payloads run for real under node: exact strings for every
# builder, the one selector rule, the escaper, integer validation, the cursorpos
# parse, and the recording seam.
node - "$ROOT/tests/qmljs.js" "$DLOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const hd = qmljs.load(process.argv[3]);

// selector: one 0x rule for every caller. A prefix is optional, the hex is
// lowercased, and anything that is not a hex address is rejected so it cannot
// reach the Lua source.
check('selector/plain', hd.selector('a1b2c3d4'), '0xa1b2c3d4');
check('selector/prefixed', hd.selector('0xa1b2c3d4'), '0xa1b2c3d4');
check('selector/uppercase', hd.selector('0xA1B2C3D4'), '0xa1b2c3d4');
check('selector/uppercase-plain', hd.selector('A1B2'), '0xa1b2');
check('selector/empty', hd.selector(''), '');
check('selector/prefix-only', hd.selector('0x'), '');
check('selector/null', hd.selector(null), '');
check('selector/undefined', hd.selector(undefined), '');
check('selector/bad-quote', hd.selector('a1b2"c3'), '');
check('selector/backslash', hd.selector('a1b2\\c3'), '');
check('selector/non-hex', hd.selector('kitty'), '');
check('selector/spaces', hd.selector(' a1b2 '), '');

// focusWorkspace: an integer id, and no payload for anything else.
check('focus-workspace/one', hd.focusWorkspace(1), 'hl.dsp.focus({ workspace = 1 })');
check('focus-workspace/ten', hd.focusWorkspace(10), 'hl.dsp.focus({ workspace = 10 })');
check('focus-workspace/numeric-text', hd.focusWorkspace('7'), 'hl.dsp.focus({ workspace = 7 })');
check('focus-workspace/zero', hd.focusWorkspace(0), '');
check('focus-workspace/negative', hd.focusWorkspace(-3), '');
check('focus-workspace/nan', hd.focusWorkspace(NaN), '');
check('focus-workspace/infinity', hd.focusWorkspace(Infinity), '');
check('focus-workspace/float', hd.focusWorkspace(3.7), '');
check('focus-workspace/text', hd.focusWorkspace('abc'), '');
check('focus-workspace/null', hd.focusWorkspace(null), '');
check('focus-workspace/boolean', hd.focusWorkspace(true), '');
check('focus-workspace/injection', hd.focusWorkspace('1 }); hl.dsp.exit(); ({'), '');

// focusWindow: the address rule, then the payload.
check('focus-window/plain', hd.focusWindow('a1b2'), 'hl.dsp.focus({ window = "address:0xa1b2" })');
check('focus-window/prefixed', hd.focusWindow('0xA1B2'), 'hl.dsp.focus({ window = "address:0xa1b2" })');
check('focus-window/empty', hd.focusWindow(''), '');
check('focus-window/bad', hd.focusWindow('a1"b2'), '');

// moveWindowToWorkspace: the confirmed unfocused-window call, follow explicit.
check('move-window/no-follow',
      hd.moveWindowToWorkspace('0xa1b2', 9, false),
      'hl.dsp.window.move({ workspace = 9, follow = false, window = "address:0xa1b2" })');
check('move-window/follow',
      hd.moveWindowToWorkspace('a1b2', 9, true),
      'hl.dsp.window.move({ workspace = 9, follow = true, window = "address:0xa1b2" })');
check('move-window/default-no-follow',
      hd.moveWindowToWorkspace('a1b2', 9),
      'hl.dsp.window.move({ workspace = 9, follow = false, window = "address:0xa1b2" })');
check('move-window/bad-address', hd.moveWindowToWorkspace('', 9, false), '');
check('move-window/bad-workspace', hd.moveWindowToWorkspace('a1b2', 0, false), '');

// toggleFloating / toggleFullscreen: the confirmed by-address calls; a mode
// other than maximized falls back to the fullscreen mode.
check('toggle-floating', hd.toggleFloating('0xa1b2'),
      'hl.dsp.window.float({ action = "toggle", window = "address:0xa1b2" })');
check('toggle-floating/bad', hd.toggleFloating('0x'), '');
check('toggle-fullscreen',
      hd.toggleFullscreen('0xa1b2', 'fullscreen'),
      'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = "address:0xa1b2" })');
check('toggle-fullscreen/default',
      hd.toggleFullscreen('0xa1b2'),
      'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = "address:0xa1b2" })');
check('toggle-fullscreen/maximized',
      hd.toggleFullscreen('0xa1b2', 'maximized'),
      'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle", window = "address:0xa1b2" })');
check('toggle-fullscreen/bad-mode',
      hd.toggleFullscreen('0xa1b2', 'fullscreen" }); hl.dsp.exit(); ({'),
      'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle", window = "address:0xa1b2" })');
check('toggle-fullscreen/bad-address', hd.toggleFullscreen('nope', 'fullscreen'), '');

// execOnWorkspace: the shell command as one escaped Lua string.
check('exec/plain', hd.execOnWorkspace('kitty', 3),
      'hl.dsp.exec_cmd("kitty", { workspace = 3 })');
check('exec/quote', hd.execOnWorkspace('notify-send "hi"', 3),
      'hl.dsp.exec_cmd("notify-send \\"hi\\"", { workspace = 3 })');
check('exec/backslash', hd.execOnWorkspace('wine C:\\a\\b', 3),
      'hl.dsp.exec_cmd("wine C:\\\\a\\\\b", { workspace = 3 })');
check('exec/newline', hd.execOnWorkspace('a\nb', 3),
      'hl.dsp.exec_cmd("a\\nb", { workspace = 3 })');
check('exec/cr', hd.execOnWorkspace('a\rb', 3),
      'hl.dsp.exec_cmd("a\\rb", { workspace = 3 })');
check('exec/nul', hd.execOnWorkspace('a\0b', 3),
      'hl.dsp.exec_cmd("a\\0b", { workspace = 3 })');
check('exec/empty', hd.execOnWorkspace('', 3), '');
check('exec/null', hd.execOnWorkspace(null, 3), '');
check('exec/bad-workspace', hd.execOnWorkspace('kitty', 0), '');

// escapeLua: quotes, backslashes, newlines, CR, NUL, and an empty value.
check('lua/quote', hd.escapeLua('DP"1'), 'DP\\"1');
check('lua/backslash', hd.escapeLua('a\\b'), 'a\\\\b');
check('lua/newline', hd.escapeLua('a\nb'), 'a\\nb');
check('lua/cr', hd.escapeLua('a\rb'), 'a\\rb');
check('lua/nul', hd.escapeLua('a\0b'), 'a\\0b');
check('lua/empty', hd.escapeLua(''), '');
check('lua/null', hd.escapeLua(null), '');

// focusWorkspaceInPlace: the focus, then a refocus of the cursor's monitor,
// in a no_warps hold, as one expression; no payload for an id focusWorkspace
// would refuse.
const inPlace = hd.focusWorkspaceInPlace(7);
check('in-place/focus', inPlace.includes('hl.dsp.focus({ workspace = 7 })'), true);
check('in-place/expression', inPlace.startsWith('(function() ') && inPlace.endsWith('end)()'), true);
check('in-place/holds-no-warps', inPlace.includes('hl.config({ cursor = { no_warps = true } })'), true);
check('in-place/restores', inPlace.includes('hl.config({ cursor = { no_warps = warps } })'), true);
check('in-place/pcall', inPlace.includes('pcall(function() '), true);
check('in-place/keeps-monitor', inPlace.includes('hl.dsp.focus({ monitor = home.name })'), true);
check('in-place/focus-order',
    inPlace.indexOf('workspace = 7') < inPlace.indexOf('monitor = home.name')
    && inPlace.indexOf('monitor = home.name') < inPlace.indexOf('no_warps = warps'), true);
check('in-place/saved-as-bool', inPlace.includes('hl.get_config("cursor.no_warps") == true'), true);
check('in-place/numeric-text', hd.focusWorkspaceInPlace('7'), inPlace);
check('in-place/zero', hd.focusWorkspaceInPlace(0), '');
check('in-place/negative', hd.focusWorkspaceInPlace(-1), '');
check('in-place/nan', hd.focusWorkspaceInPlace(NaN), '');
check('in-place/boolean', hd.focusWorkspaceInPlace(true), '');
check('in-place/float', hd.focusWorkspaceInPlace(3.7), '');
check('in-place/injection', hd.focusWorkspaceInPlace('1 }); hl.dsp.exit(); ({'), '');

// moveCursor: whole-number coordinates, negative included, so a monitor left of
// the origin restores too.
check('cursor/plain', hd.moveCursor(123, 456), 'hl.dsp.cursor.move({ x = 123, y = 456 })');
check('cursor/negative', hd.moveCursor(-5, -6), 'hl.dsp.cursor.move({ x = -5, y = -6 })');
check('cursor/zero', hd.moveCursor(0, 0), 'hl.dsp.cursor.move({ x = 0, y = 0 })');
check('cursor/numeric-text', hd.moveCursor('12', '34'), 'hl.dsp.cursor.move({ x = 12, y = 34 })');
check('cursor/float', hd.moveCursor(12.5, 34), '');
check('cursor/nan', hd.moveCursor(NaN, 34), '');
check('cursor/text', hd.moveCursor('12', 'y'), '');
check('cursor/null', hd.moveCursor(null, 34), '');

// parseCursorPos: both hyprctl spacings, a trimmed line, and nothing for
// garbage, so the caller keeps the cursor where it is.
check('cursorpos/spaced', hd.parseCursorPos('123, 456'), { x: 123, y: 456 });
check('cursorpos/tight', hd.parseCursorPos('123,456'), { x: 123, y: 456 });
check('cursorpos/newline', hd.parseCursorPos('123, 456\n'), { x: 123, y: 456 });
check('cursorpos/padded', hd.parseCursorPos('  12 , 34  '), { x: 12, y: 34 });
check('cursorpos/negative', hd.parseCursorPos('-5, -6'), { x: -5, y: -6 });
check('cursorpos/garbage', hd.parseCursorPos('nope'), null);
check('cursorpos/empty', hd.parseCursorPos(''), null);
check('cursorpos/null', hd.parseCursorPos(null), null);
check('cursorpos/one-number', hd.parseCursorPos('123'), null);
check('cursorpos/trailing-text', hd.parseCursorPos('123, 456 nope'), null);
check('cursorpos/leading-text', hd.parseCursorPos('at 123, 456'), null);
check('cursorpos/float', hd.parseCursorPos('12.5, 34'), null);

// deliver: the recording seam. A valid payload reaches the adapter verbatim, an
// empty one reaches neither path, and without an adapter it falls to the live
// dispatcher.
const recorded = [];
check('deliver/recorded', hd.deliver('hl.dsp.focus({ workspace = 3 })', text => recorded.push(text)), true);
check('deliver/recorded-text', recorded, ['hl.dsp.focus({ workspace = 3 })']);
check('deliver/empty', hd.deliver('', text => recorded.push(text)), false);
check('deliver/empty-recorded', recorded.length, 1);
const live = [];
check('deliver/live', hd.deliver('hl.dsp.focus({ workspace = 4 })', null, text => live.push(text)), true);
check('deliver/live-text', live, ['hl.dsp.focus({ workspace = 4 })']);
check('deliver/no-sink', hd.deliver('hl.dsp.focus({ workspace = 5 })', null, null), false);
check('deliver/non-string', hd.deliver(7, text => recorded.push(text)), false);
NODEEOF

# --- 4. single invoke path for notification actions ---
for pill in components/NotificationToast.qml components/NotificationRow.qml; do
    if grep -q 'focusApp(' "$ROOT/$pill"; then
        fail "$pill calls focusApp directly instead of invokeAction"
    fi
    if grep -q '\.invoke()' "$ROOT/$pill"; then
        fail "$pill invokes the action directly instead of invokeAction"
    fi
done

# --- 5. single cava height formula and style array ---
if grep -q 'CavaService.levels\[index\]' "$ROOT/modules/Cava.qml"; then
    fail "inline bar-height math remains in Cava.qml"
fi
if grep -q 'styleMode === 0 ?' "$ROOT/modules/Cava.qml"; then
    fail "style ternary is back in Cava.qml"
fi
CAVASVC="$ROOT/services/CavaService.qml"
test "$(grep -c 'if (idSettingsState.loading || !idSettingsState.loaded)' "$CAVASVC")" -eq 5 \
    || fail "CavaService does not guard all five change handlers on the StateFile loading/loaded flags"
if grep -qE 'if \(idSettingsState\.loading\)' "$CAVASVC"; then
    fail "CavaService has a change handler guarded on loading alone"
fi
grep -A1 'onBarCountChanged: {' "$CAVASVC" | grep -q 'root.levels = root.flatLevels();' \
    || fail "CavaService onBarCountChanged no longer resets levels before the guard"

# --- 6. python oracles for the pure helpers ---
python3 - <<'EOF'
import re
import sys

def check(name, got, want):
    if got != want:
        print(f"panel-logic FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)

# Mirror of PanelShell.anchorLeft (components/PanelShell.qml):
# panelWidth = min(centerWidth=380, screenW - 2*edge), edge = panelEdgeMargin = 10.
def anchor_left(screen_w, center_x):
    panel_w = min(380, screen_w - 20)
    raw = center_x - panel_w / 2
    max_left = screen_w - panel_w - 10
    return min(max(raw, 10), max(max_left, 10))

check("clamp/centered", anchor_left(1920, 200), 10)
check("clamp/left-edge", anchor_left(1920, 100), 10)
check("clamp/right-edge", anchor_left(1920, 1900), 1530)
check("clamp/bell-case", anchor_left(1920, 1700), 1510)
check("clamp/narrow", anchor_left(400, 200), 10)
check("clamp/tiny", anchor_left(300, 150), 10)

# Mirror of Globals.screensByPosition and Globals.primaryMonitor
# (config/Globals.qml): the screens sort by x, then y, then name; the stored
# override wins only when it names a connected screen, otherwise the first
# screen, otherwise "". onPrimaryMonitor still treats an empty name as primary.
def resolve_primary(screens, override):
    ordered = sorted(screens, key=lambda s: (s["x"], s["y"], s["name"]))
    names = [s["name"] for s in ordered]
    if override in names:
        return override
    return names[0] if names else ""

def on_primary(monitor, primary):
    return monitor == "" or monitor == primary

SCREENS = [
    {"name": "DP-2", "x": 1920, "y": 0},
    {"name": "DP-1", "x": 0, "y": 0},
]
check("monitor/override-wins", resolve_primary(SCREENS, "DP-2"), "DP-2")
check("monitor/auto-first", resolve_primary(SCREENS, ""), "DP-1")
check("monitor/unknown-falls-back", resolve_primary(SCREENS, "HDMI-A-1"), "DP-1")
check("monitor/x-order", resolve_primary([{"name": "B", "x": 1, "y": 0}, {"name": "A", "x": 0, "y": 0}], ""), "A")
check("monitor/y-order", resolve_primary([{"name": "B", "x": 0, "y": 1}, {"name": "A", "x": 0, "y": 0}], ""), "A")
check("monitor/name-order", resolve_primary([{"name": "B", "x": 0, "y": 0}, {"name": "A", "x": 0, "y": 0}], ""), "A")
check("monitor/no-screens", resolve_primary([], ""), "")
check("monitor/no-screens-unknown", resolve_primary([], "DP-1"), "")
check("monitor/empty-primary", on_primary("", resolve_primary(SCREENS, "")), True)
check("monitor/override-primary", on_primary("DP-2", resolve_primary(SCREENS, "DP-2")), True)
check("monitor/other-hides", on_primary("DP-1", resolve_primary(SCREENS, "DP-2")), False)
# A stored override for a screen that is away is kept, not cleared; the bar
# falls back to the first screen and the choice returns on reconnect.
RECONNECTED = SCREENS + [{"name": "HDMI-A-1", "x": 3840, "y": 0}]
check("monitor/override-falls-back", resolve_primary(SCREENS, "HDMI-A-1"), "DP-1")
check("monitor/override-returns", resolve_primary(RECONNECTED, "HDMI-A-1"), "HDMI-A-1")

# Mirror of PanelState.toggle debounce (services/PanelState.qml): 300 ms.
def toggle(visible, last_close_at, now):
    if not visible and now - last_close_at < 300:
        return visible
    return not visible

check("debounce/swallowed", toggle(False, 1000, 1100), False)
check("debounce/boundary", toggle(False, 1000, 1300), True)
check("debounce/open-toggles", toggle(True, 1000, 1100), False)

# Mirror of HyprlandFocus queueing (services/HyprlandFocus.qml): concurrent
# clicks queue behind the in-flight read and dispatch in order.
queue = []
dispatched = []
queue = queue + ["0xaaa"]
queue = queue + ["0xbbb"]
while queue:
    active = queue[0]
    queue = queue[1:]
    dispatched.append(f"focus {active}")
    dispatched.append("restore cursor")
check("queue/order", dispatched,
      ["focus 0xaaa", "restore cursor", "focus 0xbbb", "restore cursor"])

# Mirror of HyprlandFocus.keysFor/classMatches (services/HyprlandFocus.qml): the
# token is kept whole (never collapsed to its first segment), a single-segment
# token matches any class segment, and a reverse-DNS token matches the class's
# last segment so it cannot collapse to a generic prefix.
def keys_for(tokens):
    keys = []
    for token in tokens:
        norm = str(token or "").lower().strip()
        if norm and norm not in keys:
            keys.append(norm)
    return keys

def class_matches(source, key):
    source_parts = [part for part in re.split(r"[^a-z0-9]+", source.lower()) if part]
    key_parts = [part for part in re.split(r"[^a-z0-9]+", key.lower()) if part]
    if not source_parts or not key_parts:
        return False
    if len(key_parts) == 1:
        return key_parts[0] in source_parts
    return source_parts[-1] == key_parts[-1]

check("focus/keys-whole", keys_for(["org.kde.spectacle", "Spectacle"]), ["org.kde.spectacle", "spectacle"])
check("focus/single-segment", class_matches("spotify", "spotify"), True)
check("focus/single-in-reverse-dns", class_matches("com.spotify.client", "spotify"), True)
check("focus/reverse-dns", class_matches("org.kde.spectacle", "org.kde.spectacle"), True)
check("focus/reverse-dns-last", class_matches("spectacle", "org.kde.spectacle"), True)
check("focus/reverse-dns-prefix-guard", class_matches("org.kde.okular", "org.kde.spectacle"), False)
check("focus/no-match", class_matches("firefox", "spotify"), False)
EOF

# Monitor logic runs under node: MonitorLogic.parseMonitorSettings and
# clampWorkspacesPerMonitor keep a string primary verbatim (a disconnected
# choice survives), ignore a non-string one, and clamp the count to 1..20.
# orderMonitors and firstWorkspaceFor give the primary the first block; modeFor,
# positionFor and scaleFor rebuild a disabled output's geometry; setEnabledSpec
# returns no spec for a no-op, a last display or an unknown output.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/MonitorLogic.js" "$ROOT/services/HyprlandDispatchLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const ml = qmljs.load(process.argv[3]);
const hd = qmljs.load(process.argv[4]);

check('settings/primary-kept', ml.parseMonitorSettings('{"primary":"HDMI-A-1"}', 5).primary, 'HDMI-A-1');
check('settings/primary-nonstring', ml.parseMonitorSettings('{"primary":7}', 5).primary, null);
check('settings/count-kept', ml.parseMonitorSettings('{"primary":"DP-2"}', 5).workspacesPerMonitor, 5);
check('settings/count-clamped', ml.parseMonitorSettings('{"workspacesPerMonitor":50}', 5).workspacesPerMonitor, 20);
check('settings/count-low', ml.parseMonitorSettings('{"workspacesPerMonitor":0}', 5).workspacesPerMonitor, 1);
check('settings/count-rounds', ml.parseMonitorSettings('{"workspacesPerMonitor":7.5}', 5).workspacesPerMonitor, 8);
check('settings/malformed', ml.parseMonitorSettings('{nope', 5), null);
check('settings/null', ml.parseMonitorSettings('null', 5), null);
check('settings/number', ml.parseMonitorSettings('5', 5), null);
check('settings/array-ignores', ml.parseMonitorSettings('[1,2]', 5), { primary: null, workspacesPerMonitor: 5 });

check('clamp/high', ml.clampWorkspacesPerMonitor(50, 5), 20);
check('clamp/low', ml.clampWorkspacesPerMonitor(0, 5), 1);
check('clamp/round', ml.clampWorkspacesPerMonitor(7.5, 5), 8);
check('clamp/numeric-text', ml.clampWorkspacesPerMonitor('12', 5), 12);
check('clamp/text', ml.clampWorkspacesPerMonitor('nope', 5), 5);
check('clamp/missing', ml.clampWorkspacesPerMonitor(undefined, 5), 5);

check('order/primary', ml.orderMonitors('DP-1', ['DP-1', 'DP-2', 'DP-3']), ['DP-1', 'DP-2', 'DP-3']);
check('order/override', ml.orderMonitors('DP-2', ['DP-1', 'DP-2', 'DP-3']), ['DP-2', 'DP-1', 'DP-3']);
check('order/auto', ml.orderMonitors('', ['DP-1', 'DP-2']), ['DP-1', 'DP-2']);
check('order/disconnected-primary', ml.orderMonitors('HDMI-A-1', ['DP-1', 'DP-2']), ['HDMI-A-1', 'DP-1', 'DP-2']);

const ordered = ['DP-1', 'DP-2', 'DP-3'];
check('workspaces/first-primary', ml.firstWorkspaceFor(ordered, 'DP-1', 5), 1);
check('workspaces/first-second', ml.firstWorkspaceFor(ordered, 'DP-2', 5), 6);
check('workspaces/first-third', ml.firstWorkspaceFor(ordered, 'DP-3', 5), 11);
check('workspaces/first-unknown', ml.firstWorkspaceFor(ordered, 'HDMI-A-1', 5), 1);
check('workspaces/first-empty', ml.firstWorkspaceFor(ordered, '', 5), 1);
check('workspaces/count-three', ml.firstWorkspaceFor(ordered, 'DP-3', 3), 7);
check('workspaces/override-order', ml.firstWorkspaceFor(ml.orderMonitors('DP-2', ['DP-1', 'DP-2', 'DP-3']), 'DP-1', 5), 6);

const norm = m => ({
    name: m.name,
    disabled: m.disabled === true,
    mode: ml.modeFor(m),
    position: ml.positionFor(m),
    scale: ml.scaleFor(m)
});
const TWO = [
    { name: 'DP-1', disabled: false, x: 0, y: 0, width: 2560, height: 1440, refreshRate: 179.96, scale: 1 },
    { name: 'DP-2', disabled: false, x: 2560, y: 100, width: 1920, height: 1080, refreshRate: 165.003, scale: 1 }
];
const ONE = [TWO[0]];
const OFF = [TWO[0], Object.assign({}, TWO[1], { disabled: true })];
const NODATA = { name: 'DP-9', disabled: false, width: 0, height: 0, refreshRate: 0, scale: 0 };

check('display/mode-rounds', ml.modeFor(TWO[0]), '2560x1440@180');
check('display/mode-disabled-kept', ml.modeFor(OFF[1]), '1920x1080@165');
check('display/mode-half-up', ml.modeFor({ width: 100, height: 50, refreshRate: 59.5 }), '100x50@60');
check('display/mode-no-geometry', ml.modeFor(NODATA), 'preferred');
check('display/position', ml.positionFor(OFF[1]), '2560x100');
check('display/position-missing', ml.positionFor(NODATA), 'auto');
check('display/scale-fallback', ml.scaleFor(NODATA), 1);
check('display/escape', hd.escapeLua('DP"1'), 'DP\\"1');
check('display/disable-spec', ml.setEnabledSpec(hd.escapeLua('DP-1'), norm(TWO[0]), false, true),
      'hl.monitor({ output = "DP-1", disabled = true })');
check('display/enable-spec', ml.setEnabledSpec(hd.escapeLua('DP-2'), norm(OFF[1]), true, true),
      'hl.monitor({ output = "DP-2", disabled = false, mode = "1920x1080@165", position = "2560x100", scale = 1 })');
check('display/refuse-last', ml.setEnabledSpec(hd.escapeLua('DP-1'), norm(ONE[0]), false, false), null);
check('display/refuse-noop-off', ml.setEnabledSpec(hd.escapeLua('DP-2'), norm(OFF[1]), false, true), null);
check('display/refuse-noop-on', ml.setEnabledSpec(hd.escapeLua('DP-1'), norm(TWO[0]), true, true), null);
check('display/refuse-unknown', ml.setEnabledSpec(hd.escapeLua('HDMI-A-1'), null, true, true), null);

check('screen/focused', ml.pickScreenName('DP-2', 'DP-1', ['DP-1', 'DP-2']), 'DP-2');
check('screen/no-focus-primary', ml.pickScreenName('', 'DP-2', ['DP-1', 'DP-2']), 'DP-2');
check('screen/focused-missing-primary', ml.pickScreenName('HDMI-A-1', 'DP-1', ['DP-1', 'DP-2']), 'DP-1');
check('screen/both-missing-first', ml.pickScreenName('HDMI-A-1', 'HDMI-A-2', ['DP-1', 'DP-2']), 'DP-1');
check('screen/disconnected-primary-first', ml.pickScreenName('HDMI-A-2', 'HDMI-A-1', ['DP-1', 'DP-2']), 'DP-1');
check('screen/empty', ml.pickScreenName('DP-1', 'DP-1', []), '');
NODEEOF

# --- 7. power confirm loop: the arm/confirm rules run for real under node ---
# The power menu is the most destructive path, so its rules live in
# services/PowerLogic.js and run through tests/qmljs.js. The argv is data the
# test inspects; nothing here starts a process.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/PowerLogic.js" "$ROOT/config/Icons.qml" <<'NODEEOF'
const fs = require('fs');
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const pl = qmljs.load(process.argv[3]);
const icons = fs.readFileSync(process.argv[4], 'utf8');

const IDS = ['lock', 'suspend', 'logout', 'reboot', 'shutdown', 'winboot'];
const DANGEROUS = { lock: false, suspend: false, logout: false, reboot: true, shutdown: true, winboot: true };
const LABELS = {
    lock: 'Lock', suspend: 'Suspend', logout: 'Logout',
    reboot: 'Reboot', shutdown: 'Shutdown', winboot: 'Reboot to Windows'
};
const ARGV = {
    lock: null,
    suspend: ['sh', '-c', 'playerctl pause -a 2>/dev/null; mpc -q pause 2>/dev/null; systemctl suspend'],
    logout: ['hyprctl', 'dispatch', 'exit'],
    reboot: ['systemctl', 'reboot'],
    shutdown: ['systemctl', 'poweroff'],
    winboot: ['sh', '-c', 'pkexec efibootmgr -n 0000 && systemctl reboot']
};
const idle = { armed: '' };

// Lock flags the lock service and disarms, even over an armed action.
const lock = pl.press(idle, 'lock');
check('power/lock-runs', lock.run, ARGV.lock);
check('power/lock-flag', lock.lock, true);
check('power/lock-disarms', lock.state.armed, '');
const lockOver = pl.press({ armed: 'reboot' }, 'lock');
check('power/lock-overrides', lockOver.run, ARGV.lock);
check('power/lock-overrides-flag', lockOver.lock, true);
check('power/lock-overrides-disarms', lockOver.state.armed, '');
check('power/lock-argv', pl.argv('lock'), null);

// Every other action arms first, and only confirm yields its exact argv.
for (let i = 0; i < IDS.length; i++) {
    const id = IDS[i];
    if (id === 'lock')
        continue;
    const armed = pl.press(idle, id);
    check('power/arm-' + id, armed.run, null);
    check('power/arm-state-' + id, armed.state.armed, id);
    const done = pl.confirm(armed.state);
    check('power/confirm-' + id, done.run, ARGV[id]);
    check('power/confirm-disarms-' + id, done.state.armed, '');
}

// Confirm with nothing armed is inert.
const noop = pl.confirm(idle);
check('power/idle-confirm-run', noop.run, null);
check('power/idle-confirm-state', noop.state.armed, '');

// Cancel disarms; a different action re-arms, and re-pressing the armed one
// leaves it armed (confirmation is the separate gesture above).
check('power/cancel', pl.cancel({ armed: 'shutdown' }).armed, '');
check('power/cancel-idle', pl.cancel(idle).armed, '');
check('power/rearm-different', pl.press({ armed: 'reboot' }, 'shutdown').state.armed, 'shutdown');
check('power/rearm-same-run', pl.press({ armed: 'reboot' }, 'reboot').run, null);
check('power/rearm-same-state', pl.press({ armed: 'reboot' }, 'reboot').state.armed, 'reboot');

// An unknown id still arms (press arms anything but lock), but confirm has no
// argv for it, so the run stays null and the state stays armed.
const unknownPress = pl.press(idle, 'nope');
check('power/press-unknown-run', unknownPress.run, null);
check('power/press-unknown-state', unknownPress.state.armed, 'nope');
const unknownConfirm = pl.confirm({ armed: 'nope' });
check('power/confirm-unknown-run', unknownConfirm.run, null);
check('power/confirm-unknown-state', unknownConfirm.state.armed, 'nope');
check('power/argv-unknown', pl.argv('nope'), null);

// isArmed is the per-row state read.
check('power/is-armed', pl.isArmed({ armed: 'reboot' }, 'reboot'), true);
check('power/is-armed-other', pl.isArmed({ armed: 'reboot' }, 'lock'), false);
check('power/is-armed-idle', pl.isArmed(idle, 'lock'), false);

// Label and the dangerous flag for every action, plus the unknown lookup.
for (let i = 0; i < IDS.length; i++) {
    const id = IDS[i];
    check('power/label-' + id, pl.label(id), LABELS[id]);
    check('power/dangerous-' + id, pl.dangerous(id), DANGEROUS[id]);
}
check('power/label-unknown', pl.label('nope'), '');
check('power/dangerous-unknown', pl.dangerous('nope'), false);

// Rows: each card's context draws its own hints, in its own order, with the
// argv and glyph key from the one table. The lock card is the ADR 0022 subset
// renumbered from its row position.
const BAR = pl.rows('bar');
const LOCK = pl.rows('lock');
check('rows/bar-ids', BAR.map(row => row.id), IDS);
check('rows/bar-hints', BAR.map(row => row.hint), ['1', '2', '3', '4', '5', '6']);
check('rows/bar-argv', BAR.map(row => row.argv), IDS.map(id => ARGV[id]));
check('rows/lock-ids', LOCK.map(row => row.id), ['suspend', 'reboot', 'shutdown']);
check('rows/lock-hints', LOCK.map(row => row.hint), ['1', '2', '3']);
check('rows/lock-argv', LOCK.map(row => row.argv), ['suspend', 'reboot', 'shutdown'].map(id => ARGV[id]));
check('rows/lock-subset', LOCK.filter(row => ['lock', 'logout', 'winboot'].indexOf(row.id) !== -1).length, 0);
check('rows/unknown-context', pl.rows('nope'), []);
check('rows/every-row-has-glyph', BAR.filter(row => row.glyph === '').concat(LOCK.filter(row => row.glyph === '')).length, 0);
// A glyph is an Icons.qml property name, so a new action without one fails here
// instead of drawing an empty box (the seventh-action bug).
const GLYPHS = Array.from(new Set(BAR.map(row => row.glyph).concat(LOCK.map(row => row.glyph))));
for (let i = 0; i < GLYPHS.length; i++)
    check('rows/glyph-' + GLYPHS[i], new RegExp('property string ' + GLYPHS[i] + ':').test(icons), true);

// Every drawn hint routes to its own row in both contexts, so the drawn key and
// the routed key cannot drift.
for (const context of ['bar', 'lock']) {
    const rows = pl.rows(context);
    for (let i = 0; i < rows.length; i++)
        check('rows/' + context + '-hint-' + rows[i].hint, pl.route(context, '', rows[i].hint), { kind: 'arm', id: rows[i].id });
}
check('rows/lock-hides-bar-only', pl.route('lock', '', '4'), { kind: 'none' });
check('rows/bar-sixth', pl.route('bar', '', '6'), { kind: 'arm', id: 'winboot' });
check('route/unknown-context', pl.route('nope', '', '1'), { kind: 'none' });
check('route/unknown-armed-confirm', pl.route('bar', 'nope', 'Return'), { kind: 'confirm' });
check('route/idle-confirm', pl.route('bar', '', 'Enter'), { kind: 'none' });
check('route/escape', pl.route('bar', 'reboot', 'Escape'), { kind: 'disarm' });

// The card strings live here too, and an unknown id never throws.
check('header/both', pl.header('box', '2 hours'), 'box · up 2 hours');
check('header/host-only', pl.header('box', ''), 'box');
check('header/up-only', pl.header('', '2 hours'), '2 hours');
check('header/empty', pl.header('', ''), '');
check('header/undefined', pl.header(undefined, undefined), '');
check('question/idle', pl.question(''), 'Pick an action.');
check('question/armed', pl.question('reboot'), 'Reboot? Confirm to run.');
check('question/unknown', pl.question('nope'), '? Confirm to run.');
check('keys/confirm', pl.confirmKeys(), ['Return', 'Enter']);
NODEEOF

# The rules live in PowerLogic; PowerService only delegates through a relative
# self-import and keeps no action argv of its own. PowerCenter's shortcut wiring
# is driven offscreen by tests/power-keys.qml below.
PSVC="$ROOT/services/PowerService.qml"
PCENTER="$ROOT/windows/PowerCenter.qml"
LSURFACE="$ROOT/windows/LockSurface.qml"
grep -q 'import "PowerLogic.js" as PowerLogic' "$PSVC" \
    || fail "PowerService does not delegate to PowerLogic"
if grep -q 'systemctl reboot\|systemctl poweroff\|hyprlock\|efibootmgr' "$PSVC"; then
    fail "PowerService still carries the action argv; the table lives in PowerLogic"
fi
if grep -qE 'hint: "[0-9]"' "$PCENTER" "$LSURFACE"; then
    fail "a power card draws a literal hint; PowerLogic.rows numbers the rows"
fi
grep -q 'PowerLogic.header' "$PSVC" || fail "PowerService does not take its header from PowerLogic"
grep -q 'PowerLogic.question' "$PSVC" "$ROOT/services/LockService.qml" \
    || fail "a power card copies the confirm question; PowerLogic.question owns it"
if grep -qF 'Confirm to run' "$PCENTER" "$LSURFACE"; then
    fail "a power card copies the confirm question string"
fi
if grep -qF 'up %2' "$PCENTER" "$LSURFACE"; then
    fail "a power card copies the host header string"
fi
# Monochrome is deliberate: no red color anywhere in the panel or its
# service (the `dangerous` model flag is data for label plus confirm only).
if grep -qnE 'Colors\.(danger|red)|#ff5252' "$PCENTER" "$PSVC"; then
    fail "power panel carries red; danger travels by label plus confirm only"
fi
# The panel hide clears the arm, and a run hides the panel.
grep -q 'onVisibleChanged: root.armedAction = ""' "$PSVC" \
    || fail "PowerService does not clear the armed action when the panel hides"
grep -q 'idPanelState.visible = false' "$PSVC" \
    || fail "the power run path does not hide the panel"

# The bar card's shortcuts route the keys it draws. tests/power-keys.qml drives
# the real components/PowerKeys.qml with a recorder PowerService whose routing is
# the shipped PowerLogic.route: every drawn hint must arm its row, Return/Enter
# must confirm, and Escape must disarm then close.
QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
POWER_KEYS_TEST="$ROOT/tests/power-keys.qml"
POWER_KEYS_FIXTURES="$ROOT/tests/fixtures/power-keys"
test -f "$POWER_KEYS_TEST" \
    || fail "tests/power-keys.qml is missing"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "panel-logic: qmltestrunner not found, skipping the offscreen power-key test" >&2
else
    POWER_KEYS_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$POWER_KEYS_FIXTURES" -input "$POWER_KEYS_TEST" >"$POWER_KEYS_OUT" 2>&1; then
        rm -f "$POWER_KEYS_OUT"
    else
        cat "$POWER_KEYS_OUT" >&2
        rm -f "$POWER_KEYS_OUT"
        fail "the offscreen power-key test failed"
    fi
fi

# --- 8. dashboard shell: standalone visibility outside the exclusive registry ---
DSVC="$ROOT/services/DashboardService.qml"
test -f "$DSVC" \
    || fail "services/DashboardService.qml is missing"
grep -q '^import qs.services' "$DSVC" \
    || fail "DashboardService.qml is missing its qs.services self-import"
grep -q '^PanelState 1.0 PanelState.qml' "$ROOT/services/qmldir" \
    || fail "PanelState is not registered in services/qmldir"
grep -q '^singleton DashboardService 1.0 DashboardService.qml' "$ROOT/services/qmldir" \
    || fail "DashboardService is not registered in services/qmldir"
if grep -q 'DashboardService' "$ROOT/services/Panels.qml"; then
    fail "Panels owns DashboardService; the dashboard stays open beside quick panels"
fi

# Dashboard trigger lives on the bar center title, outside the registry.
if grep -q 'Panels\.' "$ROOT/modules/ActiveWindow.qml"; then
    fail "ActiveWindow calls the exclusive registry; the dashboard stays beside quick panels"
fi
if grep -q 'enableHover: *false' "$ROOT/modules/ActiveWindow.qml" || grep -q 'enableMouseArea: *false' "$ROOT/modules/ActiveWindow.qml"; then
    fail "ActiveWindow.qml disables hover or mouse input; the title is the dashboard toggle"
fi

# Dashboard card is a centered PanelShell on the clicked screen, wider than
# the standard panel, palette tokens only.
DCENTER="$ROOT/windows/DashboardCenter.qml"
test -f "$DCENTER" \
    || fail "windows/DashboardCenter.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$DCENTER"; then
    fail "DashboardCenter carries raw hex; palette tokens only"
fi
if grep -qiE 'cream|peach' "$DCENTER" "$ROOT/config/Globals.qml" "$ROOT/config/Colors.qml"; then
    fail "dashboard carries reference cream/peach; palette tokens only"
fi

# Attached panels slide from behind the bar; floating panels fade (ADR 0005).
PSHELL="$ROOT/components/PanelShell.qml"
grep -q 'property real reveal: root.panelVisible ? 1 : 0' "$PSHELL" \
    || fail "PanelShell has no reveal driver"
grep -qF 'return root.attachedToBar ? -idPanel.height * (1 - idPanel.reveal)' "$PSHELL" \
    || fail "attached panels no longer slide from behind the bar"
grep -qF 'visible: root.panelVisible || idPanel.reveal > 0' "$PSHELL" \
    || fail "the panel hides before its close slide finishes"
grep -qF ': -8 * (1 - idPanel.reveal)' "$PSHELL" \
    || fail "floating panels lost their 8px drop"
grep -qF 'opacity: idPanel.slides ? 1 : idPanel.reveal' "$PSHELL" \
    || fail "floating panels no longer fade, or attached panels fade while sliding"
grep -qF 'DashboardService.keyboardOpened' "$ROOT/windows/DashboardCenter.qml" \
    || fail "the dashboard no longer skips its opening slide on keyboard opens"
grep -qF 'root.instantReveal && !root.panelVisible' "$PSHELL" \
    || fail "keyboard-opened dashboards must still slide closed (CODING_STANDARDS §4)"
grep -qF 'root.panelVisible ? Globals.dashboardCloseMs : Globals.dashboardOpenMs' "$PSHELL" \
    || fail "the dashboard slide timing is missing or no longer inverted"
grep -qF "idPanel.height * (idPanel.slides ? idPanel.reveal : (root.attachedToBar && !root.panelVisible ? 0 : 1))" "$PSHELL" \
    || fail "the input mask does not follow the slide"
grep -q 'property int dashboardOpenMs: 200' "$ROOT/config/Globals.qml" \
    || fail "Globals dashboardOpenMs is missing or no longer 200 (ADR 0005)"
grep -q 'property int dashboardCloseMs: 180' "$ROOT/config/Globals.qml" \
    || fail "Globals dashboardCloseMs is missing or no longer 180 (ADR 0005)"
grep -A1 'item: root.inputOverlay' "$PSHELL" | grep -q 'intersection: Intersection.Combine' \
    || fail "PanelShell does not join inputOverlay to its mask"
grep -q 'WlrLayershell.namespace: "quickshell-dashboard"' "$DCENTER" \
    || fail "the dashboard lost its own layer namespace; the Hyprland no_anim rule stops matching"
grep -q 'attachedToBar ? -Globals.panelSeamOverlap : Globals.panelTopGap' "$ROOT/components/PanelShell.qml" \
    || fail "PanelShell top margin does not branch on attachedToBar; attached underlaps the bar to hide the seam"

# Dashboard card layout follows the reference card: tab row plus block grid
# with stub content in palette tokens. Live data arrives in later tickets.
for block in DashboardWeatherBlock DashboardSystemBlock DashboardCpuBlock DashboardVolumeBlock DashboardPlayerBlock DashboardThemeBlock; do
    test -f "$ROOT/windows/$block.qml" \
        || fail "windows/$block.qml is missing"
    if grep -qnE '#[0-9a-fA-F]{3,8}' "$ROOT/windows/$block.qml"; then
        fail "$block.qml carries raw hex; palette tokens only"
    fi
    if grep -q 'Process\|XmlHttpRequest\|fetch(' "$ROOT/windows/$block.qml"; then
        fail "$block.qml reaches the network; stubs stay fixed with no traffic"
    fi
done
test -f "$ROOT/windows/DashboardTabs.qml" \
    || fail "windows/DashboardTabs.qml is missing"
if grep -qiE 'cream|peach' "$ROOT"/windows/Dashboard*.qml; then
    fail "dashboard blocks carry reference cream/peach; palette tokens only"
fi

# --- 9. settings tab: dashboard tab host, section registry, search ---
# Settings is the dashboard's Settings tab (ADR 0012), not a separate window.
# DashboardService.activeTab picks the page; windows/SettingsView.qml holds
# the search field, the section rail, and the card-wrapped section body. The
# SettingsService singleton keeps the section registry and a deep link.
SSVC="$ROOT/services/SettingsService.qml"
SCENTER="$ROOT/windows/SettingsView.qml"
CSV="$ROOT/windows/CavaSettingsView.qml"
DTABS="$ROOT/windows/DashboardTabs.qml"

test -f "$SSVC" \
    || fail "services/SettingsService.qml is missing"
grep -q '^import qs.services' "$SSVC" \
    || fail "SettingsService.qml is missing its qs.services self-import"
grep -q '^singleton SettingsService 1.0 SettingsService.qml' "$ROOT/services/qmldir" \
    || fail "SettingsService is not registered in services/qmldir"

if grep -q 'SettingsService' "$ROOT/services/Panels.qml"; then
    fail "Panels owns SettingsService; settings opens from the dashboard, not the registry"
fi

# The toplevel window is gone: no FloatingWindow, no title selector, no
# dependency on the external Hyprland float rule.
if grep -rqE 'FloatingWindow|settingsWindowTitle' "$ROOT/windows" "$ROOT/shell.qml" "$ROOT/services"; then
    fail "settings is still a FloatingWindow; the dashboard tab owns it now"
fi
if grep -q 'SettingsCenter' "$ROOT/shell.qml"; then
    fail "shell.qml still instantiates the removed SettingsCenter"
fi
test -f "$ROOT/windows/SettingsCenter.qml" \
    && fail "windows/SettingsCenter.qml still exists"
if grep -qE 'grabEnabled|extraGrabWindows' "$ROOT/components/PanelShell.qml"; then
    fail "PanelShell still carries the settings shared-grab switches"
fi

# Tab host: the row renders DashboardService.tabs, marks and switches the
# active key, and every tab is an accessible button.
test -f "$DTABS" \
    || fail "windows/DashboardTabs.qml is missing"

# Apps tab: the Media placeholder becomes the launcher. Super opens on Apps,
# a plain A–Z AppService list launches, and the placeholder stays for the
# remaining empty tabs. Ranking, icons, and persistence arrive later.
if grep -qF '{ key: "media"' "$DSVC"; then
    fail "DashboardService tabs still carry the Media row tab; Apps replaces it"
fi
test -f "$ROOT/services/AppService.qml" \
    || fail "services/AppService.qml is missing"
grep -q '^singleton AppService 1.0 AppService.qml' "$ROOT/services/qmldir" \
    || fail "AppService is not registered in services/qmldir"
test -f "$ROOT/windows/DashboardAppsView.qml" \
    || fail "windows/DashboardAppsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$ROOT/windows/DashboardAppsView.qml" "$ROOT/services/AppService.qml"; then
    fail "apps view carries raw hex; palette tokens only"
fi

# Settings view: search plus rail plus the card-wrapped section body.
test -f "$SCENTER" \
    || fail "windows/SettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$SCENTER" "$CSV" "$SSVC" "$ROOT/components/NavItem.qml"; then
    fail "settings surface carries raw hex; palette tokens only"
fi

# The dashboard gear and the theme block switch to the Settings tab; the
# dashboard stays open, and the theme block deep-links to its section.
if grep -qF '{ key: "settings"' "$DSVC"; then
    fail "DashboardService.tabs still carries a Settings row tab; the gear owns settings"
fi
if grep -q 'SettingsService.close()' "$DSVC"; then
    fail "DashboardService still closes settings when the dashboard opens"
fi

# Cava editor is one component shared by the quick panel and settings, so the
# mirror is the same binding, not a copy.
test -f "$CSV" \
    || fail "windows/CavaSettingsView.qml is missing"

# Settings tokens: the dashboard width carries the surface, so the window
# width/height tokens are gone; the rail width and body cap remain.
if grep -q 'property int settingsWidth' "$ROOT/config/Globals.qml"; then
    fail "Globals still has the removed settingsWidth token"
fi
if grep -q 'property int settingsHeight' "$ROOT/config/Globals.qml"; then
    fail "Globals still has the removed settingsHeight token"
fi
test -f "$ROOT/components/NavItem.qml" \
    || fail "components/NavItem.qml is missing"

# --- 10. settings domains: calendar zones plus feeds, DND mirror, motion ---
CAL="$ROOT/windows/CalendarSettingsView.qml"
WZE="$ROOT/windows/WorldClockEditor.qml"
NOTIF="$ROOT/windows/NotificationSettingsView.qml"
MOTION="$ROOT/windows/MotionSettingsView.qml"

# World clock add plus remove is one editor shared by the quick panel and
# settings, so the mirror is the same binding to CalendarService, not a copy.
test -f "$WZE" \
    || fail "windows/WorldClockEditor.qml is missing"

# Calendar settings section: zones plus feed toggles, filterable for search.
test -f "$CAL" \
    || fail "windows/CalendarSettingsView.qml is missing"

# DND switch mirrors the notification center: both bind NotificationServer.
test -f "$NOTIF" \
    || fail "windows/NotificationSettingsView.qml is missing"

# Reduced motion switch gates the same Globals property every animation reads.
test -f "$MOTION" \
    || fail "windows/MotionSettingsView.qml is missing"
grep -q 'Globals.reducedMotion' "$MOTION" \
    || fail "MotionSettingsView does not switch Globals.reducedMotion"

# Weather city search writes the same WeatherService location the block reads.
WV="$ROOT/windows/WeatherSettingsView.qml"
test -f "$WV" \
    || fail "windows/WeatherSettingsView.qml is missing"

# Monitors section: a dropdown picks the primary from the connected screens,
# writes the one MonitorService, and the choice persists behind its StateFile.
MSVC="$ROOT/services/MonitorService.qml"
MVIEW="$ROOT/windows/MonitorSettingsView.qml"
test -f "$MSVC" \
    || fail "services/MonitorService.qml is missing"
test -f "$MVIEW" \
    || fail "windows/MonitorSettingsView.qml is missing"
grep -q '^singleton MonitorService 1.0 MonitorService.qml' "$ROOT/services/qmldir" \
    || fail "MonitorService is not registered in services/qmldir"
grep -q '^import qs.services' "$MSVC" \
    || fail "MonitorService.qml is missing its qs.services self-import"
grep -q 'MonitorLogic.setEnabledSpec' "$MSVC" \
    || fail "MonitorService does not build the Lua monitor spec through MonitorLogic"
grep -q 'import "MonitorLogic.js" as MonitorLogic' "$MSVC" \
    || fail "MonitorService does not import MonitorLogic.js"
grep -q 'MonitorLogic.orderMonitors' "$MSVC" \
    || fail "MonitorService does not derive the monitor order from MonitorLogic"
grep -q 'MonitorLogic.parseMonitorSettings' "$MSVC" \
    || fail "MonitorService does not parse its settings through MonitorLogic"
grep -q 'name: "monitor-settings"' "$MSVC" \
    || fail "MonitorService does not persist to the monitor-settings state file"
if grep -q 'hyprctl", "keyword"' "$MSVC"; then
    fail "MonitorService uses hyprctl keyword, which the Lua config parser rejects"
fi
# A refresh that lands mid-poll is held and drained by the run now; the node
# gate for the hold/drain is scripts/test-coalesced-run.sh, so here only the
# adoption is pinned.
grep -q 'CoalescedRun {' "$MSVC" \
    || fail "MonitorService does not coalesce its monitor poll through CoalescedRun"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$MVIEW" "$MSVC"; then
    fail "monitors settings surface carries raw hex; palette tokens only"
fi

# Media section: one toggle per seen MPRIS app. The shared MprisPlayers state
# file that pairs the dashboard player with the bar is pinned in
# test-dashboard-data.sh §5, so here the view and its palette boundary remain.
MEDVIEW="$ROOT/windows/MediaSettingsView.qml"
test -f "$MEDVIEW" \
    || fail "windows/MediaSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$MEDVIEW"; then
    fail "media settings surface carries raw hex; palette tokens only"
fi

# Apps section: every hidden id comes back from Settings. Each id resolves to
# its installed entry (else shows the raw id) and unhides through
# AppService.unhide, which rewrites the shared app-launcher state so the app
# reappears in the Apps tab at once. The row composes the shared AppIcon.
APPSVIEW="$ROOT/windows/AppsSettingsView.qml"
test -f "$APPSVIEW" \
    || fail "windows/AppsSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$APPSVIEW"; then
    fail "apps settings surface carries raw hex; palette tokens only"
fi

# Dashboard junction radius: a slider writes the service across the whole
# range and the service persists it behind the StateFile load guard.
DJUNC="$ROOT/services/DashboardService.qml"
DVIEW="$ROOT/windows/DashboardSettingsView.qml"
test -f "$DVIEW" \
    || fail "windows/DashboardSettingsView.qml is missing"
grep -q 'name: "dashboard-junction"' "$DJUNC" \
    || fail "DashboardService does not persist the junction radius behind a StateFile"
test -f "$ROOT/components/SettingsSliderRow.qml" \
    || fail "components/SettingsSliderRow.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$DVIEW" "$ROOT/components/SettingsSliderRow.qml"; then
    fail "dashboard settings surface carries raw hex; palette tokens only"
fi

# Oracle for DashboardService.clampJunctionRadius: round, clamp to 0..max,
# and keep the fallback when the value is not numeric. JS Number(null) is 0.
python3 - <<'EOF'
import math
import sys

def check(name, got, want):
    if got != want:
        print(f"panel-logic FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)

def clamp_radius(value, fallback, maximum=32):
    if value is None or (isinstance(value, str) and value.strip() == ""):
        value = 0
    try:
        n = float(value)
    except (TypeError, ValueError):
        return fallback
    if math.isnan(n):
        return fallback
    if math.isinf(n):
        return 0 if n < 0 else maximum
    n = math.floor(n + 0.5)
    return max(0, min(maximum, n))

check("radius/high", clamp_radius(40, 16), 32)
check("radius/low", clamp_radius(-3, 16), 0)
check("radius/round", clamp_radius(7.5, 16), 8)
check("radius/zero", clamp_radius(0, 16), 0)
check("radius/numeric-text", clamp_radius("20", 16), 20)
check("radius/text", clamp_radius("nope", 16), 16)
check("radius/empty", clamp_radius("", 16), 0)
check("radius/whitespace", clamp_radius("  ", 16), 0)
check("radius/null", clamp_radius(None, 16), 0)
check("radius/infinite", clamp_radius(float("inf"), 16), 32)
check("radius/negative-infinite", clamp_radius(float("-inf"), 16), 0)
check("radius/missing", clamp_radius(float("nan"), 16), 16)
EOF

# Audio section: every detected output is listed with a visibility toggle and
# reorder arrows, all through AudioService. The dashboard list and the bar
# cycle read the same service.
AUDIOVIEW="$ROOT/windows/AudioSettingsView.qml"
AUDIOSVC="$ROOT/services/AudioService.qml"
test -f "$AUDIOVIEW" \
    || fail "windows/AudioSettingsView.qml is missing"
if grep -q 'AudioService.setLabel\|labelOverrides' "$AUDIOVIEW"; then
    fail "AudioSettingsView still offers rename"
fi
if grep -q 'function setLabel\|labelOverrides' "$AUDIOSVC"; then
    fail "AudioService still carries rename state"
fi

# Volume OSD: one switch on AudioService, filtered and registered, read by the
# OSD window and written back with the same persist path as the output state.
if grep -qnE '#[0-9a-fA-F]{3,8}' "$AUDIOVIEW" "$AUDIOSVC"; then
    fail "audio settings surface carries raw hex; palette tokens only"
fi

# Both toggle sections share one row component, so On/Off plus hint cannot drift.
test -f "$ROOT/components/SettingsToggleRow.qml" \
    || fail "components/SettingsToggleRow.qml is missing"

# Theme section: the catalog renders as one repeated selectable row per theme,
# the active theme is marked, and selection writes the shared ThemeService the
# bar repaints from with no restart.
THEMEVIEW="$ROOT/windows/ThemeSettingsView.qml"
test -f "$THEMEVIEW" \
    || fail "windows/ThemeSettingsView.qml is missing"

# Themed apps section: one toggle per renderer target, deriving its labels from
# ThemeService.themeTargets so the registry and the view cannot drift, and
# filtering each row through the shared SettingsFilter.
TAV="$ROOT/windows/ThemedAppsSettingsView.qml"
test -f "$TAV" \
    || fail "windows/ThemedAppsSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$TAV"; then
    fail "themed apps settings surface carries raw hex; palette tokens only"
fi

# Settings filtering lives once: every view delegates to the shared
# SettingsFilter rather than copying the predicate into its own matches().
FILTER="$ROOT/services/SettingsFilter.qml"
test -f "$FILTER" \
    || fail "services/SettingsFilter.qml is missing"
grep -q '^singleton SettingsFilter 1.0 SettingsFilter.qml' "$ROOT/services/qmldir" \
    || fail "SettingsFilter is not registered in services/qmldir"
grep -q 'SettingsLogic\.filtering(' "$FILTER" \
    || fail "SettingsFilter.filtering does not call SettingsLogic.filtering"
grep -q 'SettingsLogic\.matches(' "$FILTER" \
    || fail "SettingsFilter.matches does not call SettingsLogic.matches"
grep -q 'SettingsLogic\.sectionMatches(' "$FILTER" \
    || fail "SettingsFilter.sectionMatches does not call SettingsLogic.sectionMatches"
if grep -rn --include='*.qml' 'includes(root.filter' "$ROOT/windows" "$ROOT/services" | grep -q .; then
    fail "a settings view copies the filter predicate instead of using SettingsFilter"
fi

# The filter predicate and the section predicate (title or any option) live in
# SettingsLogic.js, which runs for real under node; both QML delegates call it.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/SettingsLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const sl = qmljs.load(process.argv[3]);

check('settings/filtering-empty', sl.filtering(''), false);
check('settings/filtering-text', sl.filtering('audio'), true);
check('settings/empty-filter-matches', sl.matches('', 'Anything'), true);
check('settings/case-folding', sl.matches('AUDIO', 'audio outputs'), true);
check('settings/non-match', sl.matches('zones', 'Audio outputs'), false);
check('settings/section-title-hit', sl.sectionMatches('audio', 'Audio', ['Volume OSD']), true);
check('settings/section-option-hit', sl.sectionMatches('osd', 'Audio', ['Volume OSD']), true);
check('settings/section-no-option-miss', sl.sectionMatches('zones', 'Audio', []), false);
check('settings/section-empty-query', sl.sectionMatches('', 'Audio', []), true);
NODEEOF

# The calendar date math lives in CalendarLogic.js and runs for real under node:
# leap February, both lead-day boundaries, the year wraps, the stale window,
# and the zone list transitions. CalendarService keeps its public surface as
# one-line delegates and passes the reactive state in.
CLOGIC="$ROOT/services/CalendarLogic.js"
test -f "$CLOGIC" \
    || fail "services/CalendarLogic.js is missing"
grep -q 'import "CalendarLogic.js" as CalendarLogic' "$ROOT/services/CalendarService.qml" \
    || fail "CalendarService does not import CalendarLogic.js"
for call in 'CalendarLogic.monthCells(' 'CalendarLogic.shiftMonth(' 'CalendarLogic.isoFor(' 'CalendarLogic.isStale(' 'CalendarLogic.zoneLabel(' 'CalendarLogic.zoneDiff(' 'CalendarLogic.zoneTitle(' 'CalendarLogic.withZone(' 'CalendarLogic.withoutZone('; do
    grep -q "$call" "$ROOT/services/CalendarService.qml" \
        || fail "CalendarService does not delegate $call"
done
node - "$ROOT/tests/qmljs.js" "$CLOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const cl = qmljs.load(process.argv[3]);

const cells = (year, month, today, selected, days) => cl.monthCells(year, month, today, selected, days || {});

// Leap February: 29 days in 2024, 28 in 2023, with the leading and trailing
// out-of-month cells on each end.
const leap = cells(2024, 1, '', '', {});
check('cells/length', leap.length, 42);
check('cells/leap-lead', leap[0].iso, '2024-01-29');
check('cells/leap-first', leap[3].iso, '2024-02-01');
check('cells/leap-last', leap[31].iso, '2024-02-29');
check('cells/leap-march', leap[32].iso, '2024-03-01');
const common = cells(2023, 1, '', '', {});
check('cells/common-lead', common[0].iso, '2023-01-30');
check('cells/common-last', common[29].iso, '2023-02-28');
check('cells/common-march', common[30].iso, '2023-03-01');

// A month whose 1st is a Monday has no lead; a Sunday start has six.
const monday = cells(2024, 0, '', '', {});
check('cells/monday-lead-zero', monday[0].iso, '2024-01-01');
check('cells/monday-in-month', monday[0].inMonth, true);
const sunday = cells(2023, 0, '', '', {});
check('cells/sunday-lead-six', sunday[0].iso, '2022-12-26');
check('cells/sunday-lead-out', sunday[0].inMonth, false);
check('cells/sunday-first', sunday[6].iso, '2023-01-01');

// December -> January and January -> December both wrap.
const december = cells(2023, 11, '', '', {});
check('cells/december-wrap', december[35].iso, '2024-01-01');
check('cells/december-last', december[41].iso, '2024-01-07');
check('cells/january-wrap', cells(2023, 0, '', '', {})[0].iso, '2022-12-26');

// isToday, isSelected and hasEvents read the passed-in state.
const marked = cells(2024, 1, '2024-02-14', '2024-02-10', { '2024-02-14': [{ t: 'x' }] });
check('cells/today', marked[16].isToday, true);
check('cells/selected', marked[12].isSelected, true);
check('cells/events', marked[16].hasEvents, true);
check('cells/no-events', marked[0].hasEvents, false);

check('iso/pads', cl.isoFor(2024, 0, 5), '2024-01-05');
check('iso/december', cl.isoFor(2023, 11, 31), '2023-12-31');

check('shift/forward-wrap', cl.shiftMonth(2023, 11, 1), { year: 2024, month: 0 });
check('shift/back-wrap', cl.shiftMonth(2024, 0, -1), { year: 2023, month: 11 });
check('shift/multi-back', cl.shiftMonth(2024, 0, -13), { year: 2022, month: 11 });
check('shift/multi-forward', cl.shiftMonth(2023, 11, 2), { year: 2024, month: 1 });
check('shift/same', cl.shiftMonth(2024, 5, 0), { year: 2024, month: 5 });

const AFTER = 30 * 60 * 1000;
check('stale/failed', cl.isStale(1000, 500, true, AFTER), true);
check('stale/never', cl.isStale(1000, 0, false, AFTER), false);
check('stale/fresh', cl.isStale(1000, 900, false, AFTER), false);
check('stale/29m', cl.isStale(29 * 60 * 1000, 0, false, AFTER), false);
check('stale/exact', cl.isStale(30 * 60 * 1000, 0, false, AFTER), false);
check('stale/31m', cl.isStale(31 * 60 * 1000, 1000, false, AFTER), true);
check('stale/boundary', cl.isStale(AFTER + 1000, 1000, false, AFTER), false);
check('stale/past-boundary', cl.isStale(AFTER + 1001, 1000, false, AFTER), true);

check('zone/label', cl.zoneLabel('America/New_York'), 'New York');
check('zone/label-utc', cl.zoneLabel('UTC'), 'UTC');
check('zone/diff-plus-hour', cl.zoneDiff('60'), '(+1h)');
check('zone/diff-minus-half', cl.zoneDiff('-330'), '(-5:30h)');
check('zone/diff-plus-quarter', cl.zoneDiff('345'), '(+5:45h)');
check('zone/diff-zero', cl.zoneDiff('0'), '(+0h)');
check('zone/diff-empty', cl.zoneDiff(''), '');
check('zone/diff-null', cl.zoneDiff(null), '');
check('zone/title-no-diff', cl.zoneTitle('Tokyo', ''), 'Tokyo');
check('zone/title-diff', cl.zoneTitle('Tokyo', '(+9h)'), 'Tokyo (+9h)');

check('zones/add', cl.withZone(['UTC'], 'Europe/Berlin', 6), ['UTC', 'Europe/Berlin']);
check('zones/add-trims', cl.withZone(['UTC'], ' Europe/Berlin ', 6), ['UTC', 'Europe/Berlin']);
check('zones/add-dedupe', cl.withZone(['UTC'], 'UTC', 6), ['UTC']);
check('zones/add-blank', cl.withZone(['UTC'], '   ', 6), ['UTC']);
check('zones/add-cap', cl.withZone(['A', 'B', 'C', 'D', 'E', 'F'], 'G', 6), ['A', 'B', 'C', 'D', 'E', 'F']);
check('zones/remove', cl.withoutZone(['UTC', 'Europe/Berlin'], 'UTC'), ['Europe/Berlin']);
check('zones/remove-missing', cl.withoutZone(['UTC'], 'Asia/Tokyo'), ['UTC']);
NODEEOF

# Zones plus feeds persist through the CalendarService state files; the parse
# validation is unchanged. WeatherService delegates its location parsers to
# WeatherLogic.js, which runs under node here; StateParsers follows.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/WeatherLogic.js" <<'NODEEOF'
// WeatherLogic.parseLocations: geocoding results map to name plus label plus
// coordinates, capped at 5, dropping blank names and out-of-range coordinates.
// isValidLocation is the validation applyLocation runs on a saved city.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const wl = qmljs.load(process.argv[3]);

const GEOCODE = '{"results": [{"name": "Berlin", "admin1": "Berlin", "country": "Germany", "latitude": 52.52, "longitude": 13.41}, {"name": "", "latitude": 0, "longitude": 0}, {"name": "Nowhere", "latitude": 91, "longitude": 0}]}';
check('locations/fixture', wl.parseLocations(GEOCODE),
      [{ name: 'Berlin', label: 'Berlin, Berlin (Germany)', latitude: 52.52, longitude: 13.41 }]);
check('locations/malformed', wl.parseLocations('{nope'), []);
check('locations/no-results', wl.parseLocations('{"results": []}'), []);
check('locations/missing-results', wl.parseLocations('{}'), []);

check('location/valid', wl.isValidLocation({ name: 'Paris', latitude: 48.85, longitude: 2.35 }), true);
check('location/blank-name', wl.isValidLocation({ name: '  ', latitude: 48.85, longitude: 2.35 }), false);
check('location/bad-lat', wl.isValidLocation({ name: 'Paris', latitude: 91, longitude: 2.35 }), false);
check('location/bad-lon', wl.isValidLocation({ name: 'Paris', latitude: 48.85, longitude: 200 }), false);
check('location/malformed', wl.isValidLocation({ name: 'Paris' }), false);

// The boot fetch: with a saved city the location parse issues the fetch, so
// the load-completion trigger stays quiet; with no saved city (or the default
// city) it owns the fetch. Either way exactly one request, so the timer's
// triggeredOnStart no longer races the parse into a second, queued fetch.
check('boot/load-polls-without-parse', wl.shouldBootPoll(false), true);
check('boot/load-quiet-after-parse', wl.shouldBootPoll(true), false);
const bootFetches = locationPollIssued => {
    let fetches = locationPollIssued ? 1 : 0;
    if (wl.shouldBootPoll(locationPollIssued))
        fetches += 1;
    return fetches;
};
check('boot/saved-city-one-fetch', bootFetches(true), 1);
check('boot/no-saved-city-one-fetch', bootFetches(false), 1);
NODEEOF

node - "$ROOT/tests/qmljs.js" "$ROOT/services/StateParsers.js" <<'NODEEOF'
// StateParsers.parseZones: trim, reject names failing the regex, drop
// duplicates, cap at CalendarService.maxZones = 6. parseCavaSettings clamps
// each setting into the [min, max, fallback] range CavaService passes;
// parseAudioSettings and parseFontSettings keep only well-typed fields.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const sp = qmljs.load(process.argv[3]);
const zones = text => sp.parseZones(text, 6);
check('zones/trim-dedupe', zones(' UTC \nUTC\nEurope/Berlin\n'), ['UTC', 'Europe/Berlin']);
check('zones/reject-invalid', zones('UTC\nbad name\nAsia/Tokyo\n'), ['UTC', 'Asia/Tokyo']);
check('zones/cap', zones(Array.from({ length: 10 }, (_, i) => 'Z' + i).join('\n')), ['Z0', 'Z1', 'Z2', 'Z3', 'Z4', 'Z5']);
check('zones/empty', zones(''), []);

const LIMITS = {
    sensitivity: [100, 5000, 1200],
    barCount: [4, 32, 14],
    styleMode: [0, 5, 0],
    maxHeight: [6, 20, 20]
};
const cava = value => sp.parseCavaSettings(typeof value === 'string' ? value : JSON.stringify(value), LIMITS);
check('cava/in-range', cava({ sensitivity: 800, autoSensitivity: true, barCount: 20, styleMode: 3, maxHeight: 12 }),
      { sensitivity: 800, autoSensitivity: true, barCount: 20, styleMode: 3, maxHeight: 12 });
check('cava/upper-clamp', cava({ sensitivity: 9999, barCount: 99, styleMode: 9, maxHeight: 50 }),
      { sensitivity: 5000, autoSensitivity: false, barCount: 32, styleMode: 5, maxHeight: 20 });
check('cava/lower-clamp', cava({ sensitivity: 1, barCount: 0, styleMode: -3, maxHeight: 1 }),
      { sensitivity: 100, autoSensitivity: false, barCount: 4, styleMode: 0, maxHeight: 6 });
check('cava/missing-falls-back', cava({}),
      { sensitivity: 1200, autoSensitivity: false, barCount: 14, styleMode: 0, maxHeight: 20 });
check('cava/non-numeric-falls-back', cava({ sensitivity: 'loud', barCount: 'many' }).barCount, 14);
check('cava/rounds', cava({ barCount: 13.6 }).barCount, 14);
check('cava/numeric-string', cava({ sensitivity: '900' }).sensitivity, 900);
check('cava/auto-one', cava({ autoSensitivity: 1 }).autoSensitivity, true);
check('cava/auto-string', cava({ autoSensitivity: 'true' }).autoSensitivity, false);
check('cava/malformed', cava('{nope'), null);
check('cava/null', cava('null'), null);
check('cava/number', cava('5'), null);

const audio = text => sp.parseAudioSettings(text);
check('audio/lists', audio('{"hidden": ["a", 1, "b"], "order": ["c", null]}'), { hidden: ['a', 'b'], order: ['c'], osdEnabled: true });
check('audio/missing', audio('{}'), { hidden: [], order: [], osdEnabled: true });
check('audio/not-a-list', audio('{"hidden": "a", "order": {"x": 1}}'), { hidden: [], order: [], osdEnabled: true });
check('audio/osd-missing', audio('{}').osdEnabled, true);
check('audio/osd-false', audio('{"osdEnabled": false}').osdEnabled, false);
check('audio/osd-true', audio('{"osdEnabled": true}').osdEnabled, true);
check('audio/osd-non-bool', audio('{"osdEnabled": "no"}').osdEnabled, true);
check('audio/osd-existing-shape', audio('{"hidden": ["a"], "order": ["b"]}'), { hidden: ['a'], order: ['b'], osdEnabled: true });
check('audio/array', audio('["a"]'), null);
check('audio/malformed', audio('{nope'), null);
check('audio/null', audio('null'), null);

const font = text => sp.parseFontSettings(text);
check('font/all', font('{"uiFamily": "Geist", "monoFamily": "Iosevka", "iconFamily": "Symbols"}'),
      { uiFamily: 'Geist', monoFamily: 'Iosevka', iconFamily: 'Symbols' });
check('font/drops-non-string-and-unknown', font('{"uiFamily": 3, "monoFamily": "Iosevka", "other": "x"}'),
      { monoFamily: 'Iosevka' });
check('font/empty', font('{}'), {});
check('font/array', font('["Geist"]'), null);
check('font/malformed', font('{nope'), null);

// parseNotificationSettings: a missing or non-bool dnd counts as off (the
// default), while malformed input and non-objects return null so the caller
// keeps its current state.
const notify = text => sp.parseNotificationSettings(text);
check('notify/true', notify('{"dnd": true}'), { dnd: true });
check('notify/false', notify('{"dnd": false}'), { dnd: false });
check('notify/missing-key', notify('{}'), { dnd: false });
check('notify/non-bool', notify('{"dnd": "yes"}'), { dnd: false });
check('notify/null-value', notify('{"dnd": null}'), { dnd: false });
check('notify/malformed', notify('{nope'), null);
check('notify/null', notify('null'), null);
check('notify/array', notify('[true]'), null);
check('notify/number', notify('5'), null);
NODEEOF

# --- 11. bar module visibility: one switch per module, persisted ---
BSVC="$ROOT/services/BarVisibilityService.qml"
BVIEW="$ROOT/windows/LayoutSettingsView.qml"

test -f "$BSVC" \
    || fail "services/BarVisibilityService.qml is missing"
grep -q '^singleton BarVisibilityService 1.0 BarVisibilityService.qml' "$ROOT/services/qmldir" \
    || fail "BarVisibilityService is not registered in services/qmldir"
# The node runs below exercise StateParsers.js directly, so each service that
# delegates to it must keep the call site; otherwise a re-inlined copy passes.
grep -q 'StateParsers.parseVisibility' "$BSVC" \
    || fail "BarVisibilityService does not delegate parseVisibility to StateParsers"
for pair in \
    "services/AudioService.qml:StateParsers.parseAudioSettings" \
    "services/FontService.qml:StateParsers.parseFontSettings" \
    "services/CavaService.qml:StateParsers.parseCavaSettings" \
    "services/CalendarService.qml:StateParsers.parseZones" \
    "services/CalendarService.qml:StateParsers.parseZoneList" \
    "services/CalendarService.qml:StateParsers.isValidZoneName"; do
    file="${pair%%:*}"
    call="${pair#*:}"
    grep -q "$call" "$ROOT/$file" \
        || fail "$file does not delegate $call to StateParsers"
done
grep -q 'StateFile {' "$BSVC" \
    || fail "BarVisibilityService does not compose StateFile"
grep -q 'bar-visibility' "$BSVC" \
    || fail "BarVisibilityService does not persist to the bar-visibility state file"

if grep -q 'BarVisibilityService' "$ROOT/modules/ActiveWindow.qml"; then
    fail "ActiveWindow is gated by bar visibility; the dashboard trigger must stay"
fi

test -f "$BVIEW" \
    || fail "windows/LayoutSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$BVIEW" "$BSVC"; then
    fail "bar visibility surface carries raw hex; palette tokens only"
fi

# parseVisibility oracle: default all true, only an explicit false hides,
# unknown keys ignored, malformed input falls back to defaults.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/StateParsers.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const sp = qmljs.load(process.argv[3]);
const KEYS = ['clock', 'workspaces', 'tray', 'cava', 'media', 'audio', 'notifications', 'power'];
const all = () => ({ clock: true, workspaces: true, tray: true, cava: true, media: true, audio: true, notifications: true, power: true });
const barvis = text => sp.parseVisibility(text, KEYS);
check('barvis/default', barvis(''), all());
check('barvis/malformed', barvis('{nope'), all());
check('barvis/list', barvis('[1, 2]'), all());
check('barvis/hide', barvis('{"media": false}').media, false);
check('barvis/kept', barvis('{"media": false}').clock, true);
check('barvis/unknown', barvis('{"nope": false}'), all());
check('barvis/nonbool', barvis('{"clock": 0}').clock, true);
NODEEOF

# Bar margins: two shared slider rows write the one BarMarginService, which
# clamps to the Globals range and persists behind the StateFile load guard.
# The shell reads the writable Globals tokens, not moduleMargin/horizontalBarMargin.
BMSVC="$ROOT/services/BarMarginService.qml"
test -f "$BMSVC" \
    || fail "services/BarMarginService.qml is missing"
grep -q '^singleton BarMarginService 1.0 BarMarginService.qml' "$ROOT/services/qmldir" \
    || fail "BarMarginService is not registered in services/qmldir"
grep -q 'name: "bar-margins"' "$BMSVC" \
    || fail "BarMarginService does not persist to the bar-margins state file"
grep -q 'StateParsers.parseBarMargins' "$BMSVC" \
    || fail "BarMarginService does not delegate parseBarMargins to StateParsers"
grep -q '^import qs.config' "$BMSVC" \
    || fail "BarMarginService does not import qs.config for the Globals tokens"
grep -q '^import qs.services' "$BMSVC" \
    || fail "BarMarginService is missing its qs.services self-import"

# Globals: writable margins with ranges; the derived insets follow the side
# margin so the bar interior and panel edge stay aligned with the slab.
if grep -q 'horizontalBarMargin' "$ROOT/config/Globals.qml"; then
    fail "horizontalBarMargin is back; barSideMargin is the single side token"
fi

if grep -q 'Globals.moduleMargin' "$ROOT/shell.qml"; then
    fail "shell still places the bar with moduleMargin; the outer margin is barTopMargin"
fi
if grep -q 'Globals.moduleMargin' "$ROOT/components/PanelShell.qml"; then
    fail "PanelShell still offsets panels with moduleMargin; the bar top gap is barTopMargin"
fi
if grep -q 'horizontalBarMargin' "$ROOT/shell.qml" "$ROOT/windows/NotificationPopups.qml"; then
    fail "horizontalBarMargin survives; barSideMargin is the single side token"
fi

# parseBarMargins oracle: only numeric margins survive, malformed input falls
# back to null, and the service clamps the survivors into their range.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/StateParsers.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const sp = qmljs.load(process.argv[3]);
const margins = text => sp.parseBarMargins(text);
check('barmargins/all', margins('{"topMargin": 8, "sideMargin": 20}'), { topMargin: 8, sideMargin: 20 });
check('barmargins/partial', margins('{"topMargin": 0}'), { topMargin: 0 });
check('barmargins/drops-non-number', margins('{"topMargin": "8", "sideMargin": true}'), {});
check('barmargins/unknown-keys', margins('{"topMargin": 8, "other": 3}'), { topMargin: 8 });
check('barmargins/empty', margins('{}'), {});
check('barmargins/array', margins('[1, 2]'), null);
check('barmargins/null', margins('null'), null);
check('barmargins/malformed', margins('{nope'), null);
NODEEOF

# --- 12. dev probe is opt-in and covers the live-verification surface ---
PROBE="$ROOT/dev/DevProbe.qml"
test -f "$PROBE" \
    || fail "dev/DevProbe.qml is missing"
grep -q 'QUICKSHELL_DEV_PROBE' "$PROBE" \
    || fail "DevProbe is not gated by QUICKSHELL_DEV_PROBE"
grep -q 'quickshell-dev-probe' "$PROBE" \
    || fail "DevProbe has no runtime flag-file escape hatch"

# The settings-section seam and the shared-row rule are documented where the
# navigator and the reviewer reach them.
test -f "$ROOT/docs/dev/settings-sections.md" \
    || fail "docs/dev/settings-sections.md is missing"
grep -q 'settings-sections.md' "$ROOT/AGENTS.md" \
    || fail "AGENTS.md does not point at docs/dev/settings-sections.md"
grep -q 'SettingsToggleRow' "$ROOT/docs/dev/CODING_STANDARDS.md" \
    || fail "coding standards do not require shared settings rows"

# --- 13. one shared focus grab across the panel shells ---
# The dashboard and a quick panel are separate windows; two HyprlandFocusGrabs
# clear each other, so exactly one grab whitelists every visible shell and
# routes an outside clear to all of them. Escape stays per window.
PGRAB="$ROOT/services/PanelGrab.qml"
test -f "$PGRAB" \
    || fail "services/PanelGrab.qml is missing"
grep -q '^singleton PanelGrab 1.0 PanelGrab.qml' "$ROOT/services/qmldir" \
    || fail "PanelGrab is not registered in services/qmldir"
if grep -q 'HyprlandFocusGrab' "$ROOT/components/PanelShell.qml"; then
    fail "PanelShell still owns a focus grab; the shared grab lives in services/PanelGrab.qml"
fi
grep -q 'HyprlandFocusGrab' "$PGRAB" \
    || fail "PanelGrab does not own the HyprlandFocusGrab"
GRAB_OWNERS="$(grep -rl 'HyprlandFocusGrab' "$ROOT/components" "$ROOT/windows" "$ROOT/modules" "$ROOT/services" "$ROOT/config" "$ROOT/dev" | wc -l)"
test "$GRAB_OWNERS" -eq 1 \
    || fail "expected exactly one HyprlandFocusGrab owner, found $GRAB_OWNERS"
# Each quick panel hands PanelShell its PanelState, so the window binds one
# property and PanelShell owns the outside-click close; a service visibility
# alias would re-scatter the panel state. A bar click must not dismiss a panel
# before its trigger fires, so the always-visible bar stays whitelisted.
for file in windows/CavaCenter.qml windows/CalendarCenter.qml windows/NotificationCenter.qml windows/PowerCenter.qml; do
    if grep -qE '(cavaVisible|calendarVisible|centerVisible|powerVisible)' "$ROOT/$file"; then
        fail "$file still binds a service visibility alias"
    fi
done

# --- 13b. panel keyboard handback and Escape policy: one tested module ---
# PanelShell used to spread the policy over five handlers, with three live bugs
# recorded only in its comments (pointer-lock rearm through the closing slide,
# dead mouse-look after the handback, gamescope/CS2 replaying a held Escape).
# The rules live in components/PanelKeyboardLogic.js and run for real under
# node below; PanelShell keeps the window, the Shortcut, and the two
# properties, and each handler applies the module's result.
KLOGIC="$ROOT/components/PanelKeyboardLogic.js"
test -f "$KLOGIC" \
    || fail "components/PanelKeyboardLogic.js is missing"
grep -q 'import "PanelKeyboardLogic.js" as PanelKeyboardLogic' "$PSHELL" \
    || fail "PanelShell does not delegate to PanelKeyboardLogic"
node - "$ROOT/tests/qmljs.js" "$KLOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const kb = qmljs.load(process.argv[3]);

const idle = () => ({ keyboardTaken: false, escapeArmed: false });

// focusMode: hidden asks for nothing; a mapped panel is exclusive until it
// first takes the keyboard; the closing slide stays on-demand until unmapped.
check('keyboard/hidden-none', kb.focusMode(false, false, false), 'none');
check('keyboard/hidden-none-latched', kb.focusMode(false, true, true), 'none');
check('keyboard/open-exclusive', kb.focusMode(true, true, false), 'exclusive');
check('keyboard/open-taken-on-demand', kb.focusMode(true, true, true), 'onDemand');
check('keyboard/closing-on-demand', kb.focusMode(true, false, false), 'onDemand');
check('keyboard/closing-on-demand-latched', kb.focusMode(true, false, true), 'onDemand');

// First open: no latch, and active only after the window is active.
check('keyboard/open-resets', kb.panelVisibleChanged(true, false).state, idle());
check('keyboard/open-no-close', kb.panelVisibleChanged(true, false).close, false);
const firstActive = kb.windowActiveChanged(idle(), true, true);
check('keyboard/active-latches', firstActive.state.keyboardTaken, true);
check('keyboard/active-arm-stays-clear', firstActive.state.escapeArmed, false);
check('keyboard/active-no-close', firstActive.close, false);

// Reopen mid-slide rebuilds the latch from the window state and drops the arm.
const reopened = kb.panelVisibleChanged(true, true);
check('keyboard/reopen-mid-slide-latches', reopened.state.keyboardTaken, true);
check('keyboard/reopen-mid-slide-clears-arm', reopened.state.escapeArmed, false);

// A visibility change clears both properties, so the closed shell is inert.
check('keyboard/close-resets', kb.panelVisibleChanged(false, true).state, idle());

// Escape: the press arms only; the release closes and accepts the key.
const armed = kb.escapePressed(idle());
check('keyboard/press-arms', armed.state.escapeArmed, true);
check('keyboard/press-keeps-latch', armed.state.keyboardTaken, false);
check('keyboard/press-no-close', armed.close, false);
const released = kb.keyReleased(armed.state, true, false);
check('keyboard/release-closes', released.close, true);
check('keyboard/release-accepted', released.accepted, true);

// An autorepeat release is ignored, state and acceptance untouched.
const repeat = kb.keyReleased(armed.state, true, true);
check('keyboard/autorepeat-no-close', repeat.close, false);
check('keyboard/autorepeat-not-accepted', repeat.accepted, undefined);
check('keyboard/autorepeat-state', repeat.state, armed.state);

// A release with nothing armed closes nothing and claims nothing.
const stray = kb.keyReleased(idle(), true, false);
check('keyboard/unarmed-release-no-close', stray.close, false);
check('keyboard/unarmed-release-not-accepted', stray.accepted, undefined);
check('keyboard/other-key-no-close', kb.keyReleased(armed.state, false, false).close, false);
check('keyboard/other-key-not-accepted', kb.keyReleased(armed.state, false, false).accepted, undefined);

// Focus lost while armed closes; without the arm it leaves the panel alone.
const lostArmed = kb.windowActiveChanged(armed.state, false, true);
check('keyboard/focus-lost-armed-closes', lostArmed.close, true);
check('keyboard/focus-lost-armed-keeps-arm', lostArmed.state.escapeArmed, true);
const lostIdle = kb.windowActiveChanged(idle(), false, true);
check('keyboard/focus-lost-idle-no-close', lostIdle.close, false);
check('keyboard/focus-lost-idle-state', lostIdle.state, idle());

// The latch survives a later focus loss, so no second Exclusive grab; a gain
// through the closing slide does not latch.
const latched = kb.windowActiveChanged(idle(), true, true).state;
check('keyboard/latch-survives-loss', kb.windowActiveChanged(latched, false, true).state.keyboardTaken, true);
check('keyboard/gain-while-closing', kb.windowActiveChanged(idle(), true, false).state.keyboardTaken, false);
NODEEOF

# --- 14. theme service: palette model plus guarded colors.toml read ---
# ThemeService answers "what is the palette right now" only. The palette is
# read from a quickshell-owned theme root through one guarded door (regular
# file, not a symlink, size capped) and normalized by pure functions in
# ThemeParsers.js. Catalog listing is ticket 03, the desktop renderer is
# ticket 05; neither belongs here.
TSVC="$ROOT/services/ThemeService.qml"
TPARSE="$ROOT/services/ThemeParsers.js"
test -f "$TSVC" \
    || fail "services/ThemeService.qml is missing"
test -f "$TPARSE" \
    || fail "services/ThemeParsers.js is missing"
grep -q '^singleton ThemeService 1.0 ThemeService.qml' "$ROOT/services/qmldir" \
    || fail "ThemeService is not registered in services/qmldir"
grep -q '^import qs.services' "$TSVC" \
    || fail "ThemeService.qml is missing its qs.services self-import"
# The theme root is quickshell-owned; omarchy paths are never read (ADR 0010).
grep -qF 'quickshell/themes' "$TSVC" \
    || fail "ThemeService does not resolve the quickshell theme root"
if grep -q 'omarchy' "$TSVC"; then
    fail "ThemeService names an omarchy path; the theme root is quickshell-owned"
fi
grep -q 'name: "theme"' "$TSVC" \
    || fail "ThemeService does not persist the selection to the theme state file"
# The colors.toml read is one guarded door: stat the raw hex mode first and
# refuse anything that is not a small regular file. %f is stat's raw mode; the
# locale-dependent %F would let a symlink masquerade as a regular file.
grep -q 'ThemeParsers.isTrustedStat' "$TSVC" \
    || fail "ThemeService does not gate the read through ThemeParsers.isTrustedStat"
grep -qF '"%f|%s"' "$TSVC" \
    || fail "ThemeService trust check must use stat's raw mode (%f), not the locale-dependent %F"
# A restored theme name is validated with the same predicate the catalog scan
# uses, and once the catalog is ready a name it does not list builds no path
# (ADR 0011).
grep -q 'function themePathAllowed' "$TSVC" \
    || fail "ThemeService does not gate a path on catalog membership"
grep -q 'root.themePathAllowed(root.activeTheme)' "$TSVC" \
    || fail "colorsPath is not gated on catalog membership"

# parseTargets / serializeTargets: the target map defaults all-on, only an
# explicit false disables, an unknown key is dropped, and serialization emits
# every known key as a boolean. Mirrors StateParsers.parseVisibility.
grep -q 'name: "theme-targets"' "$TSVC" \
    || fail "ThemeService does not persist target state to theme-targets"
node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const tp = qmljs.load(process.argv[3]);
const KEYS = ['hyprland', 'kitty', 'hyprlock', 'starship', 'yazi', 'btop', 'firefox', 'vencord', 'spicetify'];
const all = () => ({ hyprland: true, kitty: true, hyprlock: true, starship: true, yazi: true, btop: true, firefox: true, vencord: true, spicetify: true });
const targets = text => tp.parseTargets(text, KEYS);
check('targets/default', targets(''), all());
check('targets/malformed', targets('{nope'), all());
check('targets/list', targets('[1, 2]'), all());
check('targets/disable', targets('{"yazi": false}').yazi, false);
check('targets/kept', targets('{"yazi": false}').btop, true);
check('targets/unknown', targets('{"nope": false}'), all());
check('targets/nonbool', targets('{"kitty": 0}').kitty, true);
check('targets/serialize-all', tp.serializeTargets(all(), KEYS), JSON.stringify(all()) + '\n');
check('targets/serialize-missing-is-on', tp.serializeTargets({}, KEYS), JSON.stringify(all()) + '\n');
check('targets/serialize-disabled', tp.serializeTargets({ yazi: false }, KEYS), JSON.stringify(Object.assign(all(), { yazi: false })) + '\n');
check('targets/serialize-drops-unknown', tp.serializeTargets({ nope: false, yazi: false }, KEYS), JSON.stringify(Object.assign(all(), { yazi: false })) + '\n');
check('targets/serialize-null', tp.serializeTargets(null, KEYS), JSON.stringify(all()) + '\n');
check('targets/serialize-nonmap', tp.serializeTargets('nope', KEYS), JSON.stringify(all()) + '\n');
NODEEOF

# Run the shipped parser under node: ThemeParsers.parseColors and its cascade,
# isTrustedStat, and parseSelection / serializeSelection, then the B1
# regression, which feeds parseSelection the state values a tampered state file
# could hold. B1 shipped in the real file while a Python copy of it passed.
node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const ctx = qmljs.load(process.argv[3]);
function fail(message) {
    console.error('panel-logic FAIL: ' + message);
    process.exit(1);
}
const parseColors = (text, hint) => ctx.parseColors(text, hint);
const drop = (text, prefix) => text.split('\n').filter(line => !line.startsWith(prefix)).join('\n');

// parseColors: a canonical file resolves to itself; a pre-semantic ANSI file is
// filled in via omarchy-theme-color's aliases, ANSI bridge, derived fills, and
// mixed shades. mode resolves as `mode` -> `theme_type` -> hint -> background
// luminance -> dark.
const VALID = `
mode = "dark"

accent = "#7aa2f7"
selection = "#292e42"
muted = "#414868"

background = "#1a1b26"
dark_background = "#13141c"
darker_background = "#0e0e14"
lighter_background = "#24283b"

foreground = "#a9b1d6"
dark_foreground = "#565f89"
light_foreground = "#b4bee6"
bright_foreground = "#c0caf5"

red = "#f7768e"
yellow = "#e0af68"
orange = "#eb927b"
green = "#9ece6a"
cyan = "#449dab"
blue = "#7aa2f7"
magenta = "#ad8ee6"
brown = "#75493d"

bright_red = "#ff7a93"
bright_yellow = "#ff9e64"
bright_green = "#b9f27c"
bright_cyan = "#0db9d7"
bright_blue = "#7da6ff"
bright_magenta = "#bb9af7"
`;

const palette = parseColors(VALID);
check('colors/mode', palette.mode, 'dark');
check('colors/background', palette.background, '#1a1b26');
check('colors/lighter_background-kept', palette.lighter_background, '#24283b');
check('colors/red', palette.red, '#f7768e');
check('colors/optional-orange', palette.orange, '#eb927b');
check('colors/no-urgent-role', 'urgent' in palette, false);
check('colors/uppercase-lowered', parseColors(VALID.replaceAll('#1a1b26', '#1A1B26')).background, '#1a1b26');

// red is the urgent role; an explicit `urgent` key is ignored, not carried.
const urgent = parseColors(VALID + '\nurgent = "#ff0000"\n');
check('colors/urgent-ignored', 'urgent' in urgent, false);
check('colors/red-kept', urgent.red, '#f7768e');

// Eight digits are #rrggbbaa for the border roles only; a required role with
// eight digits is rejected rather than handed to QML, which reads #aarrggbb.
check('colors/required-8-digit-rejected', parseColors(
    VALID.replaceAll('accent = "#7aa2f7"', 'accent = "#7aa2f7aa"')), null);
check('colors/border-8-digit-kept', parseColors(
    VALID + '\nhyprland_inactive_border = "#00ff0080"\n').hyprland_inactive_border, '#00ff0080');
check('colors/alias-8-digit-dropped', 'orange' in parseColors(
    VALID.replaceAll('orange = "#eb927b"', 'orange = "#eb927baa"')), false);

check('colors/light', parseColors(VALID.replaceAll('mode = "dark"', 'mode = "light"')).mode, 'light');

// A pre-semantic theme (harbor's shape): ANSI color0-15 plus named accent,
// foreground, background, selection_*. The resolver fills the semantic roles.
const HARBOR = `
accent = "#5e81ac"
foreground = "#1c2d28"
background = "#dfe4c4"
selection_foreground = "#1c2d28"
selection_background = "#5e81ac"

color0 = "#dfe4c4"
color1 = "#b14752"
color2 = "#556753"
color3 = "#dc8164"
color4 = "#4c6c94"
color5 = "#8a5b81"
color6 = "#3d727d"
color7 = "#384f54"
color8 = "#7d8794"
color9 = "#b14752"
color10 = "#556753"
color11 = "#dc8164"
color12 = "#4c6c94"
color13 = "#8a5b81"
color14 = "#3d727d"
color15 = "#1c2d28"
`;
const harbor = parseColors(HARBOR, 'light');
check('colors/presemantic/resolves', harbor !== null, true);
check('colors/presemantic/mode-hint', harbor.mode, 'light');
check('colors/presemantic/mode-luminance', parseColors(HARBOR).mode, 'light');
check('colors/presemantic/red', harbor.red, '#b14752');
check('colors/presemantic/muted', harbor.muted, '#7d8794');
check('colors/presemantic/selection', harbor.selection, '#5e81ac');
check('colors/presemantic/light_foreground', harbor.light_foreground, '#1c2d28');
check('colors/presemantic/bright_foreground', harbor.bright_foreground, '#1c2d28');
check('colors/presemantic/dark_background', harbor.dark_background, '#a7ab93');
// color0 equals background, so the degenerate lighter_background steps toward
// the foreground instead of vanishing into the background.
check('colors/presemantic/lighter_background-stepped', harbor.lighter_background, '#b8bfa5');
// color9 is present, so bright_red aliases it rather than mixing.
check('colors/presemantic/bright_red-aliased', harbor.bright_red, '#b14752');

// Without color9-14 the bright roles are mixed from the base colors.
let MIXED = HARBOR;
for (const slot of ['color9', 'color10', 'color11', 'color12', 'color13', 'color14'])
    MIXED = drop(MIXED, slot + ' = ');
check('colors/presemantic/mixed-bright-red', parseColors(MIXED).bright_red, '#c16c75');

// magenta falls back to purple when color5 is absent.
const PURPLE = drop(HARBOR, 'color5 = ') + 'purple = "#123456"\n';
check('colors/presemantic/purple-alias', parseColors(PURPLE).magenta, '#123456');

// ANSI-only dark: no marker, no mode key, luminance decides.
const DARK = `
accent = "#5e81ac"
foreground = "#e0e0e0"
background = "#121212"
color0 = "#121212"
color1 = "#b14752"
color2 = "#556753"
color3 = "#dc8164"
color4 = "#4c6c94"
color5 = "#8a5b81"
color6 = "#3d727d"
color7 = "#e0e0e0"
`;
check('colors/presemantic/dark-mode', parseColors(DARK).mode, 'dark');

// A canonical value wins over its legacy form, and theme_type is the legacy mode.
const BOTH = VALID.replaceAll('background = "#1a1b26"', 'background = "#1a1b26"\nbg = "#000000"');
check('colors/canonical-over-legacy', parseColors(BOTH).background, '#1a1b26');
check('colors/theme-type', parseColors(
    VALID.replaceAll('mode = "dark"', 'theme_type = "light"')).mode, 'light');

check('colors/mode-hint-wins', parseColors(drop(VALID, 'mode = '), 'light').mode, 'light');
check('colors/short-hex', parseColors(VALID.replaceAll('#1a1b26', '#123')).background, '#112233');
check('colors/missing-key', parseColors(drop(VALID, 'red = ')), null);
check('colors/missing-mode', parseColors(drop(VALID, 'mode = ')).mode, 'dark');
check('colors/empty', parseColors(''), null);
check('colors/comments-only', parseColors('# just a comment\n'), null);

// isTrustedStat: the stat output is the raw mode in hex plus the byte size.
// Only a regular file (mode type 0x8000) at or below the 256 KB cap is
// readable; a symlink, a directory, a missing path, and an empty field are
// all refused.
const MAX_BYTES = 262144;
check('stat/max-bytes', ctx.themeMaxBytes(), MAX_BYTES);
check('stat/regular', ctx.isTrustedStat('81a4|512'), true);
check('stat/at-cap', ctx.isTrustedStat('81a4|' + MAX_BYTES), true);
check('stat/oversized', ctx.isTrustedStat('81a4|' + (MAX_BYTES + 1)), false);
check('stat/symlink', ctx.isTrustedStat('a1ff|9'), false);
check('stat/directory', ctx.isTrustedStat('41ed|4096'), false);
check('stat/missing', ctx.isTrustedStat(''), false);
check('stat/executable', ctx.isTrustedStat('81ed|14'), true);
check('stat/truncated-size', ctx.isTrustedStat('81a4|'), false);
check('stat/missing-mode', ctx.isTrustedStat('|512'), false);

// parseSelection / serializeSelection: the theme name is validated as one plain
// path segment before it can become a path, a malformed or non-object file
// falls back to no active theme with an empty background map, and a round trip
// preserves both.
const sel = text => ctx.parseSelection(text);
const none = { theme: '', backgrounds: {} };
check('selection/round-trip',
      sel(ctx.serializeSelection('tokyo-night', '{"tokyo-night": "2-swirl-buck.webp"}')),
      { theme: 'tokyo-night', backgrounds: { 'tokyo-night': '2-swirl-buck.webp' } });
check('selection/default-empty', sel(''), none);
check('selection/malformed', sel('{nope'), none);
check('selection/list', sel('[1, 2]'), none);
check('selection/keeps-backgrounds', sel('{"backgrounds": {"a": "b.jpg"}}'), { theme: '', backgrounds: { a: 'b.jpg' } });
check('selection/select-rewrites-theme-keeps-backgrounds',
      sel(ctx.serializeSelection('daylight', '{"tokyo-night": "2-swirl-buck.webp"}')),
      { theme: 'daylight', backgrounds: { 'tokyo-night': '2-swirl-buck.webp' } });
check('selection/traversal', sel('{"theme": "../../etc"}'), none);
check('selection/slash', sel('{"theme": "a/b"}'), none);
check('selection/backslash', sel(JSON.stringify({ theme: 'a\\b' })), none);
check('selection/dot', sel('{"theme": "."}'), none);
check('selection/dotdot', sel('{"theme": ".."}'), none);
check('selection/fragment', sel('{"theme": "a#b"}'), none);
check('selection/query', sel('{"theme": "a?b"}'), none);
check('selection/control', sel(JSON.stringify({ theme: 'evil\nname' })), none);
check('selection/valid', sel('{"theme": "tokyo-night"}'), { theme: 'tokyo-night', backgrounds: {} });

// B1 regression.
function selection(theme) {
    return ctx.parseSelection(JSON.stringify({ theme: theme })).theme;
}
for (const name of ['../../../etc', 'a/b', 'a\\b', 'a|b', 'a#b', 'a?b', '.', '..', '', 'evil\nname']) {
    const got = selection(name);
    if (got !== '')
        fail('parseSelection kept a rejected theme name ' + JSON.stringify(name) + ': ' + JSON.stringify(got));
}
if (selection('tokyo-night') !== 'tokyo-night')
    fail('parseSelection dropped a valid theme name');
if (ctx.isValidThemeName === undefined)
    fail('ThemeParsers.js did not expose isValidThemeName under node');
if (ctx.isSelectionObject === undefined)
    fail('ThemeParsers.js did not expose isSelectionObject under node');
if (ctx.isSelectionObject('') !== false)
    fail('isSelectionObject accepted an empty state file');
if (ctx.isSelectionObject('{nope') !== false)
    fail('isSelectionObject accepted malformed JSON');
if (ctx.isSelectionObject('[1, 2]') !== false)
    fail('isSelectionObject accepted a JSON array');
if (ctx.isSelectionObject('{"theme":""}') !== true)
    fail('isSelectionObject rejected a saved no-theme selection');
if (ctx.isSelectionObject('{"theme":"tokyo-night"}') !== true)
    fail('isSelectionObject rejected a saved selection');
const bg = ctx.parseBackgrounds('{"__proto__": "a.png"}');
if (bg["__proto__"] !== "a.png")
    fail('parseBackgrounds lost a __proto__ key');
if (Object.getPrototypeOf(bg) !== null)
    fail('parseBackgrounds kept a prototype, so a __proto__ key can shadow the map');
NODEEOF

# --- 15. colors mapping: every mapped token binds to ThemeService ---
# config/Colors.qml keeps its token names and gains a binding onto
# ThemeService per the frozen mapping table. When no
# theme is active each token falls back to the pre-theme hex, so the no-theme
# look is unchanged. Aliases (panel, card, danger, ...) resolve to their source
# token; appColor stays palette-independent.
COLORS="$ROOT/config/Colors.qml"
test -f "$COLORS" \
    || fail "config/Colors.qml is missing"
grep -q '^import qs.services' "$COLORS" \
    || fail "Colors.qml is missing its qs.services import"

python3 - "$COLORS" <<'EOF'
import re
import sys

def check(name, got, want):
    if got != want:
        print(f"panel-logic FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    text = handle.read()

# name -> expression for every `readonly property color <name>: <expr>`.
exprs = {}
for match in re.finditer(r"^\s*readonly property color (\w+):\s*(.+?)\s*$", text, re.M):
    exprs[match.group(1)] = match.group(2)

# Frozen mapping: every Colors token -> the pre-theme hex the binding keeps in
# the no-theme branch. Aliases resolve to their source token's expression.
MAPPED = {
    "background": "#141118", "panel": "#141118", "card": "#141118",
    "onAccent": "#141118",
    "backgroundSecondary": "#27222f", "cardSecondary": "#27222f",
    "surface": "#282936", "border": "#282936", "panelBorder": "#282936",
    "text": "#cac4d4",
    "textSubtle": "#9d93ad",
    "textSecondary": "#4f455f",
    "accent": "#b4befe", "accentDim": "#b4befe",
    "accentSecondary": "#a980db", "purple": "#a980db",
    "danger": "#ff5252", "red": "#ff5252",
    "warning": "#d7d370", "yellow": "#d7d370",
    "criticalCard": "#2a161c",
    "criticalCardBorder": "#40222b",
}

for token in MAPPED:
    check(f"colors/{token}/defined", token in exprs, True)

def terminal(name, seen=None):
    # Follow bare aliases (`other`, `root.other`) until an expression naming
    # ThemeService. A token that never reaches it has no palette binding.
    seen = seen or set()
    expr = exprs[name]
    if "ThemeService" in expr:
        return expr
    for ref in re.findall(r"(?:root\.)?(\w+)", expr):
        if ref in exprs and ref != name and ref not in seen:
            found = terminal(ref, seen | {name})
            if found is not None:
                return found
    return None

for token, fallback in MAPPED.items():
    resolved = terminal(token)
    check(f"colors/{token}/binds-theme", resolved is not None, True)
    check(f"colors/{token}/fallback", fallback in resolved, True)

# textFaint keeps the theme's secondary when it already sits below the accent,
# and otherwise blends the background toward the foreground.
check("colors/textFaint/defined", "textFaint" in exprs, True)
check("colors/textFaint/secondary", "textSecondary" in exprs["textFaint"], True)
check("colors/textFaint/accent", "accent" in exprs["textFaint"], True)
check("colors/textFaint/derived", "mixInto" in exprs["textFaint"], True)
check("colors/textFaint/primary", "root.text," in exprs["textFaint"], True)

# appColor keeps its hash and never reads the palette.
appmatch = re.search(r"function appColor\([^)]*\)[^{]*\{(.*?)\n    \}", text, re.S)
check("colors/appColor/defined", appmatch is not None, True)
body = appmatch.group(1) if appmatch else ""
check("colors/appColor/hash", "5381" in body, True)
check("colors/appColor/hsla", "Qt.hsla((((hash % 11) + 1) * 30) / 360, 0.65, 0.72, 1.0)" in body, True)
check("colors/appColor/palette-free", "ThemeService" in body, False)
EOF

# --- 16. theme catalog: discovery and selection ---
# ThemeService discovers themes through scripts/theme-catalog-scan.sh, which
# lists a candidate only when it is a real directory holding a readable,
# regular-file colors.toml with a v4 mode. The scan is a real artifact, so this
# gate runs it against a fixture root. ThemeParsers.parseCatalog then names,
# orders, and locates the entries; selectTheme writes the selection through the
# ticket-01 state seam.
TSCRIPT="$ROOT/scripts/theme-catalog-scan.sh"
test -f "$TSCRIPT" \
    || fail "scripts/theme-catalog-scan.sh is missing"

CATDIR="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-catalog-XXXXXX")"
# The scan lists a theme only when colors.toml carries the full v4 palette, not
# merely a mode line, so the catalog cannot offer a switch that yields no
# palette (M4). The palette text matches the parseColors node checks above.
write_palette_theme() {
    mkdir -p "$1"
    sed "s/^mode = \"dark\"/mode = \"$2\"/" "$ROOT/tests/fixtures/theme-palette.toml" > "$1/colors.toml"
}
# A pre-semantic ANSI-only palette with the given background, plus the named
# roles omarchy's cascade needs (accent has no fallback).
write_ansi_theme() {
    mkdir -p "$1"
    cat > "$1/colors.toml" <<EOF
accent = "#5e81ac"
foreground = "#e0e0e0"
background = "$2"
color1 = "#b14752"
color2 = "#556753"
color3 = "#dc8164"
color4 = "#4c6c94"
color5 = "#8a5b81"
color6 = "#3d727d"
EOF
}
mkdir -p "$CATDIR/tokyo-night" "$CATDIR/daylight" "$CATDIR/quoted" "$CATDIR/twice" \
    "$CATDIR/modeonly" "$CATDIR/missingkey" "$CATDIR/dupmode" "$CATDIR/oversized" \
    "$CATDIR/hash#name" "$CATDIR/quest?name" "$CATDIR/pipe|name" "$CATDIR/back\\slash" \
    "$CATDIR/linktheme" "$CATDIR/linkcolors" "$CATDIR/harbor" "$CATDIR/plaindark" \
    "$CATDIR/legacytype"
write_palette_theme "$CATDIR/tokyo-night" dark
write_palette_theme "$CATDIR/daylight" light
write_palette_theme "$CATDIR/quoted" light
sed -i "s/^mode = \"light\"/mode = 'light'/" "$CATDIR/quoted/colors.toml"
write_palette_theme "$CATDIR/twice" dark
printf 'mode = "light"\n' >> "$CATDIR/twice/colors.toml"
# A mode-only file, and a palette missing a required key, are both dropped.
printf 'mode = "dark"\n' > "$CATDIR/modeonly/colors.toml"
grep -v '^red = ' "$CATDIR/tokyo-night/colors.toml" > "$CATDIR/missingkey/colors.toml"
# The last value of a key wins, so a valid value followed by an invalid one is
# dropped, matching parseColors.
write_palette_theme "$CATDIR/dupmode" dark
printf 'accent = "#7aa2f7aa"\n' >> "$CATDIR/dupmode/colors.toml"
write_palette_theme "$CATDIR/oversized" dark
head -c 262145 /dev/zero | tr '\0' '#' >> "$CATDIR/oversized/colors.toml"
write_palette_theme "$CATDIR/hash#name" dark
write_palette_theme "$CATDIR/quest?name" dark
write_palette_theme "$CATDIR/pipe|name" dark
write_palette_theme "$CATDIR/back\\slash" dark
ln -s "$CATDIR/tokyo-night" "$CATDIR/linktheme"
ln -s "$CATDIR/tokyo-night/colors.toml" "$CATDIR/linkcolors/colors.toml"
: > "$CATDIR/notatheme"
# A pre-semantic ANSI theme with a light.mode marker is listed light; without
# one its luminance decides. The legacy theme_type key resolves mode too.
write_ansi_theme "$CATDIR/harbor" "#dfe4c4"
: > "$CATDIR/harbor/light.mode"
write_ansi_theme "$CATDIR/plaindark" "#121212"
# A role takes the first key holding any hex value, then must be opaque, so a
# non-opaque magenta is a dead switch the scan drops, while an absent magenta
# falls through to color5 before purple.
write_ansi_theme "$CATDIR/magenta-alpha" "#121212"
printf 'magenta = "#8a5b81aa"\n' >> "$CATDIR/magenta-alpha/colors.toml"
write_ansi_theme "$CATDIR/magenta-order" "#121212"
sed -i 's/^color5 = "#8a5b81"/color5 = "#222222"/' "$CATDIR/magenta-order/colors.toml"
printf 'purple = "#111111"\n' >> "$CATDIR/magenta-order/colors.toml"
sed 's/^mode = "dark"/theme_type = "light"/' "$ROOT/tests/fixtures/theme-palette.toml" > "$CATDIR/legacytype/colors.toml"
scan_out="$(sh "$TSCRIPT" "$CATDIR" 262144 | LC_ALL=C sort)"
scan_want="$(cat <<'EOF'
daylight|"light"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
harbor|light|#5e81ac|#8a5b81|#e0e0e0|#dfe3ca|#dfe4c4
legacytype|"light"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
magenta-order|dark|#5e81ac|#222222|#e0e0e0|#3b3b3b|#121212
plaindark|dark|#5e81ac|#8a5b81|#e0e0e0|#3b3b3b|#121212
quoted|'light'|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
tokyo-night|"dark"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
twice|"light"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
EOF
)"
test "$scan_out" = "$scan_want" \
    || fail "catalog scan listed the wrong themes: got [$scan_out] want [$scan_want]"

# The preview must match the palette the loader builds, or Settings shows
# colours the theme never applies. Run the real parseColors under node against
# each listed fixture and compare the five roles the scan emits; a listed theme
# parseColors rejects is a dead switch the scan should have dropped.
node - "$ROOT/tests/qmljs.js" "$TPARSE" "$CATDIR" "$scan_out" <<'NODEEOF'
const fs = require('fs');
const path = require('path');
const qmljs = require(process.argv[2]);
const ctx = qmljs.load(process.argv[3]);
const catdir = process.argv[4];
const scanOut = process.argv[5];
function fail(message) {
    console.error('panel-logic FAIL: ' + message);
    process.exit(1);
}
const roles = ['accent', 'magenta', 'foreground', 'lighter_background', 'background'];
for (const line of scanOut.split('\n')) {
    if (line === '')
        continue;
    const parts = line.split('|');
    const name = parts[0];
    const preview = parts.slice(2);
    const palette = ctx.parseColors(fs.readFileSync(path.join(catdir, name, 'colors.toml'), 'utf8'), '');
    if (palette === null) {
        fail('the scan listed a theme parseColors rejects: ' + name);
        continue;
    }
    for (let i = 0; i < roles.length; i++) {
        if (preview[i] !== palette[roles[i]])
            fail('preview mismatch for ' + name + ' ' + roles[i] + ': scan ' + preview[i] + ' palette ' + palette[roles[i]]);
    }
}
NODEEOF
rm -rf "$CATDIR"

node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
// ThemeParsers.displayName: split on runs of - or _, drop empty segments,
// uppercase each segment's first character, and join with single spaces.
// ThemeParsers.parseCatalog: one `name|raw mode|<preview roles>` record per line
// from the scan; the raw value goes through parseTomlString (a quoted value ends
// at its closing quote, an unquoted value at the first space), a valid mode and
// name are required, the trailing roles are normalized to lowercase opaque hex,
// and entries sort by display name then slug and are located under the theme
// root.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const tp = qmljs.load(process.argv[3]);
check('catalog/display-kebab', tp.displayName('tokyo-night'), 'Tokyo Night');
check('catalog/display-snake', tp.displayName('rose_pine'), 'Rose Pine');
check('catalog/display-single', tp.displayName('nord'), 'Nord');
check('catalog/display-runs', tp.displayName('a--b__c'), 'A B C');
check('catalog/display-lead-trail', tp.displayName('-lead-trail-'), 'Lead Trail');
check('catalog/display-digits', tp.displayName('123abc'), '123abc');
check('catalog/display-empty', tp.displayName(''), '');
check('toml/double-quoted', tp.parseTomlString(' "dark" # comment'), 'dark');
check('toml/single-quoted', tp.parseTomlString("'light'"), 'light');
check('toml/unquoted', tp.parseTomlString('dark trailing'), 'dark');
check('toml/empty', tp.parseTomlString('   '), '');
const catalog = (output, root) => tp.parseCatalog(output, root);
const catalogNames = (output, root) => catalog(output, root).map(e => e.name);
const TEXT = 'tokyo-night|"dark"\ndaylight|"light"\nnord|light\n';
check('catalog/order', catalogNames(TEXT, '/r'), ['daylight', 'nord', 'tokyo-night']);
check('catalog/dir', catalog(TEXT, '/r')[0].dir, '/r/daylight');
check('catalog/display', catalog(TEXT, '/r')[2].displayName, 'Tokyo Night');
check('catalog/single-quotes', catalog("quoted|'light'\n", '/r')[0].mode, 'light');
check('catalog/trailing-comment', catalog('commented|"dark" # dark\n', '/r')[0].mode, 'dark');
check('catalog/order-by-display', catalogNames('Zebra|dark\nalpha|light\n', '/r'), ['alpha', 'Zebra']);
check('catalog/drop-bad-mode', catalogNames('bad|purple\ngood|dark\n', '/r'), ['good']);
check('catalog/drop-no-sep', catalog('noseparator\n', '/r'), []);
check('catalog/drop-path', catalog('a/b|dark\n', '/r'), []);
check('catalog/drop-hash-name', catalog('a#b|dark\n', '/r'), []);
check('catalog/drop-quest-name', catalog('a?b|dark\n', '/r'), []);
check('catalog/empty', catalog('', '/r'), []);
check('catalog/trailing-newline-ok', catalogNames('good|dark\n', '/r'), ['good']);
check('catalog/preview-roles', catalog('tokyo-night|dark|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26\n', '/r')[0].swatches,
      ['#7aa2f7', '#ad8ee6', '#a9b1d6', '#24283b', '#1a1b26']);
check('catalog/preview-short-hex', catalog('x|dark|#ABC|#ad8ee6\n', '/r')[0].swatches, ['#aabbcc', '#ad8ee6']);
check('catalog/preview-drops-invalid', catalog('x|dark|#7aa2f7|notacolor|#ad8ee6\n', '/r')[0].swatches,
      ['#7aa2f7', '#ad8ee6']);
check('catalog/preview-drops-alpha', catalog('x|dark|#7aa2f7ff\n', '/r')[0].swatches, []);
check('catalog/no-preview', catalog('x|dark\n', '/r')[0].swatches, []);
NODEEOF

# --- 17. desktop retint: the renderer writes repo-owned templates ---
# scripts/render-theme.sh substitutes the resolved palette into the templates
# under assets/templates/ and writes the desktop files. It reads no theme
# directory, so this gate runs the real script against a fixture palette with
# XDG_CONFIG_HOME redirected (and HOME, because the Firefox, Vencord, and
# Spicetify destinations all resolve under a home), then checks the bytes, the
# border fallback and override, the empty-palette default, idempotency, and the
# per-target enable/disable and isolation contract.
RENDER="$ROOT/scripts/render-theme.sh"
test -f "$RENDER" \
    || fail "scripts/render-theme.sh is missing"
for tpl in hypr-theme.lua kitty-theme.conf hyprlock-colors.conf starship-theme.toml yazi-theme.toml btop-theme.theme; do
    test -f "$ROOT/assets/templates/$tpl" \
        || fail "assets/templates/$tpl is missing"
done
if grep -q 'colors.toml' "$RENDER"; then
    fail "render-theme.sh names colors.toml; it must consume only the resolved palette"
fi

# A stub spicetify on PATH keeps the gate from ever driving the live Spotify
# session; assert the stub resolves ahead of any installed binary. The stub
# records each invocation so the Spicetify refresh case can count them, and it
# never touches the live config because every render below redirects HOME and
# XDG_CONFIG_HOME.
RENDER_STUB="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-stub-XXXXXX")"
RENDER_STUB_LOG="$RENDER_STUB/refresh.log"
cat > "$RENDER_STUB/spicetify" <<STUB
#!/bin/sh
printf '%s\n' "\$*" >> "$RENDER_STUB_LOG"
exit 0
STUB
chmod +x "$RENDER_STUB/spicetify"
PATH="$RENDER_STUB:$PATH"
test "$(command -v spicetify)" = "$RENDER_STUB/spicetify" \
    || fail "the spicetify stub does not resolve ahead of the real binary"

RENDER_HOME="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
RENDER_PALETTE='{"accent":"#7aa2f7","selection":"#33467c","muted":"#565f89","background":"#1a1b26","dark_background":"#16161e","darker_background":"#101014","lighter_background":"#292e42","foreground":"#c0caf5","dark_foreground":"#a9b1d6","light_foreground":"#d5d6db","bright_foreground":"#ffffff","red":"#f7768e","yellow":"#e0af68","green":"#9ece6a","cyan":"#7dcfff","blue":"#7aa2f7","magenta":"#bb9af7","bright_red":"#ff7a93","bright_yellow":"#ff9e64","bright_green":"#b9f27c","bright_cyan":"#7ff7ff","bright_blue":"#7aa2ff","bright_magenta":"#c7a9ff"}'
HOME="$RENDER_HOME" XDG_CONFIG_HOME="$RENDER_HOME" sh "$RENDER" "$RENDER_PALETTE"
test -f "$RENDER_HOME/hypr/theme.lua" \
    || fail "renderer wrote no hypr theme.lua"
test -f "$RENDER_HOME/kitty/theme.conf" \
    || fail "renderer wrote no kitty theme.conf"
test -f "$RENDER_HOME/hypr/hyprlock/colors.conf" \
    || fail "renderer wrote no hyprlock colors.conf"
grep -q 'rgba(7aa2f7ff)' "$RENDER_HOME/hypr/theme.lua" \
    || fail "hypr active border does not derive from accent"
grep -q 'rgba(7aa2f7aa)' "$RENDER_HOME/hypr/theme.lua" \
    || fail "hypr inactive border does not derive from accent at reduced alpha"
grep -q 'background *#1a1b26' "$RENDER_HOME/kitty/theme.conf" \
    || fail "kitty background does not come from the palette"
grep -q 'cursor *#7aa2f7' "$RENDER_HOME/kitty/theme.conf" \
    || fail "kitty cursor does not come from accent"
grep -q 'color1 *#f7768e' "$RENDER_HOME/kitty/theme.conf" \
    || fail "kitty color1 does not come from red"
grep -q '\$theme_accent = rgb(122, 162, 247)' "$RENDER_HOME/hypr/hyprlock/colors.conf" \
    || fail "hyprlock accent does not come from the palette"
test -f "$RENDER_HOME/starship.toml" \
    || fail "renderer wrote no starship.toml"
grep -q "palette = \"theme\"" "$RENDER_HOME/starship.toml" \
    || fail "starship does not select the rendered palette"
grep -q "accent = '#7aa2f7'" "$RENDER_HOME/starship.toml" \
    || fail "starship accent does not come from the palette"
grep -q 'bg:selection' "$RENDER_HOME/starship.toml" \
    || fail "starship pill background does not come from selection"
# The fixture's hues already contrast with its selection, so they are kept.
grep -q "text_accent = '#7aa2f7'" "$RENDER_HOME/starship.toml" \
    || fail "starship dropped a pill hue that already contrasts with selection"
grep -q 'fg:text_accent' "$RENDER_HOME/starship.toml" \
    || fail "starship pill text does not use the contrast-resolved hue"
test -f "$RENDER_HOME/yazi/theme.toml" \
    || fail "renderer wrote no yazi theme.toml"
grep -q 'overall = { bg = "#1a1b26" }' "$RENDER_HOME/yazi/theme.toml" \
    || fail "yazi background does not come from the palette"
grep -q 'cwd = { fg = "#7dcfff" }' "$RENDER_HOME/yazi/theme.toml" \
    || fail "yazi cwd does not come from cyan"
# A chip paints its text with the black-or-white ink chosen against the hue,
# not with a fixed palette role.
grep -q 'fg = "#000000", bg = "#7aa2f7"' "$RENDER_HOME/yazi/theme.toml" \
    || fail "yazi chip text is not the contrast ink for its background"
if grep -q '^\[flavor\]' "$RENDER_HOME/yazi/theme.toml"; then
    fail "yazi theme still points at a static flavor"
fi
test -f "$RENDER_HOME/btop/themes/theme.theme" \
    || fail "renderer wrote no btop theme"
grep -q 'theme\[main_bg\]="#1a1b26"' "$RENDER_HOME/btop/themes/theme.theme" \
    || fail "btop background does not come from the palette"
grep -q 'theme\[hi_fg\]="#7aa2f7"' "$RENDER_HOME/btop/themes/theme.theme" \
    || fail "btop highlight does not come from accent"
grep -q 'theme\[temp_end\]="#f7768e"' "$RENDER_HOME/btop/themes/theme.theme" \
    || fail "btop temperature gradient does not come from red"
# The banner and followed-process grounds paint their text with the
# black-or-white ink chosen against the ground, not a fixed palette role.
grep -q 'theme\[proc_banner_fg\]="#000000"' "$RENDER_HOME/btop/themes/theme.theme" \
    || fail "btop banner text is not the contrast ink for accent"
grep -q 'theme\[followed_fg\]="#000000"' "$RENDER_HOME/btop/themes/theme.theme" \
    || fail "btop followed text is not the contrast ink for blue"
if grep -qE '\{\{[A-Za-z0-9_]+\}\}' "$RENDER_HOME/hypr/theme.lua" "$RENDER_HOME/kitty/theme.conf" "$RENDER_HOME/hypr/hyprlock/colors.conf" "$RENDER_HOME/starship.toml" "$RENDER_HOME/yazi/theme.toml" "$RENDER_HOME/btop/themes/theme.theme"; then
    fail "renderer left an unresolved template placeholder"
fi

before_lua="$(cat "$RENDER_HOME/hypr/theme.lua")"
before_kitty="$(cat "$RENDER_HOME/kitty/theme.conf")"
before_lock="$(cat "$RENDER_HOME/hypr/hyprlock/colors.conf")"
before_starship="$(cat "$RENDER_HOME/starship.toml")"
before_yazi="$(cat "$RENDER_HOME/yazi/theme.toml")"
before_btop="$(cat "$RENDER_HOME/btop/themes/theme.theme")"
stamp="$(stat -c '%y' "$RENDER_HOME/kitty/theme.conf")"
sleep 1
HOME="$RENDER_HOME" XDG_CONFIG_HOME="$RENDER_HOME" sh "$RENDER" "$RENDER_PALETTE"
test "$before_lua" = "$(cat "$RENDER_HOME/hypr/theme.lua")" \
    || fail "renderer is not idempotent: theme.lua changed on an identical rerun"
test "$before_kitty" = "$(cat "$RENDER_HOME/kitty/theme.conf")" \
    || fail "renderer is not idempotent: theme.conf changed on an identical rerun"
test "$before_lock" = "$(cat "$RENDER_HOME/hypr/hyprlock/colors.conf")" \
    || fail "renderer is not idempotent: colors.conf changed on an identical rerun"
test "$before_starship" = "$(cat "$RENDER_HOME/starship.toml")" \
    || fail "renderer is not idempotent: starship.toml changed on an identical rerun"
test "$before_yazi" = "$(cat "$RENDER_HOME/yazi/theme.toml")" \
    || fail "renderer is not idempotent: yazi theme.toml changed on an identical rerun"
test "$before_btop" = "$(cat "$RENDER_HOME/btop/themes/theme.theme")" \
    || fail "renderer is not idempotent: btop theme changed on an identical rerun"
test "$stamp" = "$(stat -c '%y' "$RENDER_HOME/kitty/theme.conf")" \
    || fail "renderer rewrote an unchanged file"

RENDER_HOME2="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
RENDER_PALETTE2="$(printf '%s' "$RENDER_PALETTE" | sed 's/}$/,"hyprland_active_border":"#ff0000","hyprland_inactive_border":"#00ff0080"}/')"
HOME="$RENDER_HOME2" XDG_CONFIG_HOME="$RENDER_HOME2" sh "$RENDER" "$RENDER_PALETTE2"
grep -q 'rgba(ff0000ff)' "$RENDER_HOME2/hypr/theme.lua" \
    || fail "hypr does not honor hyprland_active_border"
grep -q 'rgba(00ff0080)' "$RENDER_HOME2/hypr/theme.lua" \
    || fail "hypr does not honor hyprland_inactive_border"

# An empty palette is the no-active-theme case: the renderer writes its built-in
# default so the bar's fallback and the desktop files agree (M1). A palette that
# is present but missing required roles is still a no-op.
RENDER_HOME3="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
HOME="$RENDER_HOME3" XDG_CONFIG_HOME="$RENDER_HOME3" sh "$RENDER" ""
test -f "$RENDER_HOME3/hypr/theme.lua" \
    || fail "renderer wrote no default theme.lua for an empty palette"
grep -q 'rgba(b4befe' "$RENDER_HOME3/hypr/theme.lua" \
    || fail "the empty-palette default does not use the fallback accent"
grep -q 'background *#141118' "$RENDER_HOME3/kitty/theme.conf" \
    || fail "the empty-palette default does not use the fallback background"
grep -q "accent = '#b4befe'" "$RENDER_HOME3/starship.toml" \
    || fail "the empty-palette default does not use the fallback accent for starship"
grep -q 'overall = { bg = "#141118" }' "$RENDER_HOME3/yazi/theme.toml" \
    || fail "the empty-palette default does not use the fallback background for yazi"
grep -q 'bg = "#b4befe"' "$RENDER_HOME3/yazi/theme.toml" \
    || fail "the empty-palette default does not use the fallback accent for yazi"
grep -q 'theme\[main_bg\]="#141118"' "$RENDER_HOME3/btop/themes/theme.theme" \
    || fail "the empty-palette default does not use the fallback background for btop"
grep -q 'theme\[hi_fg\]="#b4befe"' "$RENDER_HOME3/btop/themes/theme.theme" \
    || fail "the empty-palette default does not use the fallback accent for btop"

RENDER_HOME3B="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
HOME="$RENDER_HOME3B" XDG_CONFIG_HOME="$RENDER_HOME3B" sh "$RENDER" '{"accent":"#7aa2f7"}'
test -z "$(find "$RENDER_HOME3B" -type f)" \
    || fail "renderer wrote files for a palette missing required roles"

RENDER_HOME4="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
RENDER_PALETTE4="$(printf '%s' "$RENDER_PALETTE" | sed 's/}$/,"hyprland_active_border":"not-a-color"}/')"
HOME="$RENDER_HOME4" XDG_CONFIG_HOME="$RENDER_HOME4" sh "$RENDER" "$RENDER_PALETTE4"
test -f "$RENDER_HOME4/hypr/theme.lua" \
    || fail "renderer stopped writing when an optional border key is malformed"
grep -q 'rgba(7aa2f7ff)' "$RENDER_HOME4/hypr/theme.lua" \
    || fail "a malformed hyprland_active_border does not fall back to accent"

# A three-digit #rgb is expanded to six digits for the raw kitty tokens, so
# kitty reads the same colour hypr and hyprlock get.
RENDER_HOME5="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
RENDER_PALETTE5="$(printf '%s' "$RENDER_PALETTE" | sed 's/"accent":"#7aa2f7"/"accent":"#abc"/')"
HOME="$RENDER_HOME5" XDG_CONFIG_HOME="$RENDER_HOME5" sh "$RENDER" "$RENDER_PALETTE5"
grep -q 'cursor *#aabbcc' "$RENDER_HOME5/kitty/theme.conf" \
    || fail "renderer did not expand a three-digit accent for kitty"
grep -q 'rgba(aabbccff)' "$RENDER_HOME5/hypr/theme.lua" \
    || fail "renderer did not expand a three-digit accent for hypr"
grep -q "accent = '#aabbcc'" "$RENDER_HOME5/starship.toml" \
    || fail "renderer did not expand a three-digit accent for starship"
grep -q 'bg = "#aabbcc"' "$RENDER_HOME5/yazi/theme.toml" \
    || fail "renderer did not expand a three-digit accent for yazi"
grep -q 'theme\[hi_fg\]="#aabbcc"' "$RENDER_HOME5/btop/themes/theme.theme" \
    || fail "renderer did not expand a three-digit accent for btop"

# A light theme whose selection and hues are all mid-tone: none of the pill
# hues clear the contrast threshold, so each falls back to a black-or-white ink
# chosen against selection. This is the harbor case; the fixture above proves
# a theme that already contrasts is untouched.
RENDER_HOME6="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
RENDER_PALETTE6="$(printf '%s' "$RENDER_PALETTE" | sed \
    -e 's/"selection":"#33467c"/"selection":"#5e81ac"/' \
    -e 's/"accent":"#7aa2f7"/"accent":"#5e81ac"/' \
    -e 's/"blue":"#7aa2f7"/"blue":"#4c6c94"/' \
    -e 's/"cyan":"#7dcfff"/"cyan":"#3d727d"/' \
    -e 's/"red":"#f7768e"/"red":"#b14752"/' \
    -e 's/"yellow":"#e0af68"/"yellow":"#dc8164"/' \
    -e 's/"magenta":"#bb9af7"/"magenta":"#8a5b81"/')"
HOME="$RENDER_HOME6" XDG_CONFIG_HOME="$RENDER_HOME6" sh "$RENDER" "$RENDER_PALETTE6"
grep -q "selection_ink = '#000000'" "$RENDER_HOME6/starship.toml" \
    || fail "the pill ink is not the higher-contrast of black and white"
grep -q "text_blue = '#000000'" "$RENDER_HOME6/starship.toml" \
    || fail "a low-contrast pill hue did not fall back to the ink"
grep -q 'fg:text_blue' "$RENDER_HOME6/starship.toml" \
    || fail "the fallen-back pill text is not referenced by the styles"

# A light background with a mid-tone hue: the body text keeps the hue only when
# it clears the contrast threshold, and otherwise falls back to the black or
# white ink chosen against the background.
RENDER_HOME7="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
RENDER_PALETTE7="$(printf '%s' "$RENDER_PALETTE" | sed \
    -e 's/"background":"#1a1b26"/"background":"#f5f5f5"/' \
    -e 's/"dark_background":"#16161e"/"dark_background":"#e6e6e6"/' \
    -e 's/"darker_background":"#101014"/"darker_background":"#dddddd"/' \
    -e 's/"lighter_background":"#292e42"/"lighter_background":"#ffffff"/' \
    -e 's/"foreground":"#c0caf5"/"foreground":"#222222"/' \
    -e 's/"cyan":"#7dcfff"/"cyan":"#d0f0f0"/')"
HOME="$RENDER_HOME7" XDG_CONFIG_HOME="$RENDER_HOME7" sh "$RENDER" "$RENDER_PALETTE7"
grep -q 'cwd = { fg = "#000000" }' "$RENDER_HOME7/yazi/theme.toml" \
    || fail "yazi did not fall a low-contrast body hue back to the background ink"

# The nine target keys. A one-argument invocation above already renders every
# target (backward compatibility); the cases below cover the two-argument form.
# A disabled target writes a valid unthemed layer: the two whole-config targets
# (starship, hyprlock) render the built-in default palette so the prompt and the
# hyprlock `$theme_*` variables stay defined, and every other destination writes
# a comment-only no-op in its own syntax.
RENDER_OFF="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
HOME="$RENDER_OFF" XDG_CONFIG_HOME="$RENDER_OFF" sh "$RENDER" "$RENDER_PALETTE" ""
test "$(cat "$RENDER_OFF/hypr/theme.lua")" = "-- quickshell theme target disabled" \
    || fail "an all-off render left hypr theme.lua themed or malformed"
test "$(cat "$RENDER_OFF/kitty/theme.conf")" = "# quickshell theme target disabled" \
    || fail "an all-off render left kitty theme.conf themed"
test "$(cat "$RENDER_OFF/yazi/theme.toml")" = "# quickshell theme target disabled" \
    || fail "an all-off render left yazi theme.toml themed"
test "$(cat "$RENDER_OFF/btop/themes/theme.theme")" = "# quickshell theme target disabled" \
    || fail "an all-off render left btop theme.theme themed"
grep -q "accent = '#b4befe'" "$RENDER_OFF/starship.toml" \
    || fail "disabled starship does not carry the default palette values"
grep -q 'theme_accent = rgb(180, 190, 254)' "$RENDER_OFF/hypr/hyprlock/colors.conf" \
    || fail "disabled hyprlock does not carry the default palette values"
if grep -q 'quickshell theme target disabled' "$RENDER_OFF/starship.toml" "$RENDER_OFF/hypr/hyprlock/colors.conf"; then
    fail "a whole-config target wrote a comment instead of the default palette"
fi

# A single target off: the rest keep palette values and only that destination
# takes the disabled layer. btop is omitted from the CSV here.
RENDER_OFF1="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
HOME="$RENDER_OFF1" XDG_CONFIG_HOME="$RENDER_OFF1" sh "$RENDER" "$RENDER_PALETTE" \
    "hyprland,kitty,hyprlock,starship,yazi"
grep -q 'background *#1a1b26' "$RENDER_OFF1/kitty/theme.conf" \
    || fail "a single-target-off render dropped an enabled target"
grep -q "accent = '#7aa2f7'" "$RENDER_OFF1/starship.toml" \
    || fail "a single-target-off render dropped the palette from starship"
grep -q '\$theme_accent = rgb(122, 162, 247)' "$RENDER_OFF1/hypr/hyprlock/colors.conf" \
    || fail "a single-target-off render dropped the palette from hyprlock"
test "$(cat "$RENDER_OFF1/btop/themes/theme.theme")" = "# quickshell theme target disabled" \
    || fail "a single-target-off render did not write the disabled layer for the omitted target"

# Every key in the CSV is implemented, and each app target skips itself as
# success when its root is absent: vencord has no Vencord install, firefox has
# no Firefox root, and spicetify has no config root under this HOME.
RENDER_FUTURE="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
HOME="$RENDER_FUTURE" XDG_CONFIG_HOME="$RENDER_FUTURE" sh "$RENDER" "$RENDER_PALETTE" \
    "firefox,vencord,spicetify" \
    || fail "an app target with an absent root failed the run"
test "$(cat "$RENDER_FUTURE/hypr/theme.lua")" = "-- quickshell theme target disabled" \
    || fail "an unimplemented target key changed a real target's output"

# A temp copy mirrors the repo layout ($TMP/scripts/render-theme.sh beside
# $TMP/assets/templates/ and scripts/firefox_profile.py) because the script
# resolves its templates and its profile helper relative to its own directory,
# so a broken template never edits the shipped files.
RENDER_TMP="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-src-XXXXXX")"
mkdir -p "$RENDER_TMP/scripts" "$RENDER_TMP/assets"
cp "$RENDER" "$RENDER_TMP/scripts/render-theme.sh"
cp "$ROOT/scripts/firefox_profile.py" "$RENDER_TMP/scripts/firefox_profile.py"
cp -r "$ROOT/assets/templates" "$RENDER_TMP/assets/templates"

# Isolation: a template with an unresolved token skips only its target, the
# other targets still write, and the run exits non-zero with a line naming the
# failed target.
printf 'unresolved {{nope}} token\n' >> "$RENDER_TMP/assets/templates/yazi-theme.toml"
RENDER_BAD="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
if HOME="$RENDER_BAD" XDG_CONFIG_HOME="$RENDER_BAD" sh "$RENDER_TMP/scripts/render-theme.sh" \
    "$RENDER_PALETTE" >/dev/null 2>"$RENDER_TMP/isolation.log"; then
    fail "a broken template did not fail the run"
fi
test -f "$RENDER_BAD/kitty/theme.conf" \
    || fail "isolation: one broken target aborted the others"
# btop renders after the broken yazi, so this proves a failure does not abort
# the targets that follow it, not just the ones before.
test -f "$RENDER_BAD/btop/themes/theme.theme" \
    || fail "isolation: one broken target aborted a later target"
test ! -f "$RENDER_BAD/yazi/theme.toml" \
    || fail "isolation: the broken target still wrote its file"
grep -q '^yazi:' "$RENDER_TMP/isolation.log" \
    || fail "isolation: the failure line does not name the target"
cp "$ROOT/assets/templates/yazi-theme.toml" "$RENDER_TMP/assets/templates/yazi-theme.toml"

# The unresolved-token guard matches a {{name}} shape, so a literal `{{` renders
# and is not stripped. The probe also covers the optional roles (orange/brown
# fall back to yellow/red), the bare <role>_hex form, the background ink, and
# the five-step text ramp, none of which the shipped templates consume yet.
RENDER_BRACE="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
{
    printf -- '-- literal {{ braces\n'
    printf -- '-- probe {{accent_hex}} {{orange_hex}} {{orange}} {{brown}} {{background_ink}} {{text_1}} {{text_2}} {{text_3}} {{text_4}} {{text_5}}\n'
} >> "$RENDER_TMP/assets/templates/hypr-theme.lua"
HOME="$RENDER_BRACE" XDG_CONFIG_HOME="$RENDER_BRACE" sh "$RENDER_TMP/scripts/render-theme.sh" \
    "$RENDER_PALETTE" "hyprland" \
    || fail "a literal brace pair failed the render"
grep -qF -- '-- literal {{ braces' "$RENDER_BRACE/hypr/theme.lua" \
    || fail "a literal brace pair was stripped or rejected"
grep -qF -- '-- probe 7aa2f7 e0af68 #e0af68 #f7768e #ffffff #ffffff #d5d6db #c0caf5 #a9b1d6 #565f89' \
    "$RENDER_BRACE/hypr/theme.lua" \
    || fail "the optional, bare-hex, ink, or text-ramp tokens did not render"

# Vencord recolors Discord by overriding system24's own namespace on :root,
# so the rendered file sets only the base variables and leaves system24's
# derived ones alone. The block selects :root:root, which outranks system24's
# plain :root (0,2,0 against 0,1,0) so the override wins whatever order
# Vencord loads the themes in; !important stays forbidden. It writes under
# Vencord's own config root, skips as success when that root is absent, and
# keeps its banner and metadata header when disabled, so an enabledThemes entry
# never points at a missing file.
test -f "$ROOT/assets/templates/vencord-theme.css" \
    || fail "assets/templates/vencord-theme.css is missing"
# The enabled and disabled templates share a banner and a BetterDiscord
# metadata header. Assert the invariant header lines match between the two
# files so they cannot drift: the metadata block must be byte-identical, and
# the banner's fixed preamble (the rendered-by and do-not-edit lines plus the
# blank separator) must be too. Only the banner body differs on purpose, because
# the disabled file explains that the theme is switched off.
VENCORD_TPL="$ROOT/assets/templates/vencord-theme.css"
VENCORD_TPL_OFF="$ROOT/assets/templates/vencord-theme-disabled.css"
sed -n '/^\/\*\*$/,/^ \*\/$/p' "$VENCORD_TPL" > "$RENDER_TMP/vencord-meta-on"
sed -n '/^\/\*\*$/,/^ \*\/$/p' "$VENCORD_TPL_OFF" > "$RENDER_TMP/vencord-meta-off"
test -s "$RENDER_TMP/vencord-meta-on" \
    || fail "the Vencord templates' metadata header was not found"
if ! cmp -s "$RENDER_TMP/vencord-meta-on" "$RENDER_TMP/vencord-meta-off"; then
    fail "the Vencord templates' metadata headers differ"
fi
head -n 3 "$VENCORD_TPL" > "$RENDER_TMP/vencord-banner-on"
head -n 3 "$VENCORD_TPL_OFF" > "$RENDER_TMP/vencord-banner-off"
if ! cmp -s "$RENDER_TMP/vencord-banner-on" "$RENDER_TMP/vencord-banner-off"; then
    fail "the Vencord templates' banner preambles differ"
fi
if grep -q 'settings.json' "$RENDER"; then
    fail "the renderer names settings.json; Vencord enablement stays manual"
fi

# An installed Vencord: the enabled target writes the palette-derived theme
# under the app's own config root.
RENDER_VENCORD="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
mkdir -p "$RENDER_VENCORD/Vencord"
HOME="$RENDER_VENCORD" XDG_CONFIG_HOME="$RENDER_VENCORD" sh "$RENDER" "$RENDER_PALETTE"
VENCORD_FILE="$RENDER_VENCORD/Vencord/themes/quickshell.theme.css"
test -f "$VENCORD_FILE" \
    || fail "renderer wrote no Vencord theme"
grep -q '@name quickshell' "$VENCORD_FILE" \
    || fail "the Vencord theme has no metadata header"
grep -q -- '--colors: on' "$VENCORD_FILE" \
    || fail "the Vencord theme does not enable system24 colors"
grep -q -- '--bg-4: #1a1b26' "$VENCORD_FILE" \
    || fail "the Vencord main background does not come from the palette"
grep -q -- '--text-0: #000000' "$VENCORD_FILE" \
    || fail "the Vencord --text-0 is not the ink chosen against accent"
grep -q ':root:root[[:space:]]*{' "$VENCORD_FILE" \
    || fail "the Vencord theme does not outrank system24's :root with :root:root"
if grep -qE '^[[:space:]]*:root[[:space:]]*\{' "$VENCORD_FILE"; then
    fail "the Vencord theme still uses a bare :root selector"
fi
if grep -q '!important' "$VENCORD_FILE"; then
    fail "the Vencord theme uses !important; it must outrank system24 by specificity"
fi
if grep -qE '\{\{[A-Za-z0-9_]+\}\}' "$VENCORD_FILE"; then
    fail "the Vencord theme holds an unresolved token"
fi

# The same theme against the light fixture, so the background and text ladders
# are checked for both modes.
RENDER_VENCORD_LIGHT="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
mkdir -p "$RENDER_VENCORD_LIGHT/Vencord"
HOME="$RENDER_VENCORD_LIGHT" XDG_CONFIG_HOME="$RENDER_VENCORD_LIGHT" sh "$RENDER" "$RENDER_PALETTE7"
VENCORD_LIGHT="$RENDER_VENCORD_LIGHT/Vencord/themes/quickshell.theme.css"

# Discord's status colors stay standard: the theme sets none of the red, green
# or yellow scales, so system24's own --online/--dnd/--idle derivation survives.
if grep -qE '^[[:space:]]*--(red|green|yellow)-[1-5][[:space:]]*:' \
    "$VENCORD_FILE" "$VENCORD_LIGHT"; then
    fail "the Vencord theme sets a red, green or yellow scale; status colors must stay system24's"
fi

# Resolve the rendered CSS the way a browser would: the :root:root
# custom-property set must be exactly the base variables of the ticket (no
# derived variable survives), the four background surfaces must stay distinct,
# the blue and purple hue ladders must keep five distinct stops, the red, green
# and yellow status scales must stay unset, and the text ramp must stay ordered
# and contrast against the background.
python3 - "$VENCORD_FILE" "$VENCORD_LIGHT" <<'PYEOF'
import re
import sys

def fail(message):
    print("panel-logic FAIL: " + message, file=sys.stderr)
    sys.exit(1)

EXPECTED = {"--colors"}
for i in range(1, 5):
    EXPECTED.add("--bg-%d" % i)
for i in range(0, 6):
    EXPECTED.add("--text-%d" % i)
for hue in ("blue", "purple"):
    for i in range(1, 6):
        EXPECTED.add("--%s-%d" % (hue, i))

# system24 derives these from the base variables, so the override must not set
# them (an override would freeze a derived color instead of following the base).
FORBIDDEN = re.compile(
    r"^--(mention|accent|border|hover|active|message-hover|online|"
    r"accent-new|button-border|background-|text-normal|brand-|"
    r"reply|dnd|idle|streaming|offline)")

def channels(value):
    text = value.strip().lstrip("#")
    if len(text) == 3:
        text = "".join(c * 2 for c in text)
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))

def resolve(value):
    value = value.strip()
    if value.startswith("#"):
        return channels(value)
    match = re.match(
        r"color-mix\(in srgb,\s*([^,]+?)\s+([0-9.]+)%,\s*([^)]+?)\)", value)
    if not match:
        fail("unresolvable color value %r" % value)
    first = resolve(match.group(1))
    weight = float(match.group(2)) / 100.0
    second = resolve(match.group(3))
    return tuple(round(first[i] * weight + second[i] * (1 - weight))
                 for i in range(3))

def luminance(value):
    def channel(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = value
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)

def contrast(a, b):
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)

for path, light in ((sys.argv[1], False), (sys.argv[2], True)):
    with open(path, encoding="utf-8") as handle:
        css = handle.read()
    block = re.search(r":root:root\s*\{(.*?)\}", css, re.S)
    if not block:
        fail("%s has no :root:root block" % path)
    body = re.sub(r"/\*.*?\*/", "", block.group(1), flags=re.S)
    props = {}
    for name, value in re.findall(r"(--[A-Za-z0-9-]+)\s*:\s*([^;]+);", body):
        if name in props:
            fail("%s declares %s twice" % (path, name))
        props[name] = value.strip()
    if set(props) != EXPECTED:
        fail("%s base variables differ (missing %s, extra %s)" % (
            path, sorted(EXPECTED - set(props)), sorted(set(props) - EXPECTED)))
    for name in props:
        if FORBIDDEN.match(name):
            fail("%s sets the derived variable %s" % (path, name))
    # system24 derives its status dots from these scales (--online:
    # var(--green-2), --dnd: var(--red-2), --idle: var(--yellow-2)), so the
    # theme leaves them unset and Discord's standard status colors apply.
    for name in props:
        if name.startswith(("--red-", "--green-", "--yellow-")):
            fail("%s sets %s; the status scales must stay system24's" % (
                path, name))
    if props["--colors"].lower() != "on":
        fail("%s does not set --colors: on" % path)
    bgs = [resolve(props["--bg-%d" % i]) for i in range(1, 5)]
    if len(set(bgs)) != 4:
        fail("%s background ladder collapsed: %s" % (path, bgs))
    if bgs[0] == bgs[3]:
        fail("%s --bg-1 equals --bg-4" % path)
    for hue in ("blue", "purple"):
        stops = [resolve(props["--%s-%d" % (hue, i)]) for i in range(1, 6)]
        if len(set(stops)) != 5:
            fail("%s %s ladder collapsed: %s" % (path, hue, stops))
    ramp = [resolve(props["--text-%d" % i]) for i in range(1, 6)]
    background = resolve(props["--bg-4"])
    ratios = [contrast(value, background) for value in ramp]
    if ratios != sorted(ratios, reverse=True):
        fail("%s text ramp is not ordered by contrast: %s" % (path, ratios))
    if ratios[0] < 4.5:
        fail("%s text ramp does not contrast against the background: %s" % (
            path, ratios))
    if light and ratios[1] < 4.5:
        fail("%s light text ramp does not contrast against the background: %s" % (
            path, ratios))
PYEOF

# Disabled: the destination keeps the banner and metadata header and no :root
# overrides, so Vencord still lists the theme.
RENDER_VOFF="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
mkdir -p "$RENDER_VOFF/Vencord"
HOME="$RENDER_VOFF" XDG_CONFIG_HOME="$RENDER_VOFF" sh "$RENDER" "$RENDER_PALETTE" "kitty"
VENCORD_OFF="$RENDER_VOFF/Vencord/themes/quickshell.theme.css"
test -f "$VENCORD_OFF" \
    || fail "a disabled Vencord target wrote no file"
grep -q '@name quickshell' "$VENCORD_OFF" \
    || fail "a disabled Vencord file dropped its metadata header"
grep -q '@description Shell palette' "$VENCORD_OFF" \
    || fail "a disabled Vencord file dropped its description"
if grep -q ':root' "$VENCORD_OFF"; then
    fail "a disabled Vencord file still carries a :root block"
fi
if grep -qE -- '--[A-Za-z]' "$VENCORD_OFF"; then
    fail "a disabled Vencord file still carries color variables"
fi

# No install: the target logs and skips as success, so the retint never creates
# a Vencord directory for a Discord that is not installed.
RENDER_NOVENCORD="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-render-XXXXXX")"
if ! HOME="$RENDER_NOVENCORD" XDG_CONFIG_HOME="$RENDER_NOVENCORD" sh "$RENDER" \
    "$RENDER_PALETTE" "vencord" 2>"$RENDER_NOVENCORD/vencord.log"; then
    fail "an absent Vencord root failed the render"
fi
test ! -d "$RENDER_NOVENCORD/Vencord" \
    || fail "the renderer created a Vencord directory for a Discord that is not installed"
test ! -e "$RENDER_NOVENCORD/Vencord/themes/quickshell.theme.css" \
    || fail "the renderer wrote a Vencord theme with no Vencord install"
grep -q 'vencord: not installed' "$RENDER_NOVENCORD/vencord.log" \
    || fail "an absent Vencord root was not logged"

# Firefox is themed at the chrome: a generated sheet the user's own
# userChrome.css imports once carries the palette as --shell-* variables and
# the rules mapping them onto Firefox's own chrome variables, and a managed
# block in user.js turns on legacy stylesheet support. The profile comes from
# installs.ini, not profiles.ini's Default=1 stub, and the write goes through
# the profile path (the psd symlink) without resolving it.
FF_TPL="$ROOT/assets/templates/firefox-palette.css"
FF_CONTENT_TPL="$ROOT/assets/templates/firefox-content.css"
FF_USER_TPL="$ROOT/assets/templates/firefox-user.js"
test -f "$FF_TPL" \
    || fail "assets/templates/firefox-palette.css is missing"
test -f "$FF_CONTENT_TPL" \
    || fail "assets/templates/firefox-content.css is missing"
test -f "$FF_USER_TPL" \
    || fail "assets/templates/firefox-user.js is missing"
# The target never writes a backup tree or the user-owned userContent.css (the
# user imports shell-content.css from it), and never rewrites prefs.js.
if grep -qE '(emit|write_if_changed|open)\([^)]*userContent' "$RENDER"; then
    fail "the renderer writes userContent.css; only the shell-* sheets are generated"
fi
if grep -q -- '-backup' "$RENDER"; then
    fail "the renderer names a -backup path; the profile path is the only write"
fi
if grep -q 'prefs.js' "$RENDER"; then
    fail "the renderer names prefs.js; the pref is managed through user.js"
fi

# One fixture home builder, reused by every Firefox case below.
make_firefox_fixture() {
    local root="$1/mozilla/firefox"
    mkdir -p "$root/b5dxo71e.default-release" \
             "$root/b5dxo71e.default-release-backup" \
             "$root/b5dxo71e.default-release-back-ovfs" \
             "$root/b5dxo71e.default-release-backup-crashrecovery-20260319_072438" \
             "$root/ikenjxfu.default"
    cat > "$root/installs.ini" <<'FXINI'
[4F96D1932A9F858E]
Default=b5dxo71e.default-release
Locked=1
FXINI
    cat > "$root/profiles.ini" <<'FXPROF'
[Install4F96D1932A9F858E]
Default=b5dxo71e.default-release
Locked=1

[Profile1]
Name=default
IsRelative=1
Path=ikenjxfu.default
Default=1

[Profile0]
Name=default-release
IsRelative=1
Path=b5dxo71e.default-release
FXPROF
}

RENDER_FIREFOX="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-firefox-XXXXXX")"

# The enabled target writes the palette-derived sheet and the managed block
# into the install-default profile, and leaves the stub profile and every
# psd sibling (-backup, -back-ovfs, -crashrecovery-*) untouched.
FF_ON="$RENDER_FIREFOX/on"
mkdir -p "$FF_ON"
make_firefox_fixture "$FF_ON"
HOME="$FF_ON" XDG_CONFIG_HOME="$FF_ON" sh "$RENDER" "$RENDER_PALETTE" "firefox"
FF_ROOT="$FF_ON/mozilla/firefox"
FF_PROFILE="$FF_ROOT/b5dxo71e.default-release"
FF_CSS="$FF_PROFILE/chrome/shell-palette.css"
FF_CONTENT_CSS="$FF_PROFILE/chrome/shell-content.css"
FF_USERJS="$FF_PROFILE/user.js"
test -f "$FF_CSS" \
    || fail "the Firefox target wrote no shell-palette.css"
grep -q -- '--shell-background: #1a1b26' "$FF_CSS" \
    || fail "the Firefox sheet does not carry the palette background"
grep -q -- '--toolbar-background-color: var(--shell-background)' "$FF_CSS" \
    || fail "the Firefox sheet does not map the palette onto the toolbar"
# The Nova icon and toolbox tints are flattened to the palette too: the glyph
# fills come from the foreground and the toolbox background and gradient stops
# from the palette background.
grep -q -- '--toolbarbutton-icon-fill: var(--shell-foreground)' "$FF_CSS" \
    || fail "the Firefox sheet does not tint the toolbar glyphs from the palette"
grep -q -- '--toolbox-background-color: var(--shell-background)' "$FF_CSS" \
    || fail "the Firefox sheet does not flatten the toolbox background"
grep -q -- '--toolbox-background-color-gradient-leading: var(--shell-background)' "$FF_CSS" \
    || fail "the Firefox sheet does not flatten the Nova toolbox gradient"
# The accent resolves to the palette accent: --shell-accent is the fixture
# accent and every accent token reads it (directly or through color-mix), and
# the on-accent ink is the black-or-white ink chosen against that accent.
grep -q -- '--shell-accent: #7aa2f7' "$FF_CSS" \
    || fail "the Firefox sheet does not carry the palette accent"
grep -q -- '--color-accent-primary: var(--shell-accent)' "$FF_CSS" \
    || fail "the Firefox accent does not resolve from the palette accent"
grep -q -- '--tab-loading-fill: var(--shell-accent)' "$FF_CSS" \
    || fail "the Firefox tab spinner does not resolve from the palette accent"
grep -q -- '--shell-on-accent: #000000' "$FF_CSS" \
    || fail "the Firefox on-accent ink is not the ink chosen against the accent"
grep -q -- '--button-text-color-primary: var(--shell-on-accent)' "$FF_CSS" \
    || fail "the Firefox primary-button text is not the on-accent ink"
# The chrome pins the palette's color scheme: the default fixture carries no
# mode, so it renders dark, and the panel text comes from the palette instead of
# the system-scheme light-dark() default that made a light palette unreadable.
grep -q 'color-scheme: dark !important' "$FF_CSS" \
    || fail "the dark chrome sheet does not pin color-scheme dark"
grep -q -- '--panel-text-color: var(--shell-foreground)' "$FF_CSS" \
    || fail "the chrome sheet does not take the panel text from the palette"
grep -q '\.searchmode-switcher' "$FF_CSS" \
    || fail "the Firefox sheet does not carry the scoped switcher rule"
# An unfocused window repaints the toolbox and the tabs from Firefox's inactive
# tokens, which on Linux are fed from the native headerbar/caption colors; the
# rendered sheet must carry the palette pair (and the lwtheme accent) so the
# theme does not fall away on blur.
grep -q -- '--toolbox-background-color-inactive: var(--shell-background)' "$FF_CSS" \
    || fail "the Firefox sheet does not keep the toolbox background on blur"
grep -q -- '--toolbox-text-color-inactive: var(--shell-foreground)' "$FF_CSS" \
    || fail "the Firefox sheet does not keep the toolbox text on blur"
grep -q -- '--lwt-accent-color-inactive: var(--shell-background)' "$FF_CSS" \
    || fail "the Firefox sheet does not keep the lwtheme accent on blur"
grep -q -- '--toolbox-text-color: var(--shell-foreground)' "$FF_CSS" \
    || fail "the Firefox sheet does not take the toolbox text from the palette"
if grep -qE '\{\{[A-Za-z0-9_]+\}\}' "$FF_CSS"; then
    fail "the Firefox sheet left an unresolved placeholder"
fi
# The content sheet carries the palette onto the newtab page and the search box.
test -f "$FF_CONTENT_CSS" \
    || fail "the Firefox target wrote no shell-content.css"
grep -q '^@-moz-document url("about:newtab")' "$FF_CONTENT_CSS" \
    || fail "the content sheet does not scope about:newtab"
grep -q -- '--newtab-background-color: var(--shell-background)' "$FF_CONTENT_CSS" \
    || fail "the content sheet does not map the newtab background"
grep -q -- '--shell-background: #1a1b26' "$FF_CONTENT_CSS" \
    || fail "the content sheet does not carry the palette background"
grep -q -- '--newtab-primary-action-background: var(--shell-accent)' "$FF_CONTENT_CSS" \
    || fail "the content sheet does not map the newtab accent"
# about:privatebrowsing is themed: its html.private canvas pin is overridden,
# the search box rule is bare (no .search-wrapper gate), the promo CTA reads the
# palette accent, and color-scheme follows the palette mode (dark here, since
# the fixture carries no mode).
grep -q -- '--background-color-canvas: var(--shell-background)' "$FF_CONTENT_CSS" \
    || fail "the content sheet does not override the private-browsing canvas"
grep -q 'html.private .promo-cta .primary' "$FF_CONTENT_CSS" \
    || fail "the content sheet does not theme the private-browsing CTA"
grep -q 'color-scheme: dark' "$FF_CONTENT_CSS" \
    || fail "the dark content sheet does not pin color-scheme dark"
if grep -q '\.search-wrapper content-search-handoff-ui' "$FF_CONTENT_CSS"; then
    fail "the content sheet still gates the search box behind .search-wrapper"
fi
if grep -qE '\{\{[A-Za-z0-9_]+\}\}' "$FF_CONTENT_CSS"; then
    fail "the Firefox content sheet left an unresolved placeholder"
fi
test -f "$FF_USERJS" \
    || fail "the Firefox target wrote no user.js"
grep -q '^// BEGIN quickshell$' "$FF_USERJS" \
    || fail "the generated user.js has no BEGIN marker"
grep -q 'toolkit.legacyUserProfileCustomizations.stylesheets", true' "$FF_USERJS" \
    || fail "the generated user.js does not set the legacy-sheets pref"
grep -q '^// END quickshell$' "$FF_USERJS" \
    || fail "the generated user.js has no END marker"
test ! -e "$FF_ROOT/ikenjxfu.default/chrome" \
    || fail "the Firefox target wrote into the Default=1 stub profile"
for sibling in "$FF_ROOT/b5dxo71e.default-release-backup" \
                "$FF_ROOT/b5dxo71e.default-release-back-ovfs" \
                "$FF_ROOT/b5dxo71e.default-release-backup-crashrecovery-20260319_072438"; do
    test ! -e "$sibling/chrome" && test ! -e "$sibling/user.js" \
        || fail "the Firefox target wrote into a psd sibling: $sibling"
done

# A light palette: the accent is applied and the on-accent ink is chosen
# against it (white on this dark accent), and the content sheet carries the
# light background, so a light theme under a dark system scheme is themed.
FF_LIGHT="$RENDER_FIREFOX/light"
mkdir -p "$FF_LIGHT"
make_firefox_fixture "$FF_LIGHT"
RENDER_PALETTE_LIGHT='{"mode":"light","accent":"#795334","selection":"#d9cdb8","muted":"#8a7d6a","background":"#eee8da","dark_background":"#e2dccb","darker_background":"#d6cfbc","lighter_background":"#f7f2e8","foreground":"#3b3428","dark_foreground":"#5a5245","light_foreground":"#241f17","bright_foreground":"#000000","red":"#a33a3a","yellow":"#9a7b2e","green":"#5a7a3a","cyan":"#3a7a7a","blue":"#4a6a9a","magenta":"#7a4a7a","bright_red":"#b55252","bright_yellow":"#b0913e","bright_green":"#6f8f4f","bright_cyan":"#4f8f8f","bright_blue":"#5f7faf","bright_magenta":"#8f5f8f"}'
HOME="$FF_LIGHT" XDG_CONFIG_HOME="$FF_LIGHT" sh "$RENDER" "$RENDER_PALETTE_LIGHT" "firefox"
FF_LIGHT_CSS="$FF_LIGHT/mozilla/firefox/b5dxo71e.default-release/chrome/shell-palette.css"
FF_LIGHT_CONTENT="$FF_LIGHT/mozilla/firefox/b5dxo71e.default-release/chrome/shell-content.css"
grep -q -- '--shell-accent: #795334' "$FF_LIGHT_CSS" \
    || fail "the light palette accent did not reach the Firefox sheet"
grep -q -- '--shell-on-accent: #ffffff' "$FF_LIGHT_CSS" \
    || fail "the light on-accent ink is not white against the dark accent"
grep -q -- '--color-accent-primary: var(--shell-accent)' "$FF_LIGHT_CSS" \
    || fail "the light Firefox accent does not resolve from the palette accent"
# The light chrome sheet pins color-scheme light and the palette panel text, so
# a light palette under a dark system scheme reads light rather than following
# the dark branch of Firefox's light-dark() tokens.
grep -q 'color-scheme: light !important' "$FF_LIGHT_CSS" \
    || fail "the light palette mode did not reach the chrome sheet color-scheme"
grep -q -- '--panel-text-color: var(--shell-foreground)' "$FF_LIGHT_CSS" \
    || fail "the light chrome sheet does not take the panel text from the palette"
grep -q -- '--shell-background: #eee8da' "$FF_LIGHT_CONTENT" \
    || fail "the light palette background did not reach the newtab content sheet"
grep -q -- '--newtab-background-color: var(--shell-background)' "$FF_LIGHT_CONTENT" \
    || fail "the light content sheet does not map the newtab background"
grep -q 'color-scheme: light' "$FF_LIGHT_CONTENT" \
    || fail "the light palette mode did not reach the content sheet color-scheme"
grep -q -- '--background-color-canvas: var(--shell-background)' "$FF_LIGHT_CONTENT" \
    || fail "the light content sheet does not override the private-browsing canvas"

# A pre-existing user.js keeps its own prefs, gains the block once, and an
# appended edit survives the next render.
FF_KEEP="$RENDER_FIREFOX/keep"
mkdir -p "$FF_KEEP"
make_firefox_fixture "$FF_KEEP"
FF_KEEP_USERJS="$FF_KEEP/mozilla/firefox/b5dxo71e.default-release/user.js"
printf 'user_pref("browser.startup.homepage", "about:blank");\nuser_pref("browser.tabs.warnOnClose", false);\n' > "$FF_KEEP_USERJS"
HOME="$FF_KEEP" XDG_CONFIG_HOME="$FF_KEEP" sh "$RENDER" "$RENDER_PALETTE" "firefox"
grep -q 'browser.startup.homepage' "$FF_KEEP_USERJS" \
    || fail "the Firefox target dropped a hand-written pref"
grep -q 'browser.tabs.warnOnClose' "$FF_KEEP_USERJS" \
    || fail "the Firefox target dropped a hand-written pref"
grep -q '^// BEGIN quickshell$' "$FF_KEEP_USERJS" \
    || fail "the Firefox target did not add the managed block to an existing user.js"
test "$(grep -c 'legacyUserProfileCustomizations.stylesheets' "$FF_KEEP_USERJS")" -eq 1 \
    || fail "the Firefox target added the legacy-sheets pref twice"
printf 'user_pref("app.update.auto", false);\n' >> "$FF_KEEP_USERJS"
HOME="$FF_KEEP" XDG_CONFIG_HOME="$FF_KEEP" sh "$RENDER" "$RENDER_PALETTE" "firefox"
grep -q 'app.update.auto' "$FF_KEEP_USERJS" \
    || fail "the Firefox target lost an appended edit on the next render"
test "$(grep -c '^// BEGIN quickshell$' "$FF_KEEP_USERJS")" -eq 1 \
    || fail "the Firefox managed block duplicated on a rerun"

# A pref set outside the markers is adopted into the block, not duplicated.
FF_ADOPT="$RENDER_FIREFOX/adopt"
mkdir -p "$FF_ADOPT"
make_firefox_fixture "$FF_ADOPT"
FF_ADOPT_USERJS="$FF_ADOPT/mozilla/firefox/b5dxo71e.default-release/user.js"
printf 'user_pref("browser.startup.homepage", "about:blank");\nuser_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);\nuser_pref("browser.tabs.warnOnClose", false);\n' > "$FF_ADOPT_USERJS"
HOME="$FF_ADOPT" XDG_CONFIG_HOME="$FF_ADOPT" sh "$RENDER" "$RENDER_PALETTE" "firefox"
test "$(grep -c 'legacyUserProfileCustomizations.stylesheets' "$FF_ADOPT_USERJS")" -eq 1 \
    || fail "a loose legacy-sheets pref was duplicated instead of adopted"
grep -q 'browser.startup.homepage' "$FF_ADOPT_USERJS" \
    || fail "adopting the loose pref dropped a neighbouring pref"
grep -q 'browser.tabs.warnOnClose' "$FF_ADOPT_USERJS" \
    || fail "adopting the loose pref dropped a neighbouring pref"
# The single pref now sits inside the managed block.
if ! awk '/^\/\/ BEGIN quickshell$/{on=1} on&&/legacyUserProfileCustomizations/{seen=1} /^\/\/ END quickshell$/{on=0; if(!seen) exit 1} END{exit seen?0:1}' "$FF_ADOPT_USERJS"; then
    fail "the adopted legacy-sheets pref is not inside the managed block"
fi

# A loose pref written with unusual whitespace is still recognised and adopted,
# not duplicated.
FF_SPACED="$RENDER_FIREFOX/spaced"
mkdir -p "$FF_SPACED"
make_firefox_fixture "$FF_SPACED"
FF_SPACED_USERJS="$FF_SPACED/mozilla/firefox/b5dxo71e.default-release/user.js"
printf 'user_pref( "toolkit.legacyUserProfileCustomizations.stylesheets" , true );\n' > "$FF_SPACED_USERJS"
HOME="$FF_SPACED" XDG_CONFIG_HOME="$FF_SPACED" sh "$RENDER" "$RENDER_PALETTE" "firefox"
test "$(grep -c 'legacyUserProfileCustomizations.stylesheets' "$FF_SPACED_USERJS")" -eq 1 \
    || fail "a spaced loose legacy-sheets pref was duplicated instead of adopted"

# A BEGIN marker whose END was lost (a hand-edit truncation) must not swallow
# the lines that follow it: they survive as user prefs, and exactly one
# well-formed block is written.
FF_TRUNC="$RENDER_FIREFOX/trunc"
mkdir -p "$FF_TRUNC"
make_firefox_fixture "$FF_TRUNC"
FF_TRUNC_USERJS="$FF_TRUNC/mozilla/firefox/b5dxo71e.default-release/user.js"
printf 'user_pref("browser.startup.homepage", "about:blank");\n// BEGIN quickshell\nuser_pref("browser.tabs.warnOnClose", false);\n' > "$FF_TRUNC_USERJS"
HOME="$FF_TRUNC" XDG_CONFIG_HOME="$FF_TRUNC" sh "$RENDER" "$RENDER_PALETTE" "firefox"
grep -q 'browser.startup.homepage' "$FF_TRUNC_USERJS" \
    || fail "an unterminated managed block dropped the pref before BEGIN"
grep -q 'browser.tabs.warnOnClose' "$FF_TRUNC_USERJS" \
    || fail "an unterminated managed block swallowed the user's following pref"
test "$(grep -c '^// BEGIN quickshell$' "$FF_TRUNC_USERJS")" -eq 1 \
    || fail "an unterminated managed block produced no single BEGIN marker"
test "$(grep -c '^// END quickshell$' "$FF_TRUNC_USERJS")" -eq 1 \
    || fail "an unterminated managed block produced no END marker"

# An IsRelative=0 profile resolves to its absolute Path.
FF_ABS="$RENDER_FIREFOX/abs"
mkdir -p "$FF_ABS/mozilla/firefox" "$FF_ABS/abs-profile"
printf '[4F96D1932A9F858E]\nDefault=abs-profile\n' > "$FF_ABS/mozilla/firefox/installs.ini"
printf '[Profile0]\nName=abs\nIsRelative=0\nPath=%s\n' "$FF_ABS/abs-profile" > "$FF_ABS/mozilla/firefox/profiles.ini"
HOME="$FF_ABS" XDG_CONFIG_HOME="$FF_ABS" sh "$RENDER" "$RENDER_PALETTE" "firefox"
test -f "$FF_ABS/abs-profile/chrome/shell-palette.css" \
    || fail "an IsRelative=0 absolute profile Path did not resolve"
test -f "$FF_ABS/abs-profile/user.js" \
    || fail "an IsRelative=0 absolute profile Path wrote no user.js"

# The profile symlink is written through, not resolved.
FF_SYM="$RENDER_FIREFOX/sym"
mkdir -p "$FF_SYM/mozilla/firefox/real-target"
ln -s real-target "$FF_SYM/mozilla/firefox/link.default"
printf '[4F96D1932A9F858E]\nDefault=link.default\n' > "$FF_SYM/mozilla/firefox/installs.ini"
HOME="$FF_SYM" XDG_CONFIG_HOME="$FF_SYM" sh "$RENDER" "$RENDER_PALETTE" "firefox"
test -L "$FF_SYM/mozilla/firefox/link.default" \
    || fail "the Firefox target resolved the profile symlink"
test -f "$FF_SYM/mozilla/firefox/link.default/user.js" \
    || fail "the Firefox target did not write through the profile symlink"

# More than one install section: the first wins, and the choice is noted.
FF_MULTI="$RENDER_FIREFOX/multi"
mkdir -p "$FF_MULTI/mozilla/firefox/alpha.default" "$FF_MULTI/mozilla/firefox/beta.default"
printf '[4F96D1932A9F858E]\nDefault=alpha.default\n\n[DEADBEEFDEADBEEF]\nDefault=beta.default\n' > "$FF_MULTI/mozilla/firefox/installs.ini"
HOME="$FF_MULTI" XDG_CONFIG_HOME="$FF_MULTI" sh "$RENDER" "$RENDER_PALETTE" "firefox" 2>"$FF_MULTI/log"
test -f "$FF_MULTI/mozilla/firefox/alpha.default/chrome/shell-palette.css" \
    || fail "the first install section's default profile was not used"
test ! -e "$FF_MULTI/mozilla/firefox/beta.default/chrome" \
    || fail "a later install section's default profile was used"
grep -q 'multiple install sections; using 4F96D1932A9F858E' "$FF_MULTI/log" \
    || fail "a multi-section installs.ini was not noted with the winning section"

# No installs.ini: skip as success, log the skip, and write nothing.
FF_NONE="$RENDER_FIREFOX/none"
mkdir -p "$FF_NONE/mozilla/firefox"
if ! HOME="$FF_NONE" XDG_CONFIG_HOME="$FF_NONE" sh "$RENDER" "$RENDER_PALETTE" \
    "firefox" 2>"$FF_NONE/log"; then
    fail "a Firefox root with no installs.ini failed the render"
fi
grep -q 'firefox: no profile' "$FF_NONE/log" \
    || fail "a missing Firefox profile was not logged"
test -z "$(find "$FF_NONE/mozilla" -type f)" \
    || fail "a missing Firefox profile still wrote a file"

# Disabled: shell-palette.css is comment-only, and user.js is neither created
# nor touched.
FF_OFF="$RENDER_FIREFOX/off"
mkdir -p "$FF_OFF"
make_firefox_fixture "$FF_OFF"
HOME="$FF_OFF" XDG_CONFIG_HOME="$FF_OFF" sh "$RENDER" "$RENDER_PALETTE" "kitty"
FF_OFF_CSS="$FF_OFF/mozilla/firefox/b5dxo71e.default-release/chrome/shell-palette.css"
FF_OFF_CONTENT="$FF_OFF/mozilla/firefox/b5dxo71e.default-release/chrome/shell-content.css"
test "$(cat "$FF_OFF_CSS")" = "/* quickshell theme target disabled */" \
    || fail "a disabled Firefox target did not write a comment-only palette sheet"
test "$(cat "$FF_OFF_CONTENT")" = "/* quickshell theme target disabled */" \
    || fail "a disabled Firefox target did not write a comment-only content sheet"
test ! -e "$FF_OFF/mozilla/firefox/b5dxo71e.default-release/user.js" \
    || fail "a disabled Firefox target created a user.js"

# The renderer never writes the user-owned userContent.css: it generates the
# shell-* sheets only, and the user imports shell-content.css from their own
# file. A sentinel in userContent.css must survive an enabled render byte for
# byte.
FF_UCS="$RENDER_FIREFOX/usercontent"
mkdir -p "$FF_UCS"
make_firefox_fixture "$FF_UCS"
FF_UCS_FILE="$FF_UCS/mozilla/firefox/b5dxo71e.default-release/chrome/userContent.css"
mkdir -p "$(dirname "$FF_UCS_FILE")"
printf '@import url("shell-content.css");\n/* my own rule */\n' > "$FF_UCS_FILE"
HOME="$FF_UCS" XDG_CONFIG_HOME="$FF_UCS" sh "$RENDER" "$RENDER_PALETTE" "firefox"
test "$(cat "$FF_UCS_FILE")" = '@import url("shell-content.css");
/* my own rule */' \
    || fail "the Firefox target wrote userContent.css; the user owns it"
test -f "$FF_UCS/mozilla/firefox/b5dxo71e.default-release/chrome/shell-content.css" \
    || fail "the Firefox target wrote no shell-content.css beside userContent.css"

FF_OFF2="$RENDER_FIREFOX/off2"
mkdir -p "$FF_OFF2"
make_firefox_fixture "$FF_OFF2"
FF_OFF2_USERJS="$FF_OFF2/mozilla/firefox/b5dxo71e.default-release/user.js"
printf 'user_pref("browser.startup.homepage", "about:blank");\n' > "$FF_OFF2_USERJS"
HOME="$FF_OFF2" XDG_CONFIG_HOME="$FF_OFF2" sh "$RENDER" "$RENDER_PALETTE" "kitty"
grep -q 'browser.startup.homepage' "$FF_OFF2_USERJS" \
    || fail "a disabled Firefox target clobbered an existing user.js"
if grep -q 'legacyUserProfileCustomizations' "$FF_OFF2_USERJS"; then
    fail "a disabled Firefox target edited an existing user.js"
fi

# Spicetify follows the shell through the vendored community `text` theme. The
# renderer owns Themes/quickshell/ under the app config root: it writes only
# its own color.ini and user.css, keeps every default color option, appends a
# [Quickshell] option built from the palette, refreshes the client only on a
# real byte change, and skips as success when the config root is absent.
SP_TPL_CSS="$ROOT/assets/templates/spicetify-user.css"
SP_TPL_INI="$ROOT/assets/templates/spicetify-color.ini"
test -f "$SP_TPL_CSS" \
    || fail "assets/templates/spicetify-user.css is missing"
test -f "$SP_TPL_INI" \
    || fail "assets/templates/spicetify-color.ini is missing"
# The renderer never selects the theme (a manual step), never uses the
# version-gated restore path, and never names the user-owned config file.
if grep -qE 'current_theme|color_scheme' "$RENDER"; then
    fail "the renderer sets current_theme or color_scheme; selection stays manual"
fi
if grep -qw apply "$RENDER"; then
    fail "the renderer names the version-gated restore path; only refresh is allowed"
fi
if grep -q 'config-xpui' "$RENDER"; then
    fail "the renderer names config-xpui.ini; the user owns it"
fi

# An installed Spicetify: the enabled target creates Themes/quickshell/, writes
# the palette-derived color.ini and the verbatim user.css, leaves an installed
# theme and the config file untouched, and refreshes once because bytes changed.
SP_HOME="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-spicetify-XXXXXX")"
mkdir -p "$SP_HOME/spicetify/Themes/text"
printf 'foreign theme\n' > "$SP_HOME/spicetify/Themes/text/user.css"
printf 'foreign config\n' > "$SP_HOME/spicetify/config-xpui.ini"
rm -f "$RENDER_STUB_LOG"
HOME="$SP_HOME" XDG_CONFIG_HOME="$SP_HOME" sh "$RENDER" "$RENDER_PALETTE" "spicetify"
SP_DIR="$SP_HOME/spicetify/Themes/quickshell"
SP_COLOR="$SP_DIR/color.ini"
SP_CSS="$SP_DIR/user.css"
test -f "$SP_COLOR" || fail "the Spicetify target wrote no color.ini"
test -f "$SP_CSS" || fail "the Spicetify target wrote no user.css"
grep -q 'foreign theme' "$SP_HOME/spicetify/Themes/text/user.css" \
    || fail "the Spicetify target edited a theme the user installed"
grep -q 'foreign config' "$SP_HOME/spicetify/config-xpui.ini" \
    || fail "the Spicetify target edited config-xpui.ini"
cmp -s "$SP_CSS" "$SP_TPL_CSS" \
    || fail "the Spicetify user.css is not the vendored template verbatim"
if grep -qE '\{\{[A-Za-z0-9_]+\}\}' "$SP_CSS"; then
    fail "the rendered Spicetify user.css holds an unresolved token"
fi
test "$(cat "$RENDER_STUB_LOG" 2>/dev/null)" = "refresh" \
    || fail "the Spicetify refresh stub was not invoked exactly once with refresh"

# color.ini: every default option survives, the [Quickshell] key set equals the
# union of the default options' keys, and the [Quickshell] values are bare
# palette hex.
python3 - "$SP_COLOR" "$SP_TPL_INI" "$RENDER_PALETTE" <<'PYEOF'
import json
import re
import sys

def fail(message):
    print("panel-logic FAIL: " + message, file=sys.stderr)
    sys.exit(1)

def parse(text):
    entries = []
    section = None
    values = {}
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped or stripped[0] in "#;":
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            if section is not None:
                entries.append((section, values))
            section = stripped[1:-1].strip()
            values = {}
            continue
        if section is None or "=" not in stripped:
            continue
        key, _, value = stripped.partition("=")
        values[key.strip()] = value.strip()
    if section is not None:
        entries.append((section, values))
    return entries

dest = parse(open(sys.argv[1], encoding="utf-8").read())
template = parse(open(sys.argv[2], encoding="utf-8").read())
palette = json.loads(sys.argv[3])
if [section for section, _ in dest] != [section for section, _ in template]:
    fail("color.ini sections differ from the vendored template")
default_keys = set()
quickshell = None
for section, values in dest:
    if section == "Quickshell":
        quickshell = values
    else:
        default_keys.update(values)
if quickshell is None:
    fail("color.ini has no [Quickshell] section")
if set(quickshell) != default_keys:
    fail("[Quickshell] key set differs (missing %s, extra %s)" % (
        sorted(default_keys - set(quickshell)),
        sorted(set(quickshell) - default_keys)))
# The pane border: background moved a tenth toward foreground.
bg, fg = (palette[k].lstrip("#") for k in ("background", "foreground"))
subtle_border = "".join(
    "%02x" % round(int(bg[i:i + 2], 16) + (int(fg[i:i + 2], 16) - int(bg[i:i + 2], 16)) * 0.1)
    for i in (0, 2, 4))
expected = {
    "accent": palette["accent"],
    "accent-active": palette["accent"],
    "accent-inactive": palette["background"],
    "banner": palette["accent"],
    "border-active": palette["accent"],
    "border-inactive": subtle_border,
    "header": subtle_border,
    "highlight": palette["selection"],
    "main": palette["background"],
    "notification": palette["accent"],
    "notification-error": palette["red"],
    "subtext": palette["muted"],
    "text": palette["foreground"],
}
for key, value in quickshell.items():
    if value.startswith("#"):
        fail("[Quickshell] %s keeps a leading # (%s)" % (key, value))
    if not re.fullmatch(r"[0-9A-Fa-f]{6}", value):
        fail("[Quickshell] %s is not a bare 6-hex value (%s)" % (key, value))
    if value != expected[key].lstrip("#"):
        fail("[Quickshell] %s is %s, expected %s" % (
            key, value, expected[key].lstrip("#")))
if re.search(r"\{\{[A-Za-z0-9_]+\}\}", open(sys.argv[1], encoding="utf-8").read()):
    fail("color.ini left an unresolved placeholder")
PYEOF

# A stray file the user dropped into the shell-owned directory survives, and an
# identical second render neither rewrites the files nor refreshes again.
printf 'keep me\n' > "$SP_DIR/keepme.txt"
SP_STAMP="$(stat -c '%y' "$SP_COLOR")"
sleep 1
HOME="$SP_HOME" XDG_CONFIG_HOME="$SP_HOME" sh "$RENDER" "$RENDER_PALETTE" "spicetify"
test -f "$SP_DIR/keepme.txt" \
    || fail "the Spicetify target deleted an unknown file in its directory"
test "$SP_STAMP" = "$(stat -c '%y' "$SP_COLOR")" \
    || fail "the Spicetify target rewrote an unchanged color.ini"
test "$(grep -c '^refresh$' "$RENDER_STUB_LOG")" -eq 1 \
    || fail "an identical Spicetify render refreshed the client again"
if grep -qvx refresh "$RENDER_STUB_LOG"; then
    fail "an identical Spicetify render logged a non-refresh invocation"
fi

# A real palette change refreshes again.
SP_PALETTE2="$(printf '%s' "$RENDER_PALETTE" | sed 's/"accent":"#7aa2f7"/"accent":"#abcdef"/')"
HOME="$SP_HOME" XDG_CONFIG_HOME="$SP_HOME" sh "$RENDER" "$SP_PALETTE2" "spicetify"
grep -qE '^accent[[:space:]]+= abcdef$' "$SP_COLOR" \
    || fail "a changed palette did not reach the Spicetify color.ini"
test "$(grep -c '^refresh$' "$RENDER_STUB_LOG")" -eq 2 \
    || fail "a real Spicetify change did not refresh the client"
if grep -qvx refresh "$RENDER_STUB_LOG"; then
    fail "a real Spicetify change logged a non-refresh invocation"
fi

# Disabled: the [Quickshell] section carries the DarkNight colors, every key
# the enabled section has, and user.css is still written (it is the theme's layout).
SP_OFF="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-spicetify-XXXXXX")"
mkdir -p "$SP_OFF/spicetify/Themes"
HOME="$SP_OFF" XDG_CONFIG_HOME="$SP_OFF" sh "$RENDER" "$RENDER_PALETTE" "kitty"
SP_OFF_DIR="$SP_OFF/spicetify/Themes/quickshell"
test -f "$SP_OFF_DIR/user.css" \
    || fail "a disabled Spicetify target wrote no user.css"
cmp -s "$SP_OFF_DIR/user.css" "$SP_TPL_CSS" \
    || fail "a disabled Spicetify user.css is not the vendored template verbatim"
python3 - "$SP_OFF_DIR/color.ini" "$SP_TPL_INI" <<'PYEOF'
import re

# Mirrors SPICETIFY_DISABLED_SCHEME in scripts/render-theme.sh.
DARKNIGHT = {
    "accent": "a980db", "accent-active": "a980db", "accent-inactive": "141118",
    "banner": "a980db", "border-active": "a980db", "border-inactive": "262429",
    "header": "262429", "highlight": "24283b", "main": "141118",
    "notification": "a980db", "notification-error": "ff5252",
    "subtext": "6c7086", "text": "cac4d4",
}
import sys

def fail(message):
    print("panel-logic FAIL: " + message, file=sys.stderr)
    sys.exit(1)

def parse(text):
    entries = []
    section = None
    values = {}
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped or stripped[0] in "#;":
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            if section is not None:
                entries.append((section, values))
            section = stripped[1:-1].strip()
            values = {}
            continue
        if section is None or "=" not in stripped:
            continue
        key, _, value = stripped.partition("=")
        values[key.strip()] = value.strip()
    if section is not None:
        entries.append((section, values))
    return entries

dest = parse(open(sys.argv[1], encoding="utf-8").read())
template = parse(open(sys.argv[2], encoding="utf-8").read())
template_keys = None
for section, values in template:
    if section == "Quickshell":
        template_keys = set(values)
quickshell = None
for section, values in dest:
    if section == "Quickshell":
        quickshell = values
if quickshell is None:
    fail("a disabled Spicetify color.ini has no [Quickshell] section")
if template_keys is None:
    fail("the vendored template has no [Quickshell] section")
if set(DARKNIGHT) != template_keys:
    fail("the DarkNight fallback does not cover the template's [Quickshell] keys")
if quickshell != DARKNIGHT:
    fail("a disabled [Quickshell] section is not the DarkNight colors")
if re.search(r"\{\{[A-Za-z0-9_]+\}\}", open(sys.argv[1], encoding="utf-8").read()):
    fail("a disabled color.ini left an unresolved placeholder")

def outside_quickshell(text):
    lines = []
    inside = False
    for line in text.splitlines(keepends=True):
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            inside = stripped[1:-1].strip() == "Quickshell"
        if not inside:
            lines.append(line)
    return lines

if outside_quickshell(open(sys.argv[1], encoding="utf-8").read()) != \
        outside_quickshell(open(sys.argv[2], encoding="utf-8").read()):
    fail("a disabled color.ini differs from the template outside [Quickshell]")
PYEOF

# No Spicetify config root: skip as success, log the skip, write nothing.
SP_NONE="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-spicetify-XXXXXX")"
if ! HOME="$SP_NONE" XDG_CONFIG_HOME="$SP_NONE" sh "$RENDER" "$RENDER_PALETTE" \
    "spicetify" 2>"$SP_NONE/log"; then
    fail "an absent Spicetify config root failed the render"
fi
grep -q 'spicetify: not installed' "$SP_NONE/log" \
    || fail "an absent Spicetify config root was not logged"
test ! -e "$SP_NONE/spicetify" \
    || fail "the renderer created a Spicetify root that was not installed"

rm -rf "$RENDER_HOME" "$RENDER_HOME2" "$RENDER_HOME3" "$RENDER_HOME3B" "$RENDER_HOME4" "$RENDER_HOME5" "$RENDER_HOME6" "$RENDER_HOME7" "$RENDER_OFF" "$RENDER_OFF1" "$RENDER_FUTURE" "$RENDER_BAD" "$RENDER_BRACE" "$RENDER_TMP" "$RENDER_STUB" "$RENDER_VENCORD" "$RENDER_VENCORD_LIGHT" "$RENDER_VOFF" "$RENDER_NOVENCORD" "$RENDER_FIREFOX" "$SP_HOME" "$SP_OFF" "$SP_NONE"

# --- 18. dashboard Theme block: live palette, name, settings target ---
# The block is the switcher's second home: a palette strip bound to the mapped
# roles, the active theme's display name, and a click that opens the Settings
# Theme section through the dashboard tab. The empty
# wallpaper grid is gone; ticket 08 owns the background picker.
DBLOCK="$ROOT/windows/DashboardThemeBlock.qml"
test -f "$DBLOCK" \
    || fail "windows/DashboardThemeBlock.qml is missing"
if grep -qE '\[[[:space:]]*Colors\.' "$DBLOCK"; then
    fail "DashboardThemeBlock still binds a literal swatch list"
fi
grep -q 'Colors.themeSwatches' "$DBLOCK" \
    || fail "DashboardThemeBlock does not bind the shared mapped swatches"
if grep -q 'Globals.uiTitleSize' "$DBLOCK"; then
    fail "DashboardThemeBlock uses uiTitleSize, which is not a dashboard role"
fi
if grep -qi 'wallpaper' "$DBLOCK"; then
    fail "DashboardThemeBlock still renders the empty wallpaper grid"
fi
if grep -q 'MouseArea' "$DBLOCK"; then
    fail "DashboardThemeBlock rolls its own click surface; the shared Card owns the click"
fi

# --- 19. theme backgrounds: guarded listing plus per-theme apply ---
# ThemeService lists a theme's backgrounds through scripts/theme-backgrounds-scan.sh,
# which admits a file only when it is a real regular file, not a symlink, directly
# inside backgrounds/, with an allowed image extension and at most the 32 MB cap.
# The scan is a real artifact, so this gate runs it against a fixture directory;
# ThemeParsers.parseBackgroundList then names and orders the entries, and the
# awww apply rides the ticket-05 renderer path in ThemeService.
BSCAN="$ROOT/scripts/theme-backgrounds-scan.sh"
TILE="$ROOT/components/BackgroundTile.qml"
test -f "$BSCAN" \
    || fail "scripts/theme-backgrounds-scan.sh is missing"
test -f "$TILE" \
    || fail "components/BackgroundTile.qml is missing"
if grep -q 'awww' "$DBLOCK"; then
    fail "DashboardThemeBlock applies the background itself; the renderer path owns the awww call"
fi
if grep -q 'Process' "$DBLOCK"; then
    fail "DashboardThemeBlock spawns its own process; ThemeService owns the apply"
fi

BG_DIR="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-backgrounds-XXXXXX")"
mkdir -p "$BG_DIR/nested"
printf 'a' > "$BG_DIR/a.png"
printf 'b' > "$BG_DIR/b.JPG"
printf 'c' > "$BG_DIR/c.webp"
printf 'd' > "$BG_DIR/notes.txt"
ln -s "$BG_DIR/a.png" "$BG_DIR/link.png"
ln -s "$BG_DIR/nested" "$BG_DIR/linkdir.png"
printf 'e' > "$BG_DIR/nested/deep.png"
printf 'f' > "$BG_DIR/big.png"
truncate -s 33554433 "$BG_DIR/big.png"
printf 'g' > "$BG_DIR/x..png"
printf 'h' > "$BG_DIR/pipe|name.png"
bg_out="$(sh "$BSCAN" "$BG_DIR" 33554432 | LC_ALL=C sort)"
bg_want="$(printf 'a.png\nb.JPG\nc.webp\n')"
test "$bg_out" = "$bg_want" \
    || fail "background scan listed the wrong files: got [$bg_out] want [$bg_want]"
BG_LINK="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-backgrounds-XXXXXX")"
ln -s "$BG_DIR" "$BG_LINK/backgrounds"
bg_link_out="$(sh "$BSCAN" "$BG_LINK/backgrounds" 33554432)"
test -z "$bg_link_out" \
    || fail "background scan followed a symlinked backgrounds directory"
rm -rf "$BG_DIR" "$BG_LINK"

node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
// ThemeParsers.backgroundMaxBytes, encodePath, and parseBackgroundList: the scan
// output is one file name per line; a line is kept only when it is a bare
// allowed-extension image name, resolved under the backgrounds directory, and
// the list sorts by name so the picker order is stable. The url is the path
// percent-encoded per segment, so a name holding # or ? cannot be read as a URL
// fragment or query by the thumbnail.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const tp = qmljs.load(process.argv[3]);
const list = (output, dir) => tp.parseBackgroundList(output, dir);
const names = (output, dir) => list(output, dir).map(e => e.name);
check('backgrounds/max-bytes', tp.backgroundMaxBytes(), 33554432);
check('backgrounds/names', names('b.png\na.JPG\nnotes.txt\nbig.webp\n', '/bg'), ['a.JPG', 'b.png', 'big.webp']);
check('backgrounds/order-stable', names('z.png\na.png\nm.png', '/bg'), ['a.png', 'm.png', 'z.png']);
check('backgrounds/path', list('a.png\n', '/bg')[0].path, '/bg/a.png');
check('backgrounds/empty-dir', list('a.png\n', '')[0].path, 'a.png');
check('backgrounds/url-encoded', list('a#b.png\n', '/bg')[0].url, 'file:///bg/a%23b.png');
check('backgrounds/url-space', list('a b.png\n', '/bg')[0].url, 'file:///bg/a%20b.png');
check('backgrounds/drop-extension', names('a.gif\nb.PNG\n', '/bg'), ['b.PNG']);
check('backgrounds/drop-path', list('a/b.png\n', '/bg'), []);
check('backgrounds/drop-dotdot', list('..\n.\n', '/bg'), []);
check('backgrounds/drop-pipe', list('a|b.png\n', '/bg'), []);
check('backgrounds/drop-control', list('a\tb.png\n', '/bg'), []);
check('backgrounds/drop-hidden', list('.hidden.png\n', '/bg'), []);
check('backgrounds/empty', list('', '/bg'), []);
check('backgrounds/non-string', list(null, '/bg'), []);
NODEEOF

# --- 20. fonts: one picker per role, one service, persisted ---
FONTSVC="$ROOT/services/FontService.qml"
FONTVIEW="$ROOT/windows/FontsSettingsView.qml"
FONTROW="$ROOT/components/FontPickerRow.qml"

# FontService owns enumeration, role mapping, and persistence; its setters
# write the shared Globals families every Text binds to, so a pick repaints
# the whole shell with no restart.
test -f "$FONTSVC" \
    || fail "services/FontService.qml is missing"
grep -q '^singleton FontService 1.0 FontService.qml' "$ROOT/services/qmldir" \
    || fail "FontService is not registered in services/qmldir"
grep -q 'name: "font-settings"' "$FONTSVC" \
    || fail "FontService does not persist to the font-settings state file"

# One picker row renders every role, so Change, Search, and No match cannot
# drift between Interface, Bar, and Icons.
test -f "$FONTROW" \
    || fail "components/FontPickerRow.qml is missing"

test -f "$FONTVIEW" \
    || fail "windows/FontsSettingsView.qml is missing"
grep -q 'FontsSettingsView' "$SCENTER" \
    || fail "SettingsView does not compose the Fonts section"
grep -qF 'key: "fonts"' "$SSVC" \
    || fail "SettingsService has no fonts section"

if grep -qnE '#[0-9a-fA-F]{3,8}' "$FONTVIEW" "$FONTROW"; then
    fail "fonts settings surface carries raw hex; palette tokens only"
fi

python3 - <<'EOF'
import json
import sys

def check(name, got, want):
    if got != want:
        print(f"panel-logic FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)

# Mirror of FontPickerRow.filtered: case-insensitive substring match, cap 40,
# empty query shows the first page.
def filter_fonts(families, query, cap=40):
    needle = query.strip().lower()
    out = []
    for family in families:
        if len(out) >= cap:
            break
        if needle == "" or needle in family.lower():
            out.append(family)
    return out

check("fonts/filter-empty-caps", filter_fonts([f"F{i}" for i in range(50)], ""), [f"F{i}" for i in range(40)])
check("fonts/filter-match", filter_fonts(["Geist", "Iosevka", "GeistMono"], "geist"), ["Geist", "GeistMono"])
check("fonts/filter-none", filter_fonts(["Geist"], "nope"), [])
EOF

# --- 21. cava restart backoff: exponential, capped, crash-only ---
# restartDelayMs doubles per attempt and clamps at cavaRestartMaxMs; a missing
# cava exits 0 and never enters the loop, and an intentional restartAnalyser
# stop is excluded from the backoff counter so it cannot inflate the delay.
CAVALOGIC="$ROOT/services/CavaLogic.js"
CAVASVC="$ROOT/services/CavaService.qml"

grep -q 'import "CavaLogic.js" as CavaLogic' "$CAVASVC" \
    || fail "CavaService does not import CavaLogic.js"
if grep -q 'interval: 1500' "$CAVASVC"; then
    fail "CavaService still hardcodes the 1500ms restart interval"
fi
# The intentional-exit branch must clear the flag and return before the backoff
# scheduling, so a deliberate restart never enters the crash timer. Extract the
# handler body by indentation instead of a fixed -A count.
onexit_body="$(awk '/^        onExited: exitCode =>/,/^        }$/' "$CAVASVC")"
test -n "$onexit_body" || fail "could not extract CavaService onExited"
intentional_branch="$(printf '%s\n' "$onexit_body" | awk '/if \(root.intentionalStop\)/,/^            }$/')"
printf '%s\n' "$intentional_branch" | grep -q 'root.intentionalStop = false' \
    || fail "onExited intentional branch does not clear the flag"
printf '%s\n' "$intentional_branch" | grep -q 'return;' \
    || fail "onExited intentional branch does not return before the backoff"
if printf '%s\n' "$intentional_branch" | grep -q 'idCavaRestartTimer'; then
    fail "onExited intentional branch schedules the restart timer"
fi
# restartAnalyser's deferred block must set running=true with no !running guard:
# under Quickshell 0.3.2 running=false only SIGTERMs, so the pointer is still
# alive when the deferred block runs and a guard would skip the replacement.
restart_body="$(awk '/^    function restartAnalyser/,/^    }$/' "$CAVASVC")"
test -n "$restart_body" || fail "could not extract CavaService restartAnalyser"
deferred="$(printf '%s\n' "$restart_body" | awk '/Qt\.callLater/,/^        }\);$/')"
printf '%s\n' "$deferred" | grep -q 'idCavaProcess.running = true' \
    || fail "restartAnalyser does not relaunch cava after the stop"
if printf '%s\n' "$deferred" | grep -q '!idCavaProcess.running'; then
    fail "restartAnalyser guards the relaunch on !running; it skips while the old process is alive"
fi

node - "$ROOT/tests/qmljs.js" "$CAVALOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panel-logic');
const cl = qmljs.load(process.argv[3]);

const BASE = 1500;
const MAX = 30000;
const want = [1500, 3000, 6000, 12000, 24000, 30000, 30000];
for (let i = 0; i < want.length; i++)
    check('cava/delay-' + i, cl.restartDelayMs(i, BASE, MAX), want[i]);

check('cava/negative', cl.restartDelayMs(-1, BASE, MAX), 1500);
check('cava/nan', cl.restartDelayMs(NaN, BASE, MAX), 1500);
check('cava/non-integer-floor', cl.restartDelayMs(3.9, BASE, MAX), 12000);
check('cava/huge', cl.restartDelayMs(1000, BASE, MAX), 30000);
NODEEOF

# --- 22. bar anchor + the PanelTrigger seam ---
# BarAnchor owns the registered trigger once per panel service; each bar module
# composes one PanelTrigger, a non-visual QtObject that registers its trigger
# while active, answers the anchor's toggleRequested only then, and dispatches
# through Panels.toggleAt. The IPC toggles report a miss when the trigger module
# is hidden.
BARANCHOR="$ROOT/services/BarAnchor.qml"
test -f "$BARANCHOR" \
    || fail "services/BarAnchor.qml is missing"
grep -q '^BarAnchor 1.0 BarAnchor.qml' "$ROOT/services/qmldir" \
    || fail "BarAnchor is not registered as a non-singleton in services/qmldir"

# PanelTrigger is the single bar-trigger adapter. It must be a bare QtObject:
# the bar modules are ModuleBox layouts, and an Item child would take layout
# space in the row (a QtObject in `data` is inert).
TRIGGER="$ROOT/services/PanelTrigger.qml"
test -f "$TRIGGER" \
    || fail "services/PanelTrigger.qml is missing"
grep -q '^PanelTrigger 1.0 PanelTrigger.qml' "$ROOT/services/qmldir" \
    || fail "PanelTrigger is not registered as a non-singleton in services/qmldir"
grep -q '^QtObject {' "$TRIGGER" \
    || fail "PanelTrigger is not a bare QtObject"

# The dispatch now lives in PanelTrigger: no module re-implements it, keeps its
# own barAnchor wiring, or handles the anchor signal itself.
test -z "$(grep -rn 'Panels.toggleAt' "$ROOT/modules" || true)" \
    || fail "a module still calls Panels.toggleAt directly"
for mod in Clock Notifications PowerMenu Cava; do
    grep -qE 'toggleAtBar|syncAnchor|onToggleRequested|target: .*barAnchor' "$ROOT/modules/$mod.qml" \
        && fail "$mod still carries its own bar-anchor adapter"
    grep -q 'PanelTrigger {' "$ROOT/modules/$mod.qml" \
        || fail "$mod does not compose a PanelTrigger"
done

# Every bar panel service composes one anchor and exposes it as barAnchor (cava
# gains one so its IPC target can land the panel under the module).
for svc in PowerService CalendarService NotificationServer CavaService; do
    grep -q 'BarAnchor {' "$ROOT/services/$svc.qml" \
        || fail "$svc does not compose a BarAnchor"
    grep -q 'readonly property BarAnchor barAnchor: idBarAnchor' "$ROOT/services/$svc.qml" \
        || fail "$svc does not expose barAnchor"
done

# --- 23. IPC targets: dashboard, dnd, and volume ---
# The dashboard opens on the focused screen, dnd persists through the
# notifications state file, and volume reports the sink's raw percent; each
# target is a registered IpcHandler.
DASHSVC="$ROOT/services/DashboardService.qml"
NOTIFSVC="$ROOT/services/NotificationServer.qml"
AUDIOSVC="$ROOT/services/AudioService.qml"

for pair in "dashboard:$DASHSVC" "dnd:$NOTIFSVC" "volume:$AUDIOSVC"; do
    name="${pair%%:*}"
    svc="${pair##*:}"
    grep -q "target: \"$name\"" "$svc" \
        || fail "$(basename "$svc") has no IpcHandler target \"$name\""
done
grep -q 'name: "notifications"' "$NOTIFSVC" \
    || fail "NotificationServer does not persist to the notifications state file"

# --- 24. volume OSD: transient click-through layer on the focused monitor ---
# The OSD reacts to PipeWire property changes (not the volume IPC), sits
# bottom-center on the focused monitor, and never steals input. windows/ is an
# implicit module with no qmldir, so lint.sh and lint-review.sh pick the new
# file up through their tracked-plus-untracked QML glob.
OSD="$ROOT/windows/VolumeOsd.qml"
test -f "$OSD" \
    || fail "windows/VolumeOsd.qml is missing"
# PwNodeAudio.volume declares its NOTIFY as volumesChanged; binding the
# auto-named onVolumeChanged would never fire (installed 0.3.2 qmltypes).
if grep -q 'onVolumeChanged' "$OSD"; then
    fail "VolumeOsd binds onVolumeChanged, which PwNodeAudio does not emit"
fi
# The three-arm glyph rule lives once: AudioService.volumeGlyph holds it and
# both the bar module and the OSD call it, so neither re-inlines it.
AUDIOBAR="$ROOT/modules/Audio.qml"
for surface in "$AUDIOBAR" "$OSD"; do
    grep -q 'AudioService.volumeGlyph(' "$surface" \
        || fail "$(basename "$surface") does not call AudioService.volumeGlyph()"
    if grep -q 'Icons.volumeOff\|Icons.volumeMute\|Icons.volumeHigh' "$surface"; then
        fail "$(basename "$surface") re-inlines the volume glyph rule"
    fi
done
if grep -q 'isNaN(' "$AUDIOBAR"; then
    fail "the bar Audio module still hand-rolls its own NaN guard"
fi
# No literal ms/px for the window timing or canvas: every value is a token.
if grep -qE 'interval: [0-9]' "$OSD"; then
    fail "VolumeOsd hardcodes a timer interval instead of a Globals token"
fi
for prop in implicitWidth implicitHeight; do
    if grep -qE "$prop: [0-9]" "$OSD"; then
        fail "VolumeOsd hardcodes $prop instead of a Globals token"
    fi
done
test -f "$ROOT/docs/adr/0017-volume-osd.md" \
    || fail "docs/adr/0017-volume-osd.md is missing"

# --- 25. every user-scrollable view composes the shared scroll chrome ---
# Ticket 09: each Flickable/ListView/GridView/ScrollView under windows/ or
# components/ that scrolls attaches components/ScrollBar.qml through
# QtQuick Controls and mounts components/SmoothWheel.qml, so a new scrolling
# surface without them fails the gate. A deliberately inert view
# (interactive: false, the toast stack) is skipped.
test -f "$ROOT/components/ScrollBar.qml" \
    || fail "components/ScrollBar.qml is missing"
test -f "$ROOT/components/SmoothWheel.qml" \
    || fail "components/SmoothWheel.qml is missing"
# The gate is per view, not per file: a file that holds one inert view must not
# excuse its other scrollables, and one attached ScrollBar must not excuse a
# second bare view. scripts/scroll-chrome-check.py parses each declaration's own
# block, skips `interactive: false`, and requires an id, the shared ScrollBar,
# and a SmoothWheel in the same file that targets it.
python3 "$ROOT/scripts/scroll-chrome-check.py" "$ROOT" \
    || fail "a scrollable view is missing the shared ScrollBar or SmoothWheel"

# Self-test the checker: an adorned view passes, a bare second view fails.
SCROLL_FIXTURE="$(mktemp -d "${TMPDIR:-/tmp}/qs-scroll-XXXXXX")"
trap 'rm -rf "$SCROLL_FIXTURE"' EXIT
mkdir -p "$SCROLL_FIXTURE/windows"
cat >"$SCROLL_FIXTURE/windows/Good.qml" <<'QML'
import QtQuick
Item {
    Flickable {
        id: idAdorned
        interactive: contentHeight > height
        Controls.ScrollBar.vertical: ScrollBar {}
    }
    SmoothWheel {
        flickable: idAdorned
    }
}
QML
python3 "$ROOT/scripts/scroll-chrome-check.py" "$SCROLL_FIXTURE" \
    || fail "the scroll gate rejects an adorned view"
cat >>"$SCROLL_FIXTURE/windows/Good.qml" <<'QML'
Item {
    Flickable {
        id: idBare
        interactive: true
        Controls.ScrollBar.vertical: ScrollBar {}
    }
}
QML
if python3 "$ROOT/scripts/scroll-chrome-check.py" "$SCROLL_FIXTURE" >/dev/null 2>&1; then
    fail "the scroll gate passed an unadorned second Flickable"
fi
rm -rf "$SCROLL_FIXTURE"

echo "panel-logic: all ok"
