# Input, focus and Hyprland traps

Keyboard focus, pointer routing and Hyprland behaviour that surprised us, each
with the pattern that works. To reproduce one live, see
`docs/dev/debugging-quickshell.md`.

## Keyboard focus and surfaces

- **`PanelWindow` takes no keyboard focus by default**: `focusable` is false
  (layer-shell keyboard interactivity None), so `TextInput.forceActiveFocus()`
  succeeds Qt-side while the compositor keeps routing keys to the focused app
  (verified 2026-09-12). Any window hosting text input needs `focusable: true`
  (on-demand: focus on click only, never stolen unprompted).
- **Hand the keyboard back once, with no key held, after the surface unmaps**:
  the `wl_keyboard.enter` that returns focus lists held keys, and gamescope
  replays them, so closing on an Escape press opened CS2's pause menu. A
  keyboard handed back while the surface is still mapped re-arms a game's
  pointer lock with the pointer on the panel, and Hyprland, locked, never
  hit-tests it back, so mouse look dies until a workspace switch.
  `PanelShell` closes on the Escape release and keeps keyboard focus and the
  `PanelGrab` grab through the closing slide (verified live 2026-10-18, CS2
  under gamescope).
- **Nothing outside the panel layout takes input by default**: `PanelShell`
  masks the window's input to the layout rect, so an overlay drawn past it,
  still inside the window canvas, shows but is dead to clicks. Grow the layout
  in-flow by default: the expanding dropdown list pushes rows down exactly like
  the calendar settings view (verified live 2026-09-16). An overlay that must
  hang past the card, like the Apps context menu below a short card, passes its
  rect item to `PanelShell.inputOverlay`, which joins the mask (verified live
  2026-10-10). A separate `PopupWindow` received no pointer input over the
  dashboard on Hyprland, so do not use one for this.
- **Never close or unmap a surface while a press on the bar is held**: Hyprland
  sends the bar a button release a few milliseconds after any panel surface or
  the tray menu unmaps, which ends the hold. Defer the close to the release
  (found live 2026-10-18; ADR 0021).
- **The bar stays in the `PanelGrab` whitelist**: dropping it clears the focus
  grab the moment a menu opens while the pointer is still over the bar (verified
  live 2026-10-12).

## Pointer and wheel

- **Hover probes must sit above StyledText**: text items rendering StyledText
  accept hover themselves and shadow a probe placed underneath. Put the probe
  topmost with `Qt.NoButton` so clicks pass through, and route the covered
  controls' highlights via probe-relative geometry instead of `containsMouse`.
- **Wayland wheel events carry a `pixelDelta`, and Qt labels every pointer
  `touchpad`**: Hyprland and Qt Wayland attach a small `pixelDelta` (15) to an
  ordinary mouse wheel whose `angleDelta` is 120, and `event.device.type` is
  `PointerDevice.TouchPad` for every pointer, because Qt Wayland registers only
  its gesture device, so the device type cannot pick the scroll path. Key on
  the scroll phase instead: a finger source (a touchpad) reports `ScrollBegin`
  or `ScrollUpdate` (1:1 on `pixelDelta`), while a discrete wheel reports
  `Qt.NoScrollPhase` (step on `angleDelta`) (verified live 2026-10-09;
  `SmoothWheel` and `SmoothWheelLogic.isContinuousPhase`). A rare
  `axis_source_continuous` device (a free-spin wheel) also reports
  `NoScrollPhase`, so it takes the stepped path; QML exposes no axis source to
  tell the two apart.
- **A wheel overlay must consume the whole touchpad gesture**: `Flickable` handles
  wheel events itself, and a `ScrollBegin` (often with no delta) makes it record
  a press position. If a later event of that gesture leaks too, such as one at an
  edge where the overlay has nothing to move, it drags from that stale position
  and the view jumps back to where the gesture began. `SmoothWheel` accepts every
  wheel event while its view overflows (reproduced offscreen 2026-12-29 with
  phased `QWheelEvent`s marked `MouseEventSynthesizedBySystem`; without that
  source `Flickable` takes its angle path and the jump does not show).
- **A pointer handler above a `MouseArea` starves it**: a handler in an overlay
  `Item` stacked over a module takes the press, so the module's `MouseArea`
  never sees a click. A `TapHandler` or `PointHandler` on the parent never fires
  either while a child `MouseArea` holds the exclusive grab; a parent
  `DragHandler` (`target: null`) still gets a passive grab, and its
  `grabChanged` is the one signal that survives (found live 2026-10-18;
  `tests/bar-slot-handlers.qml`, ADR 0021).

## Hyprland

- **`HyprlandToplevel.address` omits the `0x` prefix**: the `address:` window
  selector needs it, so prepend `0x` when missing (verified live 2026-09-13).
  Selecting by `class:` needs no prefix.
- **Focusing a Hyprland window warps the cursor**: snapshot the position first
  (`hyprctl cursorpos`) and restore it after with
  `hl.dsp.cursor.move({ x, y })`; focus stays on the window
  (verified live 2026-09-13).
- **Focusing a workspace on another monitor warps the cursor there**
  (`cursor.warp_on_monitor_change`), and restoring the snapshot moves it back
  onto the old monitor. Hold `cursor.no_warps` on for the dispatch instead.
  Hyprland then returns monitor focus to the cursor's monitor, but with the
  dashboard open only on the next pointer motion, so the focused-workspace
  highlight flickers; refocus that monitor in the same Lua call
  (`HyprlandDispatch.focusWorkspaceInPlace`; verified live 2026-11-11,
  Hyprland 0.57.2).
- **`hyprctl keyword` is dead under Hyprland's Lua config parser**:
  `hyprctl keyword monitor DP-2,disable` prints `keyword can't work with
  non-legacy parsers. Use eval.` and no-ops, so a `Process` around it updates
  no state (verified live 2026-10-06, Hyprland 0.56.2 with the quattro Lua
  config). Configure monitors through `hyprctl eval 'hl.monitor({ … })'`;
  ADR 0016.
