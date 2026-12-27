import QtQuick
import Quickshell
import qs.config
import qs.services

// Drives the shipped PanelState, HyprlandFocus and Globals; prints one line per
// check that fails and "done" at the end. Run by scripts/test-panels.sh, whose
// stub hyprctl puts the cursor at 10, 20 and whose screens are screens.json.
ShellRoot {
    id: root

    function check(name: string, got, want): void {
        if (JSON.stringify(got) !== JSON.stringify(want))
            console.log(`panels FAIL: ${name}: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);
    }

    function toggled(visible: bool, msSinceClose: real): bool {
        idPanelState.visible = visible;
        idPanelState.lastOutsideCloseAt = Date.now() - msSinceClose;
        idPanelState.toggle();
        return idPanelState.visible;
    }

    PanelState {
        id: idPanelState
    }

    Component.onCompleted: {
        root.check("debounce/swallowed", root.toggled(false, 100), false);
        root.check("debounce/boundary", root.toggled(false, 300), true);
        root.check("debounce/open-toggles", root.toggled(true, 100), false);
        idPanelState.visible = true;
        idPanelState.lastOutsideCloseAt = 0;
        idPanelState.closeFromOutside();
        root.check("debounce/outside-close-hides", idPanelState.visible, false);
        idPanelState.toggle();
        root.check("debounce/outside-close-arms", idPanelState.visible, false);

        // Quickshell lists screens by name; screens.json puts DP-2 on the left.
        root.check("monitor/ordered", Globals.screensByPosition.map(screen => screen.name), ["DP-2", "DP-1"]);
        root.check("monitor/auto-first", Globals.primaryMonitor, "DP-2");
        Globals.primaryMonitorOverride = "DP-1";
        root.check("monitor/override-wins", Globals.primaryMonitor, "DP-1");
        root.check("monitor/override-shows", Globals.onPrimaryMonitor("DP-1"), true);
        root.check("monitor/other-hides", Globals.onPrimaryMonitor("DP-2"), false);
        Globals.primaryMonitorOverride = "gone";
        root.check("monitor/unknown-falls-back", Globals.primaryMonitor, "DP-2");

        root.check("focus/keys-whole", HyprlandFocus.keysFor(["org.kde.spectacle", " Spectacle ", "spectacle", "", null]), ["org.kde.spectacle", "spectacle"]);

        PanelGrab.closing = true;
        HyprlandFocus.focusAddress("0xaaa");
        HyprlandFocus.focusAddress("0xbbb");
        idClosingTimer.start();
    }

    Timer {
        id: idClosingTimer

        interval: 300
        onTriggered: {
            root.check("queue/waits-for-closing-panel", HyprlandDispatch.sent, "");
            PanelGrab.closing = false;
            idDrainTimer.start();
        }
    }

    Timer {
        id: idDrainTimer

        property bool resumed: false

        interval: 50
        repeat: true
        onTriggered: {
            if (HyprlandFocus.requestQueue.length > 0 || HyprlandFocus.snapshotPending)
                return;
            if (!idDrainTimer.resumed) {
                // The held requests went out unprompted. Now the first call
                // starts a cursor read and the second lands during it.
                idDrainTimer.resumed = true;
                HyprlandFocus.focusAddress("0xccc");
                HyprlandFocus.focusAddress("0xddd");
                return;
            }
            idDrainTimer.stop();
            root.check("queue/order", HyprlandDispatch.sent, ["0xaaa", "0xbbb", "0xccc", "0xddd"].map(address => `focus ${address}; cursor 10 20; `).join(""));
            console.log("panels done");
            Qt.quit();
        }
    }
}
