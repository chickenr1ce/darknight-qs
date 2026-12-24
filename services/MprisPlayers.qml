pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import "MprisLogic.js" as MprisLogic

Singleton {
    id: root

    readonly property var loopStates: ({ None: MprisLoopState.None, Track: MprisLoopState.Track, Playlist: MprisLoopState.Playlist })
    // App key to { label, allowed } for every player seen so far.
    property var apps: ({})
    property string preferredKey: ""
    property var selection: MprisLogic.initialSelection()

    readonly property var realPlayers: MprisLogic.realPlayers(Mpris.players.values)
    readonly property var playerList: root.realPlayers.filter(player => root.isAllowed(player))
    readonly property var seenPlayers: Object.entries(root.withPlayers(root.apps))
        .map(([key, app]) => ({ key: key, label: app.label, allowed: app.allowed !== false }))
    readonly property MprisPlayer activePlayer: playerList.length > 0 ? playerList[Math.min(selection.index, playerList.length - 1)] : null
    readonly property bool canPlayPause: MprisLogic.canPlayPause(root.activePlayer)
    readonly property bool canNext: MprisLogic.canNext(root.activePlayer)
    readonly property bool canPrevious: MprisLogic.canPrevious(root.activePlayer)
    readonly property real progress: {
        const player = root.activePlayer;
        return player ? MprisLogic.progress(player.position, player.length, player.lengthSupported) : 0;
    }
    readonly property bool hasProgress: {
        const player = root.activePlayer;
        return player !== null && MprisLogic.hasProgress(player.length, player.lengthSupported);
    }

    onAppsChanged: root.saveApps()

    onPlayerListChanged: root.applySelection("players", 0)
    onPreferredKeyChanged: root.applySelection("preferred", 0)

    onActivePlayerChanged: {
        if (root.activePlayer)
            root.activePlayer.positionChanged();
    }

    Component.onCompleted: {
        root.rememberPlayers();
        root.applySelection("players", 0);
    }

    function playerLabel(player): string {
        return player.identity || player.desktopEntry || player.dbusName || "";
    }

    function isAllowed(player): bool {
        const key = MprisLogic.playerKey(player);
        return key === "" || (root.apps[key]?.allowed ?? MprisLogic.defaultAllowed(key)) !== false;
    }

    // `apps` plus an entry for each running player it does not list yet.
    function withPlayers(apps): var {
        const next = Object.assign({}, apps);
        for (const player of root.realPlayers) {
            const key = MprisLogic.playerKey(player);
            if (key !== "" && !next[key])
                next[key] = { label: root.playerLabel(player), allowed: MprisLogic.defaultAllowed(key) };
        }
        return next;
    }

    function rememberPlayers(): void {
        const next = root.withPlayers(root.apps);
        for (const player of root.realPlayers) {
            const key = MprisLogic.playerKey(player);
            const label = root.playerLabel(player);
            if (key !== "" && label !== "" && next[key].label !== label)
                next[key] = { label: label, allowed: next[key].allowed !== false };
        }
        if (!MprisLogic.sameApps(root.apps, next))
            root.apps = next;
    }

    function applySelection(type: string, delta: int): void {
        root.selection = MprisLogic.select(root.selection, {
            type: type,
            ids: root.playerList.map(player => player.dbusName),
            keys: root.playerList.map(player => MprisLogic.playerKey(player)),
            preferred: root.preferredKey,
            delta: delta
        });
    }

    function setPreferred(key: string): void {
        if (root.preferredKey === key)
            return;
        root.preferredKey = key;
        root.saveApps();
    }

    function setAllowed(key: string, label: string, allowed: bool): void {
        if (!allowed && root.preferredKey === key)
            root.preferredKey = "";
        const existing = root.apps[key];
        if (existing && (existing.allowed !== false) === allowed)
            return;
        root.apps = Object.assign({}, root.apps, { [key]: { label: existing?.label || label, allowed: allowed } });
    }

    function applyApps(jsonText: string): void {
        const merged = MprisLogic.mergeApps(MprisLogic.parseApps(jsonText), root.apps);
        if (!MprisLogic.sameApps(root.apps, merged))
            root.apps = merged;
        const preferred = MprisLogic.parsePreferred(jsonText);
        root.preferredKey = merged[preferred] && merged[preferred].allowed !== false ? preferred : "";
    }

    function saveApps(): void {
        idAppsState.saveJson({ apps: root.apps, preferred: root.preferredKey });
    }

    function selectPlayer(x: int): void {
        root.applySelection("scroll", x);
    }

    function cycleRepeat(): void {
        const player = root.activePlayer;
        if (player?.loopSupported)
            player.loopState = MprisLogic.nextLoopState(player.loopState, root.loopStates);
    }

    function toggleShuffle(): void {
        const next = MprisLogic.nextShuffle(root.activePlayer);
        if (next !== null)
            root.activePlayer.shuffle = next;
    }

    function playPause(): void {
        const method = MprisLogic.playPauseMethod(root.activePlayer);
        if (method !== "")
            root.activePlayer[method]();
    }

    function next(): void {
        if (root.canNext)
            root.activePlayer.next();
    }

    function previous(): void {
        if (root.canPrevious)
            root.activePlayer.previous();
    }

    function formatTime(seconds: real): string {
        return MprisLogic.formatTime(seconds);
    }

    function seekTo(ratio: real): void {
        const player = root.activePlayer;
        if (player?.canSeek && root.hasProgress)
            player.seek(MprisLogic.seekOffset(ratio, player.length, player.position));
    }

    StateFile {
        id: idAppsState

        name: "mpris-players"
        onParsed: text => root.applyApps(text)
    }

    Connections {
        target: Mpris.players

        function onObjectInsertedPost(): void {
            root.rememberPlayers();
        }
    }

    FrameAnimation {
        running: root.activePlayer?.playbackState === MprisPlaybackState.Playing
        onTriggered: {
            if (root.activePlayer)
                root.activePlayer.positionChanged();
        }
    }
}
