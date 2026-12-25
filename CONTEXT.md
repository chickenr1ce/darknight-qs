# CONTEXT.md

## Glossary

An entry is one or two sentences (term, meaning, owning file) and changes only when the term's meaning or owner changes; behaviour goes in `docs/user/` and reasons in `docs/adr/`.

* Calendar panel: the floating month window `windows/CalendarCenter.qml` plus `services/CalendarService.qml` state, triggered by `modules/Clock.qml`.
* Under its trigger: every floating panel opens on the clicked monitor directly below its own trigger module, pixel aligned, not side aligned (ADR 0001).
* Agenda: the selected day's event list under the month grid in `windows/CalendarCenter.qml`.
* Inline zone edit: adding and removing world clock zones inside the calendar panel (`windows/WorldClockEditor.qml`), with no separate settings window.
* Last good plus stale: the offline pattern shared by events and zones (`services/CalendarService.qml`): keep the last fetched file and mark it stale rather than showing blank.
* Backend: the calendar's event source, a secret per-calendar iCal URL fetched by `scripts/calendar-fetch.py`, with `gcalcli` as the later alternative (ADR 0002, ADR 0003, ADR 0004).
* Full feed plus per view expansion: the whole ICS feed is polled and cached, and recurrences are expanded only for the visible month, so changing month never touches the network (`services/CalendarService.qml`).
* Cava panel: the floating window `windows/CavaCenter.qml` plus `services/CavaService.qml` state, triggered by the primary-only visualizer `modules/Cava.qml`.
* Cava styles: the selectable visualizer drawing modes, shared by the bar and the panel (`services/CavaService.qml`).
* Cava tuning: the persisted user settings for the cava engine and bar drawing, such as sensitivity and bar count (`services/CavaService.qml`).
* Panels registry: the `services/Panels.qml` singleton that owns the one-panel rule for quick panels. Each panel service extends `services/PanelService.qml`.
* Hyprland focus: the `services/HyprlandFocus.qml` singleton that matches a window and focuses it, saving and restoring the cursor.
* Notification center: the grouped notification history window `windows/NotificationCenter.qml` plus `services/NotificationServer.qml` state.
* Notification toasts: the transient banners in `components/NotificationToast.qml`, as distinct from the history kept in the center.
* Notification collection: the single `notifications` list on `services/NotificationServer.qml` from which groups, toasts and unread count are derived; the raw DBus collection stays private.
* State file module: `services/StateFile.qml`, the one owner of state and cache files, which refuses to overwrite a file it has not loaded yet (cache files excepted). Pure parsers are in `services/StateParsers.js` (`docs/dev/quickshell-io-notes.md`).
* Service logic module: the `.pragma library` JS file beside a service holding its pure functions (for example `services/WeatherLogic.js`), which tests run under node through `tests/qmljs.js`.
* Primary monitor: the single screen that gets the full bar, resolved by `Globals.primaryMonitor` in `config/Globals.qml` from the `services/MonitorService.qml` override (ADR 0013).
* Workspace split: each monitor owns its own contiguous block of workspaces, primary first (`services/MonitorService.qml`).
* Display toggle: turning a monitor output off or on from Settings → Monitors (`services/MonitorService.qml`, ADR 0016).
* Tray menu: the shell-drawn tray context menu, `windows/TrayMenu.qml` plus `services/TrayMenuService.qml`, replacing the native Qt popup; it follows the one-panel rule (ADR 0021 for bar presses).
* Distro logo: the host's OS glyph in the bar power icon and dashboard system block, chosen by `services/DistroLogic.js`.
* Power panel: the session action list, `windows/PowerCenter.qml` plus `services/PowerService.qml`, triggered by the primary-only `modules/PowerMenu.qml`. Lock fires at once and every other action needs a confirm (ADR 0022).
* Audio outputs: the Pipewire sinks discovered at runtime and curated (shown, hidden, ordered) by the user, owned by `services/AudioService.qml` (ADR 0014).
* Audio card: the quick panel for output, input and per-app volumes, `windows/AudioCenter.qml` plus `services/AudioService.qml`. It writes only live PipeWire state and leaves persistence to WirePlumber (ADR 0020).
* Reduced motion: the `Globals.reducedMotion` switch (`config/Globals.qml`) that makes panel animations instant.
* Font picker: the Settings → Fonts section choosing the Interface, Bar and Icons font families (`windows/FontsSettingsView.qml`, `services/FontService.qml`).
* Interface scale: one factor for the size of panels, menus, toasts and the lock screen, never the bar (`Globals.uiScale`, set by `services/FontService.qml`).
* Keyboard layout: the one XKB layout picked in Settings → Keyboard for every keyboard, which overrides the Hyprland config without editing it (`services/KeyboardService.qml`, `services/KeyboardLogic.js`).
* Bar margins: the bar's outer top and side margins, which panels and toasts follow (`services/BarMarginService.qml`).
* Bar layout: the user-arranged order of bar modules in the left and right sections, edited by hold-and-drag (`services/BarLayoutService.qml`, `components/BarSlot.qml`, ADR 0021).
* Settings tab: the searchable settings page inside the dashboard, `windows/SettingsView.qml`, editing the same service state as the quick panels (ADR 0012, `docs/dev/settings-sections.md`).
* Dashboard tabs: the page row inside the dashboard card (`windows/DashboardTabs.qml`, `services/DashboardService.qml`); Settings is a hidden page reached from the header gear, not a row tab.
* App launcher: the dashboard's Apps tab, `windows/DashboardAppsView.qml` plus `services/AppService.qml` and `services/AppLogic.js` (ADR 0018).
* Inline actions: the launcher's per-row controls shown on the selected or hovered running app (`windows/DashboardAppsView.qml`).
* Kill: gracefully closing every window exactly matched to an app, never a force-kill (`services/AppService.qml`, ADR 0018).
* Workspace shortcut: the launcher's "open on workspace N", where N is an absolute workspace number (`services/AppLogic.js`, ADR 0018).
* AppIcon: the shared app artwork component with its tinted letter or glyph fallback (`components/AppIcon.qml`).
* Performance timeline: the dashboard's Performance tab, `windows/DashboardPerformanceView.qml`, showing recent per-metric history on a shared time axis from `services/PerformanceHistory.qml` (`docs/user/performance-tab.md`).
* Workspace overview: the dashboard's Workspaces tab, maps of each monitor's workspaces and windows, `windows/DashboardWorkspacesView.qml` plus `services/WorkspaceService.qml` (ADR 0019).
* Dashboard: the card attached under the bar, `windows/DashboardCenter.qml` plus `services/DashboardService.qml`. It lives outside the Panels registry, so a quick panel opens beside it (ADR 0008).
* Dashboard card slot: the one swappable card at the bottom right of the Dashboard tab, `windows/DashboardCardSlot.qml`, showing the card picked in `services/DashboardService.qml` (ADR 0024).
* Petri dish: the default dashboard card, a Game of Life fed by CPU load, `windows/DashboardPetriBlock.qml` plus `windows/PetriLogic.js`.
* Dashboard junction: the concave fillet where the dashboard card's top edge meets the bar, so both read as one surface (ADR 0005).
* Junction radius: the user-adjustable fillet radius of the dashboard junction, labelled "Seam radius" in Settings (`services/DashboardService.qml`).
* Quick panel mirror: the rule that the settings view and the quick panels bind the same service properties, so no state is duplicated (`windows/SettingsView.qml`).
* Spotify Connect device switch: the Connect device list in `windows/DashboardPlayerBlock.qml` that moves the session between devices, backed by `services/SpotifyService.qml` (ADR 0009, `docs/user/spotify-connect.md`).
* Player cover art: the art slot in `windows/DashboardPlayerBlock.qml`, which also jumps to the Spotify window when clicked.
* MPRIS app filter: the per-app allow list and preferred player that decide which media players the shell shows and controls (`services/MprisPlayers.qml`, `services/MprisLogic.js`).
* Weather block: the dashboard's current weather summary, `windows/DashboardWeatherBlock.qml` plus `services/WeatherService.qml` (`docs/user/weather.md`).
* City search: the location picker in `windows/WeatherSettingsView.qml`.
* Theme: an omarchy v4 (`quattro`) theme directory under the theme root, with a `colors.toml` palette and `backgrounds/` images, read as data and never executed (ADR 0010, ADR 0011).
* Palette: the color role set resolved from the active theme's `colors.toml` and mapped onto `config/Colors.qml` tokens. The word wallpaper is never used for this.
* Theme root: `~/.local/share/quickshell/themes`, the quickshell-owned (not omarchy) theme directory (ADR 0010).
* Bundled theme: `darknight` under `assets/themes/`, the one theme the repo ships, seeded by `scripts/install.sh` and matching the `config/Colors.qml` fallback.
* Default theme: the bundled theme selected only when there is no saved selection; a saved one is never overridden (`services/ThemeService.qml`, ADR 0010).
* Catalog: the themes discovered in the theme root (`services/ThemeService.qml`, `docs/dev/theme-catalog.md`).
* Background: a theme-shipped image the user picks and the shell remembers per theme (`services/ThemeBackground.qml`).
* Surface: a role group in `config/Colors.qml` (panel, card, border, text) derived from palette roles when the theme has no exact key.
* Theme switch: applying a catalog theme so palette, bar, rendered desktop files and remembered background change together (`services/ThemeService.qml`).
* qs-theme: the theme CLI, `scripts/qs-theme.sh` (`docs/user/qs-theme.md`).
* Desktop retint: writing the active palette into other apps' config files with `scripts/render-theme.sh` and the templates in `assets/templates/`, never reading a theme directory (ADR 0023, `docs/user/theme-desktop-setup.md`).
* Themed app: one of the fixed set of applications the desktop retint writes output for, each switchable on its own (`scripts/render-theme.sh`, ADR 0023).
* Spicetify theme: the bundled copy of the community `text` theme in `assets/templates/` that the retint owns and recolors (ADR 0023).
* Themed apps section: the Settings section toggling each themed app, `windows/ThemedAppsSettingsView.qml`, editing state on `services/ThemeService.qml`.
* Firefox palette sheet: the generated color stylesheets in the Firefox profile that the user's own `userChrome.css` and `userContent.css` import (`scripts/render-theme.sh`, ADR 0023).
* Vencord recolor: the generated Vencord theme that overrides the colors of a system24/midnight-style base theme and keeps its layout (ADR 0023).
* Polkit agent: the shell's authentication agent and dialog, `services/PolkitService.qml` plus `windows/PolkitDialog.qml`; it must be the only registered agent (ADR 0015).
* Bar anchor: `services/BarAnchor.qml`, which lets an IPC toggle reach the primary bar's trigger item so it takes the same path as a click (ADR 0001).
* IPC targets: the shell's callable entry points, each an `IpcHandler` on the service that owns the state (`docs/user/ipc.md`).
* Bluetooth panel: the connect and pair quick panel, `windows/BluetoothCenter.qml` plus `services/BluetoothService.qml`; the shell registers no BlueZ agent (`docs/user/bluetooth.md`).
* Volume OSD: the click-through transient level bar shown on any volume or mute change, `windows/VolumeOsd.qml` (ADR 0017).
* Lock screen: the native session lock in `shell.qml` with `windows/LockSurface.qml` per screen, locked only on explicit request (ADR 0022, `docs/user/lock.md`).
* Unlock card: the password card in `windows/LockSurface.qml`, revealed on typing and driven by `services/LockLogic.js`.
* Lock power card: the lock screen's power menu in `windows/LockSurface.qml`, limited to suspend, reboot and shutdown (`services/PowerLogic.js`, ADR 0022).
