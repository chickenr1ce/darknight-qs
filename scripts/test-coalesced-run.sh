#!/usr/bin/env bash
# Headless gate for the shared "if busy, remember one request; on exit, drain
# it" process lifecycle: CoalescedRunLogic.js under node, the CoalescedRun
# wrapper under qmltestrunner (a launch that never runs or never exits must
# finish, not wedge), and QueuedProcess, the Process every service builds on,
# under a real offscreen quickshell. Structure checks then keep services from
# hand-rolling the lifecycle again.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "coalesced-run FAIL: $*" >&2; exit 1; }

LOGIC="$ROOT/services/CoalescedRunLogic.js"

# --- 1. structure ---
for type in CoalescedRun QueuedProcess; do
    grep -q "^$type 1.0 $type.qml" "$ROOT/services/qmldir" \
        || fail "$type is not registered in services/qmldir"
done
# QueuedProcess owns the lifecycle; a service that wires its own run can forget
# to bind the process or to finish it, and wedge.
if grep -lE 'CoalescedRun \{|\.finished\(|[a-z]Queued\b' "$ROOT"/services/*.qml | grep -vE '/(CoalescedRun|QueuedProcess)\.qml$'; then
    fail "the services above hand-roll a run; use QueuedProcess"
fi

# --- 2. the lifecycle runs for real under node ---
node - "$ROOT/tests/qmljs.js" "$LOGIC" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('coalesced-run');
const cr = qmljs.load(process.argv[3]);

const IDLE = { running: false, pending: false, pendingArg: undefined, arg: undefined, attempts: 0 };
check('initial/idle', cr.initial(), IDLE);

// request when idle starts
let r = cr.request(cr.initial(), 'a');
check('request/idle-starts', [r.start, r.arg], [true, 'a']);
check('request/idle-state', r.state,
      { running: true, pending: false, pendingArg: undefined, arg: 'a', attempts: 0 });
let busy = r.state;

// request while busy does not start; the latest arg wins
r = cr.request(busy, 'b');
check('request/busy-held', [r.start, r.arg], [false, undefined]);
check('request/busy-state', r.state,
      { running: true, pending: true, pendingArg: 'b', arg: 'a', attempts: 0 });
const held = r.state;

// two requests while busy -> one drain with the latest arg
r = cr.request(held, 'c');
check('request/busy-latest-wins', r.state.pendingArg, 'c');
r = cr.exited(r.state, true, {});
check('drain/starts-latest', [r.start, r.arg, r.retry], [true, 'c', false]);
check('drain/state', r.state,
      { running: true, pending: false, pendingArg: undefined, arg: 'c', attempts: 0 });
const drained = r.state;

// exit with nothing pending idles
r = cr.exited(drained, true, {});
check('exit/idles', r.state, IDLE);
const idle = r.state;

// failed exit retries up to maxRetries then stops; the retry stays held for
// the caller's delay and keeps its budget across release
r = cr.request(idle, 'p');
let st = r.state;
r = cr.exited(st, false, { maxRetries: 2 });
check('retry/first', [r.retry, r.state.attempts, r.state.pendingArg], [true, 1, 'p']);
st = cr.release(r.state).state;
r = cr.exited(st, false, { maxRetries: 2 });
check('retry/second', [r.retry, r.state.attempts, r.state.pendingArg], [true, 2, 'p']);
st = cr.release(r.state).state;
r = cr.exited(st, false, { maxRetries: 2 });
check('retry/stops', [r.retry, r.state.running], [false, false]);
check('retry/held-gone', cr.release(r.state).start, false);

// success resets attempts
r = cr.request(idle, 'q');
st = r.state;
r = cr.exited(st, false, { maxRetries: 5 });
st = r.state;
check('success/resets', cr.exited(st, true, { maxRetries: 5 }).state.attempts, 0);

// a fresh request resets the attempts and swallows the held retry
r = cr.request(idle, 'x');
st = cr.exited(r.state, false, { maxRetries: 5 }).state;
check('fresh/resets-and-replaces', cr.request(st, 'y'),
      { state: { running: true, pending: false, pendingArg: undefined, arg: 'y', attempts: 0 }, start: true, arg: 'y' });

// the drain wins over a retry on the same exit
r = cr.request(idle, 'a');
st = r.state;
r = cr.request(st, 'b');
check('drain-beats-retry', cr.exited(r.state, false, { maxRetries: 5 }),
      { state: { running: true, pending: false, pendingArg: undefined, arg: 'b', attempts: 0 }, start: true, arg: 'b', retry: false });

// the drain-tick race: a's exit defers b's starter one tick, and the
// deferred drain counts as running, so a request landing in that tick
// queues instead of starting (the old occupied-rebinding started it and the
// deferred starter clobbered its arg)
r = cr.request(idle, 'a');
let busyA = r.state;
r = cr.request(busyA, 'b');
r = cr.exited(r.state, true, {});
check('tick/drain-deferred', [r.start, r.arg, r.state.running], [true, 'b', true]);
r = cr.request(r.state, 'c');
check('tick/request-queued', [r.start, r.arg, r.state.pendingArg], [false, undefined, 'c']);
check('tick/busy-stays-b', r.state, { running: true, pending: true, pendingArg: 'c', arg: 'b', attempts: 0 });
r = cr.exited(r.state, true, {});
check('tick/c-drains-after-b', [r.start, r.arg, r.state.running], [true, 'c', true]);
check('tick/idle-after-c', cr.exited(r.state, true, {}).state, IDLE);

// release with nothing held is inert, and a running run is not double-started
check('release/nothing', cr.release(idle).start, false);
check('release/while-busy', cr.release(busy).start, false);

// resetAttempts is the background refresh reset: budget only, pending survives
r = cr.request(idle, 'z');
st = cr.exited(r.state, false, { maxRetries: 5 }).state;
check('reset-attempts/only-budget', cr.resetAttempts(st),
      { running: false, pending: true, pendingArg: 'z', arg: 'z', attempts: 0 });
check('reset-attempts/still-holds', cr.release(cr.resetAttempts(st)).start, true);
NODEEOF
# --- 3. the wrapper's offscreen event behaviour (skip without Qt 6) ---
QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
WRAP_TEST="$ROOT/tests/coalesced-run.qml"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "SKIP: qmltestrunner not found, no wrapper test" >&2
elif [ ! -f "$WRAP_TEST" ] || [ ! -f "$ROOT/services/CoalescedRun.qml" ]; then
    fail "the offscreen wrapper test or its component is missing"
else
    # services/ carries a qmldir whose singleton prerequisites no plain QML
    # engine can load, so the runner gets a flat qmldir-free staging dir with
    # the test beside the wrapper and its logic, where the type resolves from
    # the same directory.
    WRAP_DIR="$(mktemp -d)"
    cp "$ROOT/services/CoalescedRun.qml" "$ROOT/services/CoalescedRunLogic.js" "$WRAP_TEST" "$WRAP_DIR/"
    if [ ! -f "$WRAP_DIR/CoalescedRun.qml" ]; then
        rm -rf "$WRAP_DIR"
        fail "the wrapper staging failed"
    fi
    WRAP_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -input "$WRAP_DIR/coalesced-run.qml" >"$WRAP_OUT" 2>&1; then
        rm -rf "$WRAP_DIR" "$WRAP_OUT"
    else
        cat "$WRAP_OUT" >&2
        rm -rf "$WRAP_DIR" "$WRAP_OUT"
        fail "the CoalescedRun wrapper test failed"
    fi
fi

# --- 4. QueuedProcess under a real quickshell (skip without qs) ---
if ! command -v qs >/dev/null 2>&1; then
    echo "SKIP: qs not found, no QueuedProcess test" >&2
else
    QP_DIR="$(mktemp -d)"
    trap 'rm -rf "${QP_DIR:?}"' EXIT
    mkdir "$QP_DIR/services"
    mkdir -m 700 "$QP_DIR/run"
    cp "$ROOT/tests/fixtures/queued-process/shell.qml" "$QP_DIR/"
    cp "$ROOT/services/QueuedProcess.qml" "$ROOT/services/CoalescedRun.qml" "$LOGIC" "$QP_DIR/services/"
    printf 'CoalescedRun 1.0 CoalescedRun.qml\nQueuedProcess 1.0 QueuedProcess.qml\n' > "$QP_DIR/services/qmldir"
    QP_OUT="$(env -u WAYLAND_DISPLAY -u QT_QPA_PLATFORMTHEME XDG_RUNTIME_DIR="$QP_DIR/run" \
        QT_QPA_PLATFORM=offscreen timeout --foreground 15 qs -p "$QP_DIR" --no-color 2>&1 || true)"
    if grep -q 'queued FAIL' <<<"$QP_OUT" || ! grep -q 'queued done' <<<"$QP_OUT"; then
        echo "$QP_OUT" >&2
        fail "the QueuedProcess test failed"
    fi
fi

# --- 5. boot runs once ---
# The zone clock must not run before the zones state loads, or boot issues two
# runs (defaults, then the loaded zones).
CSVC="$ROOT/services/CalendarService.qml"
grep -qF 'if (idZonesState.loaded)' < <(grep -A1 'function repollZoneTimes' "$CSVC") \
    || fail "CalendarService requests a zone run before the zones state loads"
# The weather boot fetch is load-driven: the location file's first load defers
# bootPoll, which polls only when applyLocation did not already.
grep -qF 'Qt.callLater(root.bootPoll)' "$ROOT/services/WeatherService.qml" \
    || fail "WeatherService does not defer the boot poll from the location load"

# --- 6. the Spotify transfer drops while busy instead of queuing a second pick ---
grep -q ' Process {' < <(grep -B1 'id: idTransferProcess' "$ROOT/services/SpotifyService.qml") \
    || fail "the Spotify transfer must drop while busy, not queue"

echo "coalesced-run: all ok"
