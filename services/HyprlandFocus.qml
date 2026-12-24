pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services
import "AppLogic.js" as AppLogic

Singleton {
    id: root

    readonly property var toplevels: Hyprland.toplevels?.values ?? []
    property var requestQueue: []
    property var pendingTokens: []
    property int retryLeft: 0
    property string activeAddress: ""
    property bool snapshotPending: false

    function focusByTokens(rawTokens): bool {
        const keys = root.keysFor(rawTokens);
        if (keys.length === 0) {
            console.warn("HyprlandFocus: no keys in notification tokens, cannot focus");
            return false;
        }
        const address = root.addressFor(keys);
        if (address !== "") {
            root.enqueue([address]);
            return true;
        }
        if (root.toplevels.length > 0) {
            console.warn("HyprlandFocus: no window matches keys " + JSON.stringify(keys));
            return false;
        }
        // Toplevels populate asynchronously after load; wait for them instead
        // of dropping the request while the window list is still empty.
        root.pendingTokens = root.pendingTokens.concat([rawTokens]);
        root.retryLeft = Globals.focusRetryTicks;
        idFocusRetryTimer.restart();
        return true;
    }

    function focusAddress(rawAddress): bool {
        const address = HyprlandDispatch.selector(rawAddress);
        if (address === "")
            return false;
        root.enqueue([address]);
        return true;
    }

    function flushPending(): void {
        const pending = root.pendingTokens.map(tokens => root.keysFor(tokens));
        root.pendingTokens = [];
        const addresses = [];
        for (const keys of pending) {
            const address = root.addressFor(keys);
            if (address !== "")
                addresses.push(address);
            else
                console.warn("HyprlandFocus: no window matches keys " + JSON.stringify(keys));
        }
        root.enqueue(addresses);
    }

    function keysFor(rawValues): var {
        return [...new Set(rawValues.map(value => String(value ?? "").toLowerCase().trim()).filter(Boolean))];
    }

    function classSources(toplevel): var {
        const ipc = toplevel.lastIpcObject ?? {};
        return root.keysFor([ipc["class"], ipc["initialClass"], toplevel.wayland?.appId]);
    }

    function titleOf(toplevel): string {
        return String(toplevel.lastIpcObject?.title || toplevel.title || "").toLowerCase();
    }

    // The window whose class matches a key, preferring one whose title names a key too.
    function addressFor(keys): string {
        const candidates = root.toplevels.filter(toplevel => {
            const sources = root.classSources(toplevel);
            return keys.some(key => sources.some(source => AppLogic.classMatches(source, key)));
        });
        const titled = candidates.find(toplevel => {
            const title = root.titleOf(toplevel);
            return keys.some(key => key.length >= 3 && title.includes(key));
        });
        const target = titled ?? candidates[0];
        return target ? HyprlandDispatch.selector(target.address) : "";
    }

    function enqueue(addresses): void {
        root.requestQueue = root.requestQueue.concat(addresses);
        root.pumpQueue();
    }

    function pumpQueue() {
        if (idCursorPosProcess.running || root.requestQueue.length === 0) {
            idPanelSettleTimer.stop();
            return;
        }
        if (PanelGrab.closing) {
            idPanelSettleTimer.restart();
            return;
        }
        idPanelSettleTimer.stop();
        root.activeAddress = root.requestQueue[0];
        root.requestQueue = root.requestQueue.slice(1);
        root.snapshotPending = true;
        idFocusWatchdog.restart();
        idCursorPosProcess.running = true;
    }

    Process {
        id: idCursorPosProcess

        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            id: idCursorPosCollector

            onStreamFinished: root.focusActive(HyprlandDispatch.parseCursorPos(idCursorPosCollector.text))
        }
    }

    Timer {
        id: idFocusRetryTimer

        interval: Globals.focusRetryMs
        repeat: true
        onTriggered: {
            if (root.toplevels.length === 0 && root.retryLeft > 0) {
                root.retryLeft -= 1;
                return;
            }
            idFocusRetryTimer.stop();
            root.flushPending();
        }
    }

    Timer {
        id: idPanelSettleTimer

        interval: Globals.panelSettleMs
        repeat: true
        onTriggered: root.pumpQueue()
    }

    // If the cursor snapshot never completes, focus anyway without the
    // restore instead of dropping the request silently.
    Timer {
        id: idFocusWatchdog

        interval: Globals.focusWatchdogMs
        repeat: false
        onTriggered: {
            if (!root.snapshotPending)
                return;
            console.warn("HyprlandFocus: cursor snapshot timed out, focusing without restore");
            idCursorPosProcess.running = false;
            root.focusActive(null);
        }
    }

    // Focuses the pending window, then puts the cursor back at `point`.
    function focusActive(point): void {
        idFocusWatchdog.stop();
        if (!root.snapshotPending)
            return;
        root.snapshotPending = false;
        HyprlandDispatch.focusWindow(root.activeAddress);
        root.activeAddress = "";
        if (point)
            HyprlandDispatch.moveCursor(point.x, point.y);
        root.pumpQueue();
    }
}
