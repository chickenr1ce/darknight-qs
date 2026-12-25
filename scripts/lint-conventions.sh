#!/usr/bin/env bash
# lint-conventions.sh — the repo's own structure rules, the ones the vendored
# review linter (scripts/qt_qml_lint.py) cannot know. Each rule is a grep over
# tracked plus untracked files; every finding prints as `RULE FILE:LINE text`.
#
#   icons-unique    each codepoint in config/Icons.qml is declared once; an
#                   alias reads `name: root.other`, never a second literal
#   section-label   a panel heading in windows/ or modules/ is a SectionLabel
#                   (the font capitalises it), never `text: ....toUpperCase()`
#   qt-builtins     no JavaScript that node runs and Qt 6.12's engine lacks
#   qml-id          an id is `root` or starts with `id` plus a capital
#   layout-default  no `Layout.minimumWidth: 0` or `Layout.alignment:
#                   Qt.AlignVCenter` on a plain item, where it is the default; a
#                   nested layout defaults to its content's minimum, so 0 counts
#   scratch-tracked .scratch/ files are committed on the feature branch, so the
#                   merge commit that deletes them leaves them in history
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 2

FOUND=0
OUT="$(mktemp "${TMPDIR:-/tmp}/qs-conventions-XXXXXX")"
trap 'rm -f "$OUT"' EXIT
# A crashed rule must not read as a clean one.
crashed() { echo "lint-conventions: the $1 rule crashed" >&2; exit 2; }
report() {
    echo "$1 $2"
    FOUND=1
}

if [[ -f config/Icons.qml ]]; then
    python3 - config/Icons.qml >"$OUT" <<'PY' || crashed icons-unique
import re
import sys

path = sys.argv[1]
seen = {}
pattern = re.compile(r'readonly property string (\w+):\s*"([^"]+)"')
with open(path, encoding="utf-8") as handle:
    for number, text in enumerate(handle, 1):
        match = pattern.search(text)
        if not match:
            continue
        name, glyph = match.groups()
        if glyph in seen:
            print(f"{path}:{number} {name} repeats the codepoint of {seen[glyph]}; write `{name}: root.{seen[glyph]}`")
        else:
            seen[glyph] = name
PY
    while IFS= read -r line; do
        report icons-unique "$line"
    done <"$OUT"
fi

mapfile -t PANEL_QML < <({ git ls-files 'windows/*.qml' 'modules/*.qml'; git ls-files --others --exclude-standard 'windows/*.qml' 'modules/*.qml'; } | sort -u)
if [[ ${#PANEL_QML[@]} -gt 0 ]]; then
    while IFS= read -r line; do
        report section-label "$line use SectionLabel instead of toUpperCase()"
    done < <(grep -nE '^\s*text:.*\.toUpperCase\(\)' "${PANEL_QML[@]}" 2>/dev/null | grep -v 'charAt(0)\.toUpperCase()' | sed -E 's/^([^:]+:[0-9]+):\s*/\1 /')
fi

python3 - >"$OUT" <<'PY' || crashed source
import os
import re
import subprocess

listed = subprocess.run(
    ["git", "ls-files", "--cached", "--others", "--exclude-standard", "*.qml", "*.js"],
    capture_output=True, text=True, check=True).stdout.split("\n")
paths = sorted({p for p in listed if p and not p.startswith("tests/") and os.path.isfile(p)})

MISSING = re.compile(
    r"\.(?:flat|flatMap|matchAll|replaceAll|at)\(|\bObject\.fromEntries\b|\?\?=|\bcatch\s*\{|\(\?<\w+>")
BAD_ID = re.compile(r"^\s*id:\s*(?!root\b|id[A-Z])(\w+)\s*$")
DEFAULT = re.compile(r"^\s*(Layout\.minimumWidth: 0|Layout\.alignment: Qt\.AlignVCenter)$")
OPENS = re.compile(r"^\s*(?:\w+:\s*)?([A-Z]\w*)\s*\{$")

sources = {}
for path in paths:
    with open(path, encoding="utf-8") as handle:
        sources[path] = handle.read().split("\n")


def indent(text):
    return len(text) - len(text.lstrip())


by_name = {os.path.basename(p)[:-4]: p for p in paths if p.endswith(".qml")}


def is_layout(name, seen=()):
    if name.endswith("Layout"):
        return True
    if name in seen or name not in by_name:
        return False
    base = next((m.group(1) for m in map(OPENS.match, sources[by_name[name]]) if m), "")
    return is_layout(base, (*seen, name))


def object_spreads(lines):
    """Line indexes of a `...` whose innermost open bracket is a brace."""
    stack = []
    for index, text in enumerate(lines):
        code = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|//.*', "", text)
        for token in re.findall(r"\.\.\.|[(\[{)\]}]", code):
            if token == "...":
                if stack and stack[-1] == "{":
                    yield index
            elif token in "([{":
                stack.append(token)
            elif stack and stack[-1] == {")": "(", "]": "[", "}": "{"}[token]:
                stack.pop()


for path, lines in sources.items():
    spreads = set(object_spreads(lines))
    for index, text in enumerate(lines):
        where = f"{path}:{index + 1} {text.strip()}"
        code = "" if text.lstrip().startswith("//") else text
        if MISSING.search(code) or index in spreads:
            print(f"qt-builtins\t{where} is missing from Qt's JavaScript engine")
        if not path.endswith(".qml"):
            continue
        if BAD_ID.match(text):
            print(f"qml-id\t{where} use `root` or `id<Purpose>`")
        if DEFAULT.match(text):
            above = range(index - 1, -1, -1)
            owner = next((m.group(1) for i in above
                          if indent(lines[i]) < indent(text) and (m := OPENS.match(lines[i]))), "")
            if not is_layout(owner):
                print(f"layout-default\t{where} restates the default")
PY
while IFS=$'\t' read -r rule line; do
    report "$rule" "$line"
done <"$OUT"

while IFS= read -r path; do
    report scratch-tracked "$path is untracked; commit .scratch/ on the feature branch"
done < <(git ls-files --others --exclude-standard -- .scratch)

if [[ $FOUND -ne 0 ]]; then
    exit 1
fi
echo "lint-conventions: clean"
