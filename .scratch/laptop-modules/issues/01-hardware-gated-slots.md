# 01 — Hardware-gated bar slots

**Status:** done
**Blocking:** 02, 03, 04, 05
**Blocked by:** —

## Objective

Give the bar a way to carry modules that exist only on some machines, and
reserve the four laptop keys, so 02–05 each add a module without touching the
same lines in `shell.qml`, `BarVisibilityService` or `BarLayoutService`.

## Acceptance criteria

- `services/BarVisibilityService.qml` `modules` gains `battery`, `brightness`,
  `wifi` and `bluetooth` entries, each with an `available` boolean (existing
  entries are always available). A new `isAvailable(key)` returns it, and
  `isVisible(key)` returns false for an unavailable key.
- Availability is a binding to a per-domain property, stubbed to `false` in this
  ticket (e.g. `BatteryService.available`), which 02–05 replace with the real
  detection. No module file is created here beyond what the stubs need.
- `services/BarLayoutService.qml` default `right` order includes the four keys
  before `notifications`; unavailable keys are skipped by the layout and by the
  layout editor's drag targets. Saved layouts lacking the keys still load
  (keys appended), and saved layouts containing them load on a machine without
  the hardware.
- `windows/LayoutSettingsView.qml` hides visibility toggles for unavailable
  modules.
- `shell.qml` has one `BarSlot` per new key (`idBatterySlot`, `idBrightnessSlot`,
  `idWifiSlot`, `idBluetoothSlot`) added to `idBarModules.slots`, each holding a
  placeholder the feature ticket replaces.
- `scripts/test-bar-layout.sh` covers: unavailable key absent from the computed
  layout; old saved layout without the keys; saved layout with the keys on a
  machine without them.
- On the desktop, `scripts/boot-check.sh` reports `loaded` and the bar is
  pixel-identical to `main` (compare `scripts/capture.sh` screenshots).

## Amendments

- 2026-12-11: Scope narrowed to the keys the user asked for: `brightness` and
  `wifi` only. Battery is deferred; Bluetooth shipped on `main` ungated (the
  desktop has an adapter). Placeholder modules are `modules/Brightness.qml` and
  `modules/Wifi.qml`; stub services `BrightnessService` / `WifiService` expose
  `available: false`. Default right order: `cava, media, audio, brightness,
  wifi, bluetooth, notifications, power`.
