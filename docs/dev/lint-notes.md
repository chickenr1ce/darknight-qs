# Lint and module-resolution notes

What the QML linters can and cannot see, and how `qs.*` modules resolve. Read
this when `scripts/lint.sh` or `scripts/lint-review.sh` reports something
unexpected, or when you add a `qmldir` module.

- **ORD-1 now encodes the project order**: `id, layout, properties, signals,
  assignments, attached, states, transitions, handlers, children, functions`.
  `Layout.*` sits directly under `id`; group blocks (`anchors {}`, `font {}`,
  `border {}`, `margins {}`) and JavaScript braces (`try {}`, `return {}`)
  are scopes, not child objects. Remaining ORD-1 findings are genuine —
  fix the code, do not re-baseline them.
- **Remaining linter tripwire**: object-literal keys named like properties
  fake out the imperative-assignment rule (build settings objects with
  bracket assignment).
- **`scripts/lint.sh` and `scripts/lint-review.sh` lint tracked plus untracked
  QML** (`git ls-files` plus `--others --exclude-standard`), warning on
  stderr when untracked files are included. Stage deletions before running
  the gate: an unstaged deletion (file gone, index entry kept) fails
  `lint.sh` with `Failed to open file` and exit 255 (verified 2026-09-23).
- **Files in a `qmldir` module never see siblings implicitly**: a service file
  naming a sibling type needs `import qs.services` (its own module) and the
  sibling needs a `qmldir` entry. `qmllint` still resolves the sibling by its
  directory, so `scripts/lint.sh` does not catch the missing import; only a live
  `quickshell -p` boot does (`... is not a type`, verified 2026-09-23, and
  unchanged by the shim import root of 2026-10-08).
- **A directory without a `qmldir` is an implicit module**: `components/`,
  `config/`, `modules/`, and `windows/` need no `qmldir` and resolve through
  `qs.components`, `qs.config`, `qs.modules`, and `qs.windows`. Only
  `services/` and `dev/` carry a `qmldir`, because they declare singletons.
- **`scripts/lint.sh` shims `qs.*` for `qmllint`**: Quickshell resolves
  `import qs.<dir>` to `<config>/<dir>`, which `qmllint` cannot, so with no shim
  every `qs.*` type reads as `was not found` and a real miss hides in that
  noise. The lint builds a temp import root (one directory per module, its
  `.qml` files symlinked in, a generated `qmldir`) and fails on a `was not
  found` tagged `[import]`, the class the runtime rejects as `<Type> is not a
  type`. A missing `import Quickshell.Io` fails the gate this way; a missing
  sibling module import does not (see above), so a live boot stays the
  authority for it. The `[signal-handler-parameters]` `QProcess::ExitStatus`
  warnings are a `qmllint` quirk the lint ignores (verified 2026-10-08).
- **`scripts/lint.sh` shadows empty Quickshell modules**: `qmllint` 6.12
  rejects a module whose `.qmltypes` is an empty `Module {}` and drops the
  submodules it re-exports, so `Quickshell.Hyprland` hid `HyprlandFocusGrab`.
  The lint copies each such module into its temp import root with one
  placeholder type (verified 2026-11-28, Qt 6.12.1).
- **`clip: true` is correct for a password field and a masked progress track**: `TextInput` scrolls its content but does not contain it, so an unclipped field paints a long value over its neighbours. The review linter's PRF-3 is a scene-graph batching advisory; bless a deliberate case with `scripts/lint-review.sh --update-baseline`.
