# 05 — Bluetooth module

**Status:** done
**Blocking:** 06
**Blocked by:** 01

## Objective

Bluetooth state in the bar and a panel to power the adapter, pair, connect and
disconnect devices, replacing Omarchy's `bluetui` launcher.

## Acceptance criteria

- `services/BluetoothService.qml` singleton on `Quickshell.Bluetooth`:
  `available` (`Bluetooth.defaultAdapter` non-null), `enabled`, `devices`
  (connected first, then paired, then discovered; logic in
  `services/BluetoothLogic.js`), `setDiscovering(bool)`, `connect(device)`,
  `disconnect(device)`, `pair(device)`, `forget(device)`.
- `modules/Bluetooth.qml`: off / on / connected glyphs; tooltip lists connected
  device names and battery where the device reports it.
- `windows/BluetoothCenter.qml`: adapter toggle, device list with state and
  battery, pair/connect/disconnect/forget actions. Discovery runs only while
  the panel is open and stops on close.
- Tests for `BluetoothLogic.js` (sort order, glyph choice, battery text)
  wired into `scripts/check.sh`.
- Gating: on a machine with no adapter the module is absent. Note the desktop
  may have an adapter; if it does, the module is allowed to show there — record
  which in the hand-off.
- boot-check `loaded`.

## Amendments

- 2026-12-11: Shipped on `main` as the Bluetooth feature commit (bar module, quick panel, settings), not hardware-gated.
