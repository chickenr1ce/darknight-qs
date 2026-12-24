#!/usr/bin/env bash
# Headless gate for the volume OSD layer.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "volume-osd FAIL: $*" >&2; exit 1; }

# --- 24. volume OSD: transient click-through layer on the focused monitor ---
# The OSD reacts to PipeWire property changes (not the volume IPC), sits
# bottom-center on the focused monitor, and never steals input. windows/ is an
# implicit module with no qmldir, so lint.sh and lint-review.sh pick the new
# file up through their tracked-plus-untracked QML glob.
OSD="$ROOT/windows/VolumeOsd.qml"
test -f "$OSD" \
    || fail "windows/VolumeOsd.qml is missing"
# PwNodeAudio.volume declares its NOTIFY as volumesChanged; binding the
# auto-named onVolumeChanged would never fire (installed 0.3.2 qmltypes).
if grep -q 'onVolumeChanged' "$OSD"; then
    fail "VolumeOsd binds onVolumeChanged, which PwNodeAudio does not emit"
fi
# The three-arm glyph rule lives once: AudioService.volumeGlyph holds it and
# both the bar module and the OSD call it, so neither re-inlines it.
AUDIOBAR="$ROOT/modules/Audio.qml"
for surface in "$AUDIOBAR" "$OSD"; do
    grep -q 'AudioService.volumeGlyph(' "$surface" \
        || fail "$(basename "$surface") does not call AudioService.volumeGlyph()"
    if grep -q 'Icons.volumeOff\|Icons.volumeMute\|Icons.volumeHigh' "$surface"; then
        fail "$(basename "$surface") re-inlines the volume glyph rule"
    fi
done
if grep -q 'isNaN(' "$AUDIOBAR"; then
    fail "the bar Audio module still hand-rolls its own NaN guard"
fi
# No literal ms/px for the window timing or canvas: every value is a token.
if grep -qE 'interval: [0-9]' "$OSD"; then
    fail "VolumeOsd hardcodes a timer interval instead of a Globals token"
fi
for prop in implicitWidth implicitHeight; do
    if grep -qE "$prop: [0-9]" "$OSD"; then
        fail "VolumeOsd hardcodes $prop instead of a Globals token"
    fi
done
grep -q 'WlrLayershell.layer: WlrLayer.Overlay' "$ROOT/components/OsdWindow.qml" \
    || fail "OsdWindow is not on the Overlay layer, so a fullscreen window hides it"
test -f "$ROOT/docs/adr/0017-volume-osd.md" \
    || fail "docs/adr/0017-volume-osd.md is missing"

echo "volume-osd: all ok"
