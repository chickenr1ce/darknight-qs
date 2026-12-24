.pragma library
.import "Json.js" as Json

// Pure Wi-Fi rules: list order, bar glyph buckets, failure and security text,
// and the IPC status payload. WifiService maps the Quickshell.Networking enums
// to the string keys used here, so this file never imports the module and
// scripts/test-wifi.sh runs it under node.

function text(value) {
    return String(value ?? "");
}

function clampFraction(value) {
    return Math.max(0, Math.min(1, Number(value))) || 0;
}

// Signal arrives as a 0..1 fraction from WifiNetwork.signalStrength.
function signalPercent(strength) {
    return Math.round(clampFraction(strength) * 100);
}

function compareNetworks(a, b) {
    return Number(Boolean(b.connected)) - Number(Boolean(a.connected))
        || Number(Boolean(b.known)) - Number(Boolean(a.known))
        || clampFraction(b.signalStrength) - clampFraction(a.signalStrength)
        || text(a.name).toLowerCase().localeCompare(text(b.name).toLowerCase())
        || text(a.name).localeCompare(text(b.name));
}

function sorted(networks) {
    return (networks || []).filter(network => Boolean(network)).sort(compareNetworks);
}

// Glyph buckets. Radio off or no Wi-Fi hardware is its own glyph; a radio that
// is on with no link gets the outline glyph; a link gets one of four strength
// steps.
function glyphKey(state) {
    if (!state?.available || !state.enabled)
        return "wifiOff";
    if (!state.connected)
        return "wifiDisconnected";
    return "wifiStrength" + Math.min(4, Math.floor(signalPercent(state.signalStrength) / 25) + 1);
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

// One line for the tooltip and the panel header.
function statusText(view) {
    if (!view?.available)
        return qsTr("No Wi-Fi adapter");
    if (!view.enabled)
        return qsTr("Wi-Fi is off");
    if (view.connecting)
        return qsTr("Connecting to %1…").arg(view.connecting);
    if (view.connected)
        return qsTr("%1 · %2%").arg(text(view.ssid)).arg(signalPercent(view.signalStrength));
    return qsTr("Not connected");
}

// True when two lists hold the same objects in the same order. WifiService uses
// it to rebuild its list only when the set or order changes.
function sameOrder(previous, next) {
    const before = previous || [];
    const after = next || [];
    return before.length === after.length && after.every((item, i) => item === before[i]);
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
    const connected = Boolean(view?.connected);
    return {
        available: Boolean(view?.available),
        enabled: Boolean(view?.enabled),
        connected: connected,
        ssid: connected ? text(view.ssid) : "",
        signal: connected ? signalPercent(view.signalStrength) : 0,
        networks: Number(view?.networkCount || 0)
    };
}

// wifi-settings state file. Returns null for unreadable JSON; unknown or
// mistyped keys are dropped so a hand-edited file cannot break the bar.
function parseSettings(jsonText) {
    const parsed = Json.object(jsonText);
    return parsed && (typeof parsed.showNameInBar === "boolean" ? { showNameInBar: parsed.showNameInBar } : {});
}
