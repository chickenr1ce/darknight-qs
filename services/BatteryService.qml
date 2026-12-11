pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config
import qs.services
import "BatteryLogic.js" as BatteryLogic

// Laptop battery: level, state, time estimate and rate from UPower, the power
// profile from power-profiles-daemon, and the kernel `charge_types` switch
// (Fast / Standard / Long_Life) for fast charging. Without a present battery the
// service is unavailable and every surface built on it stays hidden.
Singleton {
    id: root

    readonly property PanelState panelState: idPanelState

    readonly property BarAnchor barAnchor: idBarAnchor

    readonly property var device: UPower.displayDevice

    readonly property bool available: root.device !== null && root.device.isPresent
        && root.device.type === UPowerDeviceType.Battery

    readonly property int percent: root.available ? BatteryLogic.percentOf(root.device.percentage) : 0
    readonly property string stateKind: root.available ? BatteryLogic.stateKind(root.device.state) : "unknown"
    readonly property bool charging: root.stateKind === "charging"
    readonly property real timeSeconds: root.available
        ? BatteryLogic.timeSeconds(root.stateKind, root.device.timeToEmpty, root.device.timeToFull) : 0
    readonly property real rateW: root.available ? Math.abs(root.device.changeRate) : 0

    readonly property string glyph: Icons[BatteryLogic.glyphKey(root.percent, root.charging)]
    readonly property string barText: BatteryLogic.barText(root.percent, root.stateKind, root.timeSeconds)
    readonly property string stateText: BatteryLogic.stateLabel(root.stateKind)
    readonly property string timeLabel: BatteryLogic.timeLabel(root.stateKind)
    readonly property string timeText: BatteryLogic.timeText(root.stateKind, root.timeSeconds)
    readonly property string rateText: BatteryLogic.formatRate(root.rateW)
    readonly property string tooltipText: BatteryLogic.tooltipText(root.percent, root.stateKind, root.timeSeconds, root.rateW)

    // Power profiles.
    readonly property int profile: PowerProfiles.profile
    readonly property var profileOptions: BatteryLogic.profileOptions(PowerProfiles.hasPerformanceProfile)

    // Fast charge. chargeName is the battery whose charge_types lists Fast; empty
    // means unsupported. chargeWritable is false until a udev rule grants write.
    property string chargeName: ""
    property bool chargeWritable: false
    property string chargeActive: ""
    property int chargeWriteSeq: 0
    property int chargeReadSeq: 0

    readonly property bool fastChargeSupported: root.chargeName !== ""
    readonly property bool fastChargeOn: root.chargeActive === "Fast"
    readonly property bool longLifeActive: root.chargeActive === "Long_Life"
    readonly property var probeCommand: ["sh", "-c", 'for d in /sys/class/power_supply/*; do f="$d/charge_types"; [ -e "$f" ] || continue; [ "$(cat "$d/type" 2>/dev/null)" = Battery ] || continue; if [ -w "$f" ]; then w=w; else w=r; fi; echo "${d##*/} $w $(cat "$f" 2>/dev/null)"; done; exit 0']
    readonly property string chargePath: "/sys/class/power_supply/" + root.chargeName + "/charge_types"

    // Write generation the running probe started at; see applyProbe.
    property int probeSeq: 0

    Component.onCompleted: root.runProbe()

    function setProfile(value: int): bool {
        if (!root.available || BatteryLogic.profileOptions(PowerProfiles.hasPerformanceProfile).indexOf(value) < 0)
            return false;
        PowerProfiles.profile = value;
        return true;
    }

    function applyProbe(text: string): void {
        const found = BatteryLogic.parseProbe(text);
        root.chargeName = found.name;
        root.chargeWritable = found.writable;
        // Same guard as the FileView read: a probe begun before a toggle must
        // not roll the optimistic state back when its output lands later.
        if (BatteryLogic.readIsCurrent(root.probeSeq, root.chargeWriteSeq, idChargeRun.running))
            root.chargeActive = found.parsed.active;
    }

    function runProbe(): void {
        if (idProbeProcess.running)
            return;
        root.probeSeq = root.chargeWriteSeq;
        idProbeProcess.exec(root.probeCommand);
    }

    // Skipped while a write is in flight or queued, so a stale read cannot roll
    // back the optimistic state. Each write's exit re-reads.
    function reload(): void {
        if (!root.fastChargeSupported || idChargeRun.running)
            return;
        root.chargeReadSeq = root.chargeWriteSeq;
        idChargeFile.reload();
    }

    function setFastCharge(on: bool): bool {
        if (!root.available || !root.fastChargeSupported || !root.chargeWritable)
            return false;
        const value = BatteryLogic.fastChargeValue(on);
        root.chargeWriteSeq += 1;
        root.chargeActive = value;
        idChargeRun.request(value);
        return true;
    }

    // charge_types is a sysfs attribute: FileView would write by rename, which
    // sysfs rejects, so a shell redirect does the write.
    CoalescedRun {
        id: idChargeRun

        process: idChargeProcess
        starter: value => {
            idChargeProcess.exec(["sh", "-c", 'printf %s "$1" > "$2"', "sh", value, root.chargePath]);
        }
    }

    Process {
        id: idChargeProcess

        onExited: code => {
            idChargeRun.finished(code === 0);
            root.reload();
        }
    }

    // One line per battery with charge_types: "<name> <w|r> <contents>".
    Process {
        id: idProbeProcess

        stdout: StdioCollector {
            id: idProbeCollector

            onStreamFinished: root.applyProbe(idProbeCollector.text)
        }
    }

    FileView {
        id: idChargeFile

        path: root.fastChargeSupported ? "file://" + root.chargePath : ""
        printErrors: false
        onLoaded: {
            if (BatteryLogic.readIsCurrent(root.chargeReadSeq, root.chargeWriteSeq, idChargeRun.running))
                root.chargeActive = BatteryLogic.parseChargeTypes(idChargeFile.text()).active;
        }
    }

    Timer {
        interval: Globals.brightnessPollMs
        // Only the open panel shows the charge type; opening it re-probes.
        running: root.available && root.fastChargeSupported && idPanelState.visible
        repeat: true
        onTriggered: root.reload()
    }

    // A udev rule installed while the shell runs makes the file writable;
    // re-probe whenever the panel opens so the toggle enables without a restart.
    Connections {
        target: idPanelState

        function onVisibleChanged(): void {
            if (idPanelState.visible && root.available)
                root.runProbe();
        }
    }

    PanelState {
        id: idPanelState
    }

    BarAnchor {
        id: idBarAnchor
    }

    IpcHandler {
        target: "battery"

        function status(): string {
            if (!root.available)
                return "error: no battery";
            return BatteryLogic.statusJson(root.percent, root.stateKind, root.timeSeconds, root.rateW,
                root.profile, root.fastChargeSupported ? root.chargeActive : "");
        }

        function profile(name: string): string {
            if (!root.available)
                return "error: no battery";
            const value = BatteryLogic.profileValue(name);
            if (value < 0)
                return "error: unknown profile (power-saver, balanced, performance)";
            return root.setProfile(value) ? "ok" : "error: profile not offered";
        }

        function fastCharge(on: bool): string {
            if (!root.available)
                return "error: no battery";
            if (!root.fastChargeSupported)
                return "error: fast charge not supported";
            if (!root.chargeWritable)
                return "error: charge_types not writable (see docs/user/battery.md)";
            return root.setFastCharge(on) ? "ok" : "error: fast charge unavailable";
        }
    }
}
