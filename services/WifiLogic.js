.pragma library

// Pure Wi-Fi rules: list order, bar glyph buckets, failure and security text,
// and the IPC status payload. WifiService maps the Quickshell.Networking enums
// to the string keys used here, so this file never imports the module and
// scripts/test-wifi.sh runs it under node.

function text(value) {
    return value === undefined || value === null ? "" : String(value);
}

function clampFraction(value) {
    const number = Number(value);
    if (!isFinite(number))
        return 0;
    return Math.max(0, Math.min(1, number));
}

// Signal arrives as a 0..1 fraction from WifiNetwork.signalStrength.
function signalPercent(strength) {
    return Math.round(clampFraction(strength) * 100);
}

function compareNetworks(a, b) {
    const connected = Number(Boolean(b.connected)) - Number(Boolean(a.connected));
    if (connected !== 0)
        return connected;
    const known = Number(Boolean(b.known)) - Number(Boolean(a.known));
    if (known !== 0)
        return known;
    const signal = clampFraction(b.signalStrength) - clampFraction(a.signalStrength);
    if (signal !== 0)
        return signal > 0 ? 1 : -1;
    const byName = text(a.name).toLowerCase().localeCompare(text(b.name).toLowerCase());
    if (byName !== 0)
        return byName;
    return text(a.name).localeCompare(text(b.name));
}

function sorted(networks) {
    return (networks || []).filter(network => Boolean(network)).sort(compareNetworks);
}

// Glyph buckets. Radio off or no Wi-Fi hardware is its own glyph; a radio that
// is on with no link gets the outline glyph; a link gets one of four strength
// steps.
function glyphKey(state) {
    if (!state || !state.available || !state.enabled)
        return "wifiOff";
    if (!state.connected)
        return "wifiDisconnected";
    const percent = signalPercent(state.signalStrength);
    if (percent < 25)
        return "wifiStrength1";
    if (percent < 50)
        return "wifiStrength2";
    if (percent < 75)
        return "wifiStrength3";
    return "wifiStrength4";
}

// ConnectionFailReason keys, one per enum member. Unknown keys fall back to the
// generic line, so a new Quickshell reason still shows something useful.
function failureText(reason) {
    switch (reason) {
    case "noSecrets":
        return qsTr("The password was not accepted or was not provided.");
    case "wifiClientDisconnected":
        return qsTr("The Wi-Fi link dropped while connecting.");
    case "wifiClientFailed":
        return qsTr("The Wi-Fi client failed to connect.");
    case "wifiAuthTimeout":
        return qsTr("Authentication timed out. Check the password and try again.");
    case "wifiNetworkLost":
        return qsTr("The network went out of range.");
    default:
        return qsTr("Could not connect to this network.");
    }
}

// WifiSecurityType keys. Only the open and OWE types need no password.
function isSecured(security) {
    return security !== "open" && security !== "owe";
}

function securityLabel(security) {
    switch (security) {
    case "open":
        return qsTr("Open");
    case "owe":
        return qsTr("Enhanced open");
    case "wep":
    case "staticWep":
    case "dynamicWep":
        return qsTr("WEP");
    case "leap":
        return qsTr("LEAP");
    case "wpaPsk":
        return qsTr("WPA");
    case "wpa2Psk":
        return qsTr("WPA2");
    case "sae":
        return qsTr("WPA3");
    case "wpaEap":
    case "wpa2Eap":
        return qsTr("WPA/WPA2 Enterprise");
    case "wpa3SuiteB192":
        return qsTr("WPA3 Enterprise");
    default:
        return qsTr("Secured");
    }
}

// Bar label: the connected SSID, or nothing when the link is down.
function barLabel(ssid) {
    return text(ssid);
}

// One line for the tooltip and the panel header.
function statusText(view) {
    if (!view || !view.available)
        return qsTr("No Wi-Fi adapter");
    if (!view.enabled)
        return qsTr("Wi-Fi is off");
    if (view.connecting)
        return qsTr("Connecting to %1…").arg(view.connecting);
    if (view.connected) {
        const percent = signalPercent(view.signalStrength);
        return qsTr("%1 · %2%").arg(text(view.ssid)).arg(percent);
    }
    return qsTr("Not connected");
}

function tooltipText(view) {
    return statusText(view);
}

// True when two lists hold the same objects in the same order. WifiService uses
// it to rebuild its list only when the set or order changes.
function sameOrder(previous, next) {
    const before = previous || [];
    const after = next || [];
    if (before.length !== after.length)
        return false;
    for (let i = 0; i < after.length; i++) {
        if (before[i] !== after[i])
            return false;
    }
    return true;
}

// 802.1X (EAP) security. There is no credential flow for it here, so these
// networks never get a PSK prompt.
function isEnterprise(security) {
    return security === "wpaEap" || security === "wpa2Eap" || security === "wpa3SuiteB192";
}

// What Connect should offer for one network view:
//   "none"       connect straight away (or nothing to do);
//   "password"   open the PSK prompt;
//   "enterprise" say enterprise is unsupported and do not connect.
// A known network only reopens the prompt when the last attempt reported that
// its saved secrets were missing.
function promptDecision(view) {
    if (!view || view.connected)
        return "none";
    if (isEnterprise(view.security))
        return "enterprise";
    if (!isSecured(view.security))
        return "none";
    if (!view.known)
        return "password";
    return view.failedKey === "noSecrets" ? "password" : "none";
}

// JSON-safe payload for `qs ipc call wifi status`. Never carries a PSK.
function statusPayload(view) {
    const connected = Boolean(view && view.connected);
    return {
        available: Boolean(view && view.available),
        enabled: Boolean(view && view.enabled),
        connected: connected,
        ssid: connected ? text(view.ssid) : "",
        signal: connected ? signalPercent(view.signalStrength) : 0,
        networks: view && view.networkCount ? Number(view.networkCount) : 0
    };
}

// wifi-settings state file. Returns null for unreadable JSON; unknown or
// mistyped keys are dropped so a hand-edited file cannot break the bar.
function parseSettings(jsonText) {
    let parsed = null;
    try {
        parsed = JSON.parse(jsonText);
    } catch (e) {
        return null;
    }
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed))
        return null;
    const out = {};
    if (typeof parsed.showNameInBar === "boolean")
        out.showNameInBar = parsed.showNameInBar;
    return out;
}
