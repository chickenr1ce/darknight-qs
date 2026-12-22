#!/usr/bin/env bash
# Headless gate for the keyboard layout setting.
#   1. structure: the service is registered and is the only owner of kb_layout;
#   2. node runs of the shipped KeyboardLogic.js through tests/qmljs.js.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "keyboard FAIL: $*" >&2; exit 1; }

# --- 1. structure ---
grep -q '^singleton KeyboardService 1.0 KeyboardService.qml' "$ROOT/services/qmldir" \
    || fail "KeyboardService is not registered in services/qmldir"
grep -q 'target: "keyboard"' "$ROOT/services/KeyboardService.qml" \
    || fail "KeyboardService has no keyboard IPC target"
OWNERS="$(cd "$ROOT" && grep -rl 'kb_layout' modules windows services components shell.qml | sort | tr '\n' ' ')"
test "$OWNERS" = "services/KeyboardLogic.js services/KeyboardService.qml " \
    || fail "kb_layout is handled outside the keyboard service: $OWNERS"

# --- 2. logic ---
node - "$ROOT/tests/qmljs.js" "$ROOT/services/KeyboardLogic.js" "$ROOT/services/HyprlandDispatchLogic.js" <<'NODEEOF'
const qmljs = require(process.argv[2]);
const check = qmljs.checker('keyboard');
const kb = qmljs.load(process.argv[3]);
const { escapeLua } = qmljs.load(process.argv[4]);

const item = (name, description) => `<configItem popularity="exotic">
  <name>${name}</name> <!-- note --> <shortDescription>xx</shortDescription>
  <description>${description}</description></configItem>`;
const base = `<xkbConfigRegistry><modelList><model>${item('pc105', 'Generic')}</model></modelList><layoutList>
<layout>${item('us', 'English (US)')}<variantList>
  <variant>${item('intl', 'English (US, intl.)')}</variant></variantList></layout>
<layout>${item('de', 'German')}<variantList/></layout>
<layout>${item('custom', 'A user-defined custom Layout')}</layout>
</layoutList><optionList><group>${item('grp', 'Switch')}</group></optionList></xkbConfigRegistry>`;
const extras = `<layoutList><layout>${item('de', 'Duplicate')}<variantList>
  <variant>${item('x', 'German &amp; &lt;x&gt;')}</variant></variantList></layout>
<layout>${item('eu', 'EurKEY (US)')}</layout></layoutList>`;

const catalog = kb.parseCatalog([base, extras]);
check('catalog/labels', catalog.map(entry => entry.label).sort(), [
    'English (US) · us', 'English (US, intl.) · us(intl)', 'EurKEY (US) · eu',
    'German & <x> · de(x)', 'German · de'].sort());
check('catalog/missing-files', kb.parseCatalog(['', '']), []);
check('catalog/variant', [kb.findBy(catalog, 'key', 'us(intl)').layout, kb.findBy(catalog, 'key', 'us(intl)').variant], ['us', 'intl']);
check('find/unknown', kb.findBy(catalog, 'key', 'nope'), null);
check('label/known', kb.labelFor(catalog, { layout: 'eu', variant: '' }), 'EurKEY (US) · eu');
check('label/list', kb.labelFor(catalog, { layout: 'de,us', variant: '' }), 'de,us');

// The shape hyprctl 0.57.2 prints for a batch of two getoption calls.
const read = (layout, variant) => `{"option": "input:kb_layout", "str": "${layout}", "set": true }\n\n\n{"option": "input:kb_variant", "str": "${variant}", "set": true }`;
check('read/plain', kb.parseOptions(read('de', '')), { layout: 'de', variant: '' });
check('read/variant', kb.parseOptions(read('us', 'intl')), { layout: 'us', variant: 'intl' });
check('read/unset-variant', kb.parseOptions(read('de', '[[EMPTY]]')), { layout: 'de', variant: '' });
check('read/empty-layout-is-xkb-default', kb.parseOptions(read('', '')), { layout: 'us', variant: '' });
check('read/empty', kb.parseOptions(''), null);
check('read/broken', kb.parseOptions('{nope}'), null);

check('spec/variant', kb.applySpec({ layout: 'us', variant: 'intl' }, escapeLua),
    'hl.config({ input = { kb_layout = "us", kb_variant = "intl" } })');
check('spec/clears-variant', kb.applySpec({ layout: 'de', variant: '' }, escapeLua),
    'hl.config({ input = { kb_layout = "de", kb_variant = "" } })');
check('spec/escapes', kb.applySpec({ layout: 'a"b', variant: '' }, escapeLua),
    'hl.config({ input = { kb_layout = "a\\"b", kb_variant = "" } })');

const de = { layout: 'de', variant: '' };
const us = { layout: 'us', variant: '' };
const fr = { layout: 'fr', variant: '' };
check('state/round-trip', kb.parseState(JSON.stringify({ picked: us, config: de, session: 's1' })), { picked: us, config: de, session: 's1' });
check('state/junk-fields', kb.parseState('{"picked":{"layout":5},"config":"x"}'), { picked: kb.NONE, config: kb.NONE, session: '' });
check('state/null', kb.parseState('null'), null);
check('state/broken', kb.parseState('{'), null);

check('reconcile/no-pick', kb.reconcile('start', de, kb.NONE, kb.NONE), { config: de, apply: false });
check('reconcile/login', kb.reconcile('start', de, us, de), { config: de, apply: true });
check('reconcile/shell-restart-keeps-config', kb.reconcile('start', us, us, de), { config: de, apply: false });
check('reconcile/reload', kb.reconcile('reload', fr, us, de), { config: fr, apply: true });
check('reconcile/reload-config-equals-pick', kb.reconcile('reload', us, us, de), { config: us, apply: false });
NODEEOF

echo "keyboard: ok"
