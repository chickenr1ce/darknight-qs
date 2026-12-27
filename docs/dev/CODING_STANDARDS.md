# Coding Standards — Quickshell

Rules for QML and `scripts/*.sh` changes, enforced in review. Framework
behaviour lives beside it, read by topic:

| Touching | Read |
| --- | --- |
| Layout, bindings, delegates, animation, glyphs, service APIs | `docs/dev/qml-traps.md` |
| Focus, grabs, pointer, wheel, Hyprland dispatch | `docs/dev/input-traps.md` |
| A surprising lint result, a `qmldir` module | `docs/dev/lint-notes.md` |
| `Process`, `FileView`, state files | `docs/dev/quickshell-io-notes.md` |

A newly found trap goes in the matching file, not here.

---

## 1. QML `id` Naming Convention

The root element of a file is `id: root`; every other id is `id` plus a
PascalCase purpose, with a type suffix when it helps: `idClockLabel`,
`idWorkspaceButton`, `idCpuProcess`. `scripts/lint-conventions.sh` checks the
form; the review checks that the name says what the element is for, so `idText`
or `idTimer` is a finding.

---

## 2. Component Encapsulation & Sizing Conventions

### Sizing Contract via `implicitWidth` / `implicitHeight`
- Reusable components (e.g. `ModuleBox`) must **never assume their parent is a `Layout`** and must not declare `Layout.*` properties on their root item.
- Sizing constraints (`minWidth`, `maxWidth`) must be computed directly within `implicitWidth`:
  ```qml
  implicitWidth: {
      let w = idModuleBoxLayout.implicitWidth + (2 * root.horizontalPadding);
      if (root.minWidth > 0) w = Math.max(w, root.minWidth);
      if (root.maxWidth > 0) w = Math.min(w, root.maxWidth);
      return w;
  }
  ```

### Layout Host Pattern
- `ModuleBox` acts as a layout host wrapping an internal `RowLayout`.
- Children declared inside `ModuleBox` are reparented to the internal layout via `default property alias content: idModuleBoxLayout.data`.
- Simple single-item modules do not need manual anchors or margins; `ModuleBox` handles vertical centering and padding automatically.

---

## 3. Dynamic Content & Visual Stability

### Handling Long / Unbounded Text (e.g., Media Player)
- Use `maxWidth` on the container combined with native Qt text elision on child text items.
- Inside layout-hosted containers, configure eliding text items with:
  ```qml
  Text {
      id: idMediaLabel
      Layout.fillWidth: true
      elide: Text.ElideRight
  }
  ```
- **Avoid arbitrary string slicing in JavaScript** (e.g., `substring(0, 39) + "…"`); let Qt Quick perform accurate sub-pixel text elision.

### Stabilizing Fluctuating Numbers (e.g., CPU, Memory, Volume)
- **Do not use whitespace string padding** (e.g., `padStart(2, " ")`). It causes asymmetric visual gaps on the left side of single-digit numbers.
- **Stabilize using `minWidth` and centered text**: Set `minWidth` on the `ModuleBox` to accommodate the maximum expected number of digits, and center the label:
  ```qml
  Text {
      id: idCpuLabel
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignHCenter
  }
  ```
- Alternatively, use zero-padding (`padStart(2, "0")`) if a digital gauge / sysmon style is explicitly desired.
- **Keep state-swapped controls laid out**: when a control appears/disappears
  with state (e.g. Clear All on empty history, badge on zero count), keep it
  laid out `disabled` (dim + inert) or reserve its width instead of hiding it,
  so siblings never slide.

---

## 4. QML Layout & General Best Practices

- **Never mix `anchors` and `Layout.*` on the same item.**
- **Versionless imports (Qt 6):** Use `import QtQuick` and `import QtQuick.Layouts` without version numbers.
- **Prefer declarative bindings** over imperative JavaScript assignments in signal handlers.
- **Font family roles**: Iosevka (`Globals.fontFamily`) is the bar/module
  identity; `Globals.uiFontFamily` (Geist) is the reading-surface family for
  notification toasts, the notification center, the dashboard, and future prose
  UI. Both, plus the icon family, are user-selectable in Settings → Fonts and
  persisted by `FontService`; the names here are the shipped defaults. Text
  sizes on reading surfaces come from the named `Globals.ui*Size` scale; never
  hardcode pixel sizes there. The dashboard's type roles are in
  "Dashboard type roles" below.
- **Reserve glyph width**: state-swapped glyphs
  (e.g. bell / slashed bell) differ in advance width and reflow the bar on
  swap. List the variants in `PanelModule.reservedGlyphs` (elsewhere use
  `WidestText`), so the swap never moves siblings (verified live 2026-09-13).
- **No comments unless absolutely necessary**: the code states the what, `docs/`
  keeps the why. Keepers are machine directives (`// qmllint disable ...`,
  `//@ pragma`, shebangs) and user-manual docstrings cited as docs. Trap
  knowledge belongs in `docs/`, not beside the code.

### Dashboard type roles

Every `Text` in the dashboard fills one role. The Control row is the shell's
shared control scale for pill and button labels, not a dashboard-only style; its
example names the control whose label takes the role. Family is
`Globals.uiFontFamily` (Geist) throughout. The role sets size, weight, and
tracking. `tnum` is not a role: set `features: ({ "tnum": 1 })` on any readout
whose digits change while it is visible, so they do not jitter in place.

| Role | Size | Weight | Tracking | Example id |
| --- | --- | --- | --- | --- |
| Hero | `Globals.uiDisplaySize` 28 | `Font.DemiBold` | none | `idWeatherTemp` |
| Primary | `Globals.uiBodySize` 14 | `Font.DemiBold` | none | `idPlayerTrack` |
| Row label | `Globals.uiBodySize` 14 | `Font.Normal` | none | `idUsageLabel` |
| Value | `Globals.uiCaptionSize` 12 | `Font.Medium` | none | `idUsageValue` |
| Field label | `Globals.uiCaptionSize` 12 | `Font.Medium` | `Globals.uiLetterSpacing` | `idSystemSpecLabel` |
| Section caption | `Globals.uiCaptionSize` 12 | `Font.Medium` | `Globals.uiLetterSpacing` | `idThemeCaption` |
| Hero caption | `Globals.uiCaptionSize` 12 | `Font.Medium` | none | `idWeatherCity` |
| Secondary | `Globals.uiCaptionSize` 12 | `Font.Normal` | none | `idPlayerArtist` |
| Control | `Globals.uiPillSize` 13 | `Font.Medium` | none | `idPlayerDeviceChip` |

- Field labels and section captions track; values do not. All three are
  `uiCaptionSize` `Font.Medium`, so the tracking is what separates a metadata
  label (RAIN, KRNL, Theme) from a data value (usage percent, sink percent).
  Hero caption is a static context line, the weather city name, so it stays
  untracked as well.
- Two control scales, chosen by level. Navigation tabs (Dashboard, Media,
  Performance, Workspaces) are page-level and use the 14 Primary or Row scale;
  inline buttons and chips use the `uiPillSize` 13 Control scale. The selected
  treatment differs with the scale: an active tab turns DemiBold and gains an
  underline, while a highlighted pill stays Medium and gains a fill.
- `NET` is a row label, not a field label. It labels a data row the way CPU, GPU,
  and RAM do, and it sits in the network footer, not in a label and value
  metadata list. Keep it at `uiBodySize` `Font.Normal` with no tracking.

### Leave Qt's layout defaults out

On a plain item, `Layout.minimumWidth: 0` and
`Layout.alignment: Qt.AlignVCenter` restate the default, and
`scripts/lint-conventions.sh` fails on them. A nested layout is different: its
minimum defaults to its content's, so `Layout.minimumWidth: 0` is what lets the
text inside it elide.

### Attribute Ordering: `Layout.*` directly under `id`

Attached `Layout.*` properties come **immediately after the `id` line**, before all
property declarations, bindings, and other attributes:

```qml
// ✅ correct
Text {
    id: idMediaLabel

    Layout.fillWidth: true

    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Colors.accent
}

Rectangle {
    id: idWorkspaceButton

    Layout.fillWidth: true

    required property int index
    implicitWidth: 40
}
```

```qml
// ❌ wrong — Layout.* buried among assignments/properties
Text {
    id: idMediaLabel
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Colors.accent
    Layout.fillWidth: true
}
```

This ordering is a deliberate project style choice and intentionally overrides the
ORD-1 rule of generic QML linters (which expect attached properties after plain
assignments). Treat ORD-1 flags on `Layout.*` placement as false positives.

---

## 5. Design Language for Panels and Plugins

All panels and plugins share tokens and primitives; never invent a parallel visual vocabulary.

### No new primitive

- If a panel needs a button, card, header, or shell, extend the shared component in `components/` (`PanelShell`, `PanelHeader`, `Card`, `IconButton`, `PillButton`, `PressFeedback`, `PressScale`).
- A heading inside a panel is a `SectionLabel` (uppercase caption, below the `PanelHeader` title in weight); sections in a `Globals.listSpacing` column are split by a `SectionDivider`. `scripts/lint-conventions.sh` fails a `text: ....toUpperCase()` heading in `windows/` or `modules/`.
- New panels compose `PanelShell` plus `PanelHeader`; new rows and cards compose `Card`. Ad-hoc `Rectangle` plus `MouseArea` buttons are off-limits.

Text and small controls have one component per role. Set only what differs:

| Component | For |
| --- | --- |
| `UiText` | reading-surface text, body size |
| `HintText` | muted caption that hides while empty |
| `Caption` | spaced label naming the value beside it |
| `SectionLabel` | heading inside a panel |
| `BarText`, `BarReadout` | bar label; glyph plus reserved-width value |
| `BarTooltip` | hover readout below a bar module; never Qt Quick Controls' `ToolTip` |
| `InputField` | single-line text field with a placeholder |
| `ScrollArea` | vertical scroll container with the shared bar and wheel |
| `WidestText` | slot width that must not move when its text changes |
| `HoverFade`, `EaseOut` | the two shared animations |
| `ErrorShake` | rejected-input shake, set as `transform` |
| `PanelModule` | bar module that opens a panel |
| `OsdWindow` | transient on-screen readout |

A bar-triggered panel's service extends `services/PanelService.qml`
(`panelState`, `barAnchor`, the toggle and close functions).

### No copied rows

- Two settings rows or sections that share a shape compose one shared component (`SettingsToggleRow`, `SettingsSliderRow`, `SettingsDropdownRow`, or a section view such as `CavaSettingsView`) rather than a copy. A control's label and hint live in the shared component once, never per section.
- A value row counts as a row: two label/value rows that share a shape (label, value, their own `TextMetrics`, and a `Slider`) compose one component, not a copy. `components/SettingsSliderRow.qml` owns that shape; `CavaSettingsView` and `DashboardSettingsView` compose it.

### No raw values

- Colors, type sizes, radii, spacing, and durations come from `config/Colors.qml` or `config/Globals.qml` by role name (`Colors.panel`, `Colors.accent`, `Globals.panelPadding`, `Globals.cardRadius`), never hardcoded hex or pixel literals.
- Bar identity defaults to Iosevka (`Globals.fontFamily`, user-selectable in
  Settings → Fonts); reading surfaces use the named Geist scale
  (`Globals.ui*Size`). Text sizes on reading surfaces never hardcode pixels.
- **Panel sizes follow `Globals.uiScale`**: declare a size that holds panel text
  as `root.px(<n>)` in `Globals.qml`, and wrap a component's own number in
  `Globals.px(<n>)`. Bar tokens (`barHeight`, `fontPixelSize`, `barSpacing`) stay
  unscaled, so never use a scaled token in the bar.
- Glyphs come from `config/Icons.qml` through `components/Icon.qml`; never write a nerd-font glyph literal in a module. The registry is the single source of truth for icon codepoints, so no glyph depends on fontconfig fallback picking a foreign family.

### Distro logo

The bar power icon and the dashboard system block show the host's logo from
`/etc/os-release`, read once by `services/SystemInfo.qml` (`distroGlyph`), not
from fastfetch, so the icon is right at login. The ID-to-glyph table is the one
exception to the `Icons.qml` rule above: it lives in `services/DistroLogic.js`
beside the parser, and `Icons.qml` keeps no logo constants. An unknown or
unreadable host shows the Tux glyph.

To add a distro:

1. Add one row to `DISTRO_GLYPHS` in `services/DistroLogic.js`, keyed by the
   exact os-release `ID`, with a `// nf-linux-<name> U+Fxxx` comment that
   matches the glyph.
2. Add the same `id:codepoint` pair to the `EXPECTED` list in the DistroLogic
   block of `scripts/test-dashboard-data.sh`.

Derivatives with no row of their own resolve through `ID_LIKE`, so add a row
only for a distinct logo.

The glyphs are `nf-linux-*` (U+F300-U+F385). The icon font must include them,
or fontconfig falls back to another family. Symbols Nerd Font 3.4 or newer is
needed for `nobara` (U+F380) and `cachyos` (U+F385); older installs show a box.

### No layout reflow on state change

- Reserve width with `WidestText` or `minWidth` for state-swapped text and glyphs; keep disabled controls laid out (dim plus inert) instead of hiding them.
- Panels use a fixed canvas plus input `mask` Region (see `PanelShell`); never bind window height to animated content.

---

## 6. Shell scripts

Conventions for the shell scripts under `scripts/`. `scripts/lint-shell.sh`
(shellcheck at warning severity) covers the mechanical rules; this section
covers the judgement calls it cannot check.

### Shebang and dialect

A `#!/bin/sh` script stays POSIX: no `[[ ]]`, `local`, `mapfile`, arrays, or
`pipefail`. The test and lint scripts are `#!/usr/bin/env bash` and may use them.

### Errors and output

`die "message"` writes `script: message` to stderr and exits 1; fail loudly and
early. `say "message"` writes progress to stderr, so a command's stdout stays
machine-readable. Results a caller parses go to stdout, one per line.

### Untrusted text

Strip control characters from any name, URL, or tool error that came from
outside the script before printing it, so an escape sequence cannot reach the
terminal. `safe` removes every control character for a single line; `safe_lines`
keeps newlines so a block listing holds its shape.

### Validate before you write

Resolve and check every argument first, then mutate. One bad argument leaves the
target unchanged. A batch verb refuses the whole batch on the first problem
rather than half-applying it.

### Symlinks and paths

Refuse a symlinked source, destination, or any directory a write or delete
traverses. A destructive verb takes a slug: exactly one plain path segment,
lowercased, with no `/`, no `..`, no leading dot, and characters limited to
`a-z0-9._+-`. That makes the path it names the only path it can touch. Delete
only a plain file directly under the intended directory, never with `rm -r`.

### Options and operands

Long options are `--name value`. `--` ends option parsing, so an operand that
begins with `-` is reachable (`qs-theme remove-background -- -wall.png`). An
unknown `--option` is an error, not an operand.

### The theme-root seam

`qs-theme` writes the theme root itself for `install`, `remove`, and the
background verbs; the running shell owns the catalog, the selection, and the
applied background. After a theme-root write, ping the shell best-effort
(`quickshell ipc call theme refresh >/dev/null 2>&1 || true`) so it rescans
without a restart. The write still succeeds when the shell is down.

### Tests

Every `scripts/*.sh` change gets a headless `scripts/test-*.sh` check wired into
`scripts/check.sh`. The check runs offline: clone a local fixture repository
instead of reaching the network, and put a stub `quickshell` on `PATH` instead
of contacting the running shell.

The gate runs from a git hook, where git exports `GIT_DIR`, `GIT_WORK_TREE`, and
`GIT_INDEX_FILE`. A check that runs `git -C <tempdir> ...` must clear those
first or it retargets this repository; `scripts/check.sh` unsets them at the top,
so run a new git-using check through the gate rather than on its own.

---

## 7. Verification and review

Verification is `scripts/check.sh`, which runs its gates in parallel
(`QS_CHECK_JOBS` caps them), so a gate must not share files or ports with another:
type lint (`scripts/lint.sh`, which fails on
an unresolved type name), style lint (`scripts/lint-review.sh`), shell lint
(`scripts/lint-shell.sh`, skips when shellcheck is not installed), the repo's
own structure rules (`scripts/lint-conventions.sh`, which lists them), the headless
`scripts/test-*.sh` gates, and `scripts/check-live-log.sh` (skips when no
instance is running). A gate that could not run something reports `skip` with the
reason, never `ok`; say so at hand-off. CI runs the gate in an Arch container
with `QS_CHECK_STRICT=1`, which fails a skip unless `ALLOWED_SKIPS` in
`scripts/check.sh` names the gate; a check that needs a new tool adds its package
to `.github/workflows/check.yml`. The style linter is vendored at
`scripts/qt_qml_lint.py` (BSD-3-Clause, The Qt Company). `scripts/check.sh`
never boots an instance, so a change the shell loads also needs
`scripts/boot-check.sh <config>`: it boots the config in a throwaway instance
under a private D-Bus session and fails unless the log shows
`Configuration Loaded` with no error signatures. `scripts/smoke-toasts.sh` is a
separate deliberate run because it boots its own instance and sends toasts; it
is the regression gate for the notification toast layer. A `pre-commit` hook
(`.githooks/`, enabled once per clone with `git config core.hooksPath .githooks`)
runs the gate; bypass a single commit with `--no-verify`.

### Pure QML logic and its tests

Pure logic (parsing, formatting, ordering, clamping) lives in a `.pragma library`
JS file beside its service: `services/WeatherLogic.js`, `SpotifyLogic.js`,
`MprisLogic.js`, `MonitorLogic.js`, `SystemLogic.js`, `AudioLogic.js`,
`SettingsLogic.js`, `CalendarLogic.js`, `PowerLogic.js`, `LockLogic.js`,
`CoalescedRunLogic.js`, `AppLogic.js`, plus the shared
`services/StateParsers.js`, `services/ThemeParsers.js`, `services/Json.js` and
`services/MenuLogic.js`. `config/ScreenLogic.js` and
`components/PanelPlacementLogic.js` do the same beside `Globals` and
`PanelShell`. A logic file pulls in another with `.import`. The QML service
imports it and keeps its public functions as one-line delegates; a binding that
reads service state passes that state in as an argument so it stays reactive.
The delegates stay because they are the service's interface, not to satisfy a
grep.

Its tests run the real file under node through `tests/qmljs.js`, not a Python
copy of the logic, so a broken shipped file fails the gate. Logic bound to a QML
timer, process, or type that node cannot load runs as the shipped type over
stubbed neighbours: `tests/fixtures/panels` under an offscreen `qs`, or
`tests/dashboard-card.qml` under `qmltestrunner`. `tests/mutation-probe.sh`
plants one bug at a time and reports which checks catch it; run it by hand, it
is not a gate.

Behaviour is tested at the interface: a `*Logic.js` file under node through
`tests/qmljs.js`, a live type through `qmltestrunner` or an offscreen `qs`, a
`scripts/*.sh` change through a fixture run. Text greps stay only for structure
rules — a single owner of a concern, a forbidden dependency, a registry or
self-import, a trust boundary. Do not grep for a property name, binding text, a
function body, or a call count: `qmllint` and `boot-check.sh` already catch a
rename or a load failure, and anything visual needs a live test.

Review fanout: default to one spec pass plus one QML pass over the final diff,
each starting from `git diff` and the ticket rather than re-reading the codebase,
and verify any shell-semantics claim, and any Qt API claim through `qt-docs`,
before reporting it. Fix every High and Medium finding, then review the final
diff again with fresh reviewers, until a round reports neither.
