#!/usr/bin/env bash
# Headless gate for the IPC targets (dashboard, dnd, volume).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "ipc FAIL: $*" >&2; exit 1; }

# --- 23. IPC targets: dashboard, dnd, and volume ---
# The dashboard opens on the focused screen, dnd persists through the
# notifications state file, and volume reports the sink's raw percent; each
# target is a registered IpcHandler.
DASHSVC="$ROOT/services/DashboardService.qml"
NOTIFSVC="$ROOT/services/NotificationServer.qml"
AUDIOSVC="$ROOT/services/AudioService.qml"

for pair in "dashboard:$DASHSVC" "dnd:$NOTIFSVC" "volume:$AUDIOSVC"; do
    name="${pair%%:*}"
    svc="${pair##*:}"
    grep -q "target: \"$name\"" "$svc" \
        || fail "$(basename "$svc") has no IpcHandler target \"$name\""
done
grep -q 'name: "notifications"' "$NOTIFSVC" \
    || fail "NotificationServer does not persist to the notifications state file"

echo "ipc: all ok"
