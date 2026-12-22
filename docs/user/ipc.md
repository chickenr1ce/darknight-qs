# IPC targets

The shell answers a set of IPC targets, so a Hyprland keybind, a script, or the
`qs-theme` CLI can open a panel, toggle Do Not Disturb, change the volume, or
lock the session without touching the bar. Each target is an `IpcHandler` on the
service that owns its state; the running instance registers them, and
`quickshell ipc show` lists what an instance exposes.

## How to call

```sh
quickshell ipc call <target> <function> [args]
```

When more than one instance is running, pass the pid before `call`
(`quickshell ipc --pid <pid> call ...`) so the call reaches the intended one;
`docs/dev/debugging-quickshell.md` covers finding the pid. Most functions return
a short string that the call prints. The bar-anchored toggles (`calendar`,
`notifications`, `cava`, `audio`, `bluetooth`, `wifi`) answer `ok` when the request reached the bar module and
an `error: ...` message when it cannot; `power` is declared `void`, prints
nothing, and is a no-op when its module is hidden.

## Targets

### `power`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | — | Toggles the power panel under the bar's power glyph. A no-op when the power module is hidden. |
| `close` | — | — | Closes the panel. |

### `lock`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `lock` | — | — | Locks the session with the shell's lock screen. The only call that sets `WlSessionLock.locked`. |
| `status` | — | JSON | `locked`, `authState`, `attempts`, `powerOpen`, `previewOpen`, `previewPhase`. |

The preview calls (`preview`, `previewState <idle|typing|checking|failed|power>`)
exist only in an instance booted with `QUICKSHELL_DEV_PROBE=1`; `scripts/capture.sh`
sets it for its throwaway instance. They never lock. See
[lock screen](lock.md).

### `calendar`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: clock module is hidden` | Opens or closes the calendar under the primary monitor's clock, the same anchor a click uses. |
| `close` | — | `ok` | Closes the panel. |

### `notifications`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: notifications module is hidden` | Opens or closes the notification center under the bar's bell. |
| `close` | — | `ok` | Closes the center. |

### `cava`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: cava module is hidden` | Opens or closes the Cava visualiser panel under the bar's cava module. |
| `close` | — | `ok` | Closes the panel. |

### `audio`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: audio module is hidden` | Opens or closes the audio card under the bar's audio module. |
| `close` | — | — | Closes the card. Returns nothing. |

### `bluetooth`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: bluetooth module is hidden` | Opens or closes the Bluetooth panel under the bar's Bluetooth module. |
| `close` | — | — | Closes the panel. Returns nothing. |
| `power` | — | `on` / `off` / `error: no adapter` / `error: blocked by rfkill` | Turns the default adapter on or off and reports the requested state. |
| `status` | — | JSON | `available`, `enabled`, `discovering`, and the `connected` and `paired` device names. |

### `wifi`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: wifi module is hidden` | Opens or closes the Wi-Fi panel under the bar's Wi-Fi module. |
| `close` | — | — | Closes the panel. Returns nothing. |
| `status` | — | JSON | `available`, `enabled`, `connected`, `ssid` and `signal` (percent) while connected, and `networks` (visible count). |

### `dashboard`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `ok` / `error: no screen` | Toggles the attached dashboard card on the focused monitor. |
| `open` | — | `ok` / `error: no screen` | Opens the card on the Dashboard tab. |
| `apps` | — | `ok` / `error: no screen` | Toggles the app launcher: opens on the Apps tab when closed, switches to Apps when open on another tab, closes when Apps is showing. |
| `performance` | — | `ok` / `error: no screen` | Toggles the Performance tab: opens on it when closed, switches to it when open on another tab, closes when it is showing. |
| `close` | — | `ok` | Closes the card. |
| `settings` | `<section>` | `ok: <section>` / `error: no section <name>` / `error: no screen` | Opens the card on the Settings tab, deep-linked to a section. |

Valid `<section>` keys, each declared by a `windows/*SettingsView.qml`: `apps`,
`audio`, `bluetooth`, `calendar`, `cava`, `dashboard`, `fonts`, `keyboard`, `layout`, `media`,
`monitors`, `motion`, `notifications`, `theme`, `themed-apps`, `weather`. A name that is not one of these
is rejected with `error: no section <name>`; a name with characters outside
`a-z0-9-` is echoed back as `?`.

### `dnd`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `toggle` | — | `on` / `off` | Flips Do Not Disturb and reports the new state. |
| `on` | — | `on` | Turns Do Not Disturb on. |
| `off` | — | `off` | Turns Do Not Disturb off. |
| `status` | — | `on` / `off` | Reads the state without changing it. |

DND persists across restarts in the `notifications` state file under
`$XDG_STATE_HOME/quickshell/` (by default
`~/.local/state/quickshell/notifications`), and is restored on the next start.

### `volume`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `up` | — | status | Steps the default output up by 5%. Never lowers the volume; caps at 100% unless it is already above. |
| `down` | — | status | Steps the default output down by 5%. |
| `set` | `<percent>` | status | Sets the default output to an integer percent, clamped to 0–100. |
| `mute` | — | status | Toggles mute. |
| `status` | — | status | Reads the default output without changing it. |

The status return is the current percent (for example `55`; it can exceed `100`
on an amplified output), `muted`, or `error: no sink` when there is no default
output. `up`, `down`, and `set` change the level only, never the mute state.
`up` and `down` step by `Globals.volumeStep` (5): `up` rounds up to the next
multiple of the step, `down` rounds down, and neither crosses 0 or, for a normal
output, 100.

### `bar`

The bar's module order, one global left/right layout (ADR 0021). The keys are
the bar modules: `clock`, `workspaces`, `tray`, `cava`, `media`, `audio`, `bluetooth`,
`notifications`, and `power`.

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `order` | — | JSON | The current order, for example `{"left":["clock","workspaces","tray"],"right":["cava","media","audio","bluetooth","notifications","power"]}`. Reads without changing it. |
| `move` | `<key> <section> <index>` | `ok` / `error: unknown key <key>` / `error: unknown section <section>` | Moves one module to `<index>` in `left` or `right`. A move that leaves the order unchanged still answers `ok` and writes nothing. |
| `reset` | — | — | Restores the default order. Returns nothing. |

The examples are bare words, so they run unchanged in fish:

```fish
quickshell ipc call bar order
quickshell ipc call bar move power left 0
quickshell ipc call bar reset
```

The order is one layout for every monitor's bar and persists in the
`bar-layout` state file under `$XDG_STATE_HOME/quickshell/`; `move` and `reset`
persist it when the order changes, and a drag in the bar edits the same order. Settings → Layout →
"Reset bar order" is the mouse route to `reset`.

### `battery`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `status` | — | JSON | `{"percent", "state", "timeSeconds", "rateW", "profile", "chargeType"}`; `timeSeconds` is 0 when unknown, `chargeType` is empty without fast-charge support. |
| `profile` | `<name>` | `ok` / error | Sets `power-saver`, `balanced` or `performance`; `performance` errors when the daemon does not offer it. |
| `fastCharge` | `<true\|false>` | `ok` / error | Writes `Fast` or `Standard` to `charge_types`. Errors when unsupported or not writable (see `docs/user/battery.md`). |

Every function answers `error: no battery` on a machine without one.

### `brightness`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `up` | — | status | Steps the screen backlight up to the next multiple of 5%. |
| `down` | — | status | Steps the screen backlight down to the next multiple of 5%, with a floor of 1%. |
| `set` | `<percent>` | status | Sets the screen backlight to an integer percent, clamped to 1–100. |
| `kbdUp` | — | status | Steps the keyboard backlight up one level and raises the keyboard OSD. |
| `kbdDown` | — | status | Steps the keyboard backlight down one level and raises the keyboard OSD. |
| `kbdCycle` | — | status | Steps the keyboard backlight up one level, wrapping from the brightest back to off, and raises the keyboard OSD. |
| `kbdSet` | `<level>` | status | Sets the keyboard backlight to an integer level, clamped to 0 through its maximum, and raises the keyboard OSD. |

The status return is `ok` when the request reached the service, or
`error: no screen backlight` / `error: no keyboard backlight` when that device is
absent. See `docs/user/brightness.md` for the keybinds.

### `keyboard`

| Function | Args | Returns | Notes |
| --- | --- | --- | --- |
| `set` | `<layout>` | `ok` / `error: unknown layout` / `error: keyboard layout not read yet` | Switches every keyboard to an XKB layout, such as `us`, or a variant, such as `"us(intl)"`. |
| `reset` | — | `ok` / `error: keyboard layout not read yet` | Goes back to the layout in the Hyprland config. |
| `current` | — | layout code | The layout in use. |

See `docs/user/keyboard.md` for how a pick and the config interact.

### Other targets

- `theme` — the `qs-theme` CLI drives it (`refresh`, `list`, `current`, `set`,
  `background`); see `docs/user/qs-theme.md`.
- `display` — mirrors one monitor onto another, or returns it to extended:
  - `mirror <output> <source>` makes `<output>` show `<source>`'s picture. Both
    must be enabled and the source must not already mirror; `<output>` must not
    be the source of another display. Replies `ok: requested` or `error: ...`;
    the reply means the request was sent, not that the layout has changed.
  - `extend <output>` ends mirroring on `<output>`. It restores the mode,
    position and scale remembered before mirroring started; if nothing was
    remembered, it falls back to the preferred mode, automatic position and
    scale 1. Replies `ok: requested` or `error: ...`.
  - `list` prints a JSON array of `{ name, disabled, mirrorOf }`, where
    `mirrorOf` is `""` when the display is not mirroring.

  Mirroring is runtime-only: a config reload or reboot restores the configured
  layout. Settings → Monitors has the same control as a per-row Mirror menu.
- `devprobe` — an opt-in debugging surface; see
  `docs/dev/debugging-quickshell.md`.

## Placement

- `power`, `calendar`, `notifications`, `cava`, `audio`, `bluetooth`, and `wifi` open under their bar
  trigger on the primary monitor, the same anchor a click uses. The trigger
  module registers the anchor while it is visible, so a hidden module has
  nothing to open under: the toggle answers `error: ...` (`calendar`,
  `notifications`, `cava`, `audio`, `bluetooth`, `wifi`) or does nothing (`power`).
- `dashboard` opens on the Hyprland-focused monitor, falling back to the primary
  monitor, then to the first screen. `dashboard settings <section>` opens on the
  same monitor, deep-linked. `dashboard apps` uses the same monitor and is the
  intended Super keybind target.
- A toggle that would open a panel within about 300 ms of that panel closing from
  an outside click or an IPC `close` is ignored, so the close gesture does not
  immediately reopen it.

## Hyprland keybinds (Lua)

Add lines to `~/.config/hypr/modules/binds.lua` (or wherever your binds live),
then run `hyprctl reload`. Pick combos your config doesn't already use (`SUPER + C`
closes the active window in the default `binds.lua`):

```lua
hl.bind("SUPER + D", hl.dsp.exec_cmd("quickshell ipc call dashboard toggle"))
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("quickshell ipc call calendar toggle"))
hl.bind("SUPER + N", hl.dsp.exec_cmd("quickshell ipc call notifications toggle"))
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd("quickshell ipc call cava toggle"))
hl.bind("SUPER + SHIFT + D", hl.dsp.exec_cmd("quickshell ipc call dnd toggle"))
```

The volume OSD reacts to any writer, so media keys already bound to `wpctl`
show it too. Routing them through the `volume` target is optional; it gives the
shell's 5% snapping and never raises an amplified output further. To switch,
replace the existing `XF86Audio*` binds (don't add these alongside them):

```lua
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("quickshell ipc call volume up"), {
    locked = true,
    repeating = true
})
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("quickshell ipc call volume down"), {
    locked = true,
    repeating = true
})
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("quickshell ipc call volume mute"), {
    locked = true,
    repeating = true
})
```

See `docs/adr/0017-volume-osd.md` for how the OSD decides when to show.
