#!/usr/bin/env bash
# Headless gate for the power menu: the arm/confirm loop in PowerLogic.js runs
# for real under node, and structural plus offscreen checks pin PowerService,
# PowerCenter, and LockSurface to it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "power FAIL: $*" >&2; exit 1; }

# --- 7. power confirm loop: the arm/confirm rules run for real under node ---
# The power menu is the most destructive path, so its rules live in
# services/PowerLogic.js and run through tests/qmljs.js. The argv is data the
# test inspects; nothing here starts a process.
node - "$ROOT/tests/qmljs.js" "$ROOT/services/PowerLogic.js" "$ROOT/config/Icons.qml" <<'NODEEOF'
const fs = require('fs');
const qmljs = require(process.argv[2]);
const check = qmljs.checker('power');
const pl = qmljs.load(process.argv[3]);
const icons = fs.readFileSync(process.argv[4], 'utf8');

const IDS = ['lock', 'suspend', 'logout', 'reboot', 'shutdown', 'winboot'];
const DANGEROUS = { lock: false, suspend: false, logout: false, reboot: true, shutdown: true, winboot: true };
const LABELS = {
    lock: 'Lock', suspend: 'Suspend', logout: 'Logout',
    reboot: 'Reboot', shutdown: 'Shutdown', winboot: 'Reboot to Windows'
};
const ARGV = {
    lock: null,
    suspend: ['sh', '-c', 'playerctl pause -a 2>/dev/null; mpc -q pause 2>/dev/null; systemctl suspend'],
    logout: ['hyprctl', 'dispatch', 'exit'],
    reboot: ['systemctl', 'reboot'],
    shutdown: ['systemctl', 'poweroff'],
    winboot: ['sh', '-c', 'pkexec efibootmgr -n 0000 && systemctl reboot']
};
const idle = { armed: '' };

// Lock flags the lock service and disarms, even over an armed action.
const lock = pl.press(idle, 'lock');
check('power/lock-runs', lock.run, ARGV.lock);
check('power/lock-flag', lock.lock, true);
check('power/lock-disarms', lock.state.armed, '');
const lockOver = pl.press({ armed: 'reboot' }, 'lock');
check('power/lock-overrides', lockOver.run, ARGV.lock);
check('power/lock-overrides-flag', lockOver.lock, true);
check('power/lock-overrides-disarms', lockOver.state.armed, '');
check('power/lock-argv', pl.argv('lock'), null);

// Every other action arms first, and only confirm yields its exact argv.
for (let i = 0; i < IDS.length; i++) {
    const id = IDS[i];
    if (id === 'lock')
        continue;
    const armed = pl.press(idle, id);
    check('power/arm-' + id, armed.run, null);
    check('power/arm-state-' + id, armed.state.armed, id);
    const done = pl.confirm(armed.state);
    check('power/confirm-' + id, done.run, ARGV[id]);
    check('power/confirm-disarms-' + id, done.state.armed, '');
}

// Confirm with nothing armed is inert.
const noop = pl.confirm(idle);
check('power/idle-confirm-run', noop.run, null);
check('power/idle-confirm-state', noop.state.armed, '');

// Cancel disarms; a different action re-arms, and re-pressing the armed one
// leaves it armed (confirmation is the separate gesture above).
check('power/cancel', pl.cancel({ armed: 'shutdown' }).armed, '');
check('power/cancel-idle', pl.cancel(idle).armed, '');
check('power/rearm-different', pl.press({ armed: 'reboot' }, 'shutdown').state.armed, 'shutdown');
check('power/rearm-same-run', pl.press({ armed: 'reboot' }, 'reboot').run, null);
check('power/rearm-same-state', pl.press({ armed: 'reboot' }, 'reboot').state.armed, 'reboot');

// An unknown id still arms (press arms anything but lock), but confirm has no
// argv for it, so the run stays null and the state stays armed.
const unknownPress = pl.press(idle, 'nope');
check('power/press-unknown-run', unknownPress.run, null);
check('power/press-unknown-state', unknownPress.state.armed, 'nope');
const unknownConfirm = pl.confirm({ armed: 'nope' });
check('power/confirm-unknown-run', unknownConfirm.run, null);
check('power/confirm-unknown-state', unknownConfirm.state.armed, 'nope');
check('power/argv-unknown', pl.argv('nope'), null);

// isArmed is the per-row state read.
check('power/is-armed', pl.isArmed({ armed: 'reboot' }, 'reboot'), true);
check('power/is-armed-other', pl.isArmed({ armed: 'reboot' }, 'lock'), false);
check('power/is-armed-idle', pl.isArmed(idle, 'lock'), false);

// Label and the dangerous flag for every action, plus the unknown lookup.
for (let i = 0; i < IDS.length; i++) {
    const id = IDS[i];
    check('power/label-' + id, pl.label(id), LABELS[id]);
    check('power/dangerous-' + id, pl.dangerous(id), DANGEROUS[id]);
}
check('power/label-unknown', pl.label('nope'), '');
check('power/dangerous-unknown', pl.dangerous('nope'), false);

// Rows: each card's context draws its own hints, in its own order, with the
// argv and glyph key from the one table. The lock card is the ADR 0022 subset
// renumbered from its row position.
const BAR = pl.rows('bar');
const LOCK = pl.rows('lock');
check('rows/bar-ids', BAR.map(row => row.id), IDS);
check('rows/bar-hints', BAR.map(row => row.hint), ['1', '2', '3', '4', '5', '6']);
check('rows/bar-argv', BAR.map(row => row.argv), IDS.map(id => ARGV[id]));
check('rows/lock-ids', LOCK.map(row => row.id), ['suspend', 'reboot', 'shutdown']);
check('rows/lock-hints', LOCK.map(row => row.hint), ['1', '2', '3']);
check('rows/lock-argv', LOCK.map(row => row.argv), ['suspend', 'reboot', 'shutdown'].map(id => ARGV[id]));
check('rows/lock-subset', LOCK.filter(row => ['lock', 'logout', 'winboot'].indexOf(row.id) !== -1).length, 0);
check('rows/unknown-context', pl.rows('nope'), []);
check('rows/every-row-has-glyph', BAR.filter(row => row.glyph === '').concat(LOCK.filter(row => row.glyph === '')).length, 0);
// A glyph is an Icons.qml property name, so a new action without one fails here
// instead of drawing an empty box (the seventh-action bug).
const GLYPHS = Array.from(new Set(BAR.map(row => row.glyph).concat(LOCK.map(row => row.glyph))));
for (let i = 0; i < GLYPHS.length; i++)
    check('rows/glyph-' + GLYPHS[i], new RegExp('property string ' + GLYPHS[i] + ':').test(icons), true);

// Every drawn hint routes to its own row in both contexts, so the drawn key and
// the routed key cannot drift.
for (const context of ['bar', 'lock']) {
    const rows = pl.rows(context);
    for (let i = 0; i < rows.length; i++)
        check('rows/' + context + '-hint-' + rows[i].hint, pl.route(context, '', rows[i].hint), { kind: 'arm', id: rows[i].id });
}
check('rows/lock-hides-bar-only', pl.route('lock', '', '4'), { kind: 'none' });
check('rows/bar-sixth', pl.route('bar', '', '6'), { kind: 'arm', id: 'winboot' });
check('route/unknown-context', pl.route('nope', '', '1'), { kind: 'none' });
check('route/unknown-armed-confirm', pl.route('bar', 'nope', 'Return'), { kind: 'confirm' });
check('route/idle-confirm', pl.route('bar', '', 'Enter'), { kind: 'none' });
check('route/escape', pl.route('bar', 'reboot', 'Escape'), { kind: 'disarm' });

// The card strings live here too, and an unknown id never throws.
check('header/both', pl.header('box', '2 hours'), 'box · up 2 hours');
check('header/host-only', pl.header('box', ''), 'box');
check('header/up-only', pl.header('', '2 hours'), '2 hours');
check('header/empty', pl.header('', ''), '');
check('header/undefined', pl.header(undefined, undefined), '');
check('question/idle', pl.question(''), 'Pick an action.');
check('question/armed', pl.question('reboot'), 'Reboot? Confirm to run.');
check('question/unknown', pl.question('nope'), '? Confirm to run.');
check('keys/confirm', pl.confirmKeys(), ['Return', 'Enter']);
NODEEOF

# The rules live in PowerLogic; PowerService only delegates through a relative
# self-import and keeps no action argv of its own. PowerCenter's shortcut wiring
# is driven offscreen by tests/power-keys.qml below.
PSVC="$ROOT/services/PowerService.qml"
PCENTER="$ROOT/windows/PowerCenter.qml"
LSURFACE="$ROOT/windows/LockSurface.qml"
grep -q 'import "PowerLogic.js" as PowerLogic' "$PSVC" \
    || fail "PowerService does not delegate to PowerLogic"
if grep -q 'systemctl reboot\|systemctl poweroff\|hyprlock\|efibootmgr' "$PSVC"; then
    fail "PowerService still carries the action argv; the table lives in PowerLogic"
fi
if grep -qE 'hint: "[0-9]"' "$PCENTER" "$LSURFACE"; then
    fail "a power card draws a literal hint; PowerLogic.rows numbers the rows"
fi
grep -q 'PowerLogic.header' "$PSVC" || fail "PowerService does not take its header from PowerLogic"
grep -q 'PowerLogic.question' "$PSVC" "$ROOT/services/LockService.qml" \
    || fail "a power card copies the confirm question; PowerLogic.question owns it"
if grep -qF 'Confirm to run' "$PCENTER" "$LSURFACE"; then
    fail "a power card copies the confirm question string"
fi
if grep -qF 'up %2' "$PCENTER" "$LSURFACE"; then
    fail "a power card copies the host header string"
fi
# Monochrome is deliberate: no red color anywhere in the panel or its
# service (the `dangerous` model flag is data for label plus confirm only).
if grep -qnE 'Colors\.(danger|red)|#ff5252' "$PCENTER" "$PSVC"; then
    fail "power panel carries red; danger travels by label plus confirm only"
fi
# The panel hide clears the arm, and a run hides the panel.
grep -q 'onVisibleChanged: root.armedAction = ""' "$PSVC" \
    || fail "PowerService does not clear the armed action when the panel hides"
grep -q 'idPanelState.visible = false' "$PSVC" \
    || fail "the power run path does not hide the panel"

# The bar card's shortcuts route the keys it draws. tests/power-keys.qml drives
# the real components/PowerKeys.qml with a recorder PowerService whose routing is
# the shipped PowerLogic.route: every drawn hint must arm its row, Return/Enter
# must confirm, and Escape must disarm then close.
QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
POWER_KEYS_TEST="$ROOT/tests/power-keys.qml"
POWER_KEYS_FIXTURES="$ROOT/tests/fixtures/power-keys"
test -f "$POWER_KEYS_TEST" \
    || fail "tests/power-keys.qml is missing"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "power: qmltestrunner not found, skipping the offscreen power-key test" >&2
else
    POWER_KEYS_OUT="$(mktemp)"
    if env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$POWER_KEYS_FIXTURES" -input "$POWER_KEYS_TEST" >"$POWER_KEYS_OUT" 2>&1; then
        rm -f "$POWER_KEYS_OUT"
    else
        cat "$POWER_KEYS_OUT" >&2
        rm -f "$POWER_KEYS_OUT"
        fail "the offscreen power-key test failed"
    fi
fi

echo "power: all ok"
