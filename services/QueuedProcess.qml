import QtQuick
import Quickshell.Io
import qs.services

// A Process that never overlaps itself. request(arg) starts it, or remembers
// the newest request while it is busy and starts that one when it exits.
//
// - prepare(arg) runs right before each start. Return an array to launch that
//   command, false to skip the launch, or nothing to launch `command` as set.
// - done(ok) fires after the run is closed: `text` / `errorText` hold the full
//   output, and `busy` is false unless a queued request already took the slot.
// - A failed run is retried `maxRetries` times, `retryMs` apart.
Process {
    id: root

    property var prepare: null
    property int maxRetries: 0
    property int retryMs: 1000

    readonly property bool busy: idRun.running
    readonly property string text: idOutput.text
    readonly property string errorText: idErrors.text.trim()

    signal done(bool ok)

    stdout: StdioCollector {
        id: idOutput
    }

    stderr: StdioCollector {
        id: idErrors
    }

    onExited: code => {
        idRun.finished(code === 0);
        root.done(code === 0);
    }

    readonly property CoalescedRun run: CoalescedRun {
        id: idRun

        process: root
        maxRetries: root.maxRetries
        starter: arg => {
            const command = root.prepare ? root.prepare(arg) : true;
            if (command === false)
                return false;
            if (Array.isArray(command))
                root.command = command;
            root.running = true;
        }
        onRetry: idRetryTimer.restart()
    }

    readonly property Timer retryTimer: Timer {
        id: idRetryTimer

        interval: root.retryMs
        onTriggered: idRun.release()
    }

    function request(arg): void {
        idRun.request(arg);
    }

    function resetAttempts(): void {
        idRun.resetAttempts();
    }
}
