# Laptop modules: battery, brightness, Wi-Fi, Bluetooth

## Why

The laptop (`thinkbook-15`, ThinkBook 15, AMD Lucienne iGPU) moves from Omarchy
to CachyOS and will run this shell. Omarchy's bar and helper TUIs currently
provide battery, brightness, Wi-Fi and Bluetooth; this shell has none of them.
They must exist and be verified on the laptop *before* the reinstall.

## Laptop facts (checked 2026-11-12)

| Need | Hardware / service on the laptop | Source in the shell |
| --- | --- | --- |
| Battery | `/sys/class/power_supply/BAT1`, `ACAD`; `upower` active; `power-profiles-daemon` enabled | `Quickshell.Services.UPower` (`UPower.displayDevice`, `UPowerDevice`, `PowerProfiles`) |
| Brightness | `/sys/class/backlight/amdgpu_bl1`; `brightnessctl` installed | `brightnessctl` via `Quickshell.Io.Process` (no native module) |
| Wi-Fi | NetworkManager active, iwd inactive | `Quickshell.Networking` (`Networking`, `WifiDevice`, `WifiNetwork`) |
| Bluetooth | `bluetooth.service` active | `Quickshell.Bluetooth` (`Bluetooth.defaultAdapter`, `BluetoothDevice`) |

## Rules for every module

- **Hardware-gated.** A module is absent from the bar, the layout editor, the
  visibility toggles and the settings rail on a machine without the hardware.
  The desktop (`cachyos-alexiz`) must look exactly as it does today.
- **Follows the existing shape.** Bar module in `modules/`, state in a
  `services/` singleton with pure logic in a sibling `*Logic.js`, quick panel in
  `windows/<Name>Center.qml`, settings per `docs/dev/settings-sections.md`.
  Model on `modules/Audio.qml` + `services/AudioService.qml` +
  `windows/AudioCenter.qml` + `windows/VolumeOsd.qml`.
- **No Omarchy dependencies** (`omarchy-*` scripts, `impala`, `bluetui`); they
  will not exist after the reinstall.
- Gate: `scripts/check.sh` and `scripts/boot-check.sh <worktree>` per
  `docs/dev/CODING_STANDARDS.md`.

## Tickets

1. `01-hardware-gated-slots` — the shared plumbing; blocks the rest.
2. `02-battery`
3. `03-brightness`
4. `04-wifi`
5. `05-bluetooth`
6. `06-laptop-live-check` — human, on the laptop, before the reinstall.

02–05 are independent of each other and can run as parallel slices once 01 is
done.

## Amendments

- 2026-12-11: Resumed with a narrower scope: Wi-Fi (04), brightness including
  keyboard backlight (03), and display mirroring (new 07). Battery (02)
  deferred; Bluetooth (05) already on `main`. 01 done in the worktree.
