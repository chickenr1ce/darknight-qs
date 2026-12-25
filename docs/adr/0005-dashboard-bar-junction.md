# ADR 0005: dashboard card joins the bar with a concave fillet

Date: 2026-09-25. Feature: dashboard-settings (`#02`).

## Context

`#01` shipped the dashboard as a centered card toggled from the bar center.
`#02` attaches it to the bar. The reference screenshot is a floating card
with convex corners and a drop shadow, so it fixes the layout but says
nothing about the junction: there is no bar in it. Attached with the shared
`Globals.panelRadius` (9), the card's two convex top corners leave
background-coloured notches against the bar's straight bottom edge, so the
card reads as detached and merely touching.

## Decision

Attached mode shapes the junction as a concave fillet. The card widens to
`dashboardWidth + 2 × junctionRadius` and arcs are centred outside the body
at `(bodyL − r, r)` and `(bodyR + r, r)`, tangent to the bar's bottom edge
and to the card's side, so bar and card read as one surface.

- Default `r = 16`, user adjustable `0..32`; `0` renders the square join, so
  one property covers both.
- The value lives on `DashboardService.junctionRadius`. `PanelShell` gains an
  opt-in `junctionRadius` (default `0`) so quick panels keep plain chrome.
  Ticket `#03` adds the settings control and its state-file persistence.
- Top margin is 31: a 1px underlap beneath the bar, safe because both
  surfaces are `Colors.panel`. The border stroke runs left-arc → side →
  bottom → side → right-arc, omitting the top straight segment, so no line
  crosses the join.
- The input mask is a nested `Region` matching the outline: the window rect,
  minus one strip per side below the fillet, minus one ellipse per top corner
  whose quadrant is exactly the fillet's notch (the ellipse's lower half lies
  outside the body, where the desktop shows). That keeps the widened window's
  empty side strips from swallowing clicks meant for the desktop.
- The widened window is clamped to `panelEdgeMargin`; the card body shifts
  inward by up to `r` only when the screen runs out.

## Alternatives considered

- **Convex rounded top corners (the reference shape).** Two notches at the
  join; the card reads as detached. This is the state the ticket started in.
- **Square top, radius 0.** No notch and no new geometry, but a hard right
  angle against a bar whose own corners round at 9. Kept as the `r = 0` case
  of the same property rather than a separate mode.
- **Copying the reference's curvature.** It is a floating card over wallpaper
  with a drop shadow, so its corner radius is a different problem; it cannot
  answer a junction that does not exist in it.

## Consequences

- The window widens to 752 at `r = 16` and shifts left by `r`; the anchor
  clamp and the input mask both follow the widened window, not the body.
- The 1px underlap depends on bar and card sharing `Colors.panel`; a future
  border or gradient on either surface would expose it.
- `r = 16` exceeds `panelPadding` (12), but content is inset from the body, so
  it stays clear of the fillet at every radius in range.
- Motion is unchanged. The entrance translates from 8px above final, so the
  shaped top crosses the bar while opening; that is a verify-live item, and
  the fix if it reads is to drop the upward translate in attached mode.

The verdict came from `.scratch/dashboard-settings/prototype-junction.html`
(variants A/B concave at r=9/16, C/D convex anchors, E square).

## Amendments

- 2026-09-28 (dashboard-settings Spec review): the settings control and its
  state-file persistence, promised to `#03` above, did not ship. `#03` reopened
  and moved settings to a Hyprland-managed window (ADR 0007) with no dashboard
  section, so `DashboardService.junctionRadius` stayed a fixed
  `Globals.junctionRadiusDefault` (16) with no `FileView`. The claim that the
  radius is user adjustable 0 to 32 is pending, tracked by
  `.scratch/dashboard-junction-radius/issues/01-junction-radius-control.md`.
  The geometry, the default, and `Globals.junctionRadiusMax` are unchanged; only
  the control and its persistence are outstanding.

- 2026-09-30 (dashboard-junction-radius): the control and its persistence
  shipped. `DashboardService.junctionRadius` persists to the
  `dashboard-junction` state file behind the `StateFile` load guard, and the
  Settings Dashboard section exposes it over `0..Globals.junctionRadiusMax`
  through `components/Slider.qml`. The default, `Globals.junctionRadiusMax`,
  and the geometry are unchanged.

- 2026-10-10 (dashboard-slide): attached mode no longer fades. It slides
  down from behind the bar: `PanelShell` drives one `reveal` value (0..1) and
  places the panel at `-height × (1 − reveal)`, so the window's top edge clips
  it and the shaped top never crosses the bar. Open runs 240ms with OutCubic,
  close runs 180ms with InCubic (`Globals.dashboardOpenMs`/`dashboardCloseMs`).
  Floating panels keep the fade and 8px drop, but the fade now renders through
  a layer while it runs. Unlayered, the translucent chrome and the cards
  stacked on it faded separately, so the cards seemed to outlive the panel.
  Two more fixes came out of a 120fps capture. First, Hyprland's own layer fade
  ran on top of the slide, so the dashboard maps as `quickshell-dashboard` and
  a `no_anim` layer rule (documented in `docs/user/app-launcher.md`) turns that
  fade off. Second, the launcher emptied its rows as soon as close began, which
  collapsed the card before it slid. Its rows now stay until the window unmaps.
  The input mask's height follows the slide (`height × reveal`), so during the
  slide a click on the strip the card has not yet covered reaches the desktop.
- 2026-10-20 (motion-review): the slide now runs 200ms open and 180ms close,
  both on the strong ease-out curve `Globals.easeOutCurve`; the InCubic close
  delayed the moment the user watches. A dashboard opened from the keyboard
  (any `dashboard` IPC call, which the Super tap uses) skips the opening slide
  (`DashboardService.keyboardOpened`), since a launcher opened that often
  should not animate. It still slides closed: Enter and Ctrl+digit launch on
  the key press, and an instant close would unmap with the key held, handing
  the keyboard back mid-press (`docs/dev/input-traps.md`). The 180ms close is a
  buffer for that release, not a guarantee. Reduced motion swaps the slide
  for a fade, and the input mask drops to zero as the fade-out starts.
