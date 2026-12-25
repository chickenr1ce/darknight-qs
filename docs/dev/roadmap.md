# Roadmap

Planned work that is not done yet, and ideas already turned down. Shipped work
is recorded in `docs/adr/`, `docs/user/` and git history, so an item leaves this
file when it ships.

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

### Laptop live session

Checks that need hands on the laptop (`denkbuch-cachyos`); the rest of the
laptop modules was verified over SSH on 2026-12-11:

- The Fn brightness and keyboard-backlight keys change the level and raise the
  OSD.
- The brightness wheel and slider change the level too.
- Unplugging and replugging the charger flips the battery's charging state.
- Wi-Fi: connect to a known and a new secured network, forget one, radio off and
  on.
- Bluetooth: pair, connect and disconnect a device, adapter off and on.
- Mirroring, with an external display attached.

### Dashboard cards from a user folder

Step 2 of the dashboard card slot (ADR 0024): the slot also lists cards the user
drops into a folder, with a starter template and a short guide. Find out first
whether a QML file outside the config can import `qs.components` and
`qs.services`; if not, the folder has to live inside the config.

## Declined

Raise one of these again only when its reason no longer holds.

- An item contract inside `ContextMenu`: speculative, no friction since the
  launcher menu-item set moved behind `AppService`.
- A readership gate on `SystemMonitor`: the Performance tab records every
  sample.
- Deriving the polkit state elsewhere: no change in that code since.
- Lock tokens with units: no observed bug.
- A dashboard menu-host module: two hosts (Apps, Workspaces); a third reopens it.
- `PerformanceHistory` owning the view model: one consumer and no bug.
- `diskMinScale` and `netMinScale` in `Globals`: tuning constants for one view.
- Declaring a bar module key fully in one place: fights ADR 0021 and the static
  slot ids in `shell.qml`; an unknown key warns and hides instead.
- Splitting `BluetoothService`: already deep, with its own logic module and gate.
- An idle inhibitor: private API and no demand.
- A schema for persisted settings: `StateFile` owns the load guard and
  `saveJson`; parsing stays per service.
- The matugen pipeline: the palette comes from `colors.toml`, not the wallpaper.
  GTK, icon themes, rofi and a theme-switching keybind are deferred.
- Chrome and Helium theming: tried in November 2026 and reverted.
