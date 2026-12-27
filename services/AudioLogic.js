.pragma library

function isSinkNode(node) {
    return Boolean(node?.isSink && !node.isStream && node.audio);
}

function isSourceNode(node) {
    const mediaClass = property(node, "media.class");
    if (!node || node.isSink || node.isStream || !mediaClass.startsWith("Audio/Source"))
        return false;
    // The virtual class is the one sound source Quickshell does not type as an
    // audio node, so it is a source on its media class alone.
    return mediaClass.startsWith("Audio/Source/Virtual") || Boolean(node.audio);
}

function property(node, name) {
    return String(node?.properties?.[name] || "");
}

function keyFor(node) {
    return node ? node.name || node.description || node.nickname || String(node.id) : "";
}

function rawLabelFor(node) {
    return node?.description || node?.nickname || node?.name || "";
}

function appName(node) {
    const name = property(node, "application.name") || node?.name || "";
    // Spotify reports "spotify" as its app name and "Spotify" as its media
    // name; take the media name's casing when the two only differ in case.
    const media = property(node, "media.name");
    return media.toLowerCase() === name.toLowerCase() ? media : name;
}

function isAppStream(node) {
    return Boolean(node?.audio) && property(node, "media.class") === "Stream/Output/Audio";
}

function streamTitle(node) {
    const title = property(node, "media.name");
    return title.toLowerCase() === appName(node).toLowerCase() ? "" : title;
}

function appIconName(node) {
    return property(node, "application.icon-name") || property(node, "application.process.binary");
}

function compareText(a, b) {
    const left = a.toLowerCase();
    const right = b.toLowerCase();
    return left < right ? -1 : (left > right ? 1 : 0);
}

function sortStreams(nodes) {
    return (nodes || []).slice().sort((a, b) => compareText(appName(a), appName(b))
        || (Number(a?.id) || 0) - (Number(b?.id) || 0));
}

function captureAppNames(linkGroups) {
    const targets = (linkGroups || []).map(group => group?.target)
        .filter(target => property(target, "media.class") === "Stream/Input/Audio");
    return [...new Set(targets.map(appName).filter(Boolean))];
}

function orderedNodes(nodes, orderKeys) {
    const order = orderKeys || [];
    const placed = order.map(key => nodes.find(node => keyFor(node) === key)).filter(Boolean);
    const rest = nodes.filter(node => !order.includes(keyFor(node)));
    return placed.concat(rest.sort((a, b) => compareText(rawLabelFor(a), rawLabelFor(b))));
}

function withoutKeys(nodes, keys) {
    return nodes.filter(node => !keys.includes(keyFor(node)));
}

function indexOfKey(entries, key) {
    return (entries || []).findIndex(entry => entry?.key === key);
}

// The sink the cycle switches to: the entry after the default, wrapping. No
// default starts at the first entry. -1 means no switch (empty list, or the
// next entry is already the default, as with a single sink).
function nextSinkIndex(sinks, isDefault) {
    const list = sinks || [];
    const next = list.length === 0 ? -1 : (list.findIndex(sink => isDefault(sink)) + 1) % list.length;
    return next === -1 || isDefault(list[next]) ? -1 : next;
}

function percentForVolume(volume) {
    return Math.round(volumeFraction(volume) * 100);
}

function volumeForPercent(percent) {
    return volumeFraction(percent / 100);
}

function percentText(volume) {
    return String(Math.round(volume * 100) || 0);
}

function volumeFraction(volume) {
    return Math.max(0, Math.min(1, Number(volume))) || 0;
}

function statusText(volume, muted) {
    return muted ? "muted" : percentText(volume);
}

// What to show once a write settles: a sink with coarse hardware levels lands
// near the requested percent, so the request stands unless the device ended up
// a whole step away. -1 means show the device's own level.
function settledPercent(requested, volume, step) {
    return requested >= 0 && Math.abs(Number(volume) * 100 - requested) < step ? requested : -1;
}

function stepPercent(current, direction, step) {
    const p = Math.round(Number(current)) || 0;
    if (direction > 0)
        return Math.max(p, Math.min(100, Math.floor(p / step) * step + step));
    if (direction < 0)
        return Math.max(0, Math.ceil(p / step) * step - step);
    return p;
}
