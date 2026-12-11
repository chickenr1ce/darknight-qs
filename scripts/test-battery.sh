#!/usr/bin/env bash
# Headless gate for the battery module.
#   1. structure: the service is registered, gated on the display device, the
#      panel joins the one-panel registry, the module and panel are mounted, and
#      charge_types is written through a Process, never a FileView;
#   2. node runs of the shipped BatteryLogic.js through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "battery FAIL: $*" >&2; exit 1; }

SERVICE="$ROOT/services/BatteryService.qml"
LOGIC="$ROOT/services/BatteryLogic.js"

# --- 1. structure ---
grep -q '^singleton BatteryService 1.0 BatteryService.qml' "$ROOT/services/qmldir" \
    || fail "BatteryService is not registered in services/qmldir"
grep -q 'BatteryService.panelState' "$ROOT/services/Panels.qml" \
    || fail "Panels does not hold BatteryService.panelState"
grep -q 'available: BatteryService.available' "$ROOT/services/BarVisibilityService.qml" \
    || fail "the battery entry is not gated on BatteryService.available"
grep -q 'key: "battery"' "$ROOT/shell.qml" \
    || fail "shell.qml has no battery BarSlot"
grep -q 'BatteryCenter {}' "$ROOT/shell.qml" \
    || fail "shell.qml does not mount BatteryCenter"
grep -q '"audio", "battery"' "$ROOT/services/BarLayoutService.qml" \
    || fail "battery is missing from the default right order"
grep -q 'readonly property string battery:' "$ROOT/config/Icons.qml" \
    || fail "Icons.battery is missing"
grep -q 'UPower.displayDevice' "$SERVICE" \
    || fail "BatteryService does not use UPower.displayDevice"
grep -q 'PowerProfiles.profile' "$SERVICE" \
    || fail "BatteryService does not bind PowerProfiles.profile"
grep -q 'target: "battery"' "$SERVICE" \
    || fail "BatteryService has no battery IpcHandler"
grep -q 'CoalescedRun' "$SERVICE" \
    || fail "charge_types writes are not serialized through CoalescedRun"
grep -q 'printf %s' "$SERVICE" \
    || fail "charge_types is not written through a shell redirect"
grep -q 'brightnessPollMs' "$SERVICE" \
    || fail "BatteryService does not poll with a Globals interval"
if grep -q 'setText\|setData' "$SERVICE"; then
    fail "BatteryService writes through FileView (sysfs rejects atomic rename)"
fi
grep -q 'BatteryService.chargeWritable' "$ROOT/windows/BatteryCenter.qml" \
    || fail "BatteryCenter does not disable the toggle when charge_types is read-only"
test -f "$ROOT/docs/user/battery.md" || fail "docs/user/battery.md is missing"
grep -q '90-battery-charge-types.rules' "$ROOT/docs/user/battery.md" \
    || fail "docs/user/battery.md lacks the udev rule"

# --- 2. logic ---
node - "$ROOT/tests/qmljs.js" "$LOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('battery');
const b = qmljs.load(process.argv[3]);

// State kinds from the UPowerDeviceState enum.
check('state/unknown', b.stateKind(0), 'unknown');
check('state/charging', b.stateKind(1), 'charging');
check('state/discharging', b.stateKind(2), 'discharging');
check('state/empty', b.stateKind(3), 'empty');
check('state/full', b.stateKind(4), 'full');
check('state/pending-charge', b.stateKind(5), 'idle');
check('state/pending-discharge', b.stateKind(6), 'discharging');
check('state/out-of-range', b.stateKind(9), 'unknown');

// Percent from the 0-1 fraction.
check('percent/half', b.percentOf(0.5), 50);
check('percent/rounds', b.percentOf(0.676), 68);
check('percent/clamp-high', b.percentOf(1.4), 100);
check('percent/clamp-low', b.percentOf(-1), 0);
check('percent/nan', b.percentOf(undefined), 0);

// Glyph buckets.
check('glyph/critical', b.glyphKey(5, false), 'batteryAlert');
check('glyph/10', b.glyphKey(10, false), 'battery10');
check('glyph/68', b.glyphKey(68, false), 'battery60');
check('glyph/99', b.glyphKey(99, false), 'battery90');
check('glyph/full', b.glyphKey(100, false), 'battery');
check('glyph/charging-low', b.glyphKey(3, true), 'batteryCharging10');
check('glyph/charging-68', b.glyphKey(68, true), 'batteryCharging60');
check('glyph/charging-full', b.glyphKey(100, true), 'batteryCharging100');

// Time selection and formatting; 0 means unknown.
check('time/discharging', b.timeSeconds('discharging', 7800, 0), 7800);
check('time/charging', b.timeSeconds('charging', 0, 1800), 1800);
check('time/full', b.timeSeconds('full', 100, 100), 0);
check('time/negative', b.timeSeconds('discharging', -5, 0), 0);
check('compact/hours', b.formatCompact(7800), '2:10');
check('compact/pads', b.formatCompact(3900), '1:05');
check('compact/minutes', b.formatCompact(2700), '0:45');
check('compact/subminute', b.formatCompact(20), '0:01');
check('compact/unknown', b.formatCompact(0), '');
check('long/hours-minutes', b.formatLong(7800), '2 h 10 min');
check('long/exact-hour', b.formatLong(7200), '2 h');
check('long/minutes', b.formatLong(2700), '45 min');
check('long/unknown', b.formatLong(0), '');
check('bar/discharging', b.barText(68, 'discharging', 7800), '68% 2:10');
check('bar/discharging-unknown', b.barText(68, 'discharging', 0), '68%');
check('bar/charging', b.barText(68, 'charging', 1800), '68%');
check('text/calculating', b.timeText('discharging', 0), 'Calculating…');
check('text/charging', b.timeText('charging', 3600), '1 h');
check('text/full-hidden', b.timeText('full', 0), '');
check('label/charging', b.timeLabel('charging'), 'Time to full');
check('label/discharging', b.timeLabel('discharging'), 'Time left');

// Rate.
check('rate/discharge', b.formatRate(-12.34), '12.3 W');
check('rate/charge', b.formatRate(64.96), '65.0 W');
check('rate/zero', b.formatRate(0), '');
check('rate/nan', b.formatRate(undefined), '');
check('tooltip/discharging', b.tooltipText(68, 'discharging', 7800, -9),
    '68% discharging\nTime left: 2 h 10 min\nDrawing 9.0 W');
check('tooltip/full', b.tooltipText(100, 'full', 0, 0), '100% fully charged');

// Profiles.
check('profile/name', [0, 1, 2, 7].map(b.profileName), ['power-saver', 'balanced', 'performance', '']);
check('profile/value', ['power-saver', 'balanced', 'performance', 'x'].map(b.profileValue), [0, 1, 2, -1]);
check('profile/label', b.profileLabel(1), 'Balanced');
check('profile/options-no-perf', b.profileOptions(false), [0, 1]);
check('profile/options-perf', b.profileOptions(true), [0, 1, 2]);

// charge_types parsing.
check('ct/standard', b.parseChargeTypes('Fast [Standard] Long_Life\n'),
    { options: ['Fast', 'Standard', 'Long_Life'], active: 'Standard' });
check('ct/fast', b.parseChargeTypes('[Fast] Standard Long_Life').active, 'Fast');
check('ct/empty', b.parseChargeTypes(''), { options: [], active: '' });
check('ct/supported', b.fastChargeSupported(b.parseChargeTypes('Fast [Standard]')), true);
check('ct/unsupported', b.fastChargeSupported(b.parseChargeTypes('[Standard] Long_Life')), false);
check('ct/on', b.fastChargeOn(b.parseChargeTypes('[Fast] Standard')), true);
check('ct/long-life-off', b.fastChargeOn(b.parseChargeTypes('Fast Standard [Long_Life]')), false);
check('ct/value-on', b.fastChargeValue(true), 'Fast');
check('ct/value-off', b.fastChargeValue(false), 'Standard');

// Probe output.
const probe = b.parseProbe('BAT0 w Fast [Standard] Long_Life\n');
check('probe/name', probe.name, 'BAT0');
check('probe/writable', probe.writable, true);
check('probe/active', probe.parsed.active, 'Standard');
check('probe/read-only', b.parseProbe('BAT1 r Fast [Standard]').writable, false);
check('probe/no-fast', b.parseProbe('BAT0 w [Standard] Long_Life').name, '');
check('probe/second-battery', b.parseProbe('BAT0 w [Standard]\nBAT1 r [Fast] Standard').name, 'BAT1');
check('probe/empty', b.parseProbe('').name, '');

// Read generations.
check('read/current', b.readIsCurrent(3, 3, false), true);
check('read/stale-after-write', b.readIsCurrent(2, 3, false), false);
check('read/while-writing', b.readIsCurrent(3, 3, true), false);

// IPC status.
check('status', JSON.parse(b.statusJson(68, 'discharging', 7800, -9.04, 1, 'Standard')),
    { percent: 68, state: 'discharging', timeSeconds: 7800, rateW: 9, profile: 'balanced', chargeType: 'Standard' });
NODEEOF

echo "battery: ok"
