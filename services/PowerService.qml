pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "PowerLogic.js" as PowerLogic

PanelService {
    id: root

    property string armedAction: ""
    property string hostName: ""
    property string uptime: ""

    readonly property var actions: PowerLogic.rows("bar").map(row => Object.assign(row, { glyph: Icons[row.glyph] }))
    readonly property var confirmKeys: PowerLogic.confirmKeys()
    readonly property string headerSub: PowerLogic.header(root.hostName, root.uptime)
    readonly property string question: PowerLogic.question(root.armedAction)

    onPanelVisibleChanged: root.armedAction = ""

    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!idInfoProcess.running && !idRunProcess.running)
                idInfoProcess.running = true;
        }
    }

    Process {
        id: idInfoProcess

        command: ["sh", "-c", "hostname; uptime -p | sed -e 's/^up //g'"]
        stdout: StdioCollector {
            id: idInfoCollector

            onStreamFinished: {
                const [host, uptime] = idInfoCollector.text.split("\n").map(line => line.trim());
                root.hostName = host || root.hostName;
                root.uptime = uptime || root.uptime;
            }
        }
    }

    Process {
        id: idRunProcess
    }

    IpcHandler {
        target: "power"

        function toggle(): string {
            return root.togglePanel("power");
        }

        function close(): string {
            return root.closePanel();
        }
    }

    function pressKey(key: string): void {
        const route = PowerLogic.route("bar", root.armedAction, key);
        if (route.kind === "arm")
            root.arm(route.id);
        else if (route.kind === "confirm")
            root.confirmArmed();
        else if (route.kind === "disarm")
            root.cancel();
        else if (route.kind === "close")
            root.hidePanel();
    }

    function arm(actionId: string) {
        root.applyResult(PowerLogic.press({ armed: root.armedAction }, actionId));
    }

    function isArmed(actionId: string): bool {
        return PowerLogic.isArmed({ armed: root.armedAction }, actionId);
    }

    function cancel() {
        root.armedAction = PowerLogic.cancel({ armed: root.armedAction }).armed;
    }

    function confirmArmed() {
        root.applyResult(PowerLogic.confirm({ armed: root.armedAction }));
    }

    function applyResult(result: var) {
        root.armedAction = result.state.armed;
        if (result.lock === true) {
            root.hidePanel();
            LockService.lock();
            return;
        }
        if (result.run !== null) {
            idRunProcess.command = result.run;
            idRunProcess.running = true;
            root.hidePanel();
        }
    }
}
