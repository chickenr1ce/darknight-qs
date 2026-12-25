#!/usr/bin/env bash
# Headless gate for cava: the single height formula and style array, and the
# restart backoff (exponential, capped, crash-only) run for real under node.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "cava FAIL: $*" >&2; exit 1; }

# --- 5. single cava height formula and style array ---
if grep -q 'CavaService.levels\[index\]' "$ROOT/modules/Cava.qml"; then
    fail "inline bar-height math remains in Cava.qml"
fi
if grep -q 'styleMode === 0 ?' "$ROOT/modules/Cava.qml"; then
    fail "style ternary is back in Cava.qml"
fi
CAVASVC="$ROOT/services/CavaService.qml"
grep -q 'if (idSettingsState.loading || !idSettingsState.loaded)' < <(grep -A1 'function settingsEdited(' "$CAVASVC") \
    || fail "CavaService settingsEdited is not guarded on the StateFile loading/loaded flags"
for key in Sensitivity AutoSensitivity BarCount StyleMode MaxHeight; do
    grep -q 'root.settingsEdited(' < <(grep -A3 "on${key}Changed:" "$CAVASVC") \
        || fail "on${key}Changed does not save through settingsEdited"
done
grep -q 'root.levels = root.flatLevels();' < <(grep -A1 'onBarCountChanged: {' "$CAVASVC") \
    || fail "CavaService onBarCountChanged no longer resets levels before the guard"

# --- 21. cava restart backoff: exponential, capped, crash-only ---
# restartDelayMs doubles per attempt and clamps at cavaRestartMaxMs; a missing
# cava exits 0 and never enters the loop, and an intentional restartAnalyser
# stop is excluded from the backoff counter so it cannot inflate the delay.
CAVALOGIC="$ROOT/services/CavaLogic.js"
CAVASVC="$ROOT/services/CavaService.qml"

grep -q 'import "CavaLogic.js" as CavaLogic' "$CAVASVC" \
    || fail "CavaService does not import CavaLogic.js"
if grep -q 'interval: 1500' "$CAVASVC"; then
    fail "CavaService still hardcodes the 1500ms restart interval"
fi
# The intentional-exit branch must clear the flag and return before the backoff
# scheduling, so a deliberate restart never enters the crash timer. Extract the
# handler body by indentation instead of a fixed -A count.
onexit_body="$(awk '/^        onExited: exitCode =>/,/^        }$/' "$CAVASVC")"
test -n "$onexit_body" || fail "could not extract CavaService onExited"
intentional_branch="$(printf '%s\n' "$onexit_body" | awk '/if \(root.intentionalStop\)/,/^            }$/')"
grep -q 'root.intentionalStop = false' <<<"$intentional_branch" \
    || fail "onExited intentional branch does not clear the flag"
grep -q 'return;' <<<"$intentional_branch" \
    || fail "onExited intentional branch does not return before the backoff"
if grep -q 'idCavaRestartTimer' <<<"$intentional_branch"; then
    fail "onExited intentional branch schedules the restart timer"
fi
# restartAnalyser's deferred block must set running=true with no !running guard:
# under Quickshell 0.3.2 running=false only SIGTERMs, so the pointer is still
# alive when the deferred block runs and a guard would skip the replacement.
restart_body="$(awk '/^    function restartAnalyser/,/^    }$/' "$CAVASVC")"
test -n "$restart_body" || fail "could not extract CavaService restartAnalyser"
deferred="$(printf '%s\n' "$restart_body" | awk '/Qt\.callLater/,/^        }\);$/')"
grep -q 'idCavaProcess.running = true' <<<"$deferred" \
    || fail "restartAnalyser does not relaunch cava after the stop"
if grep -q '!idCavaProcess.running' <<<"$deferred"; then
    fail "restartAnalyser guards the relaunch on !running; it skips while the old process is alive"
fi

node - "$ROOT/tests/qmljs.js" "$CAVALOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('cava');
const cl = qmljs.load(process.argv[3]);

const BASE = 1500;
const MAX = 30000;
const want = [1500, 3000, 6000, 12000, 24000, 30000, 30000];
for (let i = 0; i < want.length; i++)
    check('cava/delay-' + i, cl.restartDelayMs(i, BASE, MAX), want[i]);

check('cava/negative', cl.restartDelayMs(-1, BASE, MAX), 1500);
check('cava/nan', cl.restartDelayMs(NaN, BASE, MAX), 1500);
check('cava/non-integer-floor', cl.restartDelayMs(3.9, BASE, MAX), 12000);
check('cava/huge', cl.restartDelayMs(1000, BASE, MAX), 30000);

check('cava/auto-ignores-manual-gain', cl.engineSensitivity(true, 2400), 100);
check('cava/manual-gain', cl.engineSensitivity(false, 2400), 2400);
NODEEOF

echo "cava: all ok"
