#!/usr/bin/env bash
# Headless gate for scripts/check.sh: a copy of the runner drives stub gates, so
# a failing, missing or interrupted gate can never pass as ok.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/qs-testcheck-XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "check FAIL: $*" >&2; exit 1; }

mkdir "$TMP/scripts" "$TMP/kept"
cp "$ROOT/scripts/check.sh" "$TMP/scripts/"
gates="$(sed -nE 's|^run ".*" \./(scripts/.*\.sh)$|\1|p' "$TMP/scripts/check.sh")"
[[ "$(wc -l <<<"$gates")" -gt 30 ]] || fail "could not read the gate list"

stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$TMP/$1"; chmod +x "$TMP/$1"; }
while read -r gate; do stub "$gate" 'exit 0'; done <<<"$gates"

# CI runs this gate in strict mode; each case below picks its own.
unset QS_CHECK_STRICT

check() {
    rc=0
    out="$(QS_CHECK_KEEP_DIR="$TMP/kept" QS_CHECK_JOBS="${1:-4}" timeout 20 "$TMP/scripts/check.sh" 2>&1)" || rc=$?
}

check
[[ $rc == 0 && "$out" == *"check: all gates ok"* ]] || fail "passing gates: rc $rc"
[[ "$(grep -c '^ok ' <<<"$out")" == "$(wc -l <<<"$gates")" ]] || fail "not every gate is reported"

stub scripts/lint-shell.sh 'echo "SKIP: no shellcheck"'
check
[[ $rc == 0 && "$out" != *"all gates ok"* ]] || fail "a skipped gate passes as ok: rc $rc"
grep -q '^skip shell lint$' <<<"$out" && grep -q '^     no shellcheck$' <<<"$out" || fail "a skip is not reported with its reason"

export QS_CHECK_STRICT=1
check
[[ $rc == 1 && "$out" == *"check: FAIL (shell lint)"* ]] || fail "strict mode accepts a skip: rc $rc"
[[ "$out" == *"SKIP: no shellcheck"* ]] || fail "strict mode hides the reason for the skip"
stub scripts/lint-shell.sh 'exit 0'

stub scripts/check-live-log.sh 'echo "SKIP: no running instance"'
check
[[ $rc == 0 && "$out" == *"skipped checks (live log)"* ]] || fail "strict mode rejects the allowed skip: rc $rc"
stub scripts/check-live-log.sh 'exit 0'
unset QS_CHECK_STRICT

check 0
[[ $rc == 0 ]] || fail "QS_CHECK_JOBS=0: rc $rc"

stub scripts/test-wifi.sh 'echo broken-wifi; exit 3'
rm "$TMP/scripts/test-media.sh"
check
[[ $rc == 1 && "$out" == *"check: FAIL (media wifi)"* ]] || fail "failing and missing gate: rc $rc"
[[ "$out" == *"     broken-wifi"* ]] || fail "a failed gate's output is not shown"
grep -q broken-wifi "$TMP/kept/qs-check-wifi.log" || fail "a failed gate's output is not kept"

# An interrupt must stop the gate and the children it started.
stub scripts/lint.sh "touch '$TMP/started'; sleep 3; touch '$TMP/survived'"
for signal in INT:130 TERM:143; do
    rm -f "$TMP/started"
    # The runner needs its own session: background jobs of a script ignore SIGINT.
    python3 - "$TMP" "${signal%:*}" "${signal#*:}" <<'PY' || fail "SIG${signal%:*} does not stop the run"
import os, signal, subprocess, sys, time
tmp, name, want = sys.argv[1:]
signal.signal(signal.SIGINT, signal.default_int_handler)
run = subprocess.Popen([tmp + "/scripts/check.sh"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                       start_new_session=True)
deadline = time.time() + 10
while not os.path.exists(tmp + "/started") and time.time() < deadline:
    time.sleep(0.02)
run.send_signal(getattr(signal, "SIG" + name))
sys.exit(run.wait(timeout=2) != int(want))
PY
done
sleep 3.2
[[ ! -e "$TMP/survived" ]] || fail "a gate outlived the interrupt"

echo "check: ok"
