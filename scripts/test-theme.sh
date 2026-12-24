#!/usr/bin/env bash
# Headless gate for the theme service: the palette model and guarded
# colors.toml read, the Colors token mapping, the theme catalog, the dashboard
# Theme block, and the per-theme backgrounds. ThemeParsers.js runs for real
# under node through tests/qmljs.js. The renderer has its own gate,
# scripts/test-render-theme.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "theme FAIL: $*" >&2; exit 1; }

# --- 14. theme service: palette model plus guarded colors.toml read ---
# ThemeService answers "what is the palette right now" only. The palette is
# read from a quickshell-owned theme root through one guarded door (regular
# file, not a symlink, size capped) and normalized by pure functions in
# ThemeParsers.js. Catalog listing is ticket 03, the desktop renderer is
# ticket 05; neither belongs here.
TSVC="$ROOT/services/ThemeService.qml"
TPARSE="$ROOT/services/ThemeParsers.js"
test -f "$TSVC" \
    || fail "services/ThemeService.qml is missing"
test -f "$TPARSE" \
    || fail "services/ThemeParsers.js is missing"
grep -q '^singleton ThemeService 1.0 ThemeService.qml' "$ROOT/services/qmldir" \
    || fail "ThemeService is not registered in services/qmldir"
grep -q '^import qs.services' "$TSVC" \
    || fail "ThemeService.qml is missing its qs.services self-import"
# The theme root is quickshell-owned; omarchy paths are never read (ADR 0010).
grep -qF 'quickshell/themes' "$TSVC" \
    || fail "ThemeService does not resolve the quickshell theme root"
if grep -q 'omarchy' "$TSVC"; then
    fail "ThemeService names an omarchy path; the theme root is quickshell-owned"
fi
grep -q 'name: "theme"' "$TSVC" \
    || fail "ThemeService does not persist the selection to the theme state file"
# The colors.toml read is one guarded door: stat the raw hex mode first and
# refuse anything that is not a small regular file. %f is stat's raw mode; the
# locale-dependent %F would let a symlink masquerade as a regular file.
grep -q 'ThemeParsers.isTrustedStat' "$TSVC" \
    || fail "ThemeService does not gate the read through ThemeParsers.isTrustedStat"
grep -qF '"%f|%s"' "$TSVC" \
    || fail "ThemeService trust check must use stat's raw mode (%f), not the locale-dependent %F"
# A restored theme name is validated with the same predicate the catalog scan
# uses, and once the catalog is ready a name it does not list builds no path
# (ADR 0011).
grep -q 'function themePathAllowed' "$TSVC" \
    || fail "ThemeService does not gate a path on catalog membership"
grep -q 'root.themePathAllowed(root.activeTheme)' "$TSVC" \
    || fail "colorsPath is not gated on catalog membership"

# parseTargets / serializeTargets: the target map defaults all-on, only an
# explicit false disables, an unknown key is dropped, and serialization emits
# every known key as a boolean. Mirrors StateParsers.parseVisibility.
grep -q 'name: "theme-targets"' "$TSVC" \
    || fail "ThemeService does not persist target state to theme-targets"
node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('theme');
const tp = qmljs.load(process.argv[3]);
const KEYS = ['hyprland', 'kitty', 'hyprlock', 'starship', 'yazi', 'btop', 'firefox', 'vencord', 'spicetify'];
const all = () => ({ hyprland: true, kitty: true, hyprlock: true, starship: true, yazi: true, btop: true, firefox: true, vencord: true, spicetify: true });
const targets = text => tp.parseTargets(text, KEYS);
check('targets/default', targets(''), all());
check('targets/malformed', targets('{nope'), all());
check('targets/list', targets('[1, 2]'), all());
check('targets/disable', targets('{"yazi": false}').yazi, false);
check('targets/kept', targets('{"yazi": false}').btop, true);
check('targets/unknown', targets('{"nope": false}'), all());
check('targets/nonbool', targets('{"kitty": 0}').kitty, true);
check('targets/serialize-all', tp.serializeTargets(all(), KEYS), JSON.stringify(all()) + '\n');
check('targets/serialize-missing-is-on', tp.serializeTargets({}, KEYS), JSON.stringify(all()) + '\n');
check('targets/serialize-disabled', tp.serializeTargets({ yazi: false }, KEYS), JSON.stringify(Object.assign(all(), { yazi: false })) + '\n');
check('targets/serialize-drops-unknown', tp.serializeTargets({ nope: false, yazi: false }, KEYS), JSON.stringify(Object.assign(all(), { yazi: false })) + '\n');
check('targets/serialize-null', tp.serializeTargets(null, KEYS), JSON.stringify(all()) + '\n');
check('targets/serialize-nonmap', tp.serializeTargets('nope', KEYS), JSON.stringify(all()) + '\n');
NODEEOF

# Run the shipped parser under node: ThemeParsers.parseColors and its cascade,
# isTrustedStat, and parseSelection / serializeSelection, then the B1
# regression, which feeds parseSelection the state values a tampered state file
# could hold. B1 shipped in the real file while a Python copy of it passed.
node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('theme');
const ctx = qmljs.load(process.argv[3]);
function fail(message) {
    console.error('theme FAIL: ' + message);
    process.exit(1);
}
const parseColors = (text, hint) => ctx.parseColors(text, hint);
const drop = (text, prefix) => text.split('\n').filter(line => !line.startsWith(prefix)).join('\n');

// parseColors: a canonical file resolves to itself; a pre-semantic ANSI file is
// filled in via omarchy-theme-color's aliases, ANSI bridge, derived fills, and
// mixed shades. mode resolves as `mode` -> `theme_type` -> hint -> background
// luminance -> dark.
const VALID = `
mode = "dark"

accent = "#7aa2f7"
selection = "#292e42"
muted = "#414868"

background = "#1a1b26"
dark_background = "#13141c"
darker_background = "#0e0e14"
lighter_background = "#24283b"

foreground = "#a9b1d6"
dark_foreground = "#565f89"
light_foreground = "#b4bee6"
bright_foreground = "#c0caf5"

red = "#f7768e"
yellow = "#e0af68"
orange = "#eb927b"
green = "#9ece6a"
cyan = "#449dab"
blue = "#7aa2f7"
magenta = "#ad8ee6"
brown = "#75493d"

bright_red = "#ff7a93"
bright_yellow = "#ff9e64"
bright_green = "#b9f27c"
bright_cyan = "#0db9d7"
bright_blue = "#7da6ff"
bright_magenta = "#bb9af7"
`;

const palette = parseColors(VALID);
check('colors/mode', palette.mode, 'dark');
check('colors/background', palette.background, '#1a1b26');
check('colors/lighter_background-kept', palette.lighter_background, '#24283b');
check('colors/red', palette.red, '#f7768e');
check('colors/optional-orange', palette.orange, '#eb927b');
check('colors/no-urgent-role', 'urgent' in palette, false);
check('colors/uppercase-lowered', parseColors(VALID.replaceAll('#1a1b26', '#1A1B26')).background, '#1a1b26');

// red is the urgent role; an explicit `urgent` key is ignored, not carried.
const urgent = parseColors(VALID + '\nurgent = "#ff0000"\n');
check('colors/urgent-ignored', 'urgent' in urgent, false);
check('colors/red-kept', urgent.red, '#f7768e');

// Eight digits are #rrggbbaa for the border roles only; a required role with
// eight digits is rejected rather than handed to QML, which reads #aarrggbb.
check('colors/required-8-digit-rejected', parseColors(
    VALID.replaceAll('accent = "#7aa2f7"', 'accent = "#7aa2f7aa"')), null);
check('colors/border-8-digit-kept', parseColors(
    VALID + '\nhyprland_inactive_border = "#00ff0080"\n').hyprland_inactive_border, '#00ff0080');
check('colors/alias-8-digit-dropped', 'orange' in parseColors(
    VALID.replaceAll('orange = "#eb927b"', 'orange = "#eb927baa"')), false);

check('colors/light', parseColors(VALID.replaceAll('mode = "dark"', 'mode = "light"')).mode, 'light');

// A pre-semantic theme (harbor's shape): ANSI color0-15 plus named accent,
// foreground, background, selection_*. The resolver fills the semantic roles.
const HARBOR = `
accent = "#5e81ac"
foreground = "#1c2d28"
background = "#dfe4c4"
selection_foreground = "#1c2d28"
selection_background = "#5e81ac"

color0 = "#dfe4c4"
color1 = "#b14752"
color2 = "#556753"
color3 = "#dc8164"
color4 = "#4c6c94"
color5 = "#8a5b81"
color6 = "#3d727d"
color7 = "#384f54"
color8 = "#7d8794"
color9 = "#b14752"
color10 = "#556753"
color11 = "#dc8164"
color12 = "#4c6c94"
color13 = "#8a5b81"
color14 = "#3d727d"
color15 = "#1c2d28"
`;
const harbor = parseColors(HARBOR, 'light');
check('colors/presemantic/resolves', harbor !== null, true);
check('colors/presemantic/mode-hint', harbor.mode, 'light');
check('colors/presemantic/mode-luminance', parseColors(HARBOR).mode, 'light');
check('colors/presemantic/red', harbor.red, '#b14752');
check('colors/presemantic/muted', harbor.muted, '#7d8794');
check('colors/presemantic/selection', harbor.selection, '#5e81ac');
check('colors/presemantic/light_foreground', harbor.light_foreground, '#1c2d28');
check('colors/presemantic/bright_foreground', harbor.bright_foreground, '#1c2d28');
check('colors/presemantic/dark_background', harbor.dark_background, '#a7ab93');
// color0 equals background, so the degenerate lighter_background steps toward
// the foreground instead of vanishing into the background.
check('colors/presemantic/lighter_background-stepped', harbor.lighter_background, '#b8bfa5');
// color9 is present, so bright_red aliases it rather than mixing.
check('colors/presemantic/bright_red-aliased', harbor.bright_red, '#b14752');

// Without color9-14 the bright roles are mixed from the base colors.
let MIXED = HARBOR;
for (const slot of ['color9', 'color10', 'color11', 'color12', 'color13', 'color14'])
    MIXED = drop(MIXED, slot + ' = ');
check('colors/presemantic/mixed-bright-red', parseColors(MIXED).bright_red, '#c16c75');

// magenta falls back to purple when color5 is absent.
const PURPLE = drop(HARBOR, 'color5 = ') + 'purple = "#123456"\n';
check('colors/presemantic/purple-alias', parseColors(PURPLE).magenta, '#123456');

// ANSI-only dark: no marker, no mode key, luminance decides.
const DARK = `
accent = "#5e81ac"
foreground = "#e0e0e0"
background = "#121212"
color0 = "#121212"
color1 = "#b14752"
color2 = "#556753"
color3 = "#dc8164"
color4 = "#4c6c94"
color5 = "#8a5b81"
color6 = "#3d727d"
color7 = "#e0e0e0"
`;
check('colors/presemantic/dark-mode', parseColors(DARK).mode, 'dark');

// A canonical value wins over its legacy form, and theme_type is the legacy mode.
const BOTH = VALID.replaceAll('background = "#1a1b26"', 'background = "#1a1b26"\nbg = "#000000"');
check('colors/canonical-over-legacy', parseColors(BOTH).background, '#1a1b26');
check('colors/theme-type', parseColors(
    VALID.replaceAll('mode = "dark"', 'theme_type = "light"')).mode, 'light');

check('colors/mode-hint-wins', parseColors(drop(VALID, 'mode = '), 'light').mode, 'light');
check('colors/short-hex', parseColors(VALID.replaceAll('#1a1b26', '#123')).background, '#112233');
check('colors/missing-key', parseColors(drop(VALID, 'red = ')), null);
check('colors/missing-mode', parseColors(drop(VALID, 'mode = ')).mode, 'dark');
check('colors/empty', parseColors(''), null);
check('colors/comments-only', parseColors('# just a comment\n'), null);

// isTrustedStat: the stat output is the raw mode in hex plus the byte size.
// Only a regular file (mode type 0x8000) at or below the 256 KB cap is
// readable; a symlink, a directory, a missing path, and an empty field are
// all refused.
const MAX_BYTES = 262144;
check('stat/max-bytes', ctx.themeMaxBytes(), MAX_BYTES);
check('stat/regular', ctx.isTrustedStat('81a4|512'), true);
check('stat/at-cap', ctx.isTrustedStat('81a4|' + MAX_BYTES), true);
check('stat/oversized', ctx.isTrustedStat('81a4|' + (MAX_BYTES + 1)), false);
check('stat/symlink', ctx.isTrustedStat('a1ff|9'), false);
check('stat/directory', ctx.isTrustedStat('41ed|4096'), false);
check('stat/missing', ctx.isTrustedStat(''), false);
check('stat/executable', ctx.isTrustedStat('81ed|14'), true);
check('stat/truncated-size', ctx.isTrustedStat('81a4|'), false);
check('stat/missing-mode', ctx.isTrustedStat('|512'), false);

// parseSelection / serializeSelection: the theme name is validated as one plain
// path segment before it can become a path, a malformed or non-object file
// falls back to no active theme with an empty background map, and a round trip
// preserves both.
const sel = text => ctx.parseSelection(text);
const none = { theme: '', backgrounds: {} };
check('selection/round-trip',
      sel(ctx.serializeSelection('tokyo-night', '{"tokyo-night": "2-swirl-buck.webp"}')),
      { theme: 'tokyo-night', backgrounds: { 'tokyo-night': '2-swirl-buck.webp' } });
check('selection/default-empty', sel(''), none);
check('selection/malformed', sel('{nope'), none);
check('selection/list', sel('[1, 2]'), none);
check('selection/keeps-backgrounds', sel('{"backgrounds": {"a": "b.jpg"}}'), { theme: '', backgrounds: { a: 'b.jpg' } });
check('selection/select-rewrites-theme-keeps-backgrounds',
      sel(ctx.serializeSelection('daylight', '{"tokyo-night": "2-swirl-buck.webp"}')),
      { theme: 'daylight', backgrounds: { 'tokyo-night': '2-swirl-buck.webp' } });
check('selection/traversal', sel('{"theme": "../../etc"}'), none);
check('selection/slash', sel('{"theme": "a/b"}'), none);
check('selection/backslash', sel(JSON.stringify({ theme: 'a\\b' })), none);
check('selection/dot', sel('{"theme": "."}'), none);
check('selection/dotdot', sel('{"theme": ".."}'), none);
check('selection/fragment', sel('{"theme": "a#b"}'), none);
check('selection/query', sel('{"theme": "a?b"}'), none);
check('selection/control', sel(JSON.stringify({ theme: 'evil\nname' })), none);
check('selection/valid', sel('{"theme": "tokyo-night"}'), { theme: 'tokyo-night', backgrounds: {} });

// B1 regression.
function selection(theme) {
    return ctx.parseSelection(JSON.stringify({ theme: theme })).theme;
}
for (const name of ['../../../etc', 'a/b', 'a\\b', 'a|b', 'a#b', 'a?b', '.', '..', '', 'evil\nname']) {
    const got = selection(name);
    if (got !== '')
        fail('parseSelection kept a rejected theme name ' + JSON.stringify(name) + ': ' + JSON.stringify(got));
}
if (selection('tokyo-night') !== 'tokyo-night')
    fail('parseSelection dropped a valid theme name');
if (ctx.isValidThemeName === undefined)
    fail('ThemeParsers.js did not expose isValidThemeName under node');
if (ctx.isSelectionObject === undefined)
    fail('ThemeParsers.js did not expose isSelectionObject under node');
if (ctx.isSelectionObject('') !== false)
    fail('isSelectionObject accepted an empty state file');
if (ctx.isSelectionObject('{nope') !== false)
    fail('isSelectionObject accepted malformed JSON');
if (ctx.isSelectionObject('[1, 2]') !== false)
    fail('isSelectionObject accepted a JSON array');
if (ctx.isSelectionObject('{"theme":""}') !== true)
    fail('isSelectionObject rejected a saved no-theme selection');
if (ctx.isSelectionObject('{"theme":"tokyo-night"}') !== true)
    fail('isSelectionObject rejected a saved selection');
const bg = ctx.parseBackgrounds('{"__proto__": "a.png"}');
if (bg["__proto__"] !== "a.png")
    fail('parseBackgrounds lost a __proto__ key');
if (Object.getPrototypeOf(bg) !== null)
    fail('parseBackgrounds kept a prototype, so a __proto__ key can shadow the map');
NODEEOF

# --- 15. colors mapping: every mapped token binds to ThemeService ---
# config/Colors.qml keeps its token names and binds them onto the active
# theme's palette per the frozen mapping table. When no
# theme is active each token falls back to the pre-theme hex, so the no-theme
# look is unchanged. Aliases (panel, card, danger, ...) resolve to their source
# token; appColor stays palette-independent.
COLORS="$ROOT/config/Colors.qml"
test -f "$COLORS" \
    || fail "config/Colors.qml is missing"
grep -q '^import qs.services' "$COLORS" \
    || fail "Colors.qml is missing its qs.services import"

python3 - "$COLORS" <<'EOF'
import re
import sys

def check(name, got, want):
    if got != want:
        print(f"theme FAIL: {name}: got {got!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    text = handle.read()

# name -> expression for every `readonly property color <name>: <expr>`.
exprs = {}
for match in re.finditer(r"^\s*readonly property color (\w+):\s*(.+?)\s*$", text, re.M):
    exprs[match.group(1)] = match.group(2)

# Frozen mapping: every Colors token -> the pre-theme hex the binding keeps in
# the no-theme branch. Aliases resolve to their source token's expression.
MAPPED = {
    "background": "#141118", "panel": "#141118", "card": "#141118",
    "onAccent": "#141118",
    "backgroundSecondary": "#27222f", "cardSecondary": "#27222f",
    "surface": "#282936", "border": "#282936", "panelBorder": "#282936",
    "text": "#cac4d4",
    "textSubtle": "#9d93ad",
    "textSecondary": "#4f455f",
    "accent": "#b4befe", "accentDim": "#b4befe",
    "accentSecondary": "#a980db", "purple": "#a980db",
    "danger": "#ff5252", "red": "#ff5252",
    "warning": "#d7d370", "yellow": "#d7d370",
    "criticalCard": "#2a161c",
    "criticalCardBorder": "#40222b",
}

for token in MAPPED:
    check(f"colors/{token}/defined", token in exprs, True)

def terminal(name, seen=None):
    # Follow bare aliases (`other`, `root.other`) until an expression naming
    # the palette. A token that never reaches it has no palette binding.
    seen = seen or set()
    expr = exprs[name]
    if "root.palette" in expr:
        return expr
    for ref in re.findall(r"(?:root\.)?(\w+)", expr):
        if ref in exprs and ref != name and ref not in seen:
            found = terminal(ref, seen | {name})
            if found is not None:
                return found
    return None

for token, fallback in MAPPED.items():
    resolved = terminal(token)
    check(f"colors/{token}/binds-theme", resolved is not None, True)
    check(f"colors/{token}/fallback", fallback in resolved, True)

# textFaint keeps the theme's secondary when it already sits below the accent,
# and otherwise blends the background toward the foreground.
check("colors/textFaint/defined", "textFaint" in exprs, True)
check("colors/textFaint/secondary", "textSecondary" in exprs["textFaint"], True)
check("colors/textFaint/accent", "accent" in exprs["textFaint"], True)
check("colors/textFaint/derived", "mixInto" in exprs["textFaint"], True)
check("colors/textFaint/primary", "root.text," in exprs["textFaint"], True)

# appColor keeps its hash and never reads the palette.
appmatch = re.search(r"function appColor\([^)]*\)[^{]*\{(.*?)\n    \}", text, re.S)
check("colors/appColor/defined", appmatch is not None, True)
body = appmatch.group(1) if appmatch else ""
check("colors/appColor/hash", "5381" in body, True)
check("colors/appColor/hsla", "Qt.hsla((((hash % 11) + 1) * 30) / 360, 0.65, 0.72, 1.0)" in body, True)
check("colors/appColor/palette-free", "palette" in body, False)
EOF

# --- 16. theme catalog: discovery and selection ---
# ThemeService discovers themes through scripts/theme-catalog-scan.sh, which
# lists a candidate only when it is a real directory holding a readable,
# regular-file colors.toml with a v4 mode. The scan is a real artifact, so this
# gate runs it against a fixture root. ThemeParsers.parseCatalog then names,
# orders, and locates the entries; selectTheme writes the selection through the
# ticket-01 state seam.
TSCRIPT="$ROOT/scripts/theme-catalog-scan.sh"
test -f "$TSCRIPT" \
    || fail "scripts/theme-catalog-scan.sh is missing"

CATDIR="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-catalog-XXXXXX")"
# The scan lists a theme only when colors.toml carries the full v4 palette, not
# merely a mode line, so the catalog cannot offer a switch that yields no
# palette (M4). The palette text matches the parseColors node checks above.
write_palette_theme() {
    mkdir -p "$1"
    sed "s/^mode = \"dark\"/mode = \"$2\"/" "$ROOT/tests/fixtures/theme-palette.toml" > "$1/colors.toml"
}
# A pre-semantic ANSI-only palette with the given background, plus the named
# roles omarchy's cascade needs (accent has no fallback).
write_ansi_theme() {
    mkdir -p "$1"
    cat > "$1/colors.toml" <<EOF
accent = "#5e81ac"
foreground = "#e0e0e0"
background = "$2"
color1 = "#b14752"
color2 = "#556753"
color3 = "#dc8164"
color4 = "#4c6c94"
color5 = "#8a5b81"
color6 = "#3d727d"
EOF
}
mkdir -p "$CATDIR/tokyo-night" "$CATDIR/daylight" "$CATDIR/quoted" "$CATDIR/twice" \
    "$CATDIR/modeonly" "$CATDIR/missingkey" "$CATDIR/dupmode" "$CATDIR/oversized" \
    "$CATDIR/hash#name" "$CATDIR/quest?name" "$CATDIR/pipe|name" "$CATDIR/back\\slash" \
    "$CATDIR/linktheme" "$CATDIR/linkcolors" "$CATDIR/harbor" "$CATDIR/plaindark" \
    "$CATDIR/legacytype"
write_palette_theme "$CATDIR/tokyo-night" dark
write_palette_theme "$CATDIR/daylight" light
write_palette_theme "$CATDIR/quoted" light
sed -i "s/^mode = \"light\"/mode = 'light'/" "$CATDIR/quoted/colors.toml"
write_palette_theme "$CATDIR/twice" dark
printf 'mode = "light"\n' >> "$CATDIR/twice/colors.toml"
# A mode-only file, and a palette missing a required key, are both dropped.
printf 'mode = "dark"\n' > "$CATDIR/modeonly/colors.toml"
grep -v '^red = ' "$CATDIR/tokyo-night/colors.toml" > "$CATDIR/missingkey/colors.toml"
# The last value of a key wins, so a valid value followed by an invalid one is
# dropped, matching parseColors.
write_palette_theme "$CATDIR/dupmode" dark
printf 'accent = "#7aa2f7aa"\n' >> "$CATDIR/dupmode/colors.toml"
write_palette_theme "$CATDIR/oversized" dark
head -c 262145 /dev/zero | tr '\0' '#' >> "$CATDIR/oversized/colors.toml"
write_palette_theme "$CATDIR/hash#name" dark
write_palette_theme "$CATDIR/quest?name" dark
write_palette_theme "$CATDIR/pipe|name" dark
write_palette_theme "$CATDIR/back\\slash" dark
ln -s "$CATDIR/tokyo-night" "$CATDIR/linktheme"
ln -s "$CATDIR/tokyo-night/colors.toml" "$CATDIR/linkcolors/colors.toml"
: > "$CATDIR/notatheme"
# A pre-semantic ANSI theme with a light.mode marker is listed light; without
# one its luminance decides. The legacy theme_type key resolves mode too.
write_ansi_theme "$CATDIR/harbor" "#dfe4c4"
: > "$CATDIR/harbor/light.mode"
write_ansi_theme "$CATDIR/plaindark" "#121212"
# A role takes the first key holding any hex value, then must be opaque, so a
# non-opaque magenta is a dead switch the scan drops, while an absent magenta
# falls through to color5 before purple.
write_ansi_theme "$CATDIR/magenta-alpha" "#121212"
printf 'magenta = "#8a5b81aa"\n' >> "$CATDIR/magenta-alpha/colors.toml"
write_ansi_theme "$CATDIR/magenta-order" "#121212"
sed -i 's/^color5 = "#8a5b81"/color5 = "#222222"/' "$CATDIR/magenta-order/colors.toml"
printf 'purple = "#111111"\n' >> "$CATDIR/magenta-order/colors.toml"
sed 's/^mode = "dark"/theme_type = "light"/' "$ROOT/tests/fixtures/theme-palette.toml" > "$CATDIR/legacytype/colors.toml"
scan_out="$(sh "$TSCRIPT" "$CATDIR" 262144 | LC_ALL=C sort)"
scan_want="$(cat <<'EOF'
daylight|"light"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
harbor|light|#5e81ac|#8a5b81|#e0e0e0|#dfe3ca|#dfe4c4
legacytype|"light"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
magenta-order|dark|#5e81ac|#222222|#e0e0e0|#3b3b3b|#121212
plaindark|dark|#5e81ac|#8a5b81|#e0e0e0|#3b3b3b|#121212
quoted|'light'|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
tokyo-night|"dark"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
twice|"light"|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26
EOF
)"
test "$scan_out" = "$scan_want" \
    || fail "catalog scan listed the wrong themes: got [$scan_out] want [$scan_want]"

# The preview must match the palette the loader builds, or Settings shows
# colours the theme never applies. Run the real parseColors under node against
# each listed fixture and compare the five roles the scan emits; a listed theme
# parseColors rejects is a dead switch the scan should have dropped.
node - "$ROOT/tests/qmljs.js" "$TPARSE" "$CATDIR" "$scan_out" <<'NODEEOF'
const fs = require('fs');
const path = require('path');
const qmljs = require(process.argv[2]);
const ctx = qmljs.load(process.argv[3]);
const catdir = process.argv[4];
const scanOut = process.argv[5];
function fail(message) {
    console.error('theme FAIL: ' + message);
    process.exit(1);
}
const roles = ['accent', 'magenta', 'foreground', 'lighter_background', 'background'];
for (const line of scanOut.split('\n')) {
    if (line === '')
        continue;
    const parts = line.split('|');
    const name = parts[0];
    const preview = parts.slice(2);
    const palette = ctx.parseColors(fs.readFileSync(path.join(catdir, name, 'colors.toml'), 'utf8'), '');
    if (palette === null) {
        fail('the scan listed a theme parseColors rejects: ' + name);
        continue;
    }
    for (let i = 0; i < roles.length; i++) {
        if (preview[i] !== palette[roles[i]])
            fail('preview mismatch for ' + name + ' ' + roles[i] + ': scan ' + preview[i] + ' palette ' + palette[roles[i]]);
    }
}
NODEEOF
rm -rf "$CATDIR"

node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
// ThemeParsers.displayName: split on runs of - or _, drop empty segments,
// uppercase each segment's first character, and join with single spaces.
// ThemeParsers.parseCatalog: one `name|raw mode|<preview roles>` record per line
// from the scan; the raw value goes through parseTomlString (a quoted value ends
// at its closing quote, an unquoted value at the first space), a valid mode and
// name are required, the trailing roles are normalized to lowercase opaque hex,
// and entries sort by display name then slug and are located under the theme
// root.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('theme');
const tp = qmljs.load(process.argv[3]);
check('catalog/display-kebab', tp.displayName('tokyo-night'), 'Tokyo Night');
check('catalog/display-snake', tp.displayName('rose_pine'), 'Rose Pine');
check('catalog/display-single', tp.displayName('nord'), 'Nord');
check('catalog/display-runs', tp.displayName('a--b__c'), 'A B C');
check('catalog/display-lead-trail', tp.displayName('-lead-trail-'), 'Lead Trail');
check('catalog/display-digits', tp.displayName('123abc'), '123abc');
check('catalog/display-empty', tp.displayName(''), '');
check('toml/double-quoted', tp.parseTomlString(' "dark" # comment'), 'dark');
check('toml/single-quoted', tp.parseTomlString("'light'"), 'light');
check('toml/unquoted', tp.parseTomlString('dark trailing'), 'dark');
check('toml/empty', tp.parseTomlString('   '), '');
const catalog = (output, root) => tp.parseCatalog(output, root);
const catalogNames = (output, root) => catalog(output, root).map(e => e.name);
const TEXT = 'tokyo-night|"dark"\ndaylight|"light"\nnord|light\n';
check('catalog/order', catalogNames(TEXT, '/r'), ['daylight', 'nord', 'tokyo-night']);
check('catalog/dir', catalog(TEXT, '/r')[0].dir, '/r/daylight');
check('catalog/display', catalog(TEXT, '/r')[2].displayName, 'Tokyo Night');
check('catalog/single-quotes', catalog("quoted|'light'\n", '/r')[0].mode, 'light');
check('catalog/trailing-comment', catalog('commented|"dark" # dark\n', '/r')[0].mode, 'dark');
check('catalog/order-by-display', catalogNames('Zebra|dark\nalpha|light\n', '/r'), ['alpha', 'Zebra']);
check('catalog/drop-bad-mode', catalogNames('bad|purple\ngood|dark\n', '/r'), ['good']);
check('catalog/drop-no-sep', catalog('noseparator\n', '/r'), []);
check('catalog/drop-path', catalog('a/b|dark\n', '/r'), []);
check('catalog/drop-hash-name', catalog('a#b|dark\n', '/r'), []);
check('catalog/drop-quest-name', catalog('a?b|dark\n', '/r'), []);
check('catalog/empty', catalog('', '/r'), []);
check('catalog/trailing-newline-ok', catalogNames('good|dark\n', '/r'), ['good']);
check('catalog/preview-roles', catalog('tokyo-night|dark|#7aa2f7|#ad8ee6|#a9b1d6|#24283b|#1a1b26\n', '/r')[0].swatches,
      ['#7aa2f7', '#ad8ee6', '#a9b1d6', '#24283b', '#1a1b26']);
check('catalog/preview-short-hex', catalog('x|dark|#ABC|#ad8ee6\n', '/r')[0].swatches, ['#aabbcc', '#ad8ee6']);
check('catalog/preview-drops-invalid', catalog('x|dark|#7aa2f7|notacolor|#ad8ee6\n', '/r')[0].swatches,
      ['#7aa2f7', '#ad8ee6']);
check('catalog/preview-drops-alpha', catalog('x|dark|#7aa2f7ff\n', '/r')[0].swatches, []);
check('catalog/no-preview', catalog('x|dark\n', '/r')[0].swatches, []);
NODEEOF

# --- 18. dashboard Theme block: live palette, name, settings target ---
# The block is the switcher's second home: a palette strip bound to the mapped
# roles, the active theme's display name, and a click that opens the Settings
# Theme section through the dashboard tab. The empty
# wallpaper grid is gone; ticket 08 owns the background picker.
DBLOCK="$ROOT/windows/DashboardThemeBlock.qml"
test -f "$DBLOCK" \
    || fail "windows/DashboardThemeBlock.qml is missing"
if grep -qE '\[[[:space:]]*Colors\.' "$DBLOCK"; then
    fail "DashboardThemeBlock still binds a literal swatch list"
fi
grep -q 'Colors.themeSwatches' "$DBLOCK" \
    || fail "DashboardThemeBlock does not bind the shared mapped swatches"
if grep -q 'Globals.uiTitleSize' "$DBLOCK"; then
    fail "DashboardThemeBlock uses uiTitleSize, which is not a dashboard role"
fi
if grep -qi 'wallpaper' "$DBLOCK"; then
    fail "DashboardThemeBlock still renders the empty wallpaper grid"
fi
if grep -q 'MouseArea' "$DBLOCK"; then
    fail "DashboardThemeBlock rolls its own click surface; the shared Card owns the click"
fi

# --- 19. theme backgrounds: guarded listing plus per-theme apply ---
# ThemeService lists a theme's backgrounds through scripts/theme-backgrounds-scan.sh,
# which admits a file only when it is a real regular file, not a symlink, directly
# inside backgrounds/, with an allowed image extension and at most the 32 MB cap.
# The scan is a real artifact, so this gate runs it against a fixture directory;
# ThemeParsers.parseBackgroundList then names and orders the entries, and the
# awww apply rides the ticket-05 renderer path in ThemeService.
BSCAN="$ROOT/scripts/theme-backgrounds-scan.sh"
TILE="$ROOT/components/BackgroundTile.qml"
test -f "$BSCAN" \
    || fail "scripts/theme-backgrounds-scan.sh is missing"
test -f "$TILE" \
    || fail "components/BackgroundTile.qml is missing"
if grep -q 'awww' "$DBLOCK"; then
    fail "DashboardThemeBlock applies the background itself; the renderer path owns the awww call"
fi
if grep -q 'Process' "$DBLOCK"; then
    fail "DashboardThemeBlock spawns its own process; ThemeService owns the apply"
fi

BG_DIR="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-backgrounds-XXXXXX")"
mkdir -p "$BG_DIR/nested"
printf 'a' > "$BG_DIR/a.png"
printf 'b' > "$BG_DIR/b.JPG"
printf 'c' > "$BG_DIR/c.webp"
printf 'd' > "$BG_DIR/notes.txt"
ln -s "$BG_DIR/a.png" "$BG_DIR/link.png"
ln -s "$BG_DIR/nested" "$BG_DIR/linkdir.png"
printf 'e' > "$BG_DIR/nested/deep.png"
printf 'f' > "$BG_DIR/big.png"
truncate -s 33554433 "$BG_DIR/big.png"
printf 'g' > "$BG_DIR/x..png"
printf 'h' > "$BG_DIR/pipe|name.png"
bg_out="$(sh "$BSCAN" "$BG_DIR" 33554432 | LC_ALL=C sort)"
bg_want="$(printf 'a.png\nb.JPG\nc.webp\n')"
test "$bg_out" = "$bg_want" \
    || fail "background scan listed the wrong files: got [$bg_out] want [$bg_want]"
BG_LINK="$(mktemp -d "${TMPDIR:-/tmp}/qs-theme-backgrounds-XXXXXX")"
ln -s "$BG_DIR" "$BG_LINK/backgrounds"
bg_link_out="$(sh "$BSCAN" "$BG_LINK/backgrounds" 33554432)"
test -z "$bg_link_out" \
    || fail "background scan followed a symlinked backgrounds directory"
rm -rf "$BG_DIR" "$BG_LINK"

node - "$ROOT/tests/qmljs.js" "$TPARSE" <<'NODEEOF'
// ThemeParsers.backgroundMaxBytes, encodePath, and parseBackgroundList: the scan
// output is one file name per line; a line is kept only when it is a bare
// allowed-extension image name, resolved under the backgrounds directory, and
// the list sorts by name so the picker order is stable. The url is the path
// percent-encoded per segment, so a name holding # or ? cannot be read as a URL
// fragment or query by the thumbnail.
const qmljs = require(process.argv[2]);
const check = qmljs.checker('theme');
const tp = qmljs.load(process.argv[3]);
const list = (output, dir) => tp.parseBackgroundList(output, dir);
const names = (output, dir) => list(output, dir).map(e => e.name);
check('backgrounds/max-bytes', tp.backgroundMaxBytes(), 33554432);
check('backgrounds/names', names('b.png\na.JPG\nnotes.txt\nbig.webp\n', '/bg'), ['a.JPG', 'b.png', 'big.webp']);
check('backgrounds/order-stable', names('z.png\na.png\nm.png', '/bg'), ['a.png', 'm.png', 'z.png']);
check('backgrounds/path', list('a.png\n', '/bg')[0].path, '/bg/a.png');
check('backgrounds/empty-dir', list('a.png\n', '')[0].path, 'a.png');
check('backgrounds/url-encoded', list('a#b.png\n', '/bg')[0].url, 'file:///bg/a%23b.png');
check('backgrounds/url-space', list('a b.png\n', '/bg')[0].url, 'file:///bg/a%20b.png');
check('backgrounds/drop-extension', names('a.gif\nb.PNG\n', '/bg'), ['b.PNG']);
check('backgrounds/drop-path', list('a/b.png\n', '/bg'), []);
check('backgrounds/drop-dotdot', list('..\n.\n', '/bg'), []);
check('backgrounds/drop-pipe', list('a|b.png\n', '/bg'), []);
check('backgrounds/drop-control', list('a\tb.png\n', '/bg'), []);
check('backgrounds/drop-hidden', list('.hidden.png\n', '/bg'), []);
check('backgrounds/empty', list('', '/bg'), []);
check('backgrounds/non-string', list(null, '/bg'), []);
NODEEOF

echo "theme: all ok"
