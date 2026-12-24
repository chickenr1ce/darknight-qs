pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "CavaLogic.js" as CavaLogic
import "StateParsers.js" as StateParsers

PanelService {
    id: root

    property int sensitivity: 1200
    property bool autoSensitivity: false
    property int barCount: 14
    property int styleMode: 0
    property int maxHeight: 20

    readonly property int asciiMax: 1000
    readonly property int minBarCount: 4
    readonly property int maxBarCount: 32
    readonly property int minSensitivity: 100
    readonly property int maxSensitivity: 5000
    readonly property int minStyleMode: 0
    readonly property int maxStyleMode: 5
    readonly property int minMaxHeight: 6
    readonly property int maxMaxHeight: 20
    readonly property var styleNames: ["Bars", "Mirrored", "Wave", "Wave Blocks", "Ribbon", "Ribbon Blocks"]

    property var levels: root.flatLevels()
    property string lastFrame: ""
    property double lastFrameMs: 0
    property int restartAttempts: 0
    property int restartIntervalMs: Globals.cavaRestartBaseMs
    property bool intentionalStop: false

    // StateFile drops a save while its own settings load, so only the restart
    // needs the same guard.
    onSensitivityChanged: root.settingsEdited(true)
    onAutoSensitivityChanged: root.settingsEdited(true)
    onBarCountChanged: {
        root.levels = root.flatLevels();
        root.lastFrame = "";
        root.settingsEdited(true);
    }
    onStyleModeChanged: root.settingsEdited(false)
    onMaxHeightChanged: root.settingsEdited(false)

    Process {
        id: idCavaProcess

        // Missing cava exits clean so the restart timer never spins.
        // QString truncates binary nulls, so ascii keeps every frame parseable.
        // Sensitivity 1200 fills the bars at typical listening volume; retune if peaks clip.
        // Waybar 0.77 noise maps to cava's 0-100 scale.
        command: ["sh", "-c", "command -v cava >/dev/null 2>&1 || exit 0; cfg=\"${XDG_RUNTIME_DIR:-/tmp}/quickshell-cava.conf\"; printf '%s\\n' '[general]' 'framerate = 30' 'bars = " + root.barCount + "' 'sensitivity = " + root.sensitivity + "' 'autosens = " + (root.autoSensitivity ? 1 : 0) + "' 'lower_cutoff_freq = 50' 'higher_cutoff_freq = 10000' '' '[input]' 'method = pipewire' 'source = auto' '' '[output]' 'method = raw' 'raw_target = /dev/stdout' 'data_format = ascii' 'ascii_max_range = 1000' 'bar_delimiter = 59' 'frame_delimiter = 10' 'channels = mono' 'mono_option = average' '' '[smoothing]' 'noise_reduction = 77' > \"$cfg\"; exec cava -p \"$cfg\""]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.handleFrame(data)
        }

        onExited: exitCode => {
            if (root.intentionalStop) {
                root.intentionalStop = false;
                return;
            }
            if (exitCode !== 0 && !idCavaRestartTimer.running) {
                root.restartIntervalMs = CavaLogic.restartDelayMs(root.restartAttempts, Globals.cavaRestartBaseMs, Globals.cavaRestartMaxMs);
                root.restartAttempts++;
                idCavaRestartTimer.restart();
            }
        }
    }

    Timer {
        id: idCavaRestartTimer

        interval: root.restartIntervalMs
        onTriggered: {
            if (!idCavaProcess.running)
                idCavaProcess.running = true;
        }
    }

    Timer {
        id: idCavaEngineRestartTimer

        interval: 250
        onTriggered: root.restartAnalyser()
    }

    Timer {
        interval: 300
        running: root.levels.some(level => level > 0)
        repeat: true
        onTriggered: {
            if (Date.now() - root.lastFrameMs > 600) {
                root.levels = root.flatLevels();
                root.lastFrame = "";
            }
        }
    }

    StateFile {
        id: idSettingsState

        name: "cava-settings"
        // `loaded` turns true just before `parsed`; waiting for both starts cava
        // once, with the saved settings.
        onLoadedChanged: Qt.callLater(() => idCavaProcess.running = true)
        onParsed: text => root.applySettings(text)
    }

    function settingsEdited(engine: bool): void {
        if (idSettingsState.loading || !idSettingsState.loaded)
            return;
        root.saveSettings();
        if (engine)
            idCavaEngineRestartTimer.restart();
    }

    function restartAnalyser(): void {
        if (idCavaProcess.running) {
            root.intentionalStop = true;
            idCavaProcess.running = false;
        }
        Qt.callLater(() => {
            // Unconditional: running=false only SIGTERMs, so the old process is still alive and onFinished launches the armed replacement.
            idCavaProcess.running = true;
        });
    }

    function applySettings(jsonText: string): void {
        const next = StateParsers.parseCavaSettings(jsonText, {
            sensitivity: [root.minSensitivity, root.maxSensitivity, root.sensitivity],
            barCount: [root.minBarCount, root.maxBarCount, root.barCount],
            styleMode: [root.minStyleMode, root.maxStyleMode, root.styleMode],
            maxHeight: [root.minMaxHeight, root.maxMaxHeight, root.maxHeight]
        });
        if (next === null)
            return;
        const engineBefore = root.sensitivity !== next.sensitivity || root.autoSensitivity !== next.autoSensitivity || root.barCount !== next.barCount;
        root.sensitivity = next.sensitivity;
        root.autoSensitivity = next.autoSensitivity;
        root.barCount = next.barCount;
        root.styleMode = next.styleMode;
        root.maxHeight = next.maxHeight;
        if (root.levels.length !== root.barCount)
            root.levels = root.flatLevels();
        if (engineBefore && idCavaProcess.running)
            idCavaEngineRestartTimer.restart();
    }

    function saveSettings(): void {
        idSettingsState.saveJson({
            sensitivity: root.sensitivity,
            autoSensitivity: root.autoSensitivity,
            barCount: root.barCount,
            styleMode: root.styleMode,
            maxHeight: root.maxHeight
        });
    }

    function setStyleMode(mode: int): void {
        root.styleMode = Math.max(root.minStyleMode, Math.min(root.maxStyleMode, mode));
    }

    function cycleStyle(delta: int): void {
        const count = root.maxStyleMode - root.minStyleMode + 1;
        const offset = ((root.styleMode - root.minStyleMode + delta) % count + count) % count;
        root.styleMode = root.minStyleMode + offset;
    }

    IpcHandler {
        target: "cava"

        function toggle(): string {
            return root.togglePanel("cava");
        }

        function close(): string {
            return root.closePanel();
        }
    }

    function flatLevels(): var {
        return new Array(root.barCount).fill(0);
    }

    // Cava keeps sending frames through silence, so an unchanged frame must not
    // reach `levels`: assigning it redraws the bar.
    function handleFrame(data: string): void {
        root.lastFrameMs = Date.now();
        root.restartAttempts = 0;
        if (data === root.lastFrame)
            return;
        const parts = data.trim().split(";");
        if (parts.length < root.barCount)
            return;
        root.lastFrame = data;
        root.levels = parts.slice(0, root.barCount).map(part => Math.max(0, Math.min(1, (parseInt(part, 10) || 0) / root.asciiMax)));
    }
}
