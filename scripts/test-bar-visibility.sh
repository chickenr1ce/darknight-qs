#!/usr/bin/env bash
# Headless gate for bar module visibility: one persisted switch per module,
# the StateParsers visibility parser under node, and the bar margin service.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "bar-visibility FAIL: $*" >&2; exit 1; }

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

# Hardware-gated modules: availability is bound to the owning service, an
# unavailable key is never visible, setVisible keeps the saved preference of
# keys it does not touch, and the settings rail hides an unavailable toggle.
grep -q 'available: BrightnessService.available' "$BSVC" \
    || fail "brightness entry is not gated on BrightnessService.available"
grep -q 'available: WifiService.available' "$BSVC" \
    || fail "wifi entry is not gated on WifiService.available"
grep -q 'return root.isAvailable(key) && ' "$BSVC" \
    || fail "isVisible does not return false for an unavailable module"
grep -q 'BarVisibilityService.isAvailable(idModuleRow.modelData.key)' "$BVIEW" \
    || fail "LayoutSettingsView shows a toggle for an unavailable module"

test -f "$BVIEW" \
    || fail "windows/LayoutSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$BVIEW" "$BSVC"; then
    fail "bar visibility surface carries raw hex; palette tokens only"
fi

# parseVisibility oracle: default all true, only an explicit false hides,
# unknown keys ignored, malformed input falls back to defaults.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/StateParsers.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('bar-visibility');
const sp = qmljs.load(process.argv[3]);
const KEYS = ['clock', 'workspaces', 'tray', 'cava', 'media', 'audio', 'notifications', 'power'];
const all = () => ({ clock: true, workspaces: true, tray: true, cava: true, media: true, audio: true, notifications: true, power: true });
const barvis = text => sp.parseVisibility(text, KEYS);
check('barvis/default', barvis(''), all());
check('preferences/unset-is-visible', sp.visibilityPreferences(['a', 'b'], {}, {}), { a: true, b: true });
check('preferences/keeps-untouched', sp.visibilityPreferences(['a', 'b'], { a: false }, { b: false }), { a: false, b: false });
check('preferences/change-wins', sp.visibilityPreferences(['a'], { a: false }, { a: true }), { a: true });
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
const check = qmljs.checker('bar-visibility');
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

# Module key sets must agree everywhere a key is spelled: the service's
# modules, the layout default order, shell.qml's ModuleSlot keys and its slots
# list, and every moduleKey literal in modules/. isVisible warns and
# returns false for an unknown key, so a typo hides a module instead of
# failing loudly; this check is where it fails.
node - "$ROOT" <<'NODEEOF'
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const fail = msg => { console.error('bar-visibility FAIL: ' + msg); process.exit(1); };
const sorted = a => [...a].sort();
const same = (a, b) => JSON.stringify(sorted(a)) === JSON.stringify(sorted(b));

const svc = read('services/BarVisibilityService.qml');
const modulesBlock = svc.match(/readonly property var modules: \[([\s\S]*?)\n    \]/);
if (!modulesBlock) fail('cannot find the modules list in BarVisibilityService');
const modules = [...modulesBlock[1].matchAll(/key: "([^"]+)"/g)].map(m => m[1]);
if (modules.length === 0) fail('BarVisibilityService lists no modules');
if (new Set(modules).size !== modules.length) fail('BarVisibilityService modules repeat a key');

const layout = read('services/BarLayoutService.qml');
const defaults = layout.match(/left: \[([^\]]*)\],\s*right: \[([^\]]*)\]/);
if (!defaults) fail('cannot find the default order in BarLayoutService');
const layoutKeys = [...defaults[1].matchAll(/"([^"]+)"/g), ...defaults[2].matchAll(/"([^"]+)"/g)].map(m => m[1]);
if (!same(layoutKeys, modules))
    fail('BarLayoutService default order [' + sorted(layoutKeys) + '] differs from modules [' + sorted(modules) + ']');

const shell = read('shell.qml');
const slotKeys = [...shell.matchAll(/ModuleSlot \{\s*id: (\w+)\s*[\s\S]*?key: "([^"]+)"/g)].map(m => ({ id: m[1], key: m[2] }));
if (!same(slotKeys.map(s => s.key), modules))
    fail('shell.qml ModuleSlot keys [' + sorted(slotKeys.map(s => s.key)) + '] differ from modules [' + sorted(modules) + ']');
const slotsList = shell.match(/readonly property var slots: \[([^\]]*)\]/);
if (!slotsList) fail('cannot find the slots list in shell.qml');
const listed = slotsList[1].split(',').map(s => s.trim()).filter(Boolean);
if (!same(listed, slotKeys.map(s => s.id)))
    fail('shell.qml slots list [' + listed + '] differs from the ModuleSlot ids [' + slotKeys.map(s => s.id) + ']');

const used = new Set();
for (const f of fs.readdirSync(path.join(root, 'modules')).filter(n => n.endsWith('.qml'))) {
    for (const m of read('modules/' + f).matchAll(/moduleKey: "([^"]*)"/g)) {
        used.add(m[1]);
        if (!modules.includes(m[1]))
            fail('modules/' + f + ' has moduleKey "' + m[1] + '", not a BarVisibilityService module');
    }
}
for (const key of modules)
    if (!used.has(key))
        fail('module "' + key + '" has no moduleKey in modules/');
NODEEOF

echo "bar-visibility: all ok"
