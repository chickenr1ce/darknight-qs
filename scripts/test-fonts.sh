#!/usr/bin/env bash
# Headless gate for fonts: one picker per role, one FontService, persisted.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "fonts FAIL: $*" >&2; exit 1; }

SCENTER="$ROOT/windows/SettingsView.qml"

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
grep -qF 'key: "fonts"' "$FONTVIEW" \
    || fail "FontsSettingsView does not declare the fonts section"

if grep -qnE '#[0-9a-fA-F]{3,8}' "$FONTVIEW" "$FONTROW"; then
    fail "fonts settings surface carries raw hex; palette tokens only"
fi

python3 - <<'EOF'
import json
import sys

def check(name, got, want):
    if got != want:
        print(f"fonts FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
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

echo "fonts: all ok"
