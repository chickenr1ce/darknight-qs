.pragma library
.import "Json.js" as Json

const ICON_KEYS = [
    { prefix: "audio-headset", glyph: "headset", kind: "headset" },
    { prefix: "audio-headphones", glyph: "headphones", kind: "headphones" },
    { prefix: "audio-card", glyph: "speaker", kind: "speaker" },
    { prefix: "audio-speakers", glyph: "speaker", kind: "speaker" },
    { prefix: "input-keyboard", glyph: "keyboard", kind: "keyboard" },
    { prefix: "input-mouse", glyph: "mouse", kind: "mouse" },
    { prefix: "input-tablet", glyph: "mouse", kind: "tablet" },
    { prefix: "input-gaming", glyph: "gamepad", kind: "controller" },
    { prefix: "phone", glyph: "cellphone", kind: "phone" },
    { prefix: "computer", glyph: "laptop", kind: "computer" },
    { prefix: "video-display", glyph: "monitor", kind: "display" }
];

function kindLabels() {
    return {
        headset: qsTr("Headset"),
        headphones: qsTr("Headphones"),
        speaker: qsTr("Speaker"),
        keyboard: qsTr("Keyboard"),
        mouse: qsTr("Mouse"),
        tablet: qsTr("Tablet"),
        controller: qsTr("Controller"),
        phone: qsTr("Phone"),
        computer: qsTr("Computer"),
        display: qsTr("Display")
    };
}

function text(value) {
    return String(value ?? "");
}

function label(device) {
    return text(device?.name || device?.deviceName || device?.address);
}

// BlueZ fills a missing alias with the address, dashes for colons.
function isNameless(device) {
    const address = text(device?.address);
    return !device?.deviceName && ["", address, address.replace(/:/g, "-")].includes(text(device?.name));
}

function compareDevices(a, b) {
    return Number(Boolean(b.connected)) - Number(Boolean(a.connected))
        || label(a).toLowerCase().localeCompare(label(b).toLowerCase())
        || text(a.address).localeCompare(text(b.address));
}

function sorted(devices) {
    return (devices || []).filter(Boolean).sort(compareDevices);
}

function sameDevices(a, b) {
    const left = a || [];
    const right = b || [];
    return left.length === right.length && left.every((device, i) => device === right[i]);
}

function pairedDevices(devices) {
    return sorted(devices).filter(device => Boolean(device.paired));
}

function availableDevices(devices) {
    return sorted(devices).filter(device => !device.paired && !isNameless(device));
}

function connectedDevices(devices) {
    return sorted(devices).filter(device => Boolean(device.connected));
}

function batteryPercent(device) {
    const value = device?.batteryAvailable ? Number(device.battery) : NaN;
    return isFinite(value) ? Math.round(Math.max(0, Math.min(1, value)) * 100) : -1;
}

function iconEntry(device) {
    return ICON_KEYS.find(entry => text(device?.icon).startsWith(entry.prefix));
}

function glyphKey(device) {
    return iconEntry(device)?.glyph ?? "bluetooth";
}

function kindText(device) {
    return kindLabels()[iconEntry(device)?.kind] ?? qsTr("Device");
}

function actionText(device) {
    if (!device)
        return "";
    if (device.pairing)
        return qsTr("Cancel");
    if (!device.paired)
        return qsTr("Pair");
    return device.connected ? qsTr("Disconnect") : qsTr("Connect");
}

function barGlyphKey(available, enabled, connectedCount) {
    if (!available || !enabled)
        return "bluetoothOff";
    return connectedCount > 0 ? "bluetoothConnect" : "bluetooth";
}

function barLabel(connected) {
    const list = connected || [];
    if (list.length === 0)
        return "";
    const first = label(list[0]);
    return list.length === 1 ? first : qsTr("%1 +%2").arg(first).arg(list.length - 1);
}

function statusText(device, transition) {
    if (!device)
        return "";
    if (device.pairing)
        return qsTr("Pairing…");
    if (transition === "connecting")
        return qsTr("Connecting…");
    if (transition === "disconnecting")
        return qsTr("Disconnecting…");
    const percent = batteryPercent(device);
    if (device.connected)
        return percent < 0 ? qsTr("Connected") : qsTr("Connected · %1%").arg(percent);
    if (device.paired)
        return qsTr("Not connected");
    return kindText(device);
}

function parseSettings(jsonText) {
    return { showDeviceName: Json.object(jsonText)?.showDeviceName !== false };
}

function scanStep(on, discovering, owned) {
    if (on)
        return discovering ? { discovering: null, owned: owned } : { discovering: true, owned: true };
    return { discovering: discovering ? false : null, owned: false };
}

function closeStep(discovering, owned) {
    return { discovering: owned && discovering ? false : null, owned: false };
}

function pendingStale(device) {
    return !device || (!device.pairing && !device.paired);
}

function pairToFinish(pending, paired) {
    return pending && (paired || []).find(device => device?.address === pending) || null;
}

function powerStep(available, blocked, enabled) {
    if (!available)
        return { error: "error: no adapter", next: null };
    if (blocked)
        return { error: "error: blocked by rfkill", next: null };
    return { error: "", next: !enabled };
}
