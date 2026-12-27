#!/usr/bin/env bash
# Headless gate for scripts/lint-review.sh: findings are compared with the
# baseline, and a linter that crashes fails the gate instead of reading as clean.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/qs-lint-review-XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "lint-review-test FAIL: $*" >&2; exit 1; }

mkdir "$TMP/scripts"
cp "$ROOT/scripts/lint-review.sh" "$TMP/scripts/"
echo 'A.qml ORD-1 old' >"$TMP/scripts/lint-review-baseline.txt"

# lint LINTER_SOURCE: run the gate over a stub linter.
lint() {
    echo "$1" >"$TMP/scripts/qt_qml_lint.py"
    rc=0
    out="$("$TMP/scripts/lint-review.sh" A.qml 2>&1)" || rc=$?
}

lint 'pass'
[[ $rc == 0 ]] || fail "no findings: rc $rc: $out"
lint 'print("A.qml:3 ORD-1 old"); raise SystemExit(1)'
[[ $rc == 0 ]] || fail "a baselined finding: rc $rc: $out"
lint 'print("A.qml:3 ORD-1 new"); raise SystemExit(1)'
[[ $rc != 0 && "$out" == *"ORD-1 new"* ]] || fail "a new finding passes: rc $rc: $out"
lint 'raise RuntimeError("boom")'
[[ $rc != 0 && "$out" == *boom* ]] || fail "a crashed linter passes: rc $rc: $out"
lint 'raise SystemExit(2)'
[[ $rc != 0 ]] || fail "a linter usage error passes"

echo "lint-review-test: ok"
