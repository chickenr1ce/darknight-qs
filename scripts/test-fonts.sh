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

# Qt lists the installed fonts once per process, so a rescan loads the files of
# families Qt does not know, and only those.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/FontLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('fonts');
const fonts = qmljs.load(process.argv[3]);

const scan = [
    'Geist\t/f/Geist.ttf', 'Noto Sans,Noto Sans Black\t/f/Noto.ttf', 'Courier\t/f/courier.otf',
    'New\t/f/New-Regular.ttf', 'New,New Light\t/f/New Light.ttf', 'New\t/f/New-Regular.ttf', ''
].join('\n');
check('scan/new-only', fonts.missingFiles(scan, ['Geist', 'Noto Sans', 'Courier [Adobe]']),
    ['/f/New Light.ttf', '/f/New-Regular.ttf']);
check('scan/empty', fonts.missingFiles('', ['Geist']), []);
check('url/escaped', fonts.fileUrl('/f/a b#1.ttf'), 'file:///f/a%20b%231.ttf');
NODEEOF

QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "SKIP: qmltestrunner not found, no icon centering test" >&2
else
    ICON_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$ROOT/tests/fixtures/icon" -input "$ROOT/tests/icon-centering.qml" >"$ICON_OUT" 2>&1; then
        # QtTest counts its own skips as a pass and prints them as `SKIP   : `.
        if grep -q '^SKIP  *: ' "$ICON_OUT"; then
            echo "SKIP: the default icon font is not installed, no icon centering test" >&2
        fi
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

# A font installed while the real FontService runs is listed and selectable.
NEW_FONT="$(grep -m1 '\.ttf$' < <(fc-list -f '%{family[0]}\t%{file}\n' 2>/dev/null) || true)"
if ! command -v qs >/dev/null 2>&1 || [ -z "$NEW_FONT" ]; then
    echo "SKIP: qs or a .ttf font not found, no FontService test" >&2
else
    FS_DIR="$(mktemp -d)"
    trap 'rm -rf "${FS_DIR:?}"' EXIT
    mkdir "$FS_DIR/shell" "$FS_DIR/fonts" "$FS_DIR/home"
    mkdir -m 700 "$FS_DIR/run"
    # fontconfig misses a font added in the same second as its last scan.
    touch -d '1 minute ago' "$FS_DIR/fonts"
    cp -R "$ROOT/services" "$ROOT/config" "$ROOT/components" "$FS_DIR/shell/"
    cp "$ROOT/tests/fixtures/font-service/shell.qml" "$FS_DIR/shell/"
    printf '<fontconfig><dir>%s</dir><cachedir>%s</cachedir></fontconfig>\n' \
        "$FS_DIR/fonts" "$FS_DIR/home/fontconfig" > "$FS_DIR/fonts.conf"
    FS_OUT="$(env -u WAYLAND_DISPLAY -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen \
        XDG_RUNTIME_DIR="$FS_DIR/run" XDG_STATE_HOME="$FS_DIR/home" XDG_CACHE_HOME="$FS_DIR/home" XDG_CONFIG_HOME="$FS_DIR/home" \
        FONTCONFIG_FILE="$FS_DIR/fonts.conf" FONT_DIR="$FS_DIR/fonts" \
        FONT_FAMILY="${NEW_FONT%%$'\t'*}" FONT_FILE="${NEW_FONT#*$'\t'}" \
        timeout --foreground 25 qs -p "$FS_DIR/shell" --no-color 2>&1 || true)"
    if grep -q 'font service FAIL' <<<"$FS_OUT" || ! grep -q 'font service done' <<<"$FS_OUT"; then
        echo "$FS_OUT" >&2
        fail "the FontService test failed"
    fi
fi

echo "fonts: all ok"
