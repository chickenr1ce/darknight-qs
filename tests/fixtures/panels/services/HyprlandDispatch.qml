pragma Singleton

import Quickshell
import "HyprlandDispatchLogic.js" as HyprlandDispatchLogic

// Records what the real module would send to the compositor.
Singleton {
    id: root

    property string sent: ""

    function selector(address): string {
        return HyprlandDispatchLogic.selector(address);
    }

    function parseCursorPos(text): var {
        return HyprlandDispatchLogic.parseCursorPos(text);
    }

    function focusWindow(address): void {
        root.sent += `focus ${address}; `;
    }

    function moveCursor(x, y): void {
        root.sent += `cursor ${x} ${y}; `;
    }
}
