---
name: ship
description: Review, commit and merge the current worktree's change into main.
argument-hint: "[push]"
disable-model-invocation: true
---

Take the change in this worktree from "looks done" to merged. Invoking this is
the user's approval to commit and merge into local `main`. Pushing needs the
word `push` in the arguments: "$ARGUMENTS".

1. **Scope.** `git status` and `git diff main` show only this task's work.
   Anything unrelated stops the flow: ask.
2. **Review.** Brief one reviewer subagent per `docs/agents/delegated-work.md`,
   with the user's request, the diff and any captures. Done when every finding is
   fixed or has a stated reason to stay. Only a High finding earns a second round.
3. **Gate.** `scripts/check.sh` reports no failure, and
   `scripts/boot-check.sh <worktree>` reports `loaded` when the shell loads any
   changed file. Carry each `skip` line into the report.
4. **Commit** on the branch in the log's `type(scope): summary` style, with a body
   that says why. A finished `.scratch/<feature>/` is deleted in this commit, as
   `docs/agents/issue-tracker.md` describes; commit it first if it never was, so
   history keeps it.
5. **Merge** in `<main>`, the checkout `git worktree list` shows on `main`, once
   it is clean. The running shell reloads when its files change.
   - `main` moved since the branch started: rebase the branch and repeat step 3.
   - Every commit stands on its own: `git -C <main> merge --ff-only <branch>`.
   - The branch holds fixup commits: `git -C <main> merge --squash <branch>`,
     then commit there and check that `git diff main <branch>` is empty.
6. **Push**, only when asked: list `git log origin/main..main --oneline`. If it
   holds other work, stop and ask. Otherwise push and report the CI result.
7. **Clean up.** Remove the worktree and branch (`git branch -D` after a squash), unless the worktree is this
   session's working directory: then give the user the command.

Report the commit, whether it was pushed, what the review changed, and what
nobody has tested. End with the `scripts/restart.sh` command if the shell needs a
restart.
