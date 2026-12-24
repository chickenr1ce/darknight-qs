pragma Singleton

import QtQuick
import Quickshell
import qs.services
import "PerformanceLogic.js" as PerformanceLogic

Singleton {
    id: root

    readonly property int historySeconds: 300
    readonly property real sampleSeconds: SystemMonitor.pollMs / 1000
    readonly property int capacity: PerformanceLogic.windowSamples(root.historySeconds, root.sampleSeconds)

    property var rings: PerformanceLogic.emptyRings()

    Connections {
        target: SystemMonitor

        function onSampled(): void {
            root.record();
        }
    }

    function record(): void {
        root.rings = PerformanceLogic.appendSample(root.rings, {
            cpu: SystemMonitor.cpuUsagePercent,
            cpuPeak: SystemMonitor.cpuPeakPercent,
            cpuTemp: SystemMonitor.cpuTempC,
            gpu: SystemMonitor.gpuUsagePercent,
            gpuTemp: SystemMonitor.gpuTempC,
            ram: SystemMonitor.ramUsagePercent,
            ramUsed: SystemMonitor.ramUsedBytes,
            diskRead: SystemMonitor.diskReadBytesPerSec,
            diskWrite: SystemMonitor.diskWriteBytesPerSec,
            netRx: SystemMonitor.netRxBytesPerSec,
            netTx: SystemMonitor.netTxBytesPerSec
        }, root.capacity);
    }

    function windowSamples(windowSeconds: int): int {
        return PerformanceLogic.windowSamples(windowSeconds, root.sampleSeconds);
    }

    function hasSampleAt(age: int): bool {
        return PerformanceLogic.hasSampleAt(root.rings, age);
    }

    function readingAt(age: int): var {
        return PerformanceLogic.readingAt(root.rings, age);
    }

    function windowPeak(keys, samples: int): real {
        return PerformanceLogic.windowPeak(root.rings, keys, samples);
    }

    function autoScale(peak: real, minScale: real): real {
        return PerformanceLogic.autoScale(peak, minScale);
    }

    function scrubAge(fraction: real, samples: int): int {
        return PerformanceLogic.scrubAge(fraction, samples);
    }

    function agoText(seconds: int): string {
        return PerformanceLogic.agoText(seconds);
    }

    function tempLevel(celsius: real): string {
        return PerformanceLogic.tempLevel(celsius);
    }

    function tempText(celsius: real): string {
        return PerformanceLogic.tempText(celsius);
    }
}
