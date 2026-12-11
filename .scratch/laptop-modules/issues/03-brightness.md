# 03 — Brightness module and OSD

**Status:** done (pending live check, ticket 06)
**Blocking:** 06
**Blocked by:** 01

## Objective

Screen brightness in the bar, adjustable by wheel and slider, with an OSD on
change and brightness keys that work without Omarchy's bindings.

## Acceptance criteria

- `services/BrightnessService.qml` singleton: `available` (a device exists under
  `/sys/class/backlight`), `fraction` (0–1), `setFraction(f)`, `step(dir)`.
  Reads via `brightnessctl -m` (or the sysfs files through `FileView`), writes
  via `brightnessctl set N%` through `Quickshell.Io.Process`; follow
  `docs/dev/quickshell-io-notes.md` for Process lifecycle and polling. Rapid
  wheel steps coalesce (`services/CoalescedRun.qml`) instead of spawning one
  process per tick. Step size and clamp (minimum 1%, never 0) live in
  `services/BrightnessLogic.js`.
- External changes (keys, other tools) are picked up: watch
  `/sys/class/backlight/*/actual_brightness` rather than polling on a timer
  where `FileView` allows it.
- `modules/Brightness.qml`: glyph + percent, wheel steps, click opens a slider
  panel `windows/BrightnessCenter.qml` reusing `components/Slider.qml`.
- `windows/BrightnessOsd.qml` modelled on `windows/VolumeOsd.qml`
  (click-through, same geometry tokens), raised on any brightness change.
- IPC: `brightness up|down|set <pct>` on the shell's IPC handler, so Hyprland
  binds `XF86MonBrightnessUp/Down` to `qs ipc call brightness up` (document the
  bind lines in `docs/`; do not edit the user's Hyprland config).
- Tests for `BrightnessLogic.js` (step, clamp, parse of `brightnessctl -m`
  output) wired into `scripts/check.sh`.
- Desktop: absent; boot-check `loaded`.

## Amendments

- 2026-12-11: Add keyboard backlight. `BrightnessService` also exposes
  `kbdAvailable` (a `/sys/class/leds/*::kbd_backlight` device exists),
  `kbdLevel`, `kbdMax` (small integer steps, e.g. 0–2 on the ThinkBook),
  `setKbdLevel(n)` and `kbdStep(dir)` / `kbdCycle()` (wraps to 0 after max),
  via `brightnessctl --device=<name>`; the device is discovered, not hardcoded.
  `BrightnessCenter` shows a second, stepped "Keyboard" control under the
  screen slider when `kbdAvailable`. The OSD shows the keyboard level (with a
  keyboard glyph) when it changes through the shell. IPC gains
  `brightness kbdUp|kbdDown|kbdCycle|kbdSet <n>`; document
  `XF86KbdBrightnessUp/Down` binds next to the screen ones. `available` stays
  true when either device exists; the bar module shows screen brightness, or
  the keyboard level alone if there is no backlight.
