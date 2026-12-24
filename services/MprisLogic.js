.pragma library
.import "Json.js" as Json

const BROWSER_TOKENS = ["firefox", "firefox-esr", "waterfox", "floorp", "zen-browser", "chromium", "chrome", "brave", "vivaldi",
    "opera", "microsoft-edge", "thorium", "ladybird", "epiphany"]
const BROWSER_EXACT = ["zen"]
const VOLUME_SYNC_KEYS = ["spotify"]
const PROXY_BUS_NAMES = ["org.mpris.mediaplayer2.playerctld"]

function text(value) {
    return String(value || "").toLowerCase().trim();
}

function withoutInstance(name) {
    return name.split(".instance")[0];
}

function playerKey(player) {
    return withoutInstance(text(player?.desktopEntry || player?.identity || player?.dbusName));
}

function isProxy(player) {
    return PROXY_BUS_NAMES.includes(text(player?.dbusName));
}

function realPlayers(players) {
    return (players || []).filter(player => !isProxy(player));
}

function defaultAllowed(key) {
    return !BROWSER_EXACT.includes(key) && !BROWSER_TOKENS.some(token => key.includes(token));
}

function volumeSyncStreamKey(node) {
    const properties = node?.properties || {};
    const key = text(properties["application.name"] || properties["application.process.binary"] || node?.name);
    return node?.isStream && VOLUME_SYNC_KEYS.includes(key) ? key : "";
}

function playerSyncKeys(player) {
    const bus = withoutInstance(text(player?.dbusName).replace("org.mpris.mediaplayer2.", ""));
    return [playerKey(player), text(player?.identity), bus];
}

function syncedPlayerFor(node, players) {
    const key = volumeSyncStreamKey(node);
    return key !== "" && realPlayers(players).find(player => playerSyncKeys(player).includes(key)) || null;
}

function parseApps(jsonText) {
    const stored = Json.object(jsonText)?.apps;
    const out = {};
    if (!stored || typeof stored !== "object")
        return out;
    for (const [key, entry] of Object.entries(stored)) {
        if (entry && typeof entry === "object")
            out[key.toLowerCase()] = {
                label: typeof entry.label === "string" && entry.label !== "" ? entry.label : key,
                allowed: entry.allowed !== false
            };
    }
    return out;
}

function parsePreferred(jsonText) {
    const preferred = Json.object(jsonText)?.preferred;
    return typeof preferred === "string" ? text(preferred) : "";
}

// The current player when it is kept or already preferred, else the preferred
// one, else the current one, else the first.
function pickIndex(keys, preferredKey, currentIndex, keepCurrent) {
    const list = keys || [];
    const current = currentIndex >= 0 && currentIndex < list.length ? currentIndex : -1;
    const preferred = preferredKey === "" ? -1 : list.indexOf(preferredKey);
    if (preferred === -1 || (current !== -1 && (keepCurrent || list[current] === preferredKey)))
        return Math.max(0, current);
    return preferred;
}

function sameApps(a, b) {
    const keys = Object.keys(a);
    return keys.length === Object.keys(b).length && keys.every(key => key in b
        && (a[key].allowed !== false) === (b[key].allowed !== false) && a[key].label === b[key].label);
}

// Stored entries win; the players `current` adds go after them.
function mergeApps(stored, current) {
    return Object.assign({}, stored, current, stored);
}

function formatTime(seconds) {
    const total = Math.max(0, Math.floor(Number(seconds) || 0));
    return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0");
}

function hasProgress(length, lengthSupported) {
    return Boolean(lengthSupported) && Number.isFinite(length) && length > 0;
}

function progress(position, length, lengthSupported) {
    if (!hasProgress(length, lengthSupported) || !Number.isFinite(position))
        return 0;
    return Math.max(0, Math.min(1, position / length));
}

function seekOffset(ratio, length, position) {
    if (![ratio, length, position].every(Number.isFinite) || length <= 0)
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
    return Boolean(player?.canTogglePlaying);
}

function playPauseMethod(player) {
    if (!canPlayPause(player))
        return "";
    return ["togglePlaying", "playPause"].find(name => typeof player[name] === "function") ?? "";
}

function canNext(player) {
    return Boolean(player?.canGoNext);
}

function canPrevious(player) {
    return Boolean(player?.canGoPrevious);
}

function nextShuffle(player) {
    return player?.shuffleSupported ? !player.shuffle : null;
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
