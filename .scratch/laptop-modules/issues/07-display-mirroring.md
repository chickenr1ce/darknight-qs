# 07 — Display mirroring

**Status:** done (pending live check, ticket 06)
**Blocking:** 06
**Blocked by:** —

## Objective

Mirror one display onto another (laptop panel onto a projector or TV over
HDMI) and switch back to an extended layout, from Settings → Monitors and by
IPC, without editing the user's Hyprland config.

Discovered after ticket 01: requested by the user alongside Wi-Fi and
brightness on 2026-12-11.

## Facts

- Hyprland 0.57 with the Lua config: `hyprctl eval 'hl.monitor({ output = "HDMI-A-1", mirror = "eDP-1" })'`
  (`HL.MonitorSpec.mirror`, see `/usr/share/hypr/stubs/hl.meta.lua`).
  `MonitorService.setEnabled` already applies runtime monitor specs this way
  through `MonitorLogic.setEnabledSpec` and `HyprlandDispatch.escapeLua`.
- `hyprctl monitors all -j` reports `mirrorOf` (`"none"` when not mirroring).
- Like the existing on/off toggle, the change is runtime only: a config reload
  or reboot restores the configured layout. Say so in the settings hint.

## Acceptance criteria

- `MonitorService.applyMonitors` records `mirrorOf` per monitor (`""` for
  `"none"`/missing). New `MonitorService.setMirror(name, source)`: `source`
  `""` ends mirroring (re-applies the monitor's mode, position and scale, as
  `setEnabled(true)` does), otherwise mirrors `name` onto `source`. It shares
  the existing busy/settle/watchdog path (`toggleBusy`), so a mirror and an
  on/off toggle never run at once.
- The spec string is built in `services/MonitorLogic.js` (`setMirrorSpec(output,
  monitor, source, names)`), returning `null` for: unknown source, source equal
  to the output, a disabled monitor, a source that itself mirrors (no chains),
  or no change. Names go through `HyprlandDispatch.escapeLua`.
- `windows/MonitorSettingsView.qml`: each monitor row gains a "Mirror"
  `Dropdown` (`Off` + every other enabled, non-mirroring monitor), shown only
  when more than one monitor exists; locked while `toggleBusy`. Search labels
  per `docs/dev/settings-sections.md`.
- IPC on the existing monitors target if one exists, otherwise a new
  `display` target: `mirror <output> <source>`, `extend <output>`, and
  `list` (JSON of name, disabled, mirrorOf). Documented in `docs/user/ipc.md`.
- Tests for `setMirrorSpec` and the `mirrorOf` parse under node, wired into
  `scripts/check.sh` (extend the existing monitor test script if there is one).
- Never run a real `hyprctl eval` mirror in tests or boot checks: the desktop
  has two live monitors (DP-1, DP-2) and the user is on them.
