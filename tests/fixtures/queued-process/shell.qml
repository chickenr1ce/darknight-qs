import QtQuick
import Quickshell
import qs.services

// Drives the shipped QueuedProcess with real processes; prints one line per
// check that fails and "done" at the end. Run by scripts/test-coalesced-run.sh.
ShellRoot {
    id: root

    property var log: []
    property int attempts: 0

    function check(name: string, got, want): void {
        if (JSON.stringify(got) !== JSON.stringify(want))
            console.log(`queued FAIL: ${name}: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`);
    }

    QueuedProcess {
        id: idEcho

        prepare: word => word === "skip" ? false : ["sh", "-c", 'echo "$1"; echo "$1-err" >&2', "sh", word]
        onDone: ok => root.log = root.log.concat([[ok, idEcho.busy, idEcho.text.trim(), idEcho.errorText]])
    }

    QueuedProcess {
        id: idFailing

        command: ["false"]
        maxRetries: 2
        retryMs: 20
        onDone: root.attempts += 1
    }

    QueuedProcess {
        id: idMissing

        command: ["/nonexistent/queued-process-binary"]
    }

    Component.onCompleted: {
        idEcho.request("one");
        idEcho.request("two");
        idEcho.request("three");
        root.check("busy", idEcho.busy, true);
        idFailing.request();
        idMissing.request();
    }

    Timer {
        interval: 700
        running: true
        onTriggered: {
            // The middle request is replaced by the newest; done sees the full
            // output, and the drain already holds the slot while it runs.
            root.check("coalesced", root.log, [[true, true, "one", "one-err"], [true, false, "three", "three-err"]]);
            root.check("retries", root.attempts, 3);
            root.check("retries stop", idFailing.busy, false);
            root.check("missing binary closes", idMissing.busy, false);
            idEcho.request("skip");
            root.check("prepare false launches nothing", [idEcho.busy, idEcho.running], [false, false]);
            console.log("queued done");
            Qt.quit();
        }
    }
}
