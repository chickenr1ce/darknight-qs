# Theme desktop setup

The theme switcher renders the active palette into the desktop config files for
nine targets and twelve files, because Firefox contributes three and Spicetify
two. The renderer, `scripts/render-theme.sh`, runs on every palette load and
change, so the files stay in step with the selected theme. It writes:

- `~/.config/hypr/theme.lua`
- `~/.config/kitty/theme.conf`
- `~/.config/hypr/hyprlock/colors.conf`
- `~/.config/starship.toml`
- `~/.config/yazi/theme.toml`
- `~/.config/btop/themes/theme.theme`
- the active Firefox profile's `chrome/shell-palette.css`,
  `chrome/shell-content.css`, and `user.js`
- `~/.config/Vencord/themes/quickshell.theme.css`
- `~/.config/spicetify/Themes/quickshell/color.ini` and `user.css`

The renderer substitutes colors into templates this repo owns
(`assets/templates/`) and never reads or evaluates a theme directory. It writes
a file only when the rendered bytes change, so a hand edit is reconciled on the
next palette load.

Settings → Themed apps turns each target on or off. A target renders in
isolation, so a broken template skips that app and the rest still write (the run
exits non-zero), and a switched-off target writes a valid unthemed layer instead
of a missing file.

The shell (`services/ThemeService.qml`) passes the resolved palette to the
renderer through a `Process`, so the UI thread never blocks.

## One-time wiring

### Automatic

`scripts/wire-themed-apps.sh` reports or applies every step below. Its targets
are `hyprland`, `kitty`, `hyprlock`, `btop`, `firefox`, `vencord`, and
`spicetify`; naming one or more limits the run to those, and no arguments means
all of them. `--check` is the default and changes nothing; `--apply` performs
the wiring.

```
scripts/wire-themed-apps.sh --check            # report
scripts/wire-themed-apps.sh --apply kitty btop # wire two targets
```

Before its first edit of a file the script copies it to
`<file>.bak-quickshell-<timestamp>` next to the real file, so a rerun changes no
bytes and makes no new backup (a stamp that already exists gains a numeric
suffix rather than being overwritten). A config the user manages with symlinks
stays a symlink: the script edits the file the link points at, not the link. It
refuses to write btop's or Discord's config while that app is running, because
each rewrites its file on exit; close the app and rerun.

The Hyprland check follows symlinked module files and skips a `require("theme")`
inside a Lua comment, so a commented-out line still reports `todo`.

`scripts/install.sh` runs `--check` after seeding and, when something is
`todo`, offers to apply it. `--wire-apps` applies without asking,
`--no-wire-apps` reports only, and the default asks on a terminal and prints a
note otherwise. A failed apply is reported as a warning; the install itself
still succeeds.

Two steps stay manual. hyprlock widget colors must reference the `$theme_*`
names by hand, since the script only adds the `source` line. Firefox and
Discord must be restarted once for their changes to load (Spicetify restarts
Spotify as part of `--apply`).

The per-app sections below are the reference for what the script does and for
wiring by hand.

Some files outside this repo must be pointed at the rendered output once. The
renderer does not touch them. Starship and yazi have no include directive, so
the renderer owns `~/.config/starship.toml` and `~/.config/yazi/theme.toml`
outright and there is nothing to add. Hyprland, kitty, hyprlock, and Firefox
each need a line added (Firefox needs two, one per sheet); btop needs a
one-time pick in its own options menu; and Vencord and Spicetify each need a
one-time selection in the app.

### Hyprland borders

Add `require("theme")` at the **end** of whichever of your Hyprland config files
runs last. That is usually the entry file `~/.config/hypr/hyprland.lua`: its
last statement runs after every module it requires, so the rendered border
colors win whatever layout you use. It must come after your own
`hl.config({ general = ... })`:

```lua
-- quickshell: rendered border colors; keep this the last line
require("theme")
```

`require("theme")` resolves to `~/.config/hypr/theme.lua`, next to
`hyprland.lua`. The borders honor a theme's `hyprland_active_border` and
`hyprland_inactive_border` keys when it has them, and otherwise derive from
`accent` (inactive at reduced alpha).

### kitty

In `~/.config/kitty/kitty.conf`, replace the theme include with:

```
include theme.conf
```

The `# BEGIN_KITTY_THEME` / `# END_KITTY_THEME` markers can stay; only the
included file changes.

`scripts/wire-themed-apps.sh` does exactly this: it replaces everything between
the two markers with `include theme.conf`, appends the line when there are no
markers, and leaves a file with only one of the two markers alone (reporting it
as an unmatched marker to fix by hand).

### btop

Select the rendered theme in btop's own options menu: press `Esc`, move to
`Color theme`, and cycle with the arrow keys until the value reads `theme`.
btop applies it live and remembers it. The file is
`~/.config/btop/themes/theme.theme`, which the renderer owns and reconciles on
every palette load; the selected name does not change. btop re-scans its themes
directory whenever the options menu opens, so a file that appeared after btop
started is still listed, and `Ctrl+R` reloads it.

Pick it from the menu rather than hand-editing `color_theme`, or let
`scripts/wire-themed-apps.sh` write the entry. The menu stores the theme's
absolute path, and the script writes
`color_theme = "<config home>/btop/themes/theme.theme"` — the same absolute path
— so either one matches. A hand-written `color_theme = "theme"` loads but the
menu cannot match it: the counter is off by one (`<n>/<n-1>`) and the arrow keys
start from the wrong place.

`scripts/install.sh` seeds a default `theme.theme` when the file is absent, so
btop lists `theme` even before the shell has rendered a palette; the renderer
overwrites it with the active palette. The template is
`assets/templates/btop-theme.theme`; edit the template, not the rendered file.
Text painted on a colored ground (the process banner and the followed-process
row) uses the renderer's black-or-white `on_<role>` ink, matching the yazi
chips.

### hyprlock

Add this line at the **top** of `~/.config/hypr/hyprlock.conf`, before any
widget block:

```
source = ~/.config/hypr/hyprlock/colors.conf
```

The sourced file defines `$theme_background`, `$theme_foreground`,
`$theme_accent`, `$theme_muted`, and `$theme_danger`. Point the widget color
fields at them, for example:

```
background {
    color = $theme_background
}

input-field {
    outer_color = $theme_accent
    check_color = $theme_accent
    fail_color = $theme_danger
    font_color = $theme_foreground
}
```

### starship

Starship reads one config file and has no include directive, so the renderer
overwrites `~/.config/starship.toml` whole. The prompt lives in the template
`assets/templates/starship-theme.toml`, which selects a palette named `theme`
whose roles come from the active theme:

```toml
[palettes.theme]
accent = '{{accent}}'
selection = '{{selection}}'
```

Edit the template, not the rendered file, for any prompt change. fish already
loads the file with `starship init fish | source`, so the shell needs no change.

Pill text keeps a module's hue when that hue contrasts with `selection`, and
falls back to a black-or-white ink chosen against `selection` when it does not.
That keeps a light theme whose selection and hues are all mid-tone (where a hue
can equal the pill or sit a shade off it) readable, while leaving a theme whose
hues already contrast unchanged. The renderer computes the choice.

### yazi

yazi reads one `theme.toml` and has no include directive, so the renderer owns
`~/.config/yazi/theme.toml` whole, the same way it owns the starship config.
The theme lives in `assets/templates/yazi-theme.toml`; edit the template, not
the rendered file. The template drops the flavor reference a stock yazi config
uses, so the colors come from the active palette rather than a static flavor.

Two details are worth knowing:

- Chip text. yazi paints chip text (tabs, modes, counts, markers) on a colored
  background. The renderer gives each hue used that way an `on_<role>` ink, the
  higher-contrast of black and white, so a light theme stays readable. Edit the
  mapping, not the `on_*` values, when changing a chip.
- Body text. Text painted on the app background keeps its hue when that hue
  contrasts with the background, and otherwise falls back to a black-or-white
  ink chosen against the background (`readable_<role>`). This mirrors the
  starship pill hardening for the manager, permission, and file-type colors.
- Code highlighting. Without a flavor there is no matching `.tmTheme` file, so
  the preview syntax theme falls back to the yazi preset; the rest of the UI
  follows the palette.

The rendered file takes the slot the flavor reference used to occupy. A yazi
whose `theme.toml` still carries `[flavor]` is repainted on the next palette
load, and `package.toml` can keep a flavor installed even once nothing points
at it. Unlike starship, yazi reads `theme.toml` once at startup, so an already
running yazi keeps its old colors until it is reopened.

### Firefox

Firefox follows the palette through three generated files in the active
profile: two sheets and a pref block. The browser chrome reads
`chrome/shell-palette.css`. The `about:newtab`, `about:home`, and
`about:privatebrowsing` pages read `chrome/shell-content.css`, because they are
content documents the chrome sheet cannot reach. `user.js` enables custom
stylesheets. The renderer writes all three and never edits either of your own
user sheets (`userChrome.css`, `userContent.css`).

Point your own `userChrome.css` and `userContent.css` at the generated sheets
once. Each `@import` must be the file's **first** line: CSS ignores an
`@import` that follows any other rule.

```css
@import url("shell-palette.css");
```

```css
@import url("shell-content.css");
```

This one-liner finds the default profile from `installs.ini` and prepends the
chrome import, creating `userChrome.css` if it is absent and doing nothing if
the line is already there. It is safe to paste into fish:

```bash
bash -c 'r=~/.config/mozilla/firefox; [ -d "$r" ] || r=~/.mozilla/firefox; d=$(sed -n "s/^Default=//p" "$r/installs.ini" 2>/dev/null | head -1); [ -n "$d" ] || { echo "no firefox profile found" >&2; exit 1; }; f=$r/$d/chrome/userChrome.css; l="@import url(\"shell-palette.css\");"; grep -qxF "$l" "$f" 2>/dev/null || { mkdir -p "$(dirname "$f")"; printf "%s\n" "$l" | cat - "$f" 2>/dev/null > "$f.tmp"; mv "$f.tmp" "$f"; }'
```

The matching one for `userContent.css`:

```bash
bash -c 'r=~/.config/mozilla/firefox; [ -d "$r" ] || r=~/.mozilla/firefox; d=$(sed -n "s/^Default=//p" "$r/installs.ini" 2>/dev/null | head -1); [ -n "$d" ] || { echo "no firefox profile found" >&2; exit 1; }; f=$r/$d/chrome/userContent.css; l="@import url(\"shell-content.css\");"; grep -qxF "$l" "$f" 2>/dev/null || { mkdir -p "$(dirname "$f")"; printf "%s\n" "$l" | cat - "$f" 2>/dev/null > "$f.tmp"; mv "$f.tmp" "$f"; }'
```

If the `@import` line is already in the file but not on line 1, these one-liners
leave it alone and it is ignored; move it to line 1 yourself. Use the one-liner
only on a file whose first line is the import or nothing.

The pref block is managed between markers, so a hand-written `user.js` keeps
its other lines:

```
// BEGIN quickshell
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
// END quickshell
```

Only that block is managed: the other prefs in a hand-written `user.js` survive,
a pref set outside the markers is adopted into the block rather than duplicated,
and `prefs.js` is never rewritten. The one pref covers `userContent.css` as well
as `userChrome.css`.

The sheets were verified against Firefox 157.0.1. Their chrome and newtab
variables are Firefox internals and have been renamed across releases, so the
templates may need upkeep after a Firefox upgrade; a renamed variable fails
cosmetically (the surface falls back to its built-in value), not as a render
error.

The renderer resolves the default profile from `installs.ini` (its `Default=`)
and writes through the profile path, which Profile-sync-daemon syncs back; the
path is valid whether psd is running or stopped, and its symlink is followed,
never resolved. The root is
`${XDG_CONFIG_HOME:-$HOME/.config}/mozilla/firefox`, falling back to
`$HOME/.mozilla/firefox`; Snap and Flatpak Firefox roots are not supported. With
no profile, the target logs `firefox: no profile` and skips as success (the run
still exits zero), unlike a broken template, which fails the run. A restart
applies the change. Switching Firefox off in Themed apps writes a comment-only
`shell-palette.css` and `shell-content.css` (stock Firefox and stock newtab
through the same imports) and leaves `user.js` untouched.

### Vencord

Discord is recolored through the installed `system24` theme. The renderer writes
`~/.config/Vencord/themes/quickshell.theme.css`, which overrides `system24`'s
own namespace variables and leaves its layout and its derived colors
alone. `--text-0` is the one deliberate override: it carries the on-accent ink,
so icons and badges are not painted with the background. Status colors stay
Discord-standard: the theme leaves system24's `--red-*`, `--green-*`, and
`--yellow-*` scales unset, so the online, dnd, and idle dots keep Discord's own
colors. Danger, warning, and success surfaces that share those scales
(danger buttons, input errors, notices) use system24's defaults too. Enable the
theme once in Vencord.

The override block uses the `:root:root` selector, which outranks `system24`'s
plain `:root` on specificity, so the shell palette wins whatever order Vencord
loads the themes in. The `enabledThemes` order does not matter, which is what
makes the theme work despite Vencord's UI not offering a way to reorder enabled
themes. Vencord reads the list once at launch, so restart Discord once after
enabling it. The shell never edits `settings.json`; enablement stays manual.

The generated theme depends on a `system24`/midnight-style base theme by design:
if the base theme changes or is removed, the variables the file sets are
consumed by nothing. Once enabled, the file hot-reloads through Vencord's theme
watcher, so later retints show without a restart.

Two known limits:

- `midnight.css` ships upstream debug placeholders (for example a disabled
  danger button stays `lime`, and the outline-brand hover and active states stay
  blue and magenta). They are literal values in the base theme, not derived from
  the variables this shell sets, so any namespace override leaves them in place.
  Expect a few unthemed accents rather than none.
- On a light palette, links, hover borders, and accent buttons can be hard to
  read: system24 builds its accent ladder by mixing the accent toward white,
  which loses contrast on a light background.

### Spicetify

The renderer ships the community `text` theme as a shell-owned theme under
`${XDG_CONFIG_HOME:-$HOME/.config}/spicetify/Themes/quickshell/`, as two files:
`color.ini` and `user.css`. The theme keeps the default color options it ships
(MIT, copyright 2019 morpheusthewhite), and the renderer appends one `Quickshell`
color option built from the palette. This repo maintains the vendored `user.css`,
pinned to upstream commit `bc6106c0a87feb8335ee6e7738063680f000f633`; upstream
changes do not reach you until that template is updated. The renderer owns only
those two files: it never edits a theme you installed (for example
`Themes/text/`) or `config-xpui.ini`, and it does not delete unknown files in the
directory.

Select the theme and its color option with these two commands:

```
spicetify config current_theme quickshell color_scheme Quickshell
spicetify restore backup apply
```

`restore backup apply` restarts Spotify. A theme selection only reaches the
generated `xpui/index.html` through `apply`, so `config` plus `refresh` alone
does not take effect. Plain `spicetify apply` refuses with "Preprocessed Spotify
data is outdated" when the installed CLI outpaces the recorded backup, which is
why the `restore` form is the one that works; it replaces whatever theme was
selected before (for example a Marketplace-managed theme — the Marketplace app
itself stays). Re-run the apply step after every Spotify update, as with any
Spicetify setup; if the theme still looks wrong, see
[After a Spotify update](#after-a-spotify-update).

After selection, the renderer refreshes the client with `spicetify refresh`
best-effort whenever a Spicetify file's bytes change; it never runs
`spicetify apply`. A refresh stages the new colors in `xpui/colors.css`, and they
appear on the **next Spotify start**, not live. When Spicetify's config directory
is absent, the target logs `spicetify: not installed` and skips as success (the
run still exits zero), unlike a broken template, which fails the run. Switching
Spicetify off in Themed apps renders the `text` theme's DarkNight colors (a
color option the pinned template does not ship) into the `Quickshell` option of
`color.ini` and still writes `user.css`, which is the theme's layout, not a
color layer.

#### After a Spotify update

Spotify ships its UI with hashed class names that change between builds. On
`apply`, Spicetify rewrites them back to readable names (`Root__main-view`,
`main-nowPlayingBar-left`, …) from its `css-map.json`
(`/opt/spicetify-cli/css-map.json` for the Arch package), and the `text` theme
targets those readable names. That gives two distinct failure modes:

- **Layout looks like stock Spotify, but the font, colors, and text glyphs
  still apply.** The installed Spicetify's `css-map.json` does not know the new
  build's hashes, so the rewrite does nothing. Colors survive because they are
  CSS variables in `colors.css`; the font, the glyphs, and the player bar
  survive because they key off `:root`, `data-testid`, and SVG paths. Neither
  this repo nor any other theme can fix this: wait for a Spicetify release whose
  map covers the build, update it, then run `spicetify restore backup apply`.
- **Doubled playback icons (a glyph beside each stock icon) or a broken seek
  bar.** Spotify changed the player bar's markup and the vendored theme predates
  the fix. Check upstream `text/user.css` for a newer commit and bump the pin
  (below).

To tell them apart, run `spicetify restore backup apply` first (an update leaves
the bundle unpatched until then), then check whether the readable names exist in
the applied bundle. No match means the map is behind. The path is the
spotify-launcher install; other packages put `Apps/xpui/` elsewhere:

```
grep -lF Root__main-view ~/.local/share/spotify-launcher/install/usr/share/spotify/Apps/xpui/*.js
```

Seen on Spotify 1.3.8.620 with Spicetify 2.46.7 (2026-11-20): no hash in the
bundle was in the map, the layout fell back to stock, and the player bar doubled
its icons until the pin moved to `bc6106c` (upstream #1319, which re-targets the
player bar with `data-testid` selectors).

Do not switch to the Marketplace's `text` theme to work around either case. Its
error "Please set current_theme in config-xpui.ini to 'marketplace'" is expected
while `quickshell` is selected. The Marketplace copy is the same upstream theme,
so it fails the same way, and it drops the `Quickshell` palette because the
renderer only writes `Themes/quickshell/`.

#### Bumping the vendored theme

1. Find the newest upstream commit touching `text/` at
   https://github.com/spicetify/spicetify-themes/commits/master/text.
2. Download `text/user.css` (and `text/color.ini` if it changed) at that commit.
   Replace everything below the banner in
   `assets/templates/spicetify-user.css` with it byte for byte; for
   `spicetify-color.ini`, replace the part from line 14 to the blank line before
   the `[Quickshell]` section.
3. Update the commit, date, and sha256 of the upstream file in each template's
   banner, the commit in `NOTICE`, and the pin in this section.
4. Confirm both bodies are verbatim; each command must print its banner's
   sha256:
   `tail -n +13 assets/templates/spicetify-user.css | sha256sum` and
   `sed -n '14,/^\[Quickshell\]/p' assets/templates/spicetify-color.ini | head -n -2 | sha256sum`.
5. Test it live. Booting the worktree with `scripts/restart.sh --probe <worktree>`
   renders the theme from that worktree's templates; then run
   `spicetify refresh` and restart Spotify. A hand copy is quicker
   (`cp assets/templates/spicetify-user.css ~/.config/spicetify/Themes/quickshell/user.css && spicetify refresh`,
   then restart Spotify), but the running shell overwrites it from its own
   checkout on its next render (a palette load, theme change, or Themed apps
   toggle), so restart Spotify right after copying. Launching
   `~/.local/share/spotify-launcher/install/usr/share/spotify/spotify --remote-debugging-port=9229`
   exposes the page over the DevTools protocol on loopback, which lets you check
   computed styles. Restart Spotify normally afterwards to close the port.

## Verify

Switch themes (dashboard Theme block or `qs-theme set <name>`), then confirm the
rendered files match the palette:

```
grep -h . ~/.config/hypr/theme.lua ~/.config/kitty/theme.conf \
    ~/.config/hypr/hyprlock/colors.conf ~/.config/starship.toml \
    ~/.config/yazi/theme.toml ~/.config/btop/themes/theme.theme \
    ~/.config/Vencord/themes/quickshell.theme.css \
    ~/.config/spicetify/Themes/quickshell/color.ini \
    ~/.config/spicetify/Themes/quickshell/user.css
grep -h . ~/.config/mozilla/firefox/*/chrome/shell-palette.css \
    ~/.config/mozilla/firefox/*/chrome/shell-content.css \
    ~/.config/mozilla/firefox/*/user.js
# under the fallback root:
grep -h . ~/.mozilla/firefox/*/chrome/shell-palette.css \
    ~/.mozilla/firefox/*/chrome/shell-content.css \
    ~/.mozilla/firefox/*/user.js
```

The two Firefox paths are profile-relative because the profile name varies; the
root follows `XDG_CONFIG_HOME` and falls back to `~/.mozilla/firefox` when that
root is absent. Neither Firefox file exists until a profile resolves.

For a visual check, capture a bordered window and a kitty window with
`grim -g "x,y WxH"` and compare the border and background to the active
`colors.toml`.

## Running the renderer by hand

The renderer takes the palette as JSON, the same object `ThemeParsers.parseColors`
returns, and an optional second argument: a comma-separated list of the target
keys to write (`hyprland`, `kitty`, `hyprlock`, `starship`, `yazi`, `btop`,
`firefox`, `vencord`, `spicetify`). With no second argument every target is
enabled; an empty string disables all of them. The shell passes the list from
Settings → Themed apps.

```
sh scripts/render-theme.sh '{"mode":"dark","accent":"#7aa2f7", ...}'
sh scripts/render-theme.sh '{"mode":"dark","accent":"#7aa2f7", ...}' kitty,firefox
```

Each target renders in isolation: a broken template is skipped with a line on
stderr naming it, the other targets still write, and the script exits non-zero.
A disabled target writes a valid unthemed layer instead of a missing file.

Output paths follow `XDG_CONFIG_HOME`, falling back to `HOME/.config`, so a test
can redirect them — except Firefox, whose root the script resolves from the
environment as `${XDG_CONFIG_HOME:-$HOME/.config}/mozilla/firefox`, falling back
to `$HOME/.mozilla/firefox`. An empty palette renders the built-in no-theme
default, so the desktop files match the bar's fallback; the shell normally starts
on the bundled darknight theme, so this default is reached only when no theme is
active. A malformed palette is a no-op.

## Backgrounds

Each theme ships images under its `backgrounds/` directory (the bundled
darknight theme ships two). The dashboard Theme block lists the trusted ones as
thumbnails and marks the current choice. Picking one remembers it for that theme
in the selection state and sends it to awww:

```
awww img <theme root>/<theme>/backgrounds/<file>
```

The `awww-daemon` already runs from autostart. Switching themes reapplies the
remembered image, or the first image in order when the theme has no remembered
choice, through the same `ThemeService` render path that runs the palette
renderer, so the shell is the only writer.

Images are listed only when they are regular files directly inside
`backgrounds/`, are not symlinks, have extension jpg, jpeg, png, webp, or bmp,
and are at most 32 MB. A theme with no such image applies nothing.
