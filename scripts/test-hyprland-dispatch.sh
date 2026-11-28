#!/usr/bin/env bash
# Headless gate for the Hyprland Lua IPC payload owner (HyprlandDispatch.qml and
# HyprlandDispatchLogic.js): the payload builders run for real under node and
# structural greps pin every raw dispatch to that one module.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "hyprland-dispatch FAIL: $*" >&2; exit 1; }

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
const check = qmljs.checker('hyprland-dispatch');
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

echo "hyprland-dispatch: all ok"
