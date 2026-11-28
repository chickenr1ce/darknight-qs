.pragma library

const BROWSER_TOKENS = ["firefox", "firefox-esr", "waterfox", "floorp", "zen-browser", "chromium", "chrome", "brave", "vivaldi", "opera", "microsoft-edge", "thorium", "ladybird", "epiphany"]
const BROWSER_EXACT = ["zen"]
const VOLUME_SYNC_KEYS = ["spotify"]
const PROXY_BUS_NAMES = ["org.mpris.mediaplayer2.playerctld"]

function playerKey(player) {
    if (!player)
        return "";
    let key = (player.desktopEntry || player.identity || player.dbusName || "").toLowerCase().trim();
    const instance = key.indexOf(".instance");
    if (instance !== -1)
        key = key.slice(0, instance);
    return key;
}

function isProxy(player) {
    if (!player)
        return false;
    return PROXY_BUS_NAMES.indexOf(String(player.dbusName || "").toLowerCase()) !== -1;
}

function realPlayers(players) {
    return (players || []).filter(player => !isProxy(player));
}

function defaultAllowed(key) {
    for (let i = 0; i < BROWSER_EXACT.length; i++) {
        if (key === BROWSER_EXACT[i])
            return false;
    }
    for (let i = 0; i < BROWSER_TOKENS.length; i++) {
        if (key.indexOf(BROWSER_TOKENS[i]) !== -1)
            return false;
    }
    return true;
}

function volumeSyncStreamKey(node) {
    if (!node || !node.isStream)
        return "";
    const properties = node.properties || {};
    const name = properties["application.name"] || properties["application.process.binary"] || node.name || "";
    const key = String(name).toLowerCase().trim();
    return VOLUME_SYNC_KEYS.indexOf(key) === -1 ? "" : key;
}

function playerSyncKeys(player) {
    if (!player)
        return [];
    const bus = String(player.dbusName || "").toLowerCase().replace("org.mpris.mediaplayer2.", "");
    const instance = bus.indexOf(".instance");
    const names = [playerKey(player), String(player.identity || "").toLowerCase().trim(), instance === -1 ? bus : bus.slice(0, instance)];
    return names.filter(name => name !== "");
}

function syncedPlayerFor(node, players) {
    const key = volumeSyncStreamKey(node);
    if (key === "")
        return null;
    const list = realPlayers(players);
    for (let i = 0; i < list.length; i++) {
        if (playerSyncKeys(list[i]).indexOf(key) !== -1)
            return list[i];
    }
    return null;
}

function parseApps(jsonText) {
    const out = {};
    let parsed = null;
    try {
        parsed = JSON.parse(jsonText);
    }
    catch (e)
    {
        return out;
    }
    if (!parsed || typeof parsed !== "object" || !parsed.apps || typeof parsed.apps !== "object")
        return out;
    const stored = parsed.apps;
    for (const key in stored) {
        const entry = stored[key];
        if (!entry || typeof entry !== "object")
            continue;
        const item = {};
        item["label"] = typeof entry.label === "string" && entry.label !== "" ? entry.label : key;
        item["allowed"] = entry.allowed !== false;
        out[key.toLowerCase()] = item;
    }
    return out;
}

function parsePreferred(jsonText) {
    let parsed = null;
    try {
        parsed = JSON.parse(jsonText);
    }
    catch (e)
    {
        return "";
    }
    if (!parsed || typeof parsed !== "object" || typeof parsed.preferred !== "string")
        return "";
    return parsed.preferred.toLowerCase().trim();
}

function pickIndex(keys, preferredKey, currentIndex, keepCurrent) {
    const list = keys || [];
    if (list.length === 0)
        return 0;
    const hasCurrent = currentIndex >= 0 && currentIndex < list.length;
    if (hasCurrent && (keepCurrent || (preferredKey !== "" && list[currentIndex] === preferredKey)))
        return currentIndex;
    if (preferredKey !== "") {
        const preferred = list.indexOf(preferredKey);
        if (preferred !== -1)
            return preferred;
    }
    return hasCurrent ? currentIndex : 0;
}

function sameApps(a, b) {
    const keys = Object.keys(a);
    if (keys.length !== Object.keys(b).length)
        return false;
    for (let i = 0; i < keys.length; i++) {
        const key = keys[i];
        if (!(key in b))
            return false;
        if ((a[key].allowed !== false) !== (b[key].allowed !== false))
            return false;
        if (a[key].label !== b[key].label)
            return false;
    }
    return true;
}

function mergeApps(stored, current) {
    for (const key in current) {
        if (!(key in stored))
            stored[key] = current[key];
    }
    return stored;
}

function formatTime(seconds) {
    const total = Math.max(0, Math.floor(Number(seconds) || 0));
    const minutes = Math.floor(total / 60);
    const secs = total % 60;
    return minutes + ":" + (secs < 10 ? "0" : "") + secs;
}

function hasProgress(length, lengthSupported) {
    if (!lengthSupported)
        return false;
    return Number.isFinite(length) && length > 0;
}

function progress(position, length, lengthSupported) {
    if (!hasProgress(length, lengthSupported) || !Number.isFinite(position))
        return 0;
    return Math.max(0, Math.min(1, position / length));
}

function seekOffset(ratio, length, position) {
    if (!Number.isFinite(ratio) || !Number.isFinite(length) || !Number.isFinite(position) || length <= 0)
        return 0;
    return Math.max(0, Math.min(1, ratio)) * length - position;
}

function nextLoopState(current, states) {
    if (current === states.Playlist)
        return states.Track;
    if (current === states.Track)
        return states.None;
    return states.Playlist;
}

function canPlayPause(player) {
    return Boolean(player) && Boolean(player.canTogglePlaying);
}

function playPauseMethod(player) {
    if (!canPlayPause(player))
        return "";
    if (typeof player.togglePlaying === "function")
        return "togglePlaying";
    if (typeof player.playPause === "function")
        return "playPause";
    return "";
}

function canNext(player) {
    return Boolean(player) && Boolean(player.canGoNext);
}

function canPrevious(player) {
    return Boolean(player) && Boolean(player.canGoPrevious);
}

function nextShuffle(player) {
    if (!player || !player.shuffleSupported)
        return null;
    return !player.shuffle;
}

function initialSelection() {
    return { index: 0, selected: null, manual: false };
}

// event: { type: "players" | "preferred" | "scroll", ids, keys, preferred, delta }.
// ids are opaque per-player identifiers (compared with ===), keys the app keys.
function select(state, event) {
    const ids = event.ids || [];
    const keys = event.keys || [];
    const preferred = event.preferred || "";
    if (event.type === "scroll") {
        if (ids.length === 0)
            return { index: 0, selected: state.selected, manual: state.manual };
        const index = (state.index + event.delta + ids.length) % ids.length;
        return { index: index, selected: ids[index], manual: keys[index] !== preferred };
    }
    const current = state.selected === null ? -1 : ids.indexOf(state.selected);
    const manual = event.type === "preferred" || current === -1 ? false : state.manual;
    const index = pickIndex(keys, preferred, current, manual);
    return { index: index, selected: ids.length > 0 ? ids[index] : null, manual: manual };
}
