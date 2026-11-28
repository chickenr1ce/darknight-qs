#!/usr/bin/env bash
# Headless gate for the Bluetooth module.
#   1. structure: the service owns the adapter, the panel joins the one-panel
#      registry, the bar module is registered, the settings view declares its section, and only
#      the service imports Quickshell.Bluetooth;
#   2. node runs of the shipped BluetoothLogic.js through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "bluetooth FAIL: $*" >&2; exit 1; }

SERVICE="$ROOT/services/BluetoothService.qml"
LOGIC="$ROOT/services/BluetoothLogic.js"

# --- 1. structure ---
grep -q '^singleton BluetoothService 1.0 BluetoothService.qml' "$ROOT/services/qmldir" \
    || fail "BluetoothService is not registered in services/qmldir"
grep -q 'BluetoothService.panelState' "$ROOT/services/Panels.qml" \
    || fail "Panels does not hold BluetoothService.panelState"
grep -q 'key: "bluetooth"' "$ROOT/services/BarVisibilityService.qml" \
    || fail "the bluetooth module is missing from BarVisibilityService.modules"
grep -q 'key: "bluetooth"' "$ROOT/windows/BluetoothSettingsView.qml" \
    || fail "BluetoothSettingsView does not declare the bluetooth section"
grep -q 'key: "bluetooth"' "$ROOT/shell.qml" \
    || fail "shell.qml has no bluetooth BarSlot"
OWNERS="$(grep -rln --include='*.qml' '^import Quickshell.Bluetooth' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" "$ROOT/components" "$ROOT/shell.qml" || true)"
test "$OWNERS" = "$SERVICE" \
    || fail "Quickshell.Bluetooth is imported outside BluetoothService: $OWNERS"
grep -q 'name: "bluetooth"' "$SERVICE" \
    || fail "BluetoothService does not persist behind the bluetooth StateFile"

# --- 2. logic ---
node - "$ROOT/tests/qmljs.js" "$LOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('bluetooth');
const bt = qmljs.load(process.argv[3]);

const dev = (over) => Object.assign({
    name: '', deviceName: '', address: '00:11:22:33:44:55', icon: '',
    paired: false, connected: false, pairing: false, batteryAvailable: false, battery: 0
}, over);

const buds = dev({ name: 'Buds', deviceName: 'Galaxy Buds', address: 'AA:00:00:00:00:01', icon: 'audio-headset', paired: true, connected: true, batteryAvailable: true, battery: 0.8 });
const keeb = dev({ name: 'keyboard', deviceName: 'K380', address: 'AA:00:00:00:00:02', icon: 'input-keyboard', paired: true });
const amp = dev({ name: 'Amp', deviceName: 'Amp', address: 'AA:00:00:00:00:03', icon: 'audio-card', paired: true, connected: true });
const tv = dev({ name: 'TV', deviceName: 'TV', address: 'AA:00:00:00:00:04', icon: 'video-display' });
const anon = dev({ name: 'AA-00-00-00-00-05', address: 'AA:00:00:00:00:05' });
const bare = dev({ name: '', address: 'AA:00:00:00:00:06' });
const all = [keeb, tv, anon, buds, null, amp, bare];

// label: alias, then hardware name, then address.
check('label/alias', bt.label(buds), 'Buds');
check('label/hardware', bt.label(dev({ deviceName: 'Pad' })), 'Pad');
check('label/address', bt.label(bare), 'AA:00:00:00:00:06');
check('label/null', bt.label(null), '');

// Nameless: BlueZ's placeholder alias is the address with dashes.
check('nameless/placeholder', bt.isNameless(anon), true);
check('nameless/empty', bt.isNameless(bare), true);
check('nameless/named', bt.isNameless(tv), false);
check('nameless/alias-only', bt.isNameless(dev({ name: 'Custom' })), false);

// Partition and order: connected first, then by label; nulls dropped.
const labels = list => list.map(d => d.address);
check('paired/order', labels(bt.pairedDevices(all)), [amp.address, buds.address, keeb.address]);
check('available/named-unpaired', labels(bt.availableDevices(all)), [tv.address]);
check('connected', labels(bt.connectedDevices(all)), [amp.address, buds.address]);
check('paired/empty', bt.pairedDevices(undefined), []);

// Identity compare keeps the Repeater models stable across property churn.
check('same/identical', bt.sameDevices([buds, keeb], [buds, keeb]), true);
check('same/reordered', bt.sameDevices([buds, keeb], [keeb, buds]), false);
check('same/length', bt.sameDevices([buds], [buds, keeb]), false);
check('same/copy', bt.sameDevices([dev({})], [dev({})]), false);
check('same/empty', bt.sameDevices(undefined, []), true);

// Battery: 0..1 to whole percent, -1 when absent.
check('battery/80', bt.batteryPercent(buds), 80);
check('battery/clamp', bt.batteryPercent(dev({ batteryAvailable: true, battery: 1.7 })), 100);
check('battery/absent', bt.batteryPercent(keeb), -1);
check('battery/nan', bt.batteryPercent(dev({ batteryAvailable: true, battery: NaN })), -1);

// Glyphs.
check('glyph/headset', bt.glyphKey(buds), 'headset');
check('glyph/keyboard', bt.glyphKey(keeb), 'keyboard');
check('glyph/speaker', bt.glyphKey(amp), 'speaker');
check('glyph/unknown', bt.glyphKey(bare), 'bluetooth');
check('bar/no-adapter', bt.barGlyphKey(false, true, 1), 'bluetoothOff');
check('bar/off', bt.barGlyphKey(true, false, 0), 'bluetoothOff');
check('bar/on', bt.barGlyphKey(true, true, 0), 'bluetooth');
check('bar/connected', bt.barGlyphKey(true, true, 2), 'bluetoothConnect');

// Bar label.
check('label/bar-none', bt.barLabel([]), '');
check('label/bar-one', bt.barLabel([buds]), 'Buds');
check('label/bar-many', bt.barLabel([amp, buds]), 'Amp +1');

// Status line.
check('status/battery', bt.statusText(buds, ''), 'Connected · 80%');
check('status/connected', bt.statusText(amp, ''), 'Connected');
check('status/paired', bt.statusText(keeb, ''), 'Not connected');
check('status/connecting', bt.statusText(keeb, 'connecting'), 'Connecting…');
check('status/disconnecting', bt.statusText(amp, 'disconnecting'), 'Disconnecting…');
check('status/pairing', bt.statusText(dev({ pairing: true }), 'connecting'), 'Pairing…');
check('status/unpaired', bt.statusText(tv, ''), 'Display');
check('kind/unknown', bt.kindText(bare), 'Device');
check('kind/controller', bt.kindText(dev({ icon: 'input-gaming' })), 'Controller');

// Row action verb.
check('action/connect', bt.actionText(keeb), 'Connect');
check('action/disconnect', bt.actionText(buds), 'Disconnect');
check('action/pair', bt.actionText(tv), 'Pair');
check('action/cancel', bt.actionText(dev({ pairing: true })), 'Cancel');

// Scan ownership: an explicit Stop always stops; Scan only claims a scan it
// starts; closing the panel stops only an owned scan.
check('scan/start', bt.scanStep(true, false, false), { discovering: true, owned: true });
check('scan/start-external', bt.scanStep(true, true, false), { discovering: null, owned: false });
check('scan/start-owned', bt.scanStep(true, true, true), { discovering: null, owned: true });
check('scan/stop-external', bt.scanStep(false, true, false), { discovering: false, owned: false });
check('scan/stop-idle', bt.scanStep(false, false, true), { discovering: null, owned: false });
check('close/owned', bt.closeStep(true, true), { discovering: false, owned: false });
check('close/external', bt.closeStep(true, false), { discovering: null, owned: false });
check('close/idle', bt.closeStep(false, true), { discovering: null, owned: false });

// Pairing follow-up: only the pending address is trusted and connected, and a
// pending pair that never started or failed is stale.
check('pending/stale-missing', bt.pendingStale(null), true);
check('pending/stale-failed', bt.pendingStale(dev({})), true);
check('pending/live-pairing', bt.pendingStale(dev({ pairing: true })), false);
check('pending/live-paired', bt.pendingStale(keeb), false);
check('finish/match', bt.pairToFinish(keeb.address, [buds, keeb]) === keeb, true);
check('finish/none', bt.pairToFinish('', [buds, keeb]), null);
check('finish/other', bt.pairToFinish(tv.address, [buds, keeb, null]), null);

// IPC power: errors first, otherwise the requested next state.
check('power/no-adapter', bt.powerStep(false, false, true), { error: 'error: no adapter', next: null });
check('power/blocked', bt.powerStep(true, true, false), { error: 'error: blocked by rfkill', next: null });
check('power/off', bt.powerStep(true, false, true), { error: '', next: false });
check('power/on', bt.powerStep(true, false, false), { error: '', next: true });

// Settings parse: default on, only a boolean overrides.
check('settings/empty', bt.parseSettings(''), { showDeviceName: true });
check('settings/off', bt.parseSettings('{"showDeviceName": false}'), { showDeviceName: false });
check('settings/wrong-type', bt.parseSettings('{"showDeviceName": "no"}'), { showDeviceName: true });
check('settings/array', bt.parseSettings('[]'), { showDeviceName: true });
NODEEOF

echo "bluetooth: ok"
