.pragma library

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
    return value === undefined || value === null ? "" : String(value);
}

function placeholderAlias(address) {
    return text(address).replace(/:/g, "-");
}

function label(device) {
    if (!device)
        return "";
    const alias = text(device.name);
    if (alias !== "")
        return alias;
    const hardware = text(device.deviceName);
    return hardware !== "" ? hardware : text(device.address);
}

function isNameless(device) {
    if (!device)
        return true;
    if (text(device.deviceName) !== "")
        return false;
    const alias = text(device.name);
    const address = text(device.address);
    return alias === "" || alias === address || alias === placeholderAlias(address);
}

function compareDevices(a, b) {
    const connected = Number(Boolean(b.connected)) - Number(Boolean(a.connected));
    if (connected !== 0)
        return connected;
    const byLabel = label(a).toLowerCase().localeCompare(label(b).toLowerCase());
    if (byLabel !== 0)
        return byLabel;
    return text(a.address).localeCompare(text(b.address));
}

function sorted(devices) {
    return (devices || []).filter(device => Boolean(device)).sort(compareDevices);
}

function sameDevices(a, b) {
    const left = a || [];
    const right = b || [];
    if (left.length !== right.length)
        return false;
    for (let i = 0; i < left.length; i++) {
        if (left[i] !== right[i])
            return false;
    }
    return true;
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
    if (!device || !device.batteryAvailable)
        return -1;
    const value = Number(device.battery);
    if (!isFinite(value))
        return -1;
    return Math.round(Math.max(0, Math.min(1, value)) * 100);
}

function iconEntry(device) {
    const icon = text(device ? device.icon : "");
    for (let i = 0; i < ICON_KEYS.length; i++) {
        if (icon.indexOf(ICON_KEYS[i].prefix) === 0)
            return ICON_KEYS[i];
    }
    return null;
}

function glyphKey(device) {
    const entry = iconEntry(device);
    return entry ? entry.glyph : "bluetooth";
}

function kindText(device) {
    const entry = iconEntry(device);
    return entry ? kindLabels()[entry.kind] : qsTr("Device");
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
    const out = { showDeviceName: true };
    let parsed = null;
    try {
        parsed = JSON.parse(jsonText);
    } catch (e) {
        return out;
    }
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed))
        return out;
    if (typeof parsed.showDeviceName === "boolean")
        out.showDeviceName = parsed.showDeviceName;
    return out;
}

function scanStep(on, discovering, owned) {
    if (on)
        return discovering ? { discovering: null, owned: owned } : { discovering: true, owned: true };
    return { discovering: discovering ? false : null, owned: false };
}

function closeStep(discovering, owned) {
    if (owned && discovering)
        return { discovering: false, owned: false };
    return { discovering: null, owned: false };
}

function pendingStale(device) {
    return !device || (!device.pairing && !device.paired);
}

function pairToFinish(pending, paired) {
    if (!pending)
        return null;
    return (paired || []).find(device => Boolean(device) && device.address === pending) || null;
}

function powerStep(available, blocked, enabled) {
    if (!available)
        return { error: "error: no adapter", next: null };
    if (blocked)
        return { error: "error: blocked by rfkill", next: null };
    return { error: "", next: !enabled };
}
