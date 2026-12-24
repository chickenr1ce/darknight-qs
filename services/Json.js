.pragma library

function parse(text) {
    try {
        return JSON.parse(text);
    } catch (e) {
        return null;
    }
}

// The parsed JSON object, or null for malformed text, an array or a scalar.
function object(text) {
    const parsed = parse(text);
    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : null;
}
