# Battery

The bar's battery module shows a level glyph and the percent. While the battery
discharges and UPower has an estimate, it also shows the time left, for example
`68% 2:10`. The glyph switches to a charging variant while charging. Hover for
the state, time to full or empty, and the charge or discharge rate in watts.
Click it to open the battery card below it.

The module hides itself when `UPower.displayDevice` is not a present battery, so
a desktop shows nothing.

## What the card shows

- **Level**, **State**, **Time left** (or **Time to full** while charging), and
  **Rate** in watts. The time reads "Calculating…" while UPower reports no
  estimate yet.
- **Power profile**: Power saver, Balanced and Performance, bound to
  power-profiles-daemon. Performance appears only when the daemon offers it.
- **Fast charge**: shown when the battery's `charge_types` attribute lists
  `Fast`. On means `Fast` is the active charge type, off means `Standard`. If
  `Long_Life` (conservation mode) is active the toggle shows off, and turning it
  on switches to `Fast`. On the ThinkBook 15 G3 the charge rate at about 70% went from 22 W to 31 W.

## Fast charge permission

The shell writes `/sys/class/power_supply/<BAT>/charge_types` (the
`ideapad_laptop` driver exposes it, for example `Fast [Standard] Long_Life`).
The file is root-only by default, so the toggle stays disabled until it is
group-writable. Install this udev rule as
`/etc/udev/rules.d/90-battery-charge-types.rules`:

```
ACTION=="add|change", SUBSYSTEM=="power_supply", KERNEL=="BAT*", RUN+="/bin/sh -c 'f=/sys%p/charge_types; [ -e $f ] && chgrp wheel $f && chmod g+w $f'"
```

Then reload it and re-trigger the battery, and be in the `wheel` group:

```bash
sudo udevadm control --reload && sudo udevadm trigger --subsystem-match=power_supply --action=change
```

The card re-checks writability each time it opens.

## Not included

Low-battery notifications are not part of the module.

The IPC functions are listed in `docs/user/ipc.md` under `battery`.
