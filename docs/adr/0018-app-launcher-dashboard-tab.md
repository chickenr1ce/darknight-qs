# ADR 0018: the app launcher is a dashboard Apps tab

Date: 2026-10-09. Feature: app-launcher (plan 09).

## Context

Apps launched from a rofi script bound to Super. It looks foreign next to the
native panels, knows nothing about the active theme, and has no mouse story
beyond click-to-launch: no pin, hide, focus, close, or desktop actions without a
terminal.

The dashboard's Media tab was a "Coming soon" placeholder. The player already
lives on the Dashboard page, so the tab held nothing. The dashboard is an
attached card with a concave junction (ADR 0005) and an established focus and
cursor path (`services/HyprlandFocus.qml`), and it lives outside
`services/Panels.qml`, so a quick panel can open beside it.

## Decision

The launcher is the dashboard's Apps tab, built from
`windows/DashboardAppsView.qml`, `services/AppService.qml`, and the pure
`services/AppLogic.js`. It replaces the Media row tab. It is not a standalone
window.

- **Why a tab.** One surface. The launcher reuses the card's junction, its
  search and list machinery, the context menu that fits inside the card, reduced
  motion, and the `HyprlandFocus` path that already waits for the dashboard's
  grab to release. The Media tab was already free, so the launcher costs no new
  surface. As a trade-off, there is no launcher beside the dashboard, and the
  Super bind has to deep-link (`quickshell ipc call dashboard apps`) rather than
  toggle a window of its own.
- **Interface, variant 3.** The design plan's "Inline actions" variant: one
  full-width list, no side pane, no category pills. An empty query shows
  Pinned, then Recent (unpinned, at most 4), then All apps A-Z. A query shows
  one ranked list with the matched letters highlighted; no match offers a
  `Run "query"` row. The selected or hovered running row swaps its dot, count,
  and star for inline Focus, Kill, Pin/Unpin, and `⋯` buttons; Focus and Kill
  stay laid out but dim and inert without a window, so the row never reflows.
  Workspaces are not an inline button: Ctrl+1…9 and Ctrl+0 open on absolute
  workspaces 1–9 and 10, and the menu's "Open on workspace" submenu covers
  every enabled monitor.
- **Entry points.** The dashboard `IpcHandler` gains `apps()`, which opens on
  Apps when closed, switches to Apps when open on another tab, and closes when
  Apps is showing. The Super bind is `quickshell ipc call dashboard apps` in the
  user's Hyprland config. Clicking the bar title still opens the Dashboard page.
- **Data and persistence.** `AppService` reads `DesktopEntries.applications`
  (which already excludes Hidden and NoDisplay). One `StateFile` named
  `app-launcher` holds `{ pinned, hidden, recent }` behind the load guard;
  recent keeps the last 8 launches. A hidden id keeps its place in the file,
  leaves every launcher section, and is listed in Settings → Apps for unhiding.
  An id that no longer resolves shows its raw id there and can still be
  unhidden.
- **Strict window matching.** An entry matches a `Hyprland.toplevel` when
  `AppLogic.entryKeys` (the `startupClass`, the id, and the id's last
  reverse-DNS segment when it is at least 3 characters, non-numeric, and not in
  `ENTRY_KEY_STOPLIST`) equals a normalized class source exactly
  (`AppLogic.windowMatches`). This is stricter than
  `HyprlandFocus.classMatches`, which matches segments and reverse-DNS suffixes.
  The loose rule let a `Baldur's Gate 3` entry with no `StartupWMClass` match
  Unity editor windows through a shared numeric token, so Kill could close
  unrelated apps. `HyprlandFocus` keeps the loose rule for notifications, tray,
  and the player.
- **Graceful Kill.** Kill calls `wayland.close()` on every exactly matched
  window, a graceful close. There is no confirm step because nothing is
  force-killed, and no SIGKILL path. Apps may still prompt to save. The
  dashboard stays open and the row updates when the windows go.
- **Focus.** `AppService.focusWindows` takes its windows from the same strict
  matcher, picks an `activated` one else the first, closes the dashboard, then
  calls `HyprlandFocus.focusAddress(address)`. Closing first lets
  `HyprlandFocus` wait for `PanelGrab.closing` and restore the cursor, the order
  `DashboardPlayerBlock` already uses.
- **Workspace dispatch and quoting.** Ctrl+N opens on absolute workspace N
  (Ctrl+0 is workspace 10), available while N is within
  `workspacesPerMonitor × enabled monitors`, the anchor block until the monitor
  list loads. The "Open on workspace" submenu lists the same workspaces grouped
  by monitor. The dispatch is a Hyprland Lua call,
  `hl.dsp.exec_cmd(cmd, { workspace = N })`, built and sent by
  `services/HyprlandDispatchLogic.js` through `services/HyprlandDispatch.qml`,
  never a legacy `dispatch` string. `AppLogic.shellCommand` quotes each argv
  element with POSIX single quotes and the module's one Lua escaper escapes the
  result, so Hyprland's `/bin/sh -c` sees one quoted argument per element and a
  file name with spaces, `$(...)`, backticks, or redirection cannot split or
  inject.
  Terminal entries and the `Run` row use the terminal command from
  Settings → Apps → Terminal (default `kitty -e`), parsed into an argv prefix by
  `AppLogic.terminalArgv`.
- **Menu inside the card.** `components/ContextMenu.qml` is a shared, generic
  menu. It fits inside the dashboard window without growing it: its width fits
  the widest item between `Globals.menuWidth` and `Globals.menuMaxWidth` (the
  submenu likewise), it opens at the anchor, shifts up on bottom overflow,
  caps its height at the view and scrolls its item column, and flips the
  one-level submenu left when there is no room on the right. Right (search
  cursor at the end) or the Menu key opens it on the selected row; Left on the
  top level closes it back to search, Left inside the submenu returns to the
  parent. The item order is Open (↵), Open on workspace ▸, Open keep
  dashboard (middle), Focus window (N open), the entry's desktop actions under
  an "Actions" label, Pin/Unpin (Ctrl+P), Hide from launcher, Copy launch
  command, and Kill `<name>` last in danger. The `Run` row's menu is only Run
  and Copy command.

## Alternatives considered

- **A standalone launcher window.** A second surface duplicates the dashboard's
  junction, theme, focus path, and panel-grab handling, and the Media tab was
  already free. Rejected.
- **A detail pane (design variants 1 "Split preview" and 5 "Detail drawer").**
  More surface for no gain over one list; variant 3 was chosen.
- **Category pills or filter chips.** Filtering by category duplicates the
  ranked search and adds a second navigation model beside it. Rejected.
- **Inline workspace buttons (variant 3's original row).** They crowd the row
  and cover only a few slots; Ctrl+N plus the "Open on workspace" submenu reach
  the whole block. Rejected.
- **A legacy `dispatch` string for workspace launch.** Rejected in favour of the
  Lua `hl.dsp.*` API, the path the rest of the shell uses under the quattro
  config.
- **Reusing `HyprlandFocus.classMatches` for the launcher.** Rejected; its loose
  matching caused the Baldur's Gate 3 false positive above.

## Consequences

- Super must deep-link `dashboard apps`, so the bind lives in the user's
  Hyprland config outside this repo. The rofi script stays until the native path
  has a week of daily use.
- No launcher beside the dashboard. A quick panel still opens beside the
  dashboard, but there is no second launcher surface.
- An app whose window class differs from its desktop id and declares no
  `StartupWMClass` shows no running dot, for example T3 Code Nightly. There is
  no force-kill of a hung app, and the terminal command is a Settings value
  (default `kitty -e`) rather than a constant.
- The launcher is a dashboard tab, so its behavior depends on the dashboard's
  placement and grab rules (ADR 0008). The user page is
  `docs/user/app-launcher.md`; the `dashboard apps` target is in
  `docs/user/ipc.md`.

## Amendments

- 2026-10-10 (dashboard-slide): the menu may hang below the card. With one
  search hit the Apps view was barely taller than the search field, so the
  capped menu was a sliver that scrolled after two items. Growing the card
  while the menu was open fixed that, but the jump was jarring. Now the menu
  keeps the card's width but its height bound is
  `ContextMenu.boundsHeight`: the room down to the dashboard window's bottom
  edge, from the `windowRoom` that `DashboardCenter` sets, because the window is already a fixed
  canvas of `appsMaxHeight`. `ContextMenu.inputBox`, the box around the open
  menu and submenu, joins the window's input mask through
  `PanelShell.inputOverlay`. The card never changes size, keyboard focus stays
  where it was, and the focus grab is untouched. A `PopupWindow` was tried
  first and rejected because it got no pointer input. The bounds are measured
  against the settled card (`PanelShell.slideOffset`), so a menu opened
  mid-slide does not overshoot. A transparent `MouseArea` under the menus
  covers the input box, so a click in its empty corners beside a submenu closes
  the menu. A click below the card outside that box still goes to the desktop
  and closes the dashboard, the same as any click outside the card.
