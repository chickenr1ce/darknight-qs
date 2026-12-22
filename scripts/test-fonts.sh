#!/usr/bin/env bash
# Headless gate for fonts: one picker per role, one FontService, persisted.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "fonts FAIL: $*" >&2; exit 1; }

SCENTER="$ROOT/windows/SettingsView.qml"

# --- 20. fonts: one picker per role, one service, persisted ---
FONTSVC="$ROOT/services/FontService.qml"
FONTVIEW="$ROOT/windows/FontsSettingsView.qml"
FONTROW="$ROOT/components/SearchPickerRow.qml"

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
    || fail "components/SearchPickerRow.qml is missing"

test -f "$FONTVIEW" \
    || fail "windows/FontsSettingsView.qml is missing"
grep -q 'FontsSettingsView' "$SCENTER" \
    || fail "SettingsView does not compose the Fonts section"
grep -qF 'key: "fonts"' "$FONTVIEW" \
    || fail "FontsSettingsView does not declare the fonts section"

if grep -qnE '#[0-9a-fA-F]{3,8}' "$FONTVIEW" "$FONTROW"; then
    fail "fonts settings surface carries raw hex; palette tokens only"
fi

node - "$ROOT/tests/qmljs.js" "$ROOT/components/SearchPickerLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('fonts');
const picker = qmljs.load(process.argv[3]);

const many = Array.from({ length: 50 }, (_, i) => 'F' + i);
check('filter/empty-caps', picker.filter(many, '', 40), many.slice(0, 40));
check('filter/match', picker.filter(['Geist', 'Iosevka', 'GeistMono'], ' geist ', 40), ['Geist', 'GeistMono']);
check('filter/none', picker.filter(['Geist'], 'nope', 40), []);
check('filter/match-caps', picker.filter(many, 'f', 3), ['F0', 'F1', 'F2']);
// Best first: last word, then start of text, then start of a word, then inside.
check('filter/rank', picker.filter(['Belarusian', 'My usual', 'US thing', 'English (US) · us'], 'us', 40),
    ['English (US) · us', 'US thing', 'My usual', 'Belarusian']);
check('filter/regex-text', picker.filter(['a (b)', 'ab'], '(b', 40), ['a (b)']);
NODEEOF

QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "fonts: qmltestrunner not found, skipping the icon centering test" >&2
else
    ICON_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$ROOT/tests/fixtures/icon" -input "$ROOT/tests/icon-centering.qml" >"$ICON_OUT" 2>&1; then
        rm -f "$ICON_OUT"
    else
        cat "$ICON_OUT" >&2
        rm -f "$ICON_OUT"
        fail "the icon centering test failed"
    fi
fi

if [ -x "$QMLTESTRUNNER" ]; then
    PICKER_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$ROOT/tests/fixtures/search-picker" -input "$ROOT/tests/search-picker.qml" >"$PICKER_OUT" 2>&1; then
        rm -f "$PICKER_OUT"
    else
        cat "$PICKER_OUT" >&2
        rm -f "$PICKER_OUT"
        fail "the search picker test failed"
    fi
fi

echo "fonts: all ok"
