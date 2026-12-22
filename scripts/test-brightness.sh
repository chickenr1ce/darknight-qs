#!/usr/bin/env bash
# Headless gate for screen and keyboard brightness.
#   1. structure: the service is registered, the panel joins the one-panel
#      registry, the OSD and panel are mounted in shell.qml, and only the
#      service runs brightnessctl;
#   2. node runs of the shipped BrightnessLogic.js through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "brightness FAIL: $*" >&2; exit 1; }

SERVICE="$ROOT/services/BrightnessService.qml"
LOGIC="$ROOT/services/BrightnessLogic.js"

# --- 1. structure ---
grep -q '^singleton BrightnessService 1.0 BrightnessService.qml' "$ROOT/services/qmldir" \
    || fail "BrightnessService is not registered in services/qmldir"
grep -q 'BrightnessService.panelState' "$ROOT/services/Panels.qml" \
    || fail "Panels does not hold BrightnessService.panelState"
grep -q 'key: "brightness"' "$ROOT/services/BarVisibilityService.qml" \
    || fail "the brightness module is missing from BarVisibilityService.modules"
grep -q 'key: "brightness"' "$ROOT/shell.qml" \
    || fail "shell.qml has no brightness BarSlot"
grep -q 'BrightnessOsd {}' "$ROOT/shell.qml" \
    || fail "shell.qml does not mount BrightnessOsd"
grep -q 'BrightnessCenter {}' "$ROOT/shell.qml" \
    || fail "shell.qml does not mount BrightnessCenter"
grep -q 'readonly property string brightness:' "$ROOT/config/Icons.qml" \
    || fail "Icons.brightness is missing"
grep -q 'brightnessPollMs' "$ROOT/config/Globals.qml" \
    || fail "Globals.brightnessPollMs is missing"
grep -q 'Icons.keyboard' "$ROOT/windows/BrightnessOsd.qml" \
    || fail "the keyboard OSD does not use Icons.keyboard"
grep -q 'brightnessctl' "$SERVICE" \
    || fail "BrightnessService does not drive brightnessctl"
OWNERS="$(grep -rl 'brightnessctl' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" "$ROOT/components" "$ROOT/shell.qml" || true)"
test "$OWNERS" = "$SERVICE" \
    || fail "brightnessctl is invoked outside BrightnessService: $OWNERS"

# --- 2. logic ---
node - "$ROOT/tests/qmljs.js" "$LOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('brightness');
const br = qmljs.load(process.argv[3]);

// Discovery: first backlight and first keyboard win; junk lines are ignored.
check('discover/both', br.parseDiscovery('backlight intel_backlight\nkbd asus::kbd_backlight\n'),
    { backlight: 'intel_backlight', kbd: 'asus::kbd_backlight' });
check('discover/first-wins', br.parseDiscovery('backlight a\nbacklight b\nkbd x\nkbd y'),
    { backlight: 'a', kbd: 'x' });
check('discover/none', br.parseDiscovery(''), { backlight: '', kbd: '' });
check('discover/junk', br.parseDiscovery('backlight\nfoo bar\nbacklight  \n'), { backlight: '', kbd: '' });
check('discover/keyboard-only', br.parseDiscovery('kbd dell::kbd_backlight'), { backlight: '', kbd: 'dell::kbd_backlight' });

// Device ranking by sysfs type: raw > platform > firmware; untyped ranks last;
// ties keep the listing order.
check('rank/raw-over-firmware', br.parseDiscovery('backlight a firmware\nbacklight b raw').backlight, 'b');
check('rank/platform-over-firmware', br.parseDiscovery('backlight a firmware\nbacklight b platform').backlight, 'b');
check('rank/raw-over-platform', br.parseDiscovery('backlight a platform\nbacklight b raw\nbacklight c firmware').backlight, 'b');
check('rank/typed-over-untyped', br.parseDiscovery('backlight a\nbacklight b firmware').backlight, 'b');
check('rank/tie-keeps-first', br.parseDiscovery('backlight a raw\nbacklight b raw').backlight, 'a');
check('rank/kbd-unaffected', br.parseDiscovery('backlight a raw\nkbd k1\nkbd k2').kbd, 'k1');

// Availability: the module and card show when either device exists.
check('avail/none', br.anyDevice('', ''), false);
check('avail/screen-only', br.anyDevice('intel_backlight', ''), true);
check('avail/kbd-only', br.anyDevice('', 'dell::kbd_backlight'), true);
check('avail/both', br.anyDevice('intel_backlight', 'dell::kbd_backlight'), true);

// Level reads.
check('level/number', br.parseLevel('480\n'), 480);
check('level/negative', br.parseLevel('-3'), 0);
check('level/garbage', br.parseLevel('abc'), 0);
check('percent/half', br.percentOf(50, 100), 50);
check('percent/rounds', br.percentOf(1, 3), 33);
check('percent/no-max', br.percentOf(5, 0), 0);

// Screen percent: 1% floor, 100% ceiling, rounded input.
check('clamp/floor', br.clampPercent(0), 1);
check('clamp/negative', br.clampPercent(-20), 1);
check('clamp/ceiling', br.clampPercent(140), 100);
check('clamp/round', br.clampPercent(42.6), 43);
check('step/up', br.stepPercent(50, 1, 5), 55);
check('step/down', br.stepPercent(50, -1, 5), 45);
check('step/down-floor', br.stepPercent(3, -1, 5), 1);
check('step/up-ceiling', br.stepPercent(98, 1, 5), 100);
check('step/up-from-floor', br.stepPercent(1, 1, 5), 5);
check('step/up-snaps', br.stepPercent(16, 1, 5), 20);
check('step/down-snaps', br.stepPercent(16, -1, 5), 15);
check('step/down-to-floor', br.stepPercent(5, -1, 5), 1);
check('step-level/from-floor', br.stepLevel(655, 65535, 1, 5), 3277);
check('step-level/holds-floor', br.stepLevel(655, 65535, -1, 5), 655);
check('step-level/no-max', br.stepLevel(0, 0, 1, 5), 0);
for (const max of [3, 10, 15, 100, 255, 65535]) {
    let level = br.rawLevelForPercent(1, max);
    for (let i = 0; i < 100 && level < max; i++)
        level = br.stepLevel(level, max, 1, 5);
    check('step-level/reaches-top-' + max, level, max);
    for (let i = 0; i < 100 && level > br.rawLevelForPercent(1, max); i++)
        level = br.stepLevel(level, max, -1, 5);
    check('step-level/reaches-floor-' + max, level, br.rawLevelForPercent(1, max));
}
check('level/for-percent', br.rawLevelForPercent(50, 400), 200);
check('level/floor', br.rawLevelForPercent(0, 400), 4);

// Small max_brightness: the 1% floor must stay at raw 1, never 0.
check('level/small-floor-50', br.rawLevelForPercent(1, 50), 1);
check('level/small-floor-10', br.rawLevelForPercent(1, 10), 1);
check('level/small-full-10', br.rawLevelForPercent(100, 10), 10);
check('level/small-mid-3', br.rawLevelForPercent(50, 3), 2);
check('level/no-max', br.rawLevelForPercent(50, 0), 0);

// Keyboard levels: clamped integers, cycle wraps to off.
check('kbd/clamp-low', br.clampLevel(-2, 3), 0);
check('kbd/clamp-high', br.clampLevel(9, 3), 3);
check('kbd/step-up', br.kbdStep(1, 3, 1), 2);
check('kbd/step-down', br.kbdStep(0, 3, -1), 0);
check('kbd/step-top', br.kbdStep(3, 3, 1), 3);
check('kbd/cycle-up', br.kbdCycle(1, 3), 2);
check('kbd/cycle-wrap', br.kbdCycle(3, 3), 0);
check('kbd/cycle-zero-max', br.kbdCycle(0, 0), 0);
check('read/current', br.readIsCurrent(3, 3, false), true);
check('read/stale-after-write', br.readIsCurrent(2, 3, false), false);
check('read/while-writing', br.readIsCurrent(3, 3, true), false);
NODEEOF

echo "brightness: ok"
