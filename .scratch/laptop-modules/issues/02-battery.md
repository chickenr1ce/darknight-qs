# 02 — Battery module

**Status:** implemented (pending laptop live check, ticket 06)
**Blocking:** 06
**Blocked by:** 01

## Objective

Battery level and charging state in the bar, with a quick panel for details and
power profile, and a low-battery warning that replaces Omarchy's
`omarchy-battery-alert.service`.

## Acceptance criteria

- `services/BatteryService.qml` singleton built on `Quickshell.Services.UPower`:
  `available` (true when `UPower.displayDevice` is a laptop battery and present),
  `percent`, `charging`, `timeText`, `glyph`. Formatting and glyph choice live in
  `services/BatteryLogic.js` as pure functions.
- `modules/Battery.qml`: glyph + percent; tooltip shows state and time to
  full/empty; left click opens `windows/BatteryCenter.qml`.
- `windows/BatteryCenter.qml`: level, state, time remaining, and a power-profile
  selector bound to `PowerProfiles.profile` (power-saver / balanced /
  performance; options present only when the daemon offers them).
- Low-battery notifications at 15% and 5% while discharging, sent once per
  threshold crossing (reset on charge), via the shell's existing notification
  path. Thresholds live in `BatteryService` and are editable in a `battery`
  settings section registered per `docs/dev/settings-sections.md`.
- `scripts/test-panel-logic.sh` (or a new `scripts/test-battery.sh` wired into
  `scripts/check.sh`) tests `BatteryLogic.js`: glyph buckets, time formatting
  including unknown time, and threshold-crossing logic.
- `BarVisibilityService` `battery.available` binds `BatteryService.available`.
- Desktop: module, panel and settings section absent; boot-check `loaded`.

## Amendments

- 2026-12-11: Deferred; not in the requested scope (Wi-Fi, brightness, mirroring).
- 2026-12-11: Scope replaced by the user's request (estimated time left,
  power-saving/normal toggles, fast-charge toggle). Delivered: `BatteryService`
  (UPower display device, `PowerProfiles`, rate in watts from `changeRate`),
  `modules/Battery.qml` (glyph, percent, time left while discharging, tooltip),
  `windows/BatteryCenter.qml` (level, state, time or "Calculating...", rate,
  profile selector, Fast charge toggle), IPC target `battery`
  (`status`, `profile`, `fastCharge`), `docs/user/battery.md` with the udev
  rule, `scripts/test-battery.sh` wired into `scripts/check.sh`. Fast charge
  writes the kernel `charge_types` attribute (`Fast` / `Standard`) through a
  Process; the toggle is hidden when unsupported and disabled when not
  writable. Dropped from this round: low-battery notifications (15% / 5%), the
  `battery` settings section and thresholds, and the threshold-crossing logic
  tests; they are out of scope and remain open for a later ticket.
