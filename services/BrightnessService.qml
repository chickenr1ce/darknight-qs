pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "BrightnessLogic.js" as BrightnessLogic

// Screen and keyboard backlight. Devices are discovered from sysfs; reads come
// from sysfs and writes go through brightnessctl. Missing brightnessctl or
// missing devices leave the service unavailable instead of failing.
Singleton {
    id: root

    readonly property PanelState panelState: idPanelState

    readonly property BarAnchor barAnchor: idBarAnchor

    property string screenName: ""
    property int screenLevel: 0
    property int screenMax: 0
    property string kbdName: ""
    property int kbdLevel: 0
    property int kbdMax: 0

    // Write and read generations; see BrightnessLogic.readIsCurrent.
    property int screenWriteSeq: 0
    property int screenReadSeq: 0
    property int kbdWriteSeq: 0
    property int kbdReadSeq: 0

    // Either device makes the module and card available; screen-only controls
    // need screenAvailable.
    readonly property bool available: BrightnessLogic.anyDevice(root.screenName, root.kbdName)
    readonly property bool screenAvailable: root.screenName !== ""
    readonly property real fraction: root.screenMax > 0 ? root.screenLevel / root.screenMax : 0
    readonly property bool kbdAvailable: root.kbdName !== ""

    signal screenAdjusted()
    signal kbdAdjusted()

    function applyDiscovery(text: string): void {
        const found = BrightnessLogic.parseDiscovery(text);
        root.screenName = found.backlight;
        root.kbdName = found.kbd;
    }

    // Skipped while a write is in flight or queued, so a stale read cannot
    // overwrite the optimistic level. Each write's exit re-reads.
    function reload(): void {
        if (idScreenRun.running || idKbdRun.running)
            return;
        root.screenReadSeq = root.screenWriteSeq;
        root.kbdReadSeq = root.kbdWriteSeq;
        idScreenActual.reload();
        idScreenMax.reload();
        idKbdActual.reload();
        idKbdMax.reload();
    }

    function setFraction(value: real): void {
        if (!root.screenAvailable || root.screenMax <= 0)
            return;
        const raw = BrightnessLogic.rawLevelForPercent(BrightnessLogic.clampPercent(value * 100), root.screenMax);
        root.screenWriteSeq += 1;
        root.screenLevel = raw;
        idScreenRun.request(raw);
        root.screenAdjusted();
    }

    function step(direction: int): void {
        if (!root.screenAvailable || root.screenMax <= 0)
            return;
        const current = BrightnessLogic.percentOf(root.screenLevel, root.screenMax);
        root.setFraction(BrightnessLogic.stepPercent(current, direction, Globals.brightnessStep) / 100);
    }

    function setKbdLevel(level: int): void {
        if (!root.kbdAvailable)
            return;
        const next = BrightnessLogic.clampLevel(level, root.kbdMax);
        root.kbdWriteSeq += 1;
        root.kbdLevel = next;
        idKbdRun.request(next);
        root.kbdAdjusted();
    }

    function kbdStep(direction: int): void {
        if (!root.kbdAvailable)
            return;
        root.setKbdLevel(BrightnessLogic.kbdStep(root.kbdLevel, root.kbdMax, direction));
    }

    function kbdCycle(): void {
        if (!root.kbdAvailable)
            return;
        root.setKbdLevel(BrightnessLogic.kbdCycle(root.kbdLevel, root.kbdMax));
    }

    CoalescedRun {
        id: idScreenRun

        process: idScreenProcess
        starter: raw => {
            idScreenProcess.exec(["brightnessctl", "--quiet", "--device=" + root.screenName, "set", String(raw)]);
        }
    }

    CoalescedRun {
        id: idKbdRun

        process: idKbdProcess
        starter: level => {
            idKbdProcess.exec(["brightnessctl", "--quiet", "--device=" + root.kbdName, "set", String(level)]);
        }
    }

    Process {
        id: idScreenProcess

        onExited: code => {
            idScreenRun.finished(code === 0);
            root.reload();
        }
    }

    Process {
        id: idKbdProcess

        onExited: code => {
            idKbdRun.finished(code === 0);
            root.reload();
        }
    }

    Process {
        id: idDiscoverProcess

        running: true
        command: ["sh", "-c", 'command -v brightnessctl >/dev/null || exit 0; for d in /sys/class/backlight/*; do [ -e "$d" ] && echo backlight ${d##*/} $(cat "$d/type" 2>/dev/null); done; for d in /sys/class/leds/*::kbd_backlight; do [ -e "$d" ] && echo kbd ${d##*/}; done; exit 0']

        stdout: StdioCollector {
            id: idDiscoverCollector

            onStreamFinished: root.applyDiscovery(idDiscoverCollector.text)
        }
    }

    FileView {
        id: idScreenActual

        path: "file:///sys/class/backlight/" + root.screenName + "/brightness"
        printErrors: false
        onLoaded: {
            if (BrightnessLogic.readIsCurrent(root.screenReadSeq, root.screenWriteSeq, idScreenRun.running))
                root.screenLevel = BrightnessLogic.parseLevel(idScreenActual.text());
        }
    }

    FileView {
        id: idScreenMax

        path: "file:///sys/class/backlight/" + root.screenName + "/max_brightness"
        printErrors: false
        onLoaded: root.screenMax = BrightnessLogic.parseLevel(idScreenMax.text())
    }

    FileView {
        id: idKbdActual

        path: "file:///sys/class/leds/" + root.kbdName + "/brightness"
        printErrors: false
        onLoaded: {
            if (BrightnessLogic.readIsCurrent(root.kbdReadSeq, root.kbdWriteSeq, idKbdRun.running))
                root.kbdLevel = BrightnessLogic.parseLevel(idKbdActual.text());
        }
    }

    FileView {
        id: idKbdMax

        path: "file:///sys/class/leds/" + root.kbdName + "/max_brightness"
        printErrors: false
        onLoaded: root.kbdMax = BrightnessLogic.parseLevel(idKbdMax.text())
    }

    Timer {
        interval: Globals.brightnessPollMs
        running: root.available
        repeat: true
        onTriggered: root.reload()
    }

    PanelState {
        id: idPanelState
    }

    BarAnchor {
        id: idBarAnchor
    }

    IpcHandler {
        target: "brightness"

        function up(): string {
            if (!root.screenAvailable)
                return "error: no screen backlight";
            root.step(1);
            return "ok";
        }

        function down(): string {
            if (!root.screenAvailable)
                return "error: no screen backlight";
            root.step(-1);
            return "ok";
        }

        function set(percent: int): string {
            if (!root.screenAvailable)
                return "error: no screen backlight";
            root.setFraction(percent / 100);
            return "ok";
        }

        function kbdUp(): string {
            if (!root.kbdAvailable)
                return "error: no keyboard backlight";
            root.kbdStep(1);
            return "ok";
        }

        function kbdDown(): string {
            if (!root.kbdAvailable)
                return "error: no keyboard backlight";
            root.kbdStep(-1);
            return "ok";
        }

        function kbdCycle(): string {
            if (!root.kbdAvailable)
                return "error: no keyboard backlight";
            root.kbdCycle();
            return "ok";
        }

        function kbdSet(level: int): string {
            if (!root.kbdAvailable)
                return "error: no keyboard backlight";
            root.setKbdLevel(level);
            return "ok";
        }
    }
}
