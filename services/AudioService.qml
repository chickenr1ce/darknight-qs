pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.config
import qs.services
import "AudioLogic.js" as AudioLogic
import "MprisLogic.js" as MprisLogic
import "StateParsers.js" as StateParsers

PanelService {
    id: root

    readonly property PwNode defaultSink: Pipewire.defaultAudioSink

    readonly property PwNode defaultSource: Pipewire.defaultAudioSource

    property var hiddenKeys: []
    property var orderKeys: []
    property bool osdEnabled: true

    // The percent last requested for the default sink, -1 when its own level
    // counts. ADR 0017 has the why.
    property real sinkRequest: -1

    readonly property var pipewireNodes: Pipewire.nodes?.values ?? []

    readonly property var mprisPlayers: Mpris.players?.values ?? []

    readonly property var sinkNodes: AudioLogic.orderedNodes(root.discoveredSinkNodes, root.orderKeys)

    readonly property var sourceNodes: AudioLogic.orderedNodes(root.discoveredSourceNodes, [])

    readonly property var sinks: root.sinkNodes
        .filter(node => !root.hiddenKeys.includes(root.keyFor(node)))
        .map(node => root.entryFor(node, root.isDefaultNode(node)))
    readonly property var sources: root.sourceNodes.map(node => root.entryFor(node, root.isDefaultSourceNode(node)))

    readonly property var discoveredSinkNodes: root.discover(AudioLogic.isSinkNode)
    readonly property var discoveredSourceNodes: root.discover(AudioLogic.isSourceNode)
    readonly property var appStreams: AudioLogic.sortStreams(root.discover(AudioLogic.isAppStream))

    onDefaultSinkChanged: root.sinkRequest = -1
    onHiddenKeysChanged: root.persist()
    onOrderKeysChanged: root.persist()
    onOsdEnabledChanged: root.persist()

    StateFile {
        id: idAudioState

        name: "audio-outputs"
        onParsed: text => root.applySettings(text)
    }

    PwObjectTracker {
        // A node's properties map (media.class, application.name) stays empty
        // until the node is bound, and a virtual source is not typed as an audio
        // node, so discovery and the "in use by" list need every node bound.
        objects: root.pipewireNodes
    }

    Timer {
        id: idSinkSettleTimer

        interval: Globals.volumeSettleMs
        onTriggered: root.sinkRequest = AudioLogic.settledPercent(root.sinkRequest, root.defaultSink?.audio?.volume, Globals.volumeStep)
    }

    Connections {
        target: root.defaultSink?.audio ?? null

        function onVolumesChanged(): void {
            if (!idSinkSettleTimer.running)
                root.sinkRequest = -1;
        }
    }

    component DefaultNodeRun: QueuedProcess {
        prepare: nodeId => ["wpctl", "set-default", String(nodeId)]
    }

    DefaultNodeRun {
        id: idDefaultSinkRun
    }

    DefaultNodeRun {
        id: idDefaultSourceRun
    }

    IpcHandler {
        target: "audio"

        function toggle(): string {
            return root.togglePanel("audio");
        }

        function close(): string {
            return root.closePanel();
        }
    }

    IpcHandler {
        target: "volume"

        function up(): string {
            root.stepVolume(root.defaultSink, 1);
            return root.volumeStatus();
        }

        function down(): string {
            root.stepVolume(root.defaultSink, -1);
            return root.volumeStatus();
        }

        function set(percent: int): string {
            root.setVolume(root.defaultSink, percent);
            return root.volumeStatus();
        }

        function mute(): string {
            root.toggleMute(root.defaultSink);
            return root.volumeStatus();
        }

        function status(): string {
            return root.volumeStatus();
        }
    }

    // PwNodeIface notifies only `properties` and `ready`; every other node
    // property is constant, so a discovery binding that reads a class flag
    // alone records no dependency on that node. Reading both here, for every
    // node, subscribes each discovery binding (the JS engine captures these
    // reads into its caller) to the state that can change a node's class.
    function discover(isWanted): var {
        return root.pipewireNodes.filter(node => {
            void node?.properties;
            void node?.ready;
            return isWanted(node);
        });
    }

    function entryFor(node, isDefault: bool): var {
        return { node: node, key: root.keyFor(node), label: root.rawLabelFor(node), isDefault: isDefault };
    }

    function keyFor(node): string {
        return AudioLogic.keyFor(node);
    }

    function rawLabelFor(node): string {
        return AudioLogic.rawLabelFor(node);
    }

    function appName(node): string {
        return AudioLogic.appName(node);
    }

    function streamTitle(node): string {
        return AudioLogic.streamTitle(node);
    }

    function appIconName(node): string {
        return AudioLogic.appIconName(node);
    }

    function captureAppNames(linkGroups): var {
        return AudioLogic.captureAppNames(linkGroups);
    }

    function isHidden(node): bool {
        return root.hiddenKeys.includes(root.keyFor(node));
    }

    function isDefaultNode(node): bool {
        return Boolean(node) && node.id === root.defaultSink?.id;
    }

    function isDefaultSourceNode(node): bool {
        return Boolean(node) && node.id === root.defaultSource?.id;
    }

    function setHidden(node, hidden): void {
        const key = root.keyFor(node);
        if (key === "" || root.hiddenKeys.includes(key) === hidden)
            return;
        root.hiddenKeys = hidden ? root.hiddenKeys.concat([key]) : root.hiddenKeys.filter(other => other !== key);
    }

    function moveOutput(node, delta): void {
        const order = root.sinkNodes.map(sink => root.keyFor(sink));
        const index = order.indexOf(root.keyFor(node));
        const target = index + delta;
        if (index === -1 || target < 0 || target >= order.length)
            return;
        order.splice(target, 0, order.splice(index, 1)[0]);
        root.orderKeys = order;
    }

    function indexOfKey(entries, key): int {
        return AudioLogic.indexOfKey(entries, key);
    }

    function nextSinkIndex(entries): int {
        return AudioLogic.nextSinkIndex(entries, entry => root.isDefaultNode(entry.node));
    }

    function levelOf(node): real {
        if (!node?.audio)
            return 0;
        return root.sinkRequest >= 0 && root.isDefaultNode(node) ? root.sinkRequest / 100 : node.audio.volume;
    }

    function writeVolume(node, volume: real): void {
        if (root.isDefaultNode(node)) {
            root.sinkRequest = volume * 100;
            idSinkSettleTimer.restart();
        }
        node.audio.volume = volume;
    }

    function percentForVolume(volume): int {
        return AudioLogic.percentForVolume(volume);
    }

    function percentText(volume): string {
        return AudioLogic.percentText(volume);
    }

    function volumeFraction(volume): real {
        return AudioLogic.volumeFraction(volume);
    }

    function volumeGlyph(audioNode, micGlyphs = false): string {
        if (!audioNode)
            return micGlyphs ? Icons.micOff : Icons.volumeOff;
        if (audioNode.muted)
            return micGlyphs ? Icons.micOff : Icons.volumeMute;
        return micGlyphs ? Icons.mic : Icons.volumeHigh;
    }

    function setDefaultSink(node): void {
        if (node)
            idDefaultSinkRun.request(node.id);
    }

    function setDefaultSource(node): void {
        if (node)
            idDefaultSourceRun.request(node.id);
    }

    function setVolume(node, percent): void {
        if (!node?.audio)
            return;
        const volume = AudioLogic.volumeForPercent(percent);
        root.writeVolume(node, volume);
        if (!AudioLogic.isAppStream(node))
            return;
        const player = MprisLogic.syncedPlayerFor(node, root.mprisPlayers);
        if (player?.canControl && player.volumeSupported)
            player.volume = volume;
    }

    function stepVolume(node, direction: int): void {
        if (!node?.audio)
            return;
        root.writeVolume(node, AudioLogic.stepPercent(root.levelOf(node) * 100, direction, Globals.volumeStep) / 100);
    }

    function toggleMute(node): void {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }

    function volumeStatus(): string {
        if (!root.defaultSink?.audio)
            return "error: no sink";
        return AudioLogic.statusText(root.levelOf(root.defaultSink), root.defaultSink.audio.muted);
    }

    function applySettings(jsonText: string): void {
        const parsed = StateParsers.parseAudioSettings(jsonText);
        if (parsed === null)
            return;
        root.hiddenKeys = parsed.hidden;
        root.orderKeys = parsed.order;
        root.osdEnabled = parsed.osdEnabled;
    }

    function persist(): void {
        idAudioState.saveJson({ hidden: root.hiddenKeys, order: root.orderKeys, osdEnabled: root.osdEnabled });
    }

    function setOsdEnabled(enabled: bool): void {
        root.osdEnabled = enabled;
    }
}
