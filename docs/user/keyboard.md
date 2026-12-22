# Keyboard layout

Settings → Keyboard shows the layout in use. Press **Change**, type a language
or a code (`german`, `us`, `eu`), and click a result. It applies to every
keyboard at once.

The pick stays after a reboot and wins over `kb_layout` and `kb_variant` in the
Hyprland config; `kb_options` is left alone. The shell does not edit the config.
**Reset** goes back to the config's layout, which is shown under the row. Picking
that same layout from the list does the same thing.

The pick starts with the shell, so the login screen keeps its own layout. A
keyboard with its own `kb_layout` in an `hl.device` block keeps that one.

## Hyprland keybinds (Lua)

```lua
hl.bind("SUPER + F1", hl.dsp.exec_cmd("quickshell ipc call keyboard set de"))
hl.bind("SUPER + F2", hl.dsp.exec_cmd("quickshell ipc call keyboard set 'us(intl)'"))
```

The IPC functions are listed in `docs/user/ipc.md` under `keyboard`.
