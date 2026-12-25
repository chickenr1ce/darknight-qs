# Delegated work

How a session briefs a subagent to implement or review a slice of this repo.
The brief carries the task; this file carries the standing rules, so a brief
names it in one line ("Standing rules: docs/agents/delegated-work.md") instead
of restating them.

## Standing rules for every subagent

- Work only in the worktree the brief names. Leave git history to the session
  that delegated: no `git commit`, `git push`, or `git stash`.
- Leave the running shell alone: `scripts/restart.sh` and `restart.sh --probe`
  take over the user's bar. Boot with `scripts/boot-check.sh` and look with
  `scripts/capture.sh`, which both run a throwaway instance.
- An experiment that writes files (stubbing a gate, planting a bug, a fixture)
  runs in a checkout of its own, never in the worktree under review: another
  agent may be testing there. Write `cd <dir> || exit` in every script, so a
  failed `mkdir` or `cd` stops it.
- Iterate on the area's own `scripts/test-*.sh`; run `scripts/check.sh` once, at
  hand-off.

## Implementer hand-off

The hand-off lists the files changed, each acceptance criterion with how it was
checked, and any deviation from the ticket. A change the shell draws also
carries a capture of every surface it touches (`scripts/capture.sh`, see
`docs/dev/debugging-quickshell.md`), with the PNG paths.

## Reviewer brief

The reviewer gets the ticket, the diff, and the implementer's captures. It
reviews the code against `docs/dev/CODING_STANDARDS.md` and the ticket, and the
captures for visual hierarchy, column alignment, and a match with sibling
panels. It edits nothing in the worktree it reviews.

A reviewer that only reads can share the implementer's worktree. One that will
run experiments gets a throwaway checkout, created by the delegating session,
which also removes it afterwards:

```
git -C <worktree> worktree add --detach <dir> HEAD
git -C <worktree> diff --binary HEAD | git -C <dir> apply
```

Untracked files are not in that diff, so run `git -C <worktree> add -N .` first.
