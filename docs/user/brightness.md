# Brightness

The bar's brightness module shows the screen backlight as a percent. Scroll on
it to step the level to the next multiple of 5%, and click it with any mouse button to open the brightness card below it.
Machines with a keyboard backlight also get a keyboard row in the card, and a
short keyboard OSD appears when the keyboard level changes.

The module hides itself when neither a screen backlight nor a keyboard backlight
is found. It reads `/sys/class/backlight` and `/sys/class/leds/*::kbd_backlight`,
and it writes through `brightnessctl`, so `brightnessctl` must be installed. When
it is missing, the module stays hidden and the IPC calls answer an error.

## What the card shows

- **Screen**: a slider from 0 to 100%. The floor is 1%, so the screen never goes
  fully dark from the shell.
- **Keyboard**: a slider over the keyboard's own levels, shown only when a
  keyboard backlight exists.

Steps land on multiples of 5%. A backlight with only a few hardware levels moves
one level at a time instead, so its percentages can fall between them.

Hardware keys update the module and the card, because the shell polls the
sysfs levels every 2 seconds. Writes are coalesced: a fast run of scroll steps
sends only the latest value to `brightnessctl`.

## Hyprland keybinds (Lua)

Add these to your binds file and run `hyprctl reload`. They replace the stock
brightness binds rather than adding alongside them:

```lua
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("quickshell ipc call brightness up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("quickshell ipc call brightness down"), { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessUp", hl.dsp.exec_cmd("quickshell ipc call brightness kbdUp"), { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("quickshell ipc call brightness kbdDown"), { locked = true, repeating = true })
```

The keyboard OSD appears for `kbdUp`, `kbdDown`, `kbdCycle`, and `kbdSet`. Screen
changes from the keys do not raise an OSD; the bar and card show them instead.

The IPC functions are listed in `docs/user/ipc.md` under `brightness`.
