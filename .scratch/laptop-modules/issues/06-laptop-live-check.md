# 06 — Live check on the laptop before the reinstall

**Status:** ready-for-human
**Blocking:** the CachyOS reinstall of `thinkbook-15`
**Blocked by:** 02, 03, 04, 05

## Objective

Prove the four modules on the real hardware while the laptop still runs
Omarchy, so the reinstall loses nothing.

## Acceptance criteria

- The branch boots on the laptop in place of Omarchy's waybar
  (`scripts/restart.sh --probe <worktree>`), boot-check `loaded`.
- Battery: percent matches `upower -i`; unplug/replug flips the charging
  state; power profile switch shows in `powerprofilesctl get`.
- Brightness: wheel, slider and the Fn brightness keys all change the screen
  and raise the OSD.
- Wi-Fi: scan lists networks; connect to a known network and a new secured one;
  forget works; radio off/on works.
- Bluetooth: pair and connect a device (headphones or controller), disconnect,
  adapter off/on.
- Desktop still unchanged after merging.

## Amendments

- 2026-12-11: Scope is brightness (screen + keyboard), Wi-Fi and mirroring
  (ticket 07). The laptop currently runs Omarchy; this check needs the shell
  booted there with `scripts/boot-check.sh`. On 2026-12-11 the laptop's SSH
  host key at 192.168.178.91 no longer matched `known_hosts`; confirm the
  machine before trusting the new key.
- 2026-12-11 (laptop reinstalled with CachyOS, now `denkbuch-cachyos`; the
  new host key is expected). Run on the laptop over IPC:
  - Brightness: found `amdgpu_bl1` and `platform::kbd_backlight` (max 2).
    `up`/`down` move the screen and raise the OSD; `kbdCycle` goes 1 → 2 → 0 → 1.
    Fixed: reads now use `brightness`, since amdgpu rounds `actual_brightness`
    and 5% steps drifted (100 → 94 → 99).
  - Wi-Fi: `status` reports the connected network and signal; the panel
    lists the scan. Connect, forget and radio off/on not run remotely
    (they would drop the SSH session).
  - Mirroring: `display list` shows `eDP-1` only; needs an external display.
  - Fn brightness keys and keyboard-backlight keys still to press by hand.
  - Spamming brightness showed a stale level: the Fn keys call
    `quickshell ipc call` on the default config path, which failed while the
    worktree ran via `-p` (fallback brightnessctl, 2 s poll). The laptop's
    `~/.config/quickshell` now links to this worktree. Separately, an async
    sysfs read begun before a write could land after it and roll the level
    back; fixed with read/write generations (`BrightnessLogic.readIsCurrent`).
    Verified: 8 rapid `up` calls show the final level at 0.1 s and it holds.
  - Battery (02): `battery status` matches `upower -i` (percent, state, time,
    rate). `fastCharge true/false` writes `[Fast]`/`[Standard]` (udev rule
    `/etc/udev/rules.d/90-battery-charge-types.rules` installed); measured
    22 W → 31 W charge rate at ~70%. `profile power-saver/balanced` switches
    power-profiles-daemon; unknown names are rejected.
  - Bar on a 1536 px (1.25 scale) laptop bar: the centred title now elides
    between the clusters instead of overlapping media; Wi-Fi shows glyph only
    via the new per-machine "Show network name in bar" switch.
