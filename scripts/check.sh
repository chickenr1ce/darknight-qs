#!/usr/bin/env bash
# Headless verification gate. Runs every static gate and reports all failures
# before exiting nonzero. The toast smoke gate is deliberately separate: it
# boots its own instance and claims the notification bus.
# A gate that cannot run something prints a line starting `SKIP: ` with the
# reason; the report shows it as `skip`, never as `ok`, and counts it at the end.
# QS_CHECK_STRICT=1 (set in CI) fails a gate that skips, unless ALLOWED_SKIPS
# below names it.
# A failed check's full output is kept at ${TMPDIR:-/tmp}/qs-check-<label>.log
# (override the directory with QS_CHECK_KEEP_DIR), because $TMP is deleted on
# exit and a one-off failure otherwise leaves nothing to diagnose.
set -uo pipefail

# Git exports GIT_DIR, GIT_WORK_TREE, and GIT_INDEX_FILE into hooks. A gate
# script that runs `git -C <tempdir> ...` (the test scripts do) would otherwise
# target this repository and corrupt it, so drop the hook environment and let
# every git command discover its own repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX
unset GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_ALTERNATE_OBJECT_DIRECTORIES

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 2

TMP="$(mktemp -d "${TMPDIR:-/tmp}/qs-check-XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# Job control gives each gate its own process group, so an interrupt can stop
# the gate together with everything it started.
set -m
stop_gates() {
    trap - INT TERM
    local pid
    for pid in $(jobs -p); do
        kill -TERM -- "-$pid" 2>/dev/null
    done
    wait
    exit "$1"
}
trap 'stop_gates 130' INT
trap 'stop_gates 143' TERM

# Gates run in parallel, each writing its output and exit code under $TMP; the
# report below prints them in the order they are listed.
JOBS="${QS_CHECK_JOBS:-$(nproc)}"
((JOBS > 0)) || JOBS=1
LABELS=()

STRICT="${QS_CHECK_STRICT:-0}"
# Gates that may skip in strict mode: CI has no running shell to read a log from.
ALLOWED_SKIPS=("live log")

skip_allowed() {
    local allowed
    [[ "$STRICT" == 0 ]] && return 0
    for allowed in "${ALLOWED_SKIPS[@]}"; do
        [[ "$allowed" == "$1" ]] && return 0
    done
    return 1
}

run() {
    local label="$1"
    shift
    local out="$TMP/${label// /-}"
    LABELS+=("$label")
    while (($(jobs -rp | wc -l) >= JOBS)); do
        wait -n
    done
    {
        "$@" >"$out" 2>&1 </dev/null
        echo "$?" >"$out.rc"
    } &
}

run "type lint" ./scripts/lint.sh
run "review lint" ./scripts/lint-review.sh
run "review lint test" ./scripts/test-lint-review.sh
run "shell lint" ./scripts/lint-shell.sh
run "conventions" ./scripts/lint-conventions.sh
run "conventions test" ./scripts/test-lint-conventions.sh
run "lint imports" ./scripts/test-lint-imports.sh
run "panels" ./scripts/test-panels.sh
run "hyprland dispatch" ./scripts/test-hyprland-dispatch.sh
run "power" ./scripts/test-power.sh
run "settings" ./scripts/test-settings.sh
run "bar visibility" ./scripts/test-bar-visibility.sh
run "theme" ./scripts/test-theme.sh
run "render theme" ./scripts/test-render-theme.sh
run "fonts" ./scripts/test-fonts.sh
run "cava" ./scripts/test-cava.sh
run "ipc" ./scripts/test-ipc.sh
run "volume osd" ./scripts/test-volume-osd.sh
run "brightness" ./scripts/test-brightness.sh
run "keyboard" ./scripts/test-keyboard.sh
run "battery" ./scripts/test-battery.sh
run "media" ./scripts/test-media.sh
run "lock" ./scripts/test-lock.sh
run "bar layout" ./scripts/test-bar-layout.sh
run "coalesced run" ./scripts/test-coalesced-run.sh
run "theme background" ./scripts/test-theme-background.sh
run "app launcher" ./scripts/test-app-launcher.sh
run "workspaces" ./scripts/test-workspaces.sh
run "tray menu" ./scripts/test-tray-menu.sh
run "bluetooth" ./scripts/test-bluetooth.sh
run "wifi" ./scripts/test-wifi.sh
run "qs-theme" ./scripts/test-qs-theme.sh
run "seed-themes" ./scripts/test-seed-themes.sh
run "seed-btop-theme" ./scripts/test-seed-btop-theme.sh
run "wire-themed-apps" ./scripts/test-wire-themed-apps.sh
run "dashboard data" ./scripts/test-dashboard-data.sh
run "performance" ./scripts/test-performance.sh
run "dashboard card" ./scripts/test-dashboard-card.sh
run "spotify connect" ./scripts/test-spotify-connect.sh
run "calendar clock" ./scripts/test-calendar-clock.sh
run "calendar fetch" ./scripts/test-calendar-fetch.sh
run "instance" ./scripts/test-instance.sh
run "live-log test" ./scripts/test-live-log.sh
run "check" ./scripts/test-check.sh
run "restart" ./scripts/test-restart.sh
run "boot check" ./scripts/test-boot-check.sh
run "live log" ./scripts/check-live-log.sh
wait

FAILED=()
SKIPPED=()
for label in "${LABELS[@]}"; do
    out="$TMP/${label// /-}"
    # A gate killed before it wrote a code counts as failed.
    if [[ "$(cat "$out.rc" 2>/dev/null)" == 0 ]]; then
        if ! grep -q '^SKIP: ' "$out"; then
            echo "ok   $label"
            continue
        fi
        if skip_allowed "$label"; then
            echo "skip $label"
            sed -n 's/^SKIP: /     /p' "$out"
            SKIPPED+=("$label")
            continue
        fi
        echo "FAIL $label (skipped in strict mode)"
    else
        echo "FAIL $label"
    fi
    sed 's/^/     /' "$out"
    keep="${QS_CHECK_KEEP_DIR:-${TMPDIR:-/tmp}}/qs-check-${label// /-}.log"
    if mkdir -p "$(dirname "$keep")" 2>/dev/null && cp "$out" "$keep" 2>/dev/null; then
        echo "     kept: $keep"
    else
        echo "     warning: could not keep the output at $keep" >&2
    fi
    FAILED+=("$label")
done

echo
if [[ ${#FAILED[@]} -gt 0 ]]; then
    echo "check: FAIL (${FAILED[*]})"
    exit 1
fi
if [[ ${#SKIPPED[@]} -gt 0 ]]; then
    echo "check: no failures, but ${#SKIPPED[@]} gate(s) skipped checks (${SKIPPED[*]})"
else
    echo "check: all gates ok"
fi
