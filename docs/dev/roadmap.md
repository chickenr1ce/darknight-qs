# Roadmap

Planned work that is not done yet. Completed plan artifacts are frozen under
`docs/plans/archive/` (index: `docs/plans/README.md`). Decisions behind shipped
work are in `docs/adr/`; domain terms in `CONTEXT.md`; coding rules in
`docs/dev/CODING_STANDARDS.md`.

Last updated: 2026-11-26.

## Open

### Multi-monitor live session

Checks only a human with the monitors can run, and daily use never exercises
them. Run them in one sitting and record the date:

- Hotplug: Phase 5 shipped DP-1 gating and the 1–5 / 6–10 workspace split, but
  the unplug run never happened. Source: the `Variants` block in `shell.qml`.
  Each output unplugged and replugged, the bar recreates with no errors.
- Workspaces tab (ADR 0019), verified live on one monitor only: the two- and
  three-monitor layouts, Float/Tile and Fullscreen from the window menu, the
  menu flipping and scrolling near a screen edge, and a middle click on an
  editor with unsaved changes still prompting to save.
- From architecture review 16: a quick panel opened over a fullscreen game
  hands the keyboard and pointer back on close.

## Done

- Architecture review 17, closed 2026-11-26
  (`docs/plans/archive/17-architecture-review.html`, decision ledger): the
  panel-logic gate split into one gate per module; a settings section declared
  once (`components/SettingsSection.qml`, `SettingsLabel.qml`) with a
  reachability test; media transport and player selection behind
  `MprisPlayers` / `MprisLogic.select`; `CoalescedRun` closes a launch at most
  once; one calendar zone run on boot; disabled `PillButton`s dim through
  `Globals.disabledOpacity`; unknown bar module keys warn and hide; the sink
  cycle step in `AudioLogic`; the theme-targets ADR renumbered to 0023. Closed
  without a change: the app-launcher gate flake (15 of 15 runs passed), the
  audio card persistence check (WirePlumber owns the restore; file a bug if it
  fails), and the idle inhibitor candidate (dropped).

- Architecture review 12, closed: one `CoalescedRun` module for every Process
  lifecycle, the launcher menu-item set behind `AppService`, gates that test
  behaviour at the interface (`CODING_STANDARDS.md` §7), the Background
  lifecycle in `services/ThemeBackground.qml`, one guarded playback progress
  rule in `MprisLogic.js`, the workspace submenu built from a plain snapshot,
  one Firefox profile discovery in `scripts/firefox_profile.py`, and the power
  arm/confirm rules in `PowerLogic.js`. Cards 08, 10 and 11 were declined; the
  status block records why (`docs/plans/archive/12-architecture-review.html`).
- Persisted-settings schema: decided against a schema. `StateFile` owns the
  load guard and a `saveJson(payload)` helper, so every JSON writer goes through
  it; parsing stays per service.
- Logic tests run the shipped code: pure parsing, formatting and ordering moved
  into per-service `.pragma library` modules (`services/*Logic.js`, see
  `CONTEXT.md`), tested under node through `tests/qmljs.js` instead of Python
  copies. `tests/mutation-probe.sh` catches 15 planted bugs, up from 0; the Cava
  settings save waits for the state file to load like the rest.
- Displays: turn an output off or back on from Settings → Monitors through
  `hyprctl eval` plus the Lua `hl.monitor` API, with the last display guarded.
  ADR 0016.
- Theme switching: omarchy v4 (`quattro`) theme directories as the palette
  source, live repaint, and desktop retint (Hyprland, kitty, hyprlock). The
  switcher is the Settings Theme section plus the dashboard Theme block, with
  each theme's backgrounds pickable per theme. ADRs 0010 and 0011. The matugen
  pipeline is dropped (the palette comes from `colors.toml`, not the wallpaper);
  GTK, icon themes, rofi, and a switching keybind are deferred.
- Bundled darknight theme: `assets/themes/darknight` (the old hardcoded
  `config/Colors.qml` fallback, plus two backgrounds) is seeded into the theme
  root by `scripts/install.sh`, and `ThemeService` selects it when no selection
  is saved, so a fresh install has a theme in the picker. ADR 0010 amendment.
- Waybar migration, Phases 0–7
  (`docs/plans/archive/01-master-quickshell-migration.html`).
- Unified slab (`02`), notifications exploration and spec (`03`, `04`),
  architecture review (`docs/plans/archive/06-architecture-review.html`),
  deepening (`07`).
- Calendar: month view, events, agenda, and world clocks. ADR 0001 (panel
  placement) and ADRs 0002–0004 (iCal backend and per-calendar fetch).
- Weather: dashboard block with city search. `docs/user/weather.md`.
- Cpu module: deleted 2026-09-23; the bar slot went to cava. Restore from git
  history if a CPU readout earns daily use.
- Polkit agent: a native Quickshell authentication dialog
  (`services/PolkitService.qml` + `windows/PolkitDialog.qml`, B2 "Context
  Runner"), replacing the external `polkit-kde-agent`. ADR 0015; the 2026-08-23
  incident is closed in `docs/incidents/polkit-agent-incident.md`.
- IPC targets: `power`, `calendar`, `notifications`, `cava`, `audio`,
  `dashboard`, `dnd`, and `volume` `IpcHandler`s, with the bar-anchor wiring
  extracted into `services/BarAnchor.qml` and the per-module trigger adapter
  into `services/PanelTrigger.qml` so a bar-panel IPC toggle reuses the click
  path. DND state persists in the `notifications` state file. User page
  `docs/user/ipc.md`.
- Audio card: right-clicking the bar's audio module opens a floating card
  (`windows/AudioCenter.qml`) with output, input (default mic, volume, live
  level meter, "in use by"), and a per-app mixer, replacing `pavucontrol` as
  the everyday path. Defaults go through `AudioService` with `wpctl
  set-default`; WirePlumber restores every choice, so the shell adds no state
  file. ADR 0020; user page `docs/user/audio.md`.
- Volume OSD: an event-driven level readout (`windows/VolumeOsd.qml`) raised by
  PipeWire volume or mute changes from any source, bottom-center on the focused
  monitor, click-through, and off-switchable in Settings → Audio. ADR 0017.
- App launcher: the dashboard's Apps tab (`windows/DashboardAppsView.qml`,
  `services/AppService.qml`, `services/AppLogic.js`) replaces the Media
  placeholder: ranked search with Pinned/Recent/All sections, inline
  Focus/Kill/Pin on a running app, a shared context menu, absolute-workspace
  launch through the Hyprland Lua API, a hidden-apps Settings section, and the
  `dashboard apps` IPC target. ADR 0018; user page `docs/user/app-launcher.md`.
- Workspaces tab: the dashboard's Workspaces tab
  (`windows/DashboardWorkspacesView.qml`, `services/WorkspaceService.qml`,
  `services/WorkspaceLogic.js`) shows one non-wrapping row of workspace maps per
  enabled monitor, each map drawing its windows at their real positions. Left
  click on a map or a window switches to that workspace, a drag moves a window to another workspace, a right
  click opens the window menu, and a middle click closes the window gracefully.
  ADR 0019; user page `docs/user/workspaces-tab.md`.
- Cava restart backoff: a repeatedly crashing cava process retries at 1.5 s,
  doubling to a 30 s ceiling, and a settings-driven restart does not count as a
  crash (`services/CavaLogic.js`).
- Portable scratch dirs: scripts create temp dirs under `${TMPDIR:-/tmp}`
  instead of a fixed path, and `scripts/lint-shell.sh` guards against
  reintroducing the old one.
