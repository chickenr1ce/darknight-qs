#!/usr/bin/env bash
# Headless gate for the Wi-Fi module.
#   1. structure: the service owns the Networking import, the panel joins the
#      one-panel registry, the bar module and center are wired, and only the
#      service imports Quickshell.Networking;
#   2. node runs of the shipped WifiLogic.js through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "wifi FAIL: $*" >&2; exit 1; }

SERVICE="$ROOT/services/WifiService.qml"
LOGIC="$ROOT/services/WifiLogic.js"

# --- 1. structure ---
grep -q '^singleton WifiService 1.0 WifiService.qml' "$ROOT/services/qmldir" \
    || fail "WifiService is not registered in services/qmldir"
grep -q 'WifiService.panelState' "$ROOT/services/Panels.qml" \
    || fail "Panels does not hold WifiService.panelState"
grep -q 'key: "wifi"' "$ROOT/services/BarVisibilityService.qml" \
    || fail "the wifi module is missing from BarVisibilityService.modules"
grep -q 'key: "wifi"' "$ROOT/shell.qml" \
    || fail "shell.qml has no wifi BarSlot"
grep -q 'WifiCenter {}' "$ROOT/shell.qml" \
    || fail "shell.qml does not mount WifiCenter"
grep -q 'target: "wifi"' "$SERVICE" \
    || fail "WifiService does not expose the wifi IpcHandler"
OWNERS="$(grep -rln --include='*.qml' '^import Quickshell.Networking' "$ROOT/modules" "$ROOT/windows" "$ROOT/services" "$ROOT/components" "$ROOT/shell.qml" || true)"
test "$OWNERS" = "$SERVICE" \
    || fail "Quickshell.Networking is imported outside WifiService: $OWNERS"
if grep -n 'console\.\(log\|warn\|error\|info\|debug\)' "$ROOT/windows/WifiCenter.qml" "$SERVICE" "$ROOT/modules/Wifi.qml" "$LOGIC" >/dev/null 2>&1; then
    fail "wifi code logs through console; the PSK must never reach a log"
fi
grep -q 'connectWithPsk' "$SERVICE" \
    || fail "WifiService does not connect secured networks through connectWithPsk"
grep -q 'ScriptModel' "$ROOT/windows/WifiCenter.qml" \
    || fail "WifiCenter does not drive its list from a ScriptModel (rows would be recreated)"
grep -q 'forgetArmMs' "$ROOT/components/WifiNetworkRow.qml" \
    || fail "Forget is not a two-step armed confirm (Globals.forgetArmMs)"
grep -q 'Keys.onShortcutOverride' "$ROOT/components/WifiNetworkRow.qml" \
    || fail "the password field does not take Escape ahead of the window shortcut"

# --- 2. logic ---
node - "$ROOT/tests/qmljs.js" "$LOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('wifi');
const wl = qmljs.load(process.argv[3]);

const net = (over) => Object.assign({
    name: '', connected: false, known: false, signalStrength: 0, security: 'wpa2Psk'
}, over);

// Sort order: connected, then known, then signal, then name.
const home = net({ name: 'Home', connected: true, known: true, signalStrength: 0.4 });
const cafe = net({ name: 'Cafe', known: true, signalStrength: 0.2 });
const guest = net({ name: 'Guest', signalStrength: 0.9 });
const alpha = net({ name: 'alpha', signalStrength: 0.9 });
const beta = net({ name: 'Beta', signalStrength: 0.9 });
const weak = net({ name: 'Weak', known: true, signalStrength: 0.1 });
const order = wl.sorted([guest, weak, null, beta, cafe, home, alpha]).map(n => n.name);
check('sort/order', order, ['Home', 'Cafe', 'Weak', 'alpha', 'Beta', 'Guest']);
check('sort/empty', wl.sorted(null), []);
check('sort/no-mutation', wl.sorted([guest, home]).length, 2);

// Glyph buckets: off, disconnected, then four signal steps.
const base = { available: true, enabled: true, connected: true };
check('glyph/no-adapter', wl.glyphKey({ available: false, enabled: true, connected: true, signalStrength: 1 }), 'wifiOff');
check('glyph/radio-off', wl.glyphKey(Object.assign({}, base, { enabled: false })), 'wifiOff');
check('glyph/disconnected', wl.glyphKey(Object.assign({}, base, { connected: false, signalStrength: 1 })), 'wifiDisconnected');
check('glyph/step1-low', wl.glyphKey(Object.assign({}, base, { signalStrength: 0 })), 'wifiStrength1');
check('glyph/step1-edge', wl.glyphKey(Object.assign({}, base, { signalStrength: 0.24 })), 'wifiStrength1');
check('glyph/step2', wl.glyphKey(Object.assign({}, base, { signalStrength: 0.25 })), 'wifiStrength2');
check('glyph/step3', wl.glyphKey(Object.assign({}, base, { signalStrength: 0.5 })), 'wifiStrength3');
check('glyph/step4', wl.glyphKey(Object.assign({}, base, { signalStrength: 0.75 })), 'wifiStrength4');
check('glyph/clamp-high', wl.glyphKey(Object.assign({}, base, { signalStrength: 7 })), 'wifiStrength4');
check('glyph/nan', wl.glyphKey(Object.assign({}, base, { signalStrength: NaN })), 'wifiStrength1');
check('glyph/null', wl.glyphKey(null), 'wifiOff');
check('signal/percent', wl.signalPercent(0.555), 56);

// Failure reasons: every key gives its own line; an unknown key falls back.
const reasons = ['noSecrets', 'wifiClientDisconnected', 'wifiClientFailed', 'wifiAuthTimeout', 'wifiNetworkLost'];
const lines = reasons.map(r => wl.failureText(r));
check('failure/distinct', new Set(lines).size, reasons.length);
check('failure/unknown', wl.failureText('unknown'), 'Could not connect to this network.');
check('failure/auth-mentions-password', /password/.test(wl.failureText('wifiAuthTimeout')), true);

// Security: open types need no password; everything else does.
check('security/open', wl.isSecured('open'), false);
check('security/owe', wl.isSecured('owe'), false);
check('security/wpa2', wl.isSecured('wpa2Psk'), true);
check('security/unknown', wl.isSecured('unknown'), true);
check('security/label-wpa2', wl.securityLabel('wpa2Psk'), 'WPA2');
check('security/label-sae', wl.securityLabel('sae'), 'WPA3');
check('security/label-open', wl.securityLabel('open'), 'Open');
check('security/label-fallback', wl.securityLabel('unknown'), 'Secured');

// Bar label and status text.
check('bar/label-none', wl.barLabel(''), '');
check('bar/label', wl.barLabel('Home'), 'Home');
check('status/off', wl.statusText({ available: true, enabled: false }), 'Wi-Fi is off');
check('status/no-adapter', wl.statusText({ available: false, enabled: true }), 'No Wi-Fi adapter');
check('status/connecting', wl.statusText({ available: true, enabled: true, connecting: 'Cafe' }), 'Connecting to Cafe…');
check('status/connected', wl.statusText({ available: true, enabled: true, connected: true, ssid: 'Home', signalStrength: 0.8 }), 'Home · 80%');
check('status/idle', wl.statusText({ available: true, enabled: true, connected: false }), 'Not connected');
check('tooltip/matches-status', wl.tooltipText({ available: true, enabled: true, connected: false }), 'Not connected');

// IPC payload carries no secret field.
const payload = wl.statusPayload({ available: true, enabled: true, connected: true, ssid: 'Home', signalStrength: 0.5, networkCount: 3, psk: 'hunter2' });
check('payload/shape', payload, { available: true, enabled: true, connected: true, ssid: 'Home', signal: 50, networks: 3 });
check('payload/no-psk', JSON.stringify(payload).indexOf('hunter2'), -1);
check('payload/disconnected', wl.statusPayload({ available: true, enabled: true, connected: false, ssid: 'Home' }).ssid, '');

// List-change detection: identity and order, not names.
const a1 = net({ name: 'A' }), b1 = net({ name: 'B' }), a2 = net({ name: 'A' });
check('order/same', wl.sameOrder([a1, b1], [a1, b1]), true);
check('order/reordered', wl.sameOrder([a1, b1], [b1, a1]), false);
check('order/added', wl.sameOrder([a1], [a1, b1]), false);
check('order/removed', wl.sameOrder([a1, b1], [a1]), false);
check('order/empty', wl.sameOrder([], []), true);
check('order/null-as-empty', wl.sameOrder(null, []), true);
check('order/same-name-new-object', wl.sameOrder([a1], [a2]), false);

// Prompt decision: which network shows a PSK field, which an enterprise notice.
const psk = (over) => Object.assign({ security: 'wpa2Psk', known: false, connected: false, failedKey: '' }, over);
check('prompt/unknown-psk', wl.promptDecision(psk({})), 'password');
check('prompt/open', wl.promptDecision(psk({ security: 'open' })), 'none');
check('prompt/known-psk', wl.promptDecision(psk({ known: true })), 'none');
check('prompt/known-nosecrets', wl.promptDecision(psk({ known: true, failedKey: 'noSecrets' })), 'password');
check('prompt/known-auth-timeout', wl.promptDecision(psk({ known: true, failedKey: 'wifiAuthTimeout' })), 'none');
check('prompt/connected', wl.promptDecision(psk({ connected: true })), 'none');
check('prompt/null', wl.promptDecision(null), 'none');
check('prompt/eap', wl.promptDecision(psk({ security: 'wpaEap' })), 'enterprise');
check('prompt/eap-known', wl.promptDecision(psk({ security: 'wpa2Eap', known: true })), 'enterprise');
check('prompt/suite-b', wl.promptDecision(psk({ security: 'wpa3SuiteB192' })), 'enterprise');
check('settings/off', JSON.stringify(wl.parseSettings('{"showNameInBar":false}')), '{"showNameInBar":false}');
check('settings/mistyped', JSON.stringify(wl.parseSettings('{"showNameInBar":"no"}')), '{}');
check('settings/garbage', wl.parseSettings('not json'), null);
check('settings/array', wl.parseSettings('[]'), null);
NODEEOF

echo "wifi: ok"
