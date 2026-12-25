#!/usr/bin/env bash
# Headless checks for the dashboard card slot (ADR 0024): every card
# DashboardService lists has a view in the slot, the Petri dish rules run under
# node, and the slot and its cards run offscreen through qmltestrunner.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "dashboard-card FAIL: $*" >&2; exit 1; }

LISTED="$(sed -n '/property var cards:/,/^    \]/p' "$ROOT/services/DashboardService.qml" | grep -oP 'key: "\K[^"]+' | sort)"
DRAWN="$(sed -n '/property var types:/,/^    })/p' "$ROOT/windows/DashboardCardSlot.qml" | grep -oP '^\s+\K\w+(?=: id)' | sort)"
[ -n "$LISTED" ] || fail "no cards found in DashboardService.cards"
[ "$LISTED" = "$DRAWN" ] \
    || fail "DashboardService.cards lists [${LISTED//$'\n'/ }] but DashboardCardSlot.types has [${DRAWN//$'\n'/ }]"

INPUT="$(grep -A6 'inputOverlay:' "$ROOT/windows/DashboardCenter.qml")"
[[ "$INPUT" == *idDashboardCard.menuInputBox* ]] \
    || fail "the card picker is not in the dashboard input mask"
grep -q 'DashboardService.setCard(' "$ROOT/windows/DashboardSettingsView.qml" \
    || fail "the dashboard settings do not pick the card through DashboardService"

node - "$ROOT/tests/qmljs.js" "$ROOT/windows/PetriLogic.js" "$ROOT/services/StateParsers.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('dashboard-card');
const petri = qmljs.load(process.argv[3]);
const A = petri.aliveLevel();

const saved = text => qmljs.load(process.argv[4]).parseDashboardCard(text, ['petri', 'volume']);
check('saved/known', saved('{"card":"volume"}'), 'volume');
check('saved/unknown', saved('{"card":"gone"}'), '');
check('saved/missing', saved('{}'), '');
check('saved/broken', saved('nope'), '');

const grid = (columns, rows, live) => {
  const cells = new Array(columns * rows).fill(0);
  live.forEach(([column, row]) => { cells[row * columns + column] = A; });
  return cells;
};
const alive = (cells, columns) => cells.map((cell, i) => cell === A ? [i % columns, Math.floor(i / columns)] : null).filter(Boolean);
const population = cells => cells.filter(cell => cell === A).length;

const blinker = petri.step(grid(5, 5, [[1, 2], [2, 2], [3, 2]]), 5, 5);
check('step/blinker turns', alive(blinker, 5), [[2, 1], [2, 2], [2, 3]]);
check('step/a dead cell starts to fade', blinker[2 * 5 + 1], A - 1);
const block = [[1, 1], [2, 1], [1, 2], [2, 2]];
check('step/block stays', alive(petri.step(grid(5, 5, block), 5, 5), 5), block);
check('step/wraps at the edges', alive(petri.step(grid(5, 5, [[4, 2], [0, 2], [1, 2]]), 5, 5), 5), [[0, 1], [0, 2], [0, 3]]);

let fading = grid(5, 5, [[2, 2]]);
const levels = [];
for (let i = 0; i <= A; i++) {
  fading = petri.step(fading, 5, 5);
  levels.push(fading[12]);
}
check('step/fades to nothing', levels, [3, 2, 1, 0, 0]);

check('seed/size', petri.seed(7, 3, () => 0).length, 21);
check('seed/empty when nothing hits', population(petri.seed(7, 3, () => 0.99)), 0);

const before = grid(10, 10, []);
const patched = petri.dropPatch(before, 10, 10, 0, 0, () => 0);
check('patch/fills 5x5 across the edge', population(patched), 25);
check('patch/wraps', patched[9 * 10 + 9], A);
check('patch/leaves its input alone', population(before), 0);

check('feed/busier feeds more', petri.feedChance(0) < petri.feedChance(50) && petri.feedChance(50) < petri.feedChance(100), true);
check('feed/clamps high', petri.feedChance(500), petri.feedChance(100));
check('feed/clamps low', petri.feedChance(-5), petri.feedChance(0));
check('feed/not a number is idle', petri.feedChance(NaN), petri.feedChance(0));
NODEEOF

QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
if [ ! -x "$QMLTESTRUNNER" ]; then
    echo "SKIP: qmltestrunner not found, no offscreen card test" >&2
else
    OUT="$(env -u QT_QPA_PLATFORMTHEME QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
        "$QMLTESTRUNNER" -import "$ROOT/tests/fixtures/dashboard-card" -input "$ROOT/tests/dashboard-card.qml" 2>&1)" \
        || { echo "$OUT" >&2; fail "the offscreen card test failed"; }
fi

echo "dashboard-card: ok"
