.pragma library
.import "Json.js" as Json

function parseResponse(text) {
    const out = { ok: false, error: "", message: "", devices: [], activeId: "" };
    const parsed = Json.parse(text);
    if (!parsed || typeof parsed !== "object") {
        out.message = parsed === null ? qsTr("Spotify backend returned invalid JSON")
            : qsTr("Spotify backend returned an unexpected response");
        return out;
    }
    return {
        ok: parsed.ok === true,
        error: parsed.error || "",
        message: parsed.message || "",
        devices: Array.isArray(parsed.devices) ? parsed.devices : [],
        activeId: parsed.activeId || ""
    };
}
