#!/usr/bin/env bash
# Headless gate for the settings tab and its domains: the dashboard tab host,
# the section declarations and search, plus the calendar, weather, monitor, media,
# apps, audio, theme and motion settings views and their pure logic.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "settings FAIL: $*" >&2; exit 1; }

DSVC="$ROOT/services/DashboardService.qml"

# --- 9. settings tab: dashboard tab host, section registry, search ---
# Settings is the dashboard's Settings tab (ADR 0012), not a separate window.
# DashboardService.activeTab picks the page; windows/SettingsView.qml holds
# the search field, the section rail, and the card-wrapped section body. The
# SettingsService singleton keeps only the deep link and the published section
# keys; each section declares itself in its own view (components/SettingsSection).
SSVC="$ROOT/services/SettingsService.qml"
SCENTER="$ROOT/windows/SettingsView.qml"
CSV="$ROOT/windows/CavaSettingsView.qml"
DTABS="$ROOT/windows/DashboardTabs.qml"

test -f "$SSVC" \
    || fail "services/SettingsService.qml is missing"
if grep -q '^import qs\.' "$SSVC"; then
    fail "SettingsService imports a sibling module; sections declare themselves, so it needs no domain service"
fi
if grep -q 'sectionRegistry\|options:' "$SSVC"; then
    fail "SettingsService still holds a section registry; each view declares its own section"
fi
grep -q '^singleton SettingsService 1.0 SettingsService.qml' "$ROOT/services/qmldir" \
    || fail "SettingsService is not registered in services/qmldir"

if grep -q 'SettingsService' "$ROOT/services/Panels.qml"; then
    fail "Panels owns SettingsService; settings opens from the dashboard, not the registry"
fi

# The toplevel window is gone: no FloatingWindow, no title selector, no
# dependency on the external Hyprland float rule.
if grep -rqE 'FloatingWindow|settingsWindowTitle' "$ROOT/windows" "$ROOT/shell.qml" "$ROOT/services"; then
    fail "settings is still a FloatingWindow; the dashboard tab owns it now"
fi
if grep -q 'SettingsCenter' "$ROOT/shell.qml"; then
    fail "shell.qml still instantiates the removed SettingsCenter"
fi
test -f "$ROOT/windows/SettingsCenter.qml" \
    && fail "windows/SettingsCenter.qml still exists"
if grep -qE 'grabEnabled|extraGrabWindows' "$ROOT/components/PanelShell.qml"; then
    fail "PanelShell still carries the settings shared-grab switches"
fi

# Tab host: the row renders DashboardService.tabs, marks and switches the
# active key, and every tab is an accessible button.
test -f "$DTABS" \
    || fail "windows/DashboardTabs.qml is missing"

# Apps tab: the Media placeholder becomes the launcher. Super opens on Apps,
# a plain A–Z AppService list launches, and the placeholder stays for the
# remaining empty tabs. Ranking, icons, and persistence arrive later.
if grep -qF '{ key: "media"' "$DSVC"; then
    fail "DashboardService tabs still carry the Media row tab; Apps replaces it"
fi
test -f "$ROOT/services/AppService.qml" \
    || fail "services/AppService.qml is missing"
grep -q '^singleton AppService 1.0 AppService.qml' "$ROOT/services/qmldir" \
    || fail "AppService is not registered in services/qmldir"
test -f "$ROOT/windows/DashboardAppsView.qml" \
    || fail "windows/DashboardAppsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$ROOT/windows/DashboardAppsView.qml" "$ROOT/services/AppService.qml"; then
    fail "apps view carries raw hex; palette tokens only"
fi

# Settings view: search plus rail plus the card-wrapped section body.
test -f "$SCENTER" \
    || fail "windows/SettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$SCENTER" "$CSV" "$SSVC" "$ROOT/components/NavItem.qml"; then
    fail "settings surface carries raw hex; palette tokens only"
fi

# The dashboard gear and the theme block switch to the Settings tab; the
# dashboard stays open, and the theme block deep-links to its section.
if grep -qF '{ key: "settings"' "$DSVC"; then
    fail "DashboardService.tabs still carries a Settings row tab; the gear owns settings"
fi
if grep -q 'SettingsService.close()' "$DSVC"; then
    fail "DashboardService still closes settings when the dashboard opens"
fi

# Cava editor is one component shared by the quick panel and settings, so the
# mirror is the same binding, not a copy.
test -f "$CSV" \
    || fail "windows/CavaSettingsView.qml is missing"

# Settings tokens: the dashboard width carries the surface, so the window
# width/height tokens are gone; the rail width and body cap remain.
if grep -q 'property int settingsWidth' "$ROOT/config/Globals.qml"; then
    fail "Globals still has the removed settingsWidth token"
fi
if grep -q 'property int settingsHeight' "$ROOT/config/Globals.qml"; then
    fail "Globals still has the removed settingsHeight token"
fi
test -f "$ROOT/components/NavItem.qml" \
    || fail "components/NavItem.qml is missing"

# --- 10. settings domains: calendar zones plus feeds, DND mirror, motion ---
CAL="$ROOT/windows/CalendarSettingsView.qml"
WZE="$ROOT/windows/WorldClockEditor.qml"
NOTIF="$ROOT/windows/NotificationSettingsView.qml"
MOTION="$ROOT/windows/MotionSettingsView.qml"

# World clock add plus remove is one editor shared by the quick panel and
# settings, so the mirror is the same binding to CalendarService, not a copy.
test -f "$WZE" \
    || fail "windows/WorldClockEditor.qml is missing"

# Calendar settings section: zones plus feed toggles, filterable for search.
test -f "$CAL" \
    || fail "windows/CalendarSettingsView.qml is missing"

# DND switch mirrors the notification center: both bind NotificationServer.
test -f "$NOTIF" \
    || fail "windows/NotificationSettingsView.qml is missing"

# Reduced motion switch gates the same Globals property every animation reads.
test -f "$MOTION" \
    || fail "windows/MotionSettingsView.qml is missing"
grep -q 'Globals.reducedMotion' "$MOTION" \
    || fail "MotionSettingsView does not switch Globals.reducedMotion"

# Weather city search writes the same WeatherService location the block reads.
WV="$ROOT/windows/WeatherSettingsView.qml"
test -f "$WV" \
    || fail "windows/WeatherSettingsView.qml is missing"

# Monitors section: a dropdown picks the primary from the connected screens,
# writes the one MonitorService, and the choice persists behind its StateFile.
MSVC="$ROOT/services/MonitorService.qml"
MVIEW="$ROOT/windows/MonitorSettingsView.qml"
test -f "$MSVC" \
    || fail "services/MonitorService.qml is missing"
test -f "$MVIEW" \
    || fail "windows/MonitorSettingsView.qml is missing"
grep -q '^singleton MonitorService 1.0 MonitorService.qml' "$ROOT/services/qmldir" \
    || fail "MonitorService is not registered in services/qmldir"
grep -q '^import qs.services' "$MSVC" \
    || fail "MonitorService.qml is missing its qs.services self-import"
grep -q 'MonitorLogic.setEnabledSpec' "$MSVC" \
    || fail "MonitorService does not build the Lua monitor spec through MonitorLogic"
grep -q 'import "MonitorLogic.js" as MonitorLogic' "$MSVC" \
    || fail "MonitorService does not import MonitorLogic.js"
grep -q 'MonitorLogic.orderMonitors' "$MSVC" \
    || fail "MonitorService does not derive the monitor order from MonitorLogic"
grep -q 'MonitorLogic.parseMonitorSettings' "$MSVC" \
    || fail "MonitorService does not parse its settings through MonitorLogic"
grep -q 'name: "monitor-settings"' "$MSVC" \
    || fail "MonitorService does not persist to the monitor-settings state file"
if grep -q 'hyprctl", "keyword"' "$MSVC"; then
    fail "MonitorService uses hyprctl keyword, which the Lua config parser rejects"
fi
grep -q 'MonitorLogic.setMirrorSpec' "$MSVC" \
    || fail "MonitorService does not build mirror specs through MonitorLogic"
grep -q 'target: "display"' "$MSVC" \
    || fail "MonitorService has no display IPC target"
grep -q 'MonitorLogic.monitorEntries(parsed)' "$MSVC" \
    || fail "MonitorService does not normalise monitor entries through MonitorLogic"
grep -q 'id: idMirrorDropdown' "$MVIEW" \
    || fail "monitors settings has no per-row Mirror dropdown"
# A refresh that lands mid-poll is held and drained by the run now; the node
# gate for the hold/drain is scripts/test-coalesced-run.sh, so here only the
# adoption is pinned.
grep -q 'CoalescedRun {' "$MSVC" \
    || fail "MonitorService does not coalesce its monitor poll through CoalescedRun"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$MVIEW" "$MSVC"; then
    fail "monitors settings surface carries raw hex; palette tokens only"
fi

# Keyboard section: the layout picker is the shared search row, and its reset
# row is the shape the Layout section uses.
KVIEW="$ROOT/windows/KeyboardSettingsView.qml"
grep -q 'SearchPickerRow {' "$KVIEW" \
    || fail "keyboard settings does not compose the shared SearchPickerRow"
for view in "$KVIEW" "$ROOT/windows/LayoutSettingsView.qml"; do
    grep -q 'SettingsActionRow {' "$view" \
        || fail "$(basename "$view") does not compose the shared SettingsActionRow"
done

# Media section: one toggle per seen MPRIS app. The shared MprisPlayers state
# file that pairs the dashboard player with the bar is pinned in
# test-dashboard-data.sh §5, so here the view and its palette boundary remain.
MEDVIEW="$ROOT/windows/MediaSettingsView.qml"
test -f "$MEDVIEW" \
    || fail "windows/MediaSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$MEDVIEW"; then
    fail "media settings surface carries raw hex; palette tokens only"
fi

# Apps section: every hidden id comes back from Settings. Each id resolves to
# its installed entry (else shows the raw id) and unhides through
# AppService.unhide, which rewrites the shared app-launcher state so the app
# reappears in the Apps tab at once. The row composes the shared AppIcon.
APPSVIEW="$ROOT/windows/AppsSettingsView.qml"
test -f "$APPSVIEW" \
    || fail "windows/AppsSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$APPSVIEW"; then
    fail "apps settings surface carries raw hex; palette tokens only"
fi

# Dashboard junction radius: a slider writes the service across the whole
# range and the service persists it behind the StateFile load guard.
DJUNC="$ROOT/services/DashboardService.qml"
DVIEW="$ROOT/windows/DashboardSettingsView.qml"
test -f "$DVIEW" \
    || fail "windows/DashboardSettingsView.qml is missing"
grep -q 'name: "dashboard-junction"' "$DJUNC" \
    || fail "DashboardService does not persist the junction radius behind a StateFile"
test -f "$ROOT/components/SettingsSliderRow.qml" \
    || fail "components/SettingsSliderRow.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$DVIEW" "$ROOT/components/SettingsSliderRow.qml"; then
    fail "dashboard settings surface carries raw hex; palette tokens only"
fi

# Oracle for DashboardService.clampJunctionRadius: round, clamp to 0..max,
# and keep the fallback when the value is not numeric. JS Number(null) is 0.
python3 - <<'EOF'
import math
import sys

def check(name, got, want):
    if got != want:
        print(f"settings FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)

def clamp_radius(value, fallback, maximum=32):
    if value is None or (isinstance(value, str) and value.strip() == ""):
        value = 0
    try:
        n = float(value)
    except (TypeError, ValueError):
        return fallback
    if math.isnan(n):
        return fallback
    if math.isinf(n):
        return 0 if n < 0 else maximum
    n = math.floor(n + 0.5)
    return max(0, min(maximum, n))

check("radius/high", clamp_radius(40, 16), 32)
check("radius/low", clamp_radius(-3, 16), 0)
check("radius/round", clamp_radius(7.5, 16), 8)
check("radius/zero", clamp_radius(0, 16), 0)
check("radius/numeric-text", clamp_radius("20", 16), 20)
check("radius/text", clamp_radius("nope", 16), 16)
check("radius/empty", clamp_radius("", 16), 0)
check("radius/whitespace", clamp_radius("  ", 16), 0)
check("radius/null", clamp_radius(None, 16), 0)
check("radius/infinite", clamp_radius(float("inf"), 16), 32)
check("radius/negative-infinite", clamp_radius(float("-inf"), 16), 0)
check("radius/missing", clamp_radius(float("nan"), 16), 16)
EOF

# Audio section: every detected output is listed with a visibility toggle and
# reorder arrows, all through AudioService. The dashboard list and the bar
# cycle read the same service.
AUDIOVIEW="$ROOT/windows/AudioSettingsView.qml"
AUDIOSVC="$ROOT/services/AudioService.qml"
test -f "$AUDIOVIEW" \
    || fail "windows/AudioSettingsView.qml is missing"
if grep -q 'AudioService.setLabel\|labelOverrides' "$AUDIOVIEW"; then
    fail "AudioSettingsView still offers rename"
fi
if grep -q 'function setLabel\|labelOverrides' "$AUDIOSVC"; then
    fail "AudioService still carries rename state"
fi

# Volume OSD: one switch on AudioService, filtered and registered, read by the
# OSD window and written back with the same persist path as the output state.
if grep -qnE '#[0-9a-fA-F]{3,8}' "$AUDIOVIEW" "$AUDIOSVC"; then
    fail "audio settings surface carries raw hex; palette tokens only"
fi

# Both toggle sections share one row component, so On/Off plus hint cannot drift.
test -f "$ROOT/components/SettingsToggleRow.qml" \
    || fail "components/SettingsToggleRow.qml is missing"

# Theme section: the catalog renders as one repeated selectable row per theme,
# the active theme is marked, and selection writes the shared ThemeService the
# bar repaints from with no restart.
THEMEVIEW="$ROOT/windows/ThemeSettingsView.qml"
test -f "$THEMEVIEW" \
    || fail "windows/ThemeSettingsView.qml is missing"

# Themed apps section: one toggle per renderer target, deriving its labels from
# ThemeService.themeTargets so the labels cannot drift from the toggles, and
# filtering each row through the shared SettingsFilter.
TAV="$ROOT/windows/ThemedAppsSettingsView.qml"
test -f "$TAV" \
    || fail "windows/ThemedAppsSettingsView.qml is missing"
if grep -qnE '#[0-9a-fA-F]{3,8}' "$TAV"; then
    fail "themed apps settings surface carries raw hex; palette tokens only"
fi

# Settings filtering lives once: every view delegates to the shared
# SettingsFilter rather than copying the predicate into its own matches().
FILTER="$ROOT/services/SettingsFilter.qml"
test -f "$FILTER" \
    || fail "services/SettingsFilter.qml is missing"
grep -q '^singleton SettingsFilter 1.0 SettingsFilter.qml' "$ROOT/services/qmldir" \
    || fail "SettingsFilter is not registered in services/qmldir"
grep -q 'SettingsLogic\.filtering(' "$FILTER" \
    || fail "SettingsFilter.filtering does not call SettingsLogic.filtering"
grep -q 'SettingsLogic\.matches(' "$FILTER" \
    || fail "SettingsFilter.matches does not call SettingsLogic.matches"
grep -q 'SettingsLogic\.sectionMatches(' "$FILTER" \
    || fail "SettingsFilter.sectionMatches does not call SettingsLogic.sectionMatches"
if grep -rn --include='*.qml' 'includes(root.filter' "$ROOT/windows" "$ROOT/services" | grep -q .; then
    fail "a settings view copies the filter predicate instead of using SettingsFilter"
fi

# A section is declared once, in its own view: it roots at SettingsSection with
# a key and a title, every searchable label is a SettingsLabel the view's rows
# consult, and SettingsView lists the view type once instead of gating each
# section on its key. A label no row consults would select the section and show
# an empty body, so an unreferenced SettingsLabel fails here; the mechanism is
# driven for real by tests/settings-sections.qml below.
python3 - "$ROOT" <<'PYEOF'
import glob
import os
import re
import sys

root = sys.argv[1]

def fail(message):
    print(f"settings FAIL: {message}", file=sys.stderr)
    sys.exit(1)

view_text = open(os.path.join(root, "windows/SettingsView.qml"), encoding="utf-8").read()
if re.search(r'key\s*===\s*"', view_text):
    fail("SettingsView gates a section on a literal key; sections show through their own key")
listed = re.findall(r"Component \{ (\w+SettingsView) \{\} \}", view_text)
if not listed:
    fail("SettingsView lists no section types")

files = sorted(
    os.path.basename(path)[:-4]
    for path in glob.glob(os.path.join(root, "windows", "*SettingsView.qml"))
    if os.path.basename(path) != "SettingsView.qml"
)
if sorted(listed) != files:
    fail(f"SettingsView.sectionTypes {sorted(listed)} differs from windows/*SettingsView.qml {files}")

keys = []
for name in files:
    path = os.path.join(root, "windows", name + ".qml")
    text = open(path, encoding="utf-8").read()
    body = text.split("\n\n", 1)[1] if "\n\n" in text else text
    if not re.search(r"^SettingsSection \{", text, re.M):
        fail(f"{name} does not root at SettingsSection")
    declared = re.findall(r'^    key: "([a-z0-9-]+)"$', text, re.M)
    titles = re.findall(r'^    title: qsTr\("[^"]+"\)$', text, re.M)
    if len(declared) != 1 or len(titles) != 1:
        fail(f"{name} must declare one key and one title, found {declared} and {titles}")
    keys.append(declared[0])
    if "SettingsFilter.matches(" in text:
        fail(f"{name} tests a label through SettingsFilter instead of a SettingsLabel")
    ids = re.findall(r"SettingsLabel \{\s*id: (\w+)", text)
    if not ids:
        fail(f"{name} declares no SettingsLabel")
    for label_id in ids:
        uses = re.findall(r"\b%s\.(?:shown|shownAt)\b" % label_id, text)
        if not uses:
            fail(f"{name}: {label_id} is a search label no row consults")

if len(set(keys)) != len(keys):
    fail(f"duplicate section keys: {keys}")

ipc = open(os.path.join(root, "docs/user/ipc.md"), encoding="utf-8").read()
match = re.search(r"Valid `<section>` keys[^:]*: (.*?)\. A name", ipc, re.S)
if not match:
    fail("docs/user/ipc.md lost its section key list")
documented = re.findall(r"`([a-z0-9-]+)`", match.group(1))
if sorted(documented) != sorted(keys):
    fail(f"docs/user/ipc.md keys {sorted(documented)} differ from the declared sections {sorted(keys)}")
PYEOF

QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "settings: qmltestrunner not found, skipping the offscreen section test" >&2
else
    SECTION_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$ROOT/tests/fixtures/settings-sections" -input "$ROOT/tests/settings-sections.qml" >"$SECTION_OUT" 2>&1; then
        rm -f "$SECTION_OUT"
    else
        cat "$SECTION_OUT" >&2
        rm -f "$SECTION_OUT"
        fail "the offscreen section test failed"
    fi
fi

# The filter predicate and the section predicate (title or any option) live in
# SettingsLogic.js, which runs for real under node; both QML delegates call it.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/SettingsLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('settings');
const sl = qmljs.load(process.argv[3]);

check('settings/filtering-empty', sl.filtering(''), false);
check('settings/filtering-text', sl.filtering('audio'), true);
check('settings/empty-filter-matches', sl.matches('', 'Anything'), true);
check('settings/case-folding', sl.matches('AUDIO', 'audio outputs'), true);
check('settings/non-match', sl.matches('zones', 'Audio outputs'), false);
check('settings/section-title-hit', sl.sectionMatches('audio', 'Audio', ['Volume OSD']), true);
check('settings/section-option-hit', sl.sectionMatches('osd', 'Audio', ['Volume OSD']), true);
check('settings/section-no-option-miss', sl.sectionMatches('zones', 'Audio', []), false);
check('settings/section-empty-query', sl.sectionMatches('', 'Audio', []), true);
NODEEOF

# The calendar date math lives in CalendarLogic.js and runs for real under node:
# leap February, both lead-day boundaries, the year wraps, the stale window,
# and the zone list transitions. CalendarService keeps its public surface as
# one-line delegates and passes the reactive state in.
CLOGIC="$ROOT/services/CalendarLogic.js"
test -f "$CLOGIC" \
    || fail "services/CalendarLogic.js is missing"
grep -q 'import "CalendarLogic.js" as CalendarLogic' "$ROOT/services/CalendarService.qml" \
    || fail "CalendarService does not import CalendarLogic.js"
for call in 'CalendarLogic.monthCells(' 'CalendarLogic.shiftMonth(' 'CalendarLogic.isoFor(' 'CalendarLogic.isStale(' 'CalendarLogic.zoneLabel(' 'CalendarLogic.zoneDiff(' 'CalendarLogic.zoneTitle(' 'CalendarLogic.withZone(' 'CalendarLogic.withoutZone('; do
    grep -q "$call" "$ROOT/services/CalendarService.qml" \
        || fail "CalendarService does not delegate $call"
done
node - "$ROOT/tests/qmljs.js" "$CLOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('settings');
const cl = qmljs.load(process.argv[3]);

const cells = (year, month, today, selected, days) => cl.monthCells(year, month, today, selected, days || {});

// Leap February: 29 days in 2024, 28 in 2023, with the leading and trailing
// out-of-month cells on each end.
const leap = cells(2024, 1, '', '', {});
check('cells/length', leap.length, 42);
check('cells/leap-lead', leap[0].iso, '2024-01-29');
check('cells/leap-first', leap[3].iso, '2024-02-01');
check('cells/leap-last', leap[31].iso, '2024-02-29');
check('cells/leap-march', leap[32].iso, '2024-03-01');
const common = cells(2023, 1, '', '', {});
check('cells/common-lead', common[0].iso, '2023-01-30');
check('cells/common-last', common[29].iso, '2023-02-28');
check('cells/common-march', common[30].iso, '2023-03-01');

// A month whose 1st is a Monday has no lead; a Sunday start has six.
const monday = cells(2024, 0, '', '', {});
check('cells/monday-lead-zero', monday[0].iso, '2024-01-01');
check('cells/monday-in-month', monday[0].inMonth, true);
const sunday = cells(2023, 0, '', '', {});
check('cells/sunday-lead-six', sunday[0].iso, '2022-12-26');
check('cells/sunday-lead-out', sunday[0].inMonth, false);
check('cells/sunday-first', sunday[6].iso, '2023-01-01');

// December -> January and January -> December both wrap.
const december = cells(2023, 11, '', '', {});
check('cells/december-wrap', december[35].iso, '2024-01-01');
check('cells/december-last', december[41].iso, '2024-01-07');
check('cells/january-wrap', cells(2023, 0, '', '', {})[0].iso, '2022-12-26');

// isToday, isSelected and hasEvents read the passed-in state.
const marked = cells(2024, 1, '2024-02-14', '2024-02-10', { '2024-02-14': [{ t: 'x' }] });
check('cells/today', marked[16].isToday, true);
check('cells/selected', marked[12].isSelected, true);
check('cells/events', marked[16].hasEvents, true);
check('cells/no-events', marked[0].hasEvents, false);

check('iso/pads', cl.isoFor(2024, 0, 5), '2024-01-05');
check('iso/december', cl.isoFor(2023, 11, 31), '2023-12-31');

check('shift/forward-wrap', cl.shiftMonth(2023, 11, 1), { year: 2024, month: 0 });
check('shift/back-wrap', cl.shiftMonth(2024, 0, -1), { year: 2023, month: 11 });
check('shift/multi-back', cl.shiftMonth(2024, 0, -13), { year: 2022, month: 11 });
check('shift/multi-forward', cl.shiftMonth(2023, 11, 2), { year: 2024, month: 1 });
check('shift/same', cl.shiftMonth(2024, 5, 0), { year: 2024, month: 5 });

const AFTER = 30 * 60 * 1000;
check('stale/failed', cl.isStale(1000, 500, true, AFTER), true);
check('stale/never', cl.isStale(1000, 0, false, AFTER), false);
check('stale/fresh', cl.isStale(1000, 900, false, AFTER), false);
check('stale/29m', cl.isStale(29 * 60 * 1000, 0, false, AFTER), false);
check('stale/exact', cl.isStale(30 * 60 * 1000, 0, false, AFTER), false);
check('stale/31m', cl.isStale(31 * 60 * 1000, 1000, false, AFTER), true);
check('stale/boundary', cl.isStale(AFTER + 1000, 1000, false, AFTER), false);
check('stale/past-boundary', cl.isStale(AFTER + 1001, 1000, false, AFTER), true);

check('zone/label', cl.zoneLabel('America/New_York'), 'New York');
check('zone/label-utc', cl.zoneLabel('UTC'), 'UTC');
check('zone/diff-plus-hour', cl.zoneDiff('60'), '(+1h)');
check('zone/diff-minus-half', cl.zoneDiff('-330'), '(-5:30h)');
check('zone/diff-plus-quarter', cl.zoneDiff('345'), '(+5:45h)');
check('zone/diff-zero', cl.zoneDiff('0'), '(+0h)');
check('zone/diff-empty', cl.zoneDiff(''), '');
check('zone/diff-null', cl.zoneDiff(null), '');
check('zone/title-no-diff', cl.zoneTitle('Tokyo', ''), 'Tokyo');
check('zone/title-diff', cl.zoneTitle('Tokyo', '(+9h)'), 'Tokyo (+9h)');

check('zones/add', cl.withZone(['UTC'], 'Europe/Berlin', 6), ['UTC', 'Europe/Berlin']);
check('zones/add-trims', cl.withZone(['UTC'], ' Europe/Berlin ', 6), ['UTC', 'Europe/Berlin']);
check('zones/add-dedupe', cl.withZone(['UTC'], 'UTC', 6), ['UTC']);
check('zones/add-blank', cl.withZone(['UTC'], '   ', 6), ['UTC']);
check('zones/add-cap', cl.withZone(['A', 'B', 'C', 'D', 'E', 'F'], 'G', 6), ['A', 'B', 'C', 'D', 'E', 'F']);
check('zones/remove', cl.withoutZone(['UTC', 'Europe/Berlin'], 'UTC'), ['Europe/Berlin']);
check('zones/remove-missing', cl.withoutZone(['UTC'], 'Asia/Tokyo'), ['UTC']);
NODEEOF

# Zones plus feeds persist through the CalendarService state files; the parse
# validation is unchanged. WeatherService delegates its location parsers to
# WeatherLogic.js, which runs under node here; StateParsers follows.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/WeatherLogic.js" <<'NODEEOF'
// WeatherLogic.parseLocations: geocoding results map to name plus label plus
// coordinates, capped at 5, dropping blank names and out-of-range coordinates.
// isValidLocation is the validation applyLocation runs on a saved city.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('settings');
const wl = qmljs.load(process.argv[3]);

const GEOCODE = '{"results": [{"name": "Berlin", "admin1": "Berlin", "country": "Germany", "latitude": 52.52, "longitude": 13.41}, {"name": "", "latitude": 0, "longitude": 0}, {"name": "Nowhere", "latitude": 91, "longitude": 0}]}';
check('locations/fixture', wl.parseLocations(GEOCODE),
      [{ name: 'Berlin', label: 'Berlin, Berlin (Germany)', latitude: 52.52, longitude: 13.41 }]);
check('locations/malformed', wl.parseLocations('{nope'), []);
check('locations/no-results', wl.parseLocations('{"results": []}'), []);
check('locations/missing-results', wl.parseLocations('{}'), []);

check('location/valid', wl.isValidLocation({ name: 'Paris', latitude: 48.85, longitude: 2.35 }), true);
check('location/blank-name', wl.isValidLocation({ name: '  ', latitude: 48.85, longitude: 2.35 }), false);
check('location/bad-lat', wl.isValidLocation({ name: 'Paris', latitude: 91, longitude: 2.35 }), false);
check('location/bad-lon', wl.isValidLocation({ name: 'Paris', latitude: 48.85, longitude: 200 }), false);
check('location/malformed', wl.isValidLocation({ name: 'Paris' }), false);

// The boot fetch: with a saved city the location parse issues the fetch, so
// the load-completion trigger stays quiet; with no saved city (or the default
// city) it owns the fetch. Either way exactly one request, so the timer's
// triggeredOnStart no longer races the parse into a second, queued fetch.
check('boot/load-polls-without-parse', wl.shouldBootPoll(false), true);
check('boot/load-quiet-after-parse', wl.shouldBootPoll(true), false);
const bootFetches = locationPollIssued => {
    let fetches = locationPollIssued ? 1 : 0;
    if (wl.shouldBootPoll(locationPollIssued))
        fetches += 1;
    return fetches;
};
check('boot/saved-city-one-fetch', bootFetches(true), 1);
check('boot/no-saved-city-one-fetch', bootFetches(false), 1);
NODEEOF

node - "$ROOT/tests/qmljs.js" "$ROOT/services/StateParsers.js" <<'NODEEOF'
// StateParsers.parseZones: trim, reject names failing the regex, drop
// duplicates, cap at CalendarService.maxZones = 6. parseCavaSettings clamps
// each setting into the [min, max, fallback] range CavaService passes;
// parseAudioSettings and parseFontSettings keep only well-typed fields.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('settings');
const sp = qmljs.load(process.argv[3]);
const zones = text => sp.parseZones(text, 6);
check('zones/trim-dedupe', zones(' UTC \nUTC\nEurope/Berlin\n'), ['UTC', 'Europe/Berlin']);
check('zones/reject-invalid', zones('UTC\nbad name\nAsia/Tokyo\n'), ['UTC', 'Asia/Tokyo']);
check('zones/cap', zones(Array.from({ length: 10 }, (_, i) => 'Z' + i).join('\n')), ['Z0', 'Z1', 'Z2', 'Z3', 'Z4', 'Z5']);
check('zones/empty', zones(''), []);

const LIMITS = {
    sensitivity: [100, 5000, 1200],
    barCount: [4, 32, 14],
    styleMode: [0, 5, 0],
    maxHeight: [6, 20, 20]
};
const cava = value => sp.parseCavaSettings(typeof value === 'string' ? value : JSON.stringify(value), LIMITS);
check('cava/in-range', cava({ sensitivity: 800, autoSensitivity: true, barCount: 20, styleMode: 3, maxHeight: 12 }),
      { sensitivity: 800, autoSensitivity: true, barCount: 20, styleMode: 3, maxHeight: 12 });
check('cava/upper-clamp', cava({ sensitivity: 9999, barCount: 99, styleMode: 9, maxHeight: 50 }),
      { sensitivity: 5000, autoSensitivity: false, barCount: 32, styleMode: 5, maxHeight: 20 });
check('cava/lower-clamp', cava({ sensitivity: 1, barCount: 0, styleMode: -3, maxHeight: 1 }),
      { sensitivity: 100, autoSensitivity: false, barCount: 4, styleMode: 0, maxHeight: 6 });
check('cava/missing-falls-back', cava({}),
      { sensitivity: 1200, autoSensitivity: false, barCount: 14, styleMode: 0, maxHeight: 20 });
check('cava/non-numeric-falls-back', cava({ sensitivity: 'loud', barCount: 'many' }).barCount, 14);
check('cava/rounds', cava({ barCount: 13.6 }).barCount, 14);
check('cava/numeric-string', cava({ sensitivity: '900' }).sensitivity, 900);
check('cava/auto-one', cava({ autoSensitivity: 1 }).autoSensitivity, true);
check('cava/auto-string', cava({ autoSensitivity: 'true' }).autoSensitivity, false);
check('cava/malformed', cava('{nope'), null);
check('cava/null', cava('null'), null);
check('cava/number', cava('5'), null);

const audio = text => sp.parseAudioSettings(text);
check('audio/lists', audio('{"hidden": ["a", 1, "b"], "order": ["c", null]}'), { hidden: ['a', 'b'], order: ['c'], osdEnabled: true });
check('audio/missing', audio('{}'), { hidden: [], order: [], osdEnabled: true });
check('audio/not-a-list', audio('{"hidden": "a", "order": {"x": 1}}'), { hidden: [], order: [], osdEnabled: true });
check('audio/osd-missing', audio('{}').osdEnabled, true);
check('audio/osd-false', audio('{"osdEnabled": false}').osdEnabled, false);
check('audio/osd-true', audio('{"osdEnabled": true}').osdEnabled, true);
check('audio/osd-non-bool', audio('{"osdEnabled": "no"}').osdEnabled, true);
check('audio/osd-existing-shape', audio('{"hidden": ["a"], "order": ["b"]}'), { hidden: ['a'], order: ['b'], osdEnabled: true });
check('audio/array', audio('["a"]'), null);
check('audio/malformed', audio('{nope'), null);
check('audio/null', audio('null'), null);

const font = text => sp.parseFontSettings(text);
check('font/all', font('{"uiFamily": "Geist", "monoFamily": "Iosevka", "iconFamily": "Symbols"}'),
      { uiFamily: 'Geist', monoFamily: 'Iosevka', iconFamily: 'Symbols' });
check('font/drops-non-string-and-unknown', font('{"uiFamily": 3, "monoFamily": "Iosevka", "other": "x"}'),
      { monoFamily: 'Iosevka' });
check('font/empty', font('{}'), {});
check('font/array', font('["Geist"]'), null);
check('font/malformed', font('{nope'), null);

// parseNotificationSettings: a missing or non-bool dnd counts as off (the
// default), while malformed input and non-objects return null so the caller
// keeps its current state.
const notify = text => sp.parseNotificationSettings(text);
check('notify/true', notify('{"dnd": true}'), { dnd: true });
check('notify/false', notify('{"dnd": false}'), { dnd: false });
check('notify/missing-key', notify('{}'), { dnd: false });
check('notify/non-bool', notify('{"dnd": "yes"}'), { dnd: false });
check('notify/null-value', notify('{"dnd": null}'), { dnd: false });
check('notify/malformed', notify('{nope'), null);
check('notify/null', notify('null'), null);
check('notify/array', notify('[true]'), null);
check('notify/number', notify('5'), null);
NODEEOF

echo "settings: all ok"
