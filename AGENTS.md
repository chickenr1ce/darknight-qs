# AGENTS.md — Quickshell

A Quickshell-based Wayland status bar and desktop shell (QML): a multi-monitor
panel with workspaces, system tray, media/audio/CPU modules, notifications and
power menu, styled as a unified slab. Workflow and repo conventions for AI
agents and contributors working in `~/.config/quickshell`; the documentation map
is `docs/README.md`.

## Always

- Worktrees: feature work happens under `$HOME/worktrees/`
  (`git worktree add $HOME/worktrees/quickshell-<topic>`); remove it once merged,
  deleting stray untracked files first. When the worktree is the session's own
  working directory, don't remove it; report it for the user to remove.
- Parallel slices: one worktree and branch per slice off `main`, integrated with
  plain `git apply` of each slice's `git diff`; `git apply -3` needs an index
  match and refuses when a sibling slice's edits are unstaged.
- Verify with `scripts/check.sh` (the headless gate) and, for any change the
  shell loads (`.qml`, `qmldir`, settings), `scripts/boot-check.sh <worktree>`;
  the gate and review rules live in `docs/dev/CODING_STANDARDS.md`.
- Visual change: capture every surface it touches with `scripts/capture.sh`, open
  the PNG, and compare it with a sibling panel before handing off. The user
  should never be the first to see it.
- Live-test hand-off: after any change the shell loads, run
  `scripts/boot-check.sh <worktree>` and confirm it reports `loaded` before
  ending the reply, then end with a paste-ready `bash` block booting *this*
  worktree via `scripts/restart.sh --probe <worktree>`, without being asked.
  Mechanics (bus takeover, restore, log) are in
  `docs/dev/debugging-quickshell.md`.

## Read before you change

| Task | Doc |
| --- | --- |
| QML layout, bindings, animation, glyphs, service APIs | `docs/dev/qml-traps.md` |
| Keyboard focus, pointer, wheel, Hyprland dispatch | `docs/dev/input-traps.md` |
| New panel, component or `scripts/*.sh`; any review | `docs/dev/CODING_STANDARDS.md` |
| Unexpected lint result, new `qmldir` module | `docs/dev/lint-notes.md` |
| Live behavior, IPC probing, geometry, screenshots | `docs/dev/debugging-quickshell.md` |
| Fullscreen game, focus, or input-grab bug (self-reproduce with injected input first) | `docs/dev/debugging-quickshell.md` § Fullscreen game and input-grab bugs |
| Quickshell `Io` (`Process` lifecycle, polling, `FileView` cache) | `docs/dev/quickshell-io-notes.md` |
| Adding a settings section | `docs/dev/settings-sections.md` |
| Feature tickets and ticket conventions | `docs/agents/issue-tracker.md` |
| Briefing an implementer or reviewer subagent | `docs/agents/delegated-work.md` |
| Current context, roadmap, domain terms, why-decisions | `docs/dev/roadmap.md` (open and declined), `CONTEXT.md`, `docs/adr/` (read the ADRs touching an area before changing it) |
| Research a Quickshell component | https://quickshell.org/docs/v0.3.2/guide/ |
| Qt 6 API details | `qt-docs` MCP (`qt_documentation_search` → `qt_documentation_read`), the server's default 6.12 matches the installed Qt 6.12.1 |
