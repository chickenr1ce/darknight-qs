# 04 — Wi-Fi module

**Status:** done (pending live check, ticket 06)
**Blocking:** 06
**Blocked by:** 01

## Objective

Wi-Fi state in the bar and a panel to scan, connect to and forget networks,
replacing Omarchy's `impala` launcher.

## Acceptance criteria

- `services/WifiService.qml` singleton on `Quickshell.Networking`: `available`
  (a `WifiDevice` exists — the desktop has only wired, so false there),
  `enabled` (toggle Wi-Fi radio), `connectedNetwork`, `networks` (sorted by
  connected, known, signal; logic in `services/WifiLogic.js`), `scan()`,
  `connect(network, psk)`, `forget(network)`.
- `modules/Wifi.qml`: signal-strength glyph (disconnected / off states
  distinct); tooltip shows SSID and signal; click opens
  `windows/WifiCenter.qml`.
- `windows/WifiCenter.qml`: radio toggle, network list with security and
  signal, connect (password prompt only for secured unknown networks), forget,
  and visible failure text from `ConnectionFailReason`. Keyboard navigation
  matches the other centers (`components/PanelKeyboardLogic.js`).
- Scanning runs only while the panel is open.
- Tests for `WifiLogic.js` (sort order, glyph buckets, failure-reason text)
  wired into `scripts/check.sh`.
- Desktop: absent (wired only); boot-check `loaded`.
