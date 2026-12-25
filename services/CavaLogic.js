.pragma library

// Doubles per attempt; the exponent cap keeps 2^n finite so the clamp wins.
function restartDelayMs(attempts, baseMs, maxMs) {
    const n = Math.max(0, Math.min(30, Math.floor(Number(attempts)))) || 0;
    return Math.min(maxMs, baseMs * Math.pow(2, n));
}

function engineSensitivity(auto, manual) {
    return auto ? 100 : manual;
}
