#!/usr/bin/env bash
# Headless structural gate for the panel shell: the one-panel registry, the
# monitor policy, the focus module, the notification invoke path, the
# dashboard shell, the dev probe, the shared focus grab, the panel keyboard
# policy, the bar anchor plus PanelTrigger seam, and the scroll chrome.
#
# A full QML boot needs a compositor, so this gate does not boot one. It runs:
#   1. structural assertions over the QML, so the mesh cannot silently grow
#      back (each rule lives in exactly one place);
#   2. python oracles mirroring the pure QML helpers that still live inline
#      (anchor clamp, primary monitor resolution, debounce, focus queue and
#      class matching). Each oracle cites its QML source; change the source
#      and update the mirror in the same commit;
#   3. node runs of the real MonitorLogic.js, HyprlandDispatchLogic.js and
#      PanelKeyboardLogic.js through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "panels FAIL: $*" >&2; exit 1; }

# --- 1. one-panel rule lives in services/Panels.qml only ---
# The registry holds the five services' PanelState instances and iterates
# that list: it closes every non-target entry and derives anyOpen from the
# list. A return to pairwise visibility toggles, or any module or window
# writing a panel's visibility, means the mesh is growing back.
PANELS="$ROOT/services/Panels.qml"
for entry in CalendarService NotificationServer CavaService PowerService TrayMenuService; do
    grep -qw "$entry" "$PANELS" \
        || fail "Panels does not list $entry"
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
if grep -q . < <(grep -rn --include='*.qml' -E 'panelState\.visible[[:space:]]*=' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" | grep -vE 'services/(Panels|PanelService).qml'); then
    fail "a module, window, or sibling service writes a panel's PanelState visibility directly"
fi
# The per-service debounce alias and the uncalled plain toggles stay dead.
for dead in calendarLastOutsideCloseAt centerLastOutsideCloseAt cavaLastOutsideCloseAt powerLastOutsideCloseAt dashboardLastOutsideCloseAt; do
    if grep -q . < <(grep -rn --include='*.qml' "$dead" "$ROOT/services"); then
        fail "$dead is back; PanelState owns the debounce stamp"
    fi
done
for dead in 'function toggleCalendar(' 'function toggleCenter(' 'function toggleCava(' 'function togglePower(' 'function toggleDashboard('; do
    if grep -q . < <(grep -rn --include='*.qml' "$dead" "$ROOT/services"); then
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
grep -qE 'wayland\??\.appId' "$ROOT/services/HyprlandFocus.qml" \
    || fail "HyprlandFocus class matching does not read the Wayland appId"
# A panel closing restores the previously focused window, so a focus request
# must wait for the close to finish or the restore overrides it.
grep -q 'PanelGrab.closing' "$ROOT/services/HyprlandFocus.qml" \
    || fail "HyprlandFocus does not wait for a closing panel before focusing"
grep -q 'readonly property bool closing' "$ROOT/services/PanelGrab.qml" \
    || fail "PanelGrab does not expose the closing state"
if grep -q . < <(grep -rn --include='*.qml' 'lastIpcObject' "$ROOT/modules/Tray.qml" "$ROOT/services/NotificationServer.qml" "$ROOT/windows/DashboardPlayerBlock.qml"); then
    fail "matcher logic leaked back into a call site"
fi
# A panel's settle delay is a Globals token, not a per-call literal.
grep -q 'panelSettleMs' "$ROOT/config/Globals.qml" \
    || fail "Globals has no panelSettleMs"

# --- 3b. module siblings resolve only through a self-import ---
# qmllint resolves same-directory siblings, the runtime does not when the
# directory is a qmldir module: every service file that names a sibling
# type must import qs.services, and every sibling component must be in qmldir.
for svc in CalendarService NotificationServer CavaService Panels PowerService BarVisibilityService HyprlandFocus PanelGrab; do
    grep -q '^import qs.services' "$ROOT/services/$svc.qml" \
        || fail "$svc.qml is missing its qs.services self-import"
done
grep -q '^PanelState 1.0 PanelState.qml' "$ROOT/services/qmldir" \
    || fail "PanelState is not registered in services/qmldir"
grep -q '^singleton PowerService 1.0 PowerService.qml' "$ROOT/services/qmldir" \
    || fail "PowerService is not registered in services/qmldir"

# --- 4. single invoke path for notification actions ---
for pill in components/NotificationToast.qml components/NotificationRow.qml; do
    if grep -q 'focusApp(' "$ROOT/$pill"; then
        fail "$pill calls focusApp directly instead of invokeAction"
    fi
    if grep -q '\.invoke()' "$ROOT/$pill"; then
        fail "$pill invokes the action directly instead of invokeAction"
    fi
done

# --- 6. python oracles for the pure helpers ---
python3 - <<'EOF'
import re
import sys

def check(name, got, want):
    if got != want:
        print(f"panels FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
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
# clampWorkspacesPerMonitor keep a string primary verbatim, ignore a non-string one,
# and clamp the count to 1..20. orderMonitors and firstWorkspaceFor give the primary
# the first block; modeFor, positionFor and scaleFor rebuild a disabled output's
# geometry. setEnabledSpec and setMirrorSpec take raw names plus the escaper, and
# remembered geometry (captured before mirroring) wins over parked values; without it
# a mirroring output is restored to preferred/auto. monitorEntry normalises "none" to "",
# eligibleSources and displayRowState drive the mirror menu and the last-display lock.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/MonitorLogic.js" "$ROOT/services/HyprlandDispatchLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('panels');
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
const withMirror = (m, mirrorOf) => Object.assign(norm(m), { mirrorOf: mirrorOf });
const TWO = [
    { name: 'DP-1', disabled: false, x: 0, y: 0, width: 2560, height: 1440, refreshRate: 179.96, scale: 1 },
    { name: 'DP-2', disabled: false, x: 2560, y: 100, width: 1920, height: 1080, refreshRate: 165.003, scale: 1 }
];
const ONE = [TWO[0]];
const OFF = [TWO[0], Object.assign({}, TWO[1], { disabled: true })];
const NODATA = { name: 'DP-9', disabled: false, width: 0, height: 0, refreshRate: 0, scale: 0 };
const esc = hd.escapeLua;
const REMEMBERED = { mode: '1920x1080@165', position: '2560x100', scale: 1 };
const PARKED = { mode: '3840x2160@60', position: '9999x0', scale: 2 };
const RAW = { name: 'DP-2', description: 'Panel', model: 'M1', disabled: false, mirrorOf: 'none', width: 1920, height: 1080, refreshRate: 165.003, x: 2560, y: 100, scale: 1 };

check('display/mode-rounds', ml.modeFor(TWO[0]), '2560x1440@180');
check('display/mode-disabled-kept', ml.modeFor(OFF[1]), '1920x1080@165');
check('display/mode-half-up', ml.modeFor({ width: 100, height: 50, refreshRate: 59.5 }), '100x50@60');
check('display/mode-no-geometry', ml.modeFor(NODATA), 'preferred');
check('display/position', ml.positionFor(OFF[1]), '2560x100');
check('display/position-missing', ml.positionFor(NODATA), 'auto');
check('display/scale-fallback', ml.scaleFor(NODATA), 1);
check('display/escape', hd.escapeLua('DP"1'), 'DP\\"1');
check('display/disable-spec', ml.setEnabledSpec('DP-1', norm(TWO[0]), false, true, esc, null),
      'hl.monitor({ output = "DP-1", disabled = true })');
check('display/enable-spec', ml.setEnabledSpec('DP-2', norm(OFF[1]), true, true, esc, null),
      'hl.monitor({ output = "DP-2", disabled = false, mode = "1920x1080@165", position = "2560x100", scale = 1 })');
check('display/enable-escaped', ml.setEnabledSpec('DP"2', Object.assign(norm(OFF[1]), { name: 'DP"2' }), true, true, esc, null),
      'hl.monitor({ output = "DP\\"2", disabled = false, mode = "1920x1080@165", position = "2560x100", scale = 1 })');
check('display/refuse-last', ml.setEnabledSpec('DP-1', norm(ONE[0]), false, false, esc, null), null);
check('display/refuse-noop-off', ml.setEnabledSpec('DP-2', norm(OFF[1]), false, true, esc, null), null);
check('display/refuse-noop-on', ml.setEnabledSpec('DP-1', norm(TWO[0]), true, true, esc, null), null);
check('display/refuse-unknown', ml.setEnabledSpec('HDMI-A-1', null, true, true, esc, null), null);

check('display/enable-remembered-unmirrors', ml.setEnabledSpec('DP-2', Object.assign(withMirror(OFF[1], 'DP-1'), PARKED), true, true, esc, REMEMBERED),
      'hl.monitor({ output = "DP-2", disabled = false, mirror = "none", mode = "1920x1080@165", position = "2560x100", scale = 1 })');
check('display/enable-unremembered-keeps-geometry-rule', ml.setEnabledSpec('DP-2', Object.assign(withMirror(OFF[1], 'DP-1'), PARKED), true, true, esc, null),
      'hl.monitor({ output = "DP-2", disabled = false, mode = "preferred", position = "auto", scale = 1 })');

const MIRROR = [
    { name: 'DP-1', disabled: false, mirrorOf: 'none' },
    { name: 'DP-2', disabled: false, mirrorOf: 'none' },
    { name: 'DP-3', disabled: false, mirrorOf: 'none' }
];
check('mirror/source-none', ml.mirrorSourceFor('none'), '');
check('mirror/source-missing', ml.mirrorSourceFor(undefined), '');
check('mirror/source-name', ml.mirrorSourceFor('DP-1'), 'DP-1');

check('mirror/spec', ml.setMirrorSpec('DP-2', withMirror(TWO[1], 'none'), 'DP-1', MIRROR, esc, null),
      'hl.monitor({ output = "DP-2", mirror = "DP-1", mode = "1920x1080@165", scale = 1 })');
check('mirror/spec-escaped', ml.setMirrorSpec('DP"2', withMirror(Object.assign({}, TWO[1], { name: 'DP"2' }), 'none'), 'DP"1',
      [{ name: 'DP"1', disabled: false, mirrorOf: 'none' }, { name: 'DP"2', disabled: false, mirrorOf: 'none' }], esc, null),
      'hl.monitor({ output = "DP\\"2", mirror = "DP\\"1", mode = "1920x1080@165", scale = 1 })');
check('mirror/unmirror-remembered-wins', ml.setMirrorSpec('DP-2', Object.assign(withMirror(TWO[1], 'DP-1'), PARKED), '', MIRROR, esc, REMEMBERED),
      'hl.monitor({ output = "DP-2", mirror = "none", mode = "1920x1080@165", position = "2560x100", scale = 1 })');
check('mirror/unmirror-unremembered', ml.setMirrorSpec('DP-2', Object.assign(withMirror(TWO[1], 'DP-1'), PARKED), '', MIRROR, esc, null),
      'hl.monitor({ output = "DP-2", mirror = "none", mode = "preferred", position = "auto", scale = 1 })');
check('mirror/refuse-unknown-source', ml.setMirrorSpec('DP-2', withMirror(TWO[1], 'none'), 'HDMI-A-1', MIRROR, esc, null), null);
check('mirror/refuse-self', ml.setMirrorSpec('DP-2', withMirror(TWO[1], 'none'), 'DP-2', MIRROR, esc, null), null);
check('mirror/refuse-disabled-output', ml.setMirrorSpec('DP-2', withMirror(OFF[1], 'none'), 'DP-1', MIRROR, esc, null), null);
check('mirror/refuse-disabled-source', ml.setMirrorSpec('DP-1', withMirror(TWO[0], 'none'), 'DP-2',
      [MIRROR[0], Object.assign({}, MIRROR[1], { disabled: true })], esc, null), null);
check('mirror/refuse-source-mirrors', ml.setMirrorSpec('DP-3', withMirror(MIRROR[2], 'none'), 'DP-1',
      [Object.assign({}, MIRROR[0], { mirrorOf: 'DP-2' }), MIRROR[1], MIRROR[2]], esc, null), null);
check('mirror/refuse-output-is-source', ml.setMirrorSpec('DP-1', withMirror(MIRROR[0], 'none'), 'DP-2',
      [MIRROR[0], MIRROR[1], Object.assign({}, MIRROR[2], { mirrorOf: 'DP-1' })], esc, null), null);
check('mirror/refuse-no-change', ml.setMirrorSpec('DP-2', withMirror(TWO[1], 'DP-1'), 'DP-1', MIRROR, esc, null), null);
check('mirror/refuse-unmirror-noop', ml.setMirrorSpec('DP-2', withMirror(TWO[1], 'none'), '', MIRROR, esc, null), null);

check('entry/none-normalised', ml.monitorEntry(RAW).mirrorOf, '');
check('entry/source-kept', ml.monitorEntry(Object.assign({}, RAW, { mirrorOf: 'DP-1' })).mirrorOf, 'DP-1');
// Shape captured from hyprctl 0.57.2: mirrorOf is the source's id, as a string.
const IDS = [
    { id: 0, name: 'eDP-1', mirrorOf: 'none', disabled: true },
    { id: 1, name: 'DP-5', mirrorOf: '2', disabled: false },
    { id: 2, name: 'DP-6', mirrorOf: 'none', disabled: false }
];
const IDENTRIES = ml.monitorEntries(IDS);
check('entry/id-to-name', IDENTRIES.map(entry => entry.mirrorOf), ['', 'DP-6', '']);
check('entry/list-drops-junk', ml.monitorEntries([null, {}, IDS[2]]).map(entry => entry.name), ['DP-6']);
check('entry/id-zero', ml.monitorEntry({ name: 'DP-5', mirrorOf: '0' }, IDS).mirrorOf, 'eDP-1');
check('entry/id-unknown-kept', ml.monitorEntry({ name: 'DP-5', mirrorOf: '7' }, IDS).mirrorOf, '7');
check('entry/id-source-is-locked', ml.displayRowState(IDENTRIES, 'DP-6').mirroredBy, 'DP-5');
check('entry/missing-mirror', ml.monitorEntry({ name: 'DP-2' }).mirrorOf, '');
check('entry/mode-position-scale', [ml.monitorEntry(RAW).mode, ml.monitorEntry(RAW).position, ml.monitorEntry(RAW).scale],
      ['1920x1080@165', '2560x100', 1]);
check('entry/no-name', ml.monitorEntry({ width: 1 }), null);
check('entry/null', ml.monitorEntry(null), null);

const SRC = [
    { name: 'DP-1', disabled: false, mirrorOf: 'none' },
    { name: 'DP-2', disabled: false, mirrorOf: 'DP-1' }
];
check('row/source-locked', ml.displayRowState(SRC, 'DP-1').mirroredBy, 'DP-2');
check('row/mirror-not-counted', ml.displayRowState(SRC, 'DP-1').lastDisplay, true);
check('row/mirror-not-last', ml.displayRowState(SRC, 'DP-2').lastDisplay, false);
check('row/mirror-unlocked', ml.displayRowState(SRC, 'DP-2').mirroredBy, '');
check('row/absent', ml.displayRowState(SRC, 'DP-9'), null);
check('eligible/others', ml.eligibleSources('DP-1', MIRROR), ['DP-2', 'DP-3']);
check('eligible/excludes-mirroring', ml.eligibleSources('DP-1', [MIRROR[0], MIRROR[1], Object.assign({}, MIRROR[2], { mirrorOf: 'DP-2' })]), ['DP-2']);
check('eligible/excludes-disabled', ml.eligibleSources('DP-1', OFF), []);
check('eligible/self-disabled', ml.eligibleSources('DP-2', OFF), []);
check('eligible/output-is-source', ml.eligibleSources('DP-2', [Object.assign({}, MIRROR[0], { mirrorOf: 'DP-2' }), MIRROR[1], MIRROR[2]]), []);

check('screen/focused', ml.pickScreenName('DP-2', 'DP-1', ['DP-1', 'DP-2']), 'DP-2');
check('screen/no-focus-primary', ml.pickScreenName('', 'DP-2', ['DP-1', 'DP-2']), 'DP-2');
check('screen/focused-missing-primary', ml.pickScreenName('HDMI-A-1', 'DP-1', ['DP-1', 'DP-2']), 'DP-1');
check('screen/both-missing-first', ml.pickScreenName('HDMI-A-1', 'HDMI-A-2', ['DP-1', 'DP-2']), 'DP-1');
check('screen/disconnected-primary-first', ml.pickScreenName('HDMI-A-2', 'HDMI-A-1', ['DP-1', 'DP-2']), 'DP-1');
check('screen/empty', ml.pickScreenName('DP-1', 'DP-1', []), '');
NODEEOF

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
    || fail "keyboard-opened dashboards must still slide closed (docs/dev/input-traps.md)"
grep -qF 'root.panelVisible ? Globals.dashboardCloseMs : Globals.dashboardOpenMs' "$PSHELL" \
    || fail "the dashboard slide timing is missing or no longer inverted"
grep -qF "idPanel.height * (idPanel.slides ? idPanel.reveal : (root.attachedToBar && !root.panelVisible ? 0 : 1))" "$PSHELL" \
    || fail "the input mask does not follow the slide"
grep -q 'property int dashboardOpenMs: 200' "$ROOT/config/Globals.qml" \
    || fail "Globals dashboardOpenMs is missing or no longer 200 (ADR 0005)"
grep -q 'property int dashboardCloseMs: 180' "$ROOT/config/Globals.qml" \
    || fail "Globals dashboardCloseMs is missing or no longer 180 (ADR 0005)"
grep -q 'intersection: Intersection.Combine' < <(grep -A1 'item: root.inputOverlay' "$PSHELL") \
    || fail "PanelShell does not join inputOverlay to its mask"
grep -q 'WlrLayershell.namespace: "quickshell-dashboard"' "$DCENTER" \
    || fail "the dashboard lost its own layer namespace; the Hyprland no_anim rule stops matching"
grep -q 'attachedToBar ? -Globals.panelSeamOverlap : Globals.panelTopGap' "$ROOT/components/PanelShell.qml" \
    || fail "PanelShell top margin does not branch on attachedToBar; attached underlaps the bar to hide the seam"

# Dashboard card layout follows the reference card: tab row plus block grid
# with stub content in palette tokens. Live data arrives in later tickets.
for block in DashboardWeatherBlock DashboardSystemBlock DashboardCpuBlock DashboardVolumeBlock DashboardPlayerBlock DashboardThemeBlock DashboardCardSlot DashboardPetriBlock; do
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
const check = qmljs.checker('panels');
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

# --- 22. bar anchor + the PanelTrigger seam ---
# BarAnchor owns the registered trigger once per panel service; each bar module
# gets one PanelTrigger from PanelModule, a non-visual QtObject that registers its trigger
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
    grep -q '^PanelModule {' "$ROOT/modules/$mod.qml" \
        || fail "$mod is not a PanelModule"
done
grep -q 'PanelTrigger {' "$ROOT/components/PanelModule.qml" \
    || fail "PanelModule does not compose a PanelTrigger"

# PanelService gives every bar panel service its one PanelState and BarAnchor.
for svc in AudioService BatteryService BluetoothService BrightnessService CalendarService CavaService NotificationServer PowerService WifiService; do
    grep -q '^PanelService {' "$ROOT/services/$svc.qml" \
        || fail "$svc is not a PanelService"
done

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

echo "panels: all ok"
