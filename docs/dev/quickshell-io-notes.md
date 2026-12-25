# Quickshell Io notes

Behaviors of `Quickshell.Io` that the upstream docs leave implicit, proven
with a headless probe on 2026-09-16 (a windowless `ShellRoot` replaying the
zone poll wiring with timestamped logs of every poll start, finish, model
change, and file load).

## Process

- Changing `command` on a running process affects only the next start
  (upstream docs); the running process is never killed and keeps its
  original arguments.
- The process captures `command` when the run starts. A root-level
  `onChanged` handler runs before child bindings refresh, so a start
  issued there uses the previous arguments — observed as a poll argv
  missing the just-added zone. Defer with `Qt.callLater`; see the
  bindings rule in `docs/dev/qml-traps.md`.
- A service whose process is polled or re-requested declares a
  `services/QueuedProcess.qml`: a `Process` with the run, both collectors and the
  retry timer built in. `prepare(arg)` returns the command, `request(arg)` asks for
  a run, and `done(ok)` fires after it closed, with `text` and `errorText` filled.
- Under it, latest-wins runs live in `services/CoalescedRun.qml` with
  `services/CoalescedRunLogic.js`: the module owns request-or-remember-latest,
  drain on exit, a bounded retry, and an injectable starter. Never
  hand-roll a queued flag. An
  ordered FIFO is a different shape and stays hand-rolled
  (`services/HyprlandFocus.qml`). Never restart a run to pick up new arguments;
  queue instead.
- Signal order, verified against v0.3.2 `src/io/process.cpp`: a normal exit
  emits `exited` and then `runningChanged`, and stdout parsing
  (`onStreamFinished`) runs before both, in the same call stack.
- A failed start emits `runningChanged` only and never `exited`; an empty
  `command` emits nothing at all. A run that closes only on `exited` stays busy
  until the shell restarts, so `CoalescedRun` watches the bound `Process` and
  closes the run itself.
- Starter contract: a starter that declines to launch returns `false`, and an
  exception from it is caught. Both close the run like an exit.

## StdioCollector

- With `waitForEnd` (default true), every observed finish parsed the
  complete run output; `onStreamFinished` is where the result is applied
  and any queued rerun is started.

## FileView

- `setText`/`setData` are async and atomic by default (temp file plus
  rename); `saved`/`saveFailed` signal completion (upstream docs).
- `watchChanges` fires for your own writes too (observed 1ms after
  `setText`). The usual `onFileChanged: reload()` echo reassigns the
  parsed list — a new array identity even for equal content — which
  rebuilds array models and refires change handlers. A deferred
  (`Qt.callLater`) poll start coalesces the pair into one run.
- The whole pattern — XDG path resolution, the `watchChanges` plus
  `reload()` echo, the parse hook, `save()` with an equality guard, and
  the loading and loaded flags — lives in `services/StateFile.qml` (`StateFile`).
  Pure parsers live in `services/StateParsers.js` so a harness can call
  them without booting a QML singleton. A service declares
  `StateFile { name; inCache; onParsed: ... }` and calls
  `save(text)` / `reload()`; `loading` is true while `parsed` dispatches
  and `loaded` turns true on the first load or load failure, so change
  handlers guard on `idSomeState.loading || !idSomeState.loaded` instead
  of carrying a per-file flag.
- Brightness reads poll sysfs every 2 s (`Globals.brightnessPollMs`). This is accepted because sysfs has no inotify for backlight values, so `watchChanges` cannot signal it. Reads use `brightness`, not `actual_brightness`: amdgpu rounds `actual_brightness` (64880 set reads back 65535), which made 5% steps drift.
- `StateFile.save(value)` compares against the last loaded or saved text
  and skips an identical write, so an unchanged value produces no echo,
  no reparse, and no extra queued poll or engine restart.

## State files

- Every persistence site composes `services/StateFile.qml`: `CalendarService`
  (zones, hidden calendars, events cache), `CavaService` (cava tuning), and
  `BarVisibilityService` (module visibility). The module makes a missing
  folder after the first failed load (a save creates it anyway, a watch cannot), the `FileView` watch, the parse hook, the equality guard, and the
  loading and loaded flags, so no caller carries its own `ready` or
  `applyingSettings`.
- A `property var` map's initializer fires `onChanged` at construction, before
  the async load completes and before `loading` is set, so guarding the save on
  `loading` alone still writes defaults and wipes the file on every reload.
  `StateFile.loaded` becomes true after the first load or load failure; guard
  the save on `idSomeState.loading || !idSomeState.loaded`. Found live: a
  set-then-reload reverted to all-visible.

## cava gain

- With `autosens = 1`, cava 1.0.0 scales the bars to fit and then still
  multiplies them by `sensitivity / 100`; its example config calls the value
  only a starting point, which is not what happens. At 2400 about 90% of
  samples clip. `CavaLogic.engineSensitivity` therefore sends 100 in auto mode.
- With autosens off, 1200 fills the bars at typical listening volume; lower it
  if peaks clip.

## Probe recipe

To settle a binding or ordering theory without touching the live shell,
run a config that creates no surfaces and claims no bus names:

```
quickshell -p <probe-dir> > "${TMPDIR:-/tmp}/probe.log" 2>&1 &
```

with a `shell.qml` holding only the `Timer`, `Process`,
`StdioCollector`, and `FileView` under test. Log starts (full argv),
finishes (parsed keys), model changes, and file loads with timestamps;
script the user action with a one-shot `Timer` and drive external edits
from the shell driver.
