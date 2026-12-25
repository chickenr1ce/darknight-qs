# QML traps

Qt Quick and Quickshell behaviour that surprised us, each with the pattern that
works. Read the section for what you are touching.

## Layout and centering

- **Positioners bypass `Behavior`**: `Column`/`Row` repositioning after a child is
  removed moves surviving children in a single step — `Behavior on y` never
  fires (verified empirically 2026-08-24). To animate model-driven reflow, use
  a `ListView` with a `displaced` Transition.
- **Never size a window from animated content**: binding window/viewport
  height to `contentHeight` while a `displaced`/`add` transition runs is a
  feedback loop — `contentHeight` tracks the *animated* positions, the
  viewport collapses, and off-viewport delegates are destroyed mid-animation.
  Use a fixed-size canvas plus an input `mask` Region tracking real content.
- **Fixed-height rows pin overflow to the top**: a row height shorter than its
  tallest child never centers the excess — a 22px pill in a fixed 18px row
  spans top to bottom of the slot (measured 8..30 in a 34 bar, verified live
  2026-09-14). Size rows to fit their tallest child instead of fixing height
  below content.
- **A `Card` in a horizontal row must set `Layout.fillHeight: true`**: without
  it the shorter card floats centered against its taller sibling instead of
  sharing the row height (measured live 2026-09-27: a 40px weather card
  floating in an 89px row beside an 89px system card). The card's implicit
  height follows its content, so a one-line card stays short even when the row
  grows to fit a taller neighbour.
- **A `Card` in a top-level `RowLayout` trips a recursive-rearrange warning**:
  `Card.implicitWidth` binds to `parent.width`, so a row sized from its parent
  reads a child that reads the row back; Qt logs `Detected recursive rearrange.
  Aborting after two iterations` and abandons the pass (verified live
  2026-09-27: the dashboard meters row at the shell layout root). Pin the
  flexible card's `Layout.preferredWidth` (e.g. `0`) so the layout stops
  reading its implicit width. A row nested inside another layout does not
  trigger it.
- **`fillWidth` siblings split spare width by implicit width**: a header row
  of `Text` labels gets uneven columns ("Wed" wider than "Fri") and drifts off
  a grid below it. Pin an equal `Layout.preferredWidth: 0` on every cell of
  both containers so the columns come out equal.
- **`anchors.verticalCenter` rounds fractional centers down**: a 23 row in a
  34 zone must sit at 5.5 but the anchor lands on 5 (measured live via IPC,
  verified 2026-09-14). Pin with an explicit fractional margin
  (`topMargin: (zoneHeight - implicitHeight) / 2`) when centering odd into
  even; at scale 2 the half pixel lands on a physical pixel and stays crisp.
- **Centered `Repeater` rows round upward**: per-item `AlignVCenter` floors
  fractional centers, biasing a mirror axis ~0.7px high at scale 1 (measured
  live via `grim` plus per-column pixel midpoints, 2026-09-16). Correct with an
  explicit optical nudge (`centerOpticalNudge`); `Shape` paths use float
  coordinates and need none.
- **A scrollbar gutter that toggles with overflow loops on a rescale**: the
  gutter changes the body width, which changes the content height that decides
  the gutter. Reserve it always, as both Settings scroll areas do.
- **The interface scale is a list, not a slider**: a slider would resize under
  the pointer that drags it.
- **A panel clips anything outside its layout**: every Settings picker starts
  collapsed and reveals an in-flow search field plus a capped result list.
- **The Performance readouts stay in the left gutter**: over a plot, a spike
  covers them.

## Bindings, delegates and animation

- **ListView assigns delegate `required property` values after instantiation**:
  delegate bindings evaluate once with the role null/undefined. Null-guard
  role-dependent bindings inside delegates (or wrap the delegate so role
  access is confined to one assignment).
- **A bare singleton name can resolve to a C++ type**: if a file imports both
  a Quickshell service module (for a delegate's role type) and the matching
  `qs.*` module, e.g. `NotificationServer` from `Quickshell.Services.Notifications`
  vs our `qs.services` singleton, the C++ type shadows the singleton and calls
  die at runtime (`... is not a function`, verified 2026-09-12). Alias the
  service import (`import Quickshell.Services.Notifications as Notif`) and say
  why in a comment.
- **Deleted C++ objects null out delegate bindings**: the notification server
  deletes/recreates `NotificationAction` objects on update, so delegates
  briefly hold a dead `modelData` during rebuild — null-guard member access
  (`modelData ? modelData.text : ""`), not just the role assignment. Same for
  any animator callback touching a model object (`retireToast()`), which can
  fire after its row is retired.
- **Root-level change handlers run before child bindings refresh**: a root
  `onWorldZonesChanged` fires before a child `Process.command` binding
  re-evaluates, so starting the process there captures the previous
  arguments (verified live 2026-09-16: a new zone stayed blank until the
  next minute tick). Defer the start with
  `Qt.callLater(root.repollZoneTimes)`; the command read at
  launch then sees the fresh value.
- **`Behavior` animation starts before its `duration` binding refreshes**:
  a `duration: visible ? openMs : closeMs` inside the animated `Behavior`
  still holds the previous value when the animation starts, so open runs at
  close speed and close at open speed (verified live 2026-09-16: open 220 /
  close 1000 appeared swapped). Read the inverted ternaries in `PanelShell`
  (`panelVisible ? centerCloseMs : centerOpenMs` and the dashboard pair
  `panelVisible ? dashboardCloseMs : dashboardOpenMs`) and `PressScale`
  (`pressed ? pressReleaseMs : pressMs`), plus `instantReveal &&
  !panelVisible` (true only on open) and PowerCenter's glyph
  (`isPressed ? pressReleaseMs : pressMs`); do not "fix" any of them back.
- **A binding that reads and writes the same property loops**: memoizing
  inside the binding (read the cached text, write it back) registers the
  memo as a dependency of itself — startup logs `Binding loop detected`.
  Memoize with an explicit refresh function driven by `onLoaded` instead,
  early-returning on identical input (verified 2026-09-23).
- **A signal handler can read a stale binding**: `AuthFlow.failedChanged` fires before a sibling `hasMessage` binding re-evaluates, so a handler that guards on that binding sees the old value and the action silently never runs. Trigger on the property change directly (an `onHasMessageChanged`) and defer the work with `Qt.callLater`, which also coalesces the multiple triggers.
- **A running animation keeps the render loop ticking**: a `FrameAnimation`
  used to coalesce 1 kHz pointer moves to one per frame raised a drag's CPU
  from ~11% to ~13% of a core, and a 5 ms `Timer` saved nothing measurable,
  because the cost is Qt's event delivery and the redraw, not the QML handler
  (measured 2026-10-18). Profile before coalescing input.
- **Qt's JavaScript engine lacks built-ins that node has**: Qt 6.12 has no
  `flat`, `flatMap`, `matchAll`, `Object.fromEntries`, object spread (`{...x}`),
  `.at()`, `replaceAll`, `??=`, named regex groups, or `catch` without a binding,
  so a `*Logic.js` file can pass its node tests and still throw in the shell.
  `scripts/lint-conventions.sh` (`qt-builtins`) fails on these; loop over
  `RegExp.exec` in place of `matchAll`. A top-level `const` is private to its
  file.
- **A menu's reader stays bound through the fade-out**: `TrayMenu` keeps its
  opener's handle until the close animation ends, so the card does not collapse
  while it fades.

## Glyphs and icons

- **Nerd glyphs need a measured optical nudge**: icon-font advances carry
  extra right bearing, so a `centerIn`-aligned glyph renders ~1px left of its
  box center (measured live via `grim` pixel reads at scale 1, verified
  2026-09-23). Correct with a named token (`glyphOpticalNudge`) and re-measure
  after any font-family change, since fallback resolution can shift bearings.
- **`AlignHCenter` centers a glyph by its advance, not its drawing**: a Nerd
  glyph can draw wider than its advance (Wi-Fi: 15.6 against 9.6 at 16px), so it
  lands right of center by half the difference, even in an item sized to its
  content. `components/Icon.qml` cancels that with opposite left and right
  padding, so do not nudge an `Icon` by hand; a plain `Text` glyph still needs
  the measured nudge above (measured 2026-12-22, `tests/icon-centering.qml`).
- **SNI theme icons are tint-worthy only when their name resolves in the Qt
  icon theme**: monochrome panel SVGs (e.g. Papirus `steam_tray_mono`) render in
  the icon theme's own color, not the panel text, so tint them (verified live
  2026-09-13). Tint an `image://icon/<name>` source only when
  `Quickshell.iconPath(<name>, true)` finds the name, and pass pixmaps
  (`image://qspixmap/…`) and theme misses through untinted (verified live
  2026-10-10). An item with `IconThemePath` ships
  `image://icon/<name>?path=<dir>`; the provider serves the theme's icon when
  the name resolves and otherwise the app's own file (Spotify's
  `spotify-linux-32` misses under hicolor and loads
  `/usr/share/spotify/icons/spotify-linux-32.png`), so keying on the URL shape
  instead collapses a full-color brand icon to a flat silhouette (verified live
  2026-10-10). A resolving name is assumed mono by panel-icon convention; a
  full-color asset under a tinted name would still collapse, but no tray name
  does that today.

## Services and system APIs

- **`expireTimeout` arrives in milliseconds**: Quickshell 0.3.2 delivers ms
  despite the docs claiming seconds (verified empirically on 0.3.1 2026-09-12;
  the notification server code is unchanged in 0.3.2). A `0`
  timeout clamps to `Globals.toastStickyClampMs`, currently 30s; fall back
  to 5s for `-1` and other non-positive values.
  Only critical urgency sticks, checked through
  `NotificationServer.isCritical(notification)`.
- **`AuthFlow` reports a failed attempt through `failed`, not `supplementaryMessage`**: `completed(false)` sets `failed` and re-opens the session, while `supplementaryMessage` is only populated when PAM emits `show-error`. A PAM message row must show on `supplementaryMessage !== "" || failed`, and style it as an error only when `supplementaryIsError || failed` — PAM also sends informational notices (a faillock lockout) with `supplementaryIsError` false.
- **Read `resident` before sending a notification reply**: `sendReply` in
  `services/NotificationServer.qml` depends on that order.
- **Reset the keyboard layout by restoring the remembered one**: a Hyprland
  reload would also drop runtime display changes.
- **A new background pick queues behind the running awww**: restarting it would
  make the superseded process's non-zero exit read as a failure.
- **`playerctld` is a proxy player**: `org.mpris.MediaPlayer2.playerctld`
  mirrors the last active player under that player's identity, so
  `MprisLogic.realPlayers` drops it before anything else sees it.
