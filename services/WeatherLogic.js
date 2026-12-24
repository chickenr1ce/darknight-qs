.pragma library
.import "Json.js" as Json

function parseWeather(text) {
    const parsed = Json.object(text);
    const current = parsed?.current;
    const temperatureC = Number(current?.temperature_2m);
    const weatherCode = Math.round(Number(current?.weather_code));
    if (isNaN(temperatureC) || isNaN(weatherCode))
        return null;
    const today = (key, fallback) => {
        const days = parsed.daily?.[key];
        const value = Array.isArray(days) && days.length > 0 ? Number(days[0]) : NaN;
        return isNaN(value) ? fallback : value;
    };
    return {
        temperatureC: temperatureC,
        weatherCode: weatherCode,
        precipProb: today("precipitation_probability_max", -1),
        highC: today("temperature_2m_max", temperatureC),
        lowC: today("temperature_2m_min", temperatureC)
    };
}

// The cached reading, or null when it is broken or belongs to another place.
function parseCache(text, latitude, longitude) {
    const cached = Json.object(text);
    if (Number(cached?.latitude) !== latitude || Number(cached.longitude) !== longitude)
        return null;
    const number = (value, fallback) => isNaN(Number(value)) ? fallback : Number(value);
    const temperatureC = Number(cached.temperatureC);
    const weatherCode = Math.round(Number(cached.weatherCode));
    if (!(Number(cached.fetchedAtMs) > 0) || isNaN(temperatureC) || isNaN(weatherCode))
        return null;
    return {
        fetchedAtMs: Number(cached.fetchedAtMs),
        temperatureC: temperatureC,
        weatherCode: weatherCode,
        precipProb: number(cached.precipProb, -1),
        highC: number(cached.highC, temperatureC),
        lowC: number(cached.lowC, temperatureC)
    };
}

function formatTemp(celsius) {
    const value = Math.round(Number(celsius));
    return isNaN(value) ? "" : value + "°";
}

function formatPrecip(percent) {
    return Number(percent) >= 0 ? Math.round(Math.min(100, Number(percent))) + "%" : "";
}

// WMO weather codes.
function glyphKeyFor(code) {
    const c = Math.round(Number(code));
    const within = (low, high) => c >= low && c <= high;
    if (c <= 1)
        return "weatherSunny";
    if (c === 45 || c === 48)
        return "weatherFog";
    if (within(51, 57) || within(61, 67) || within(80, 82))
        return "weatherRainy";
    if (within(71, 77) || within(85, 86))
        return "weatherSnowy";
    return within(95, 99) ? "weatherStorm" : "weatherCloudy";
}

function isStale(nowMs, fetchedAtMs, failed, staleAfterMs) {
    return failed || (fetchedAtMs > 0 && nowMs - fetchedAtMs > staleAfterMs);
}

function isValidLocation(entry) {
    return Boolean(entry) && String(entry.name || "").trim() !== ""
        && Math.abs(Number(entry.latitude)) <= 90 && Math.abs(Number(entry.longitude)) <= 180;
}

function parseLocation(text) {
    const saved = Json.object(text);
    return isValidLocation(saved)
        ? { name: String(saved.name).trim(), latitude: Number(saved.latitude), longitude: Number(saved.longitude) }
        : null;
}

function parseLocations(text) {
    const results = Json.object(text)?.results;
    return (Array.isArray(results) ? results : []).filter(isValidLocation).slice(0, 5).map(entry => {
        const name = String(entry.name).trim();
        const region = String(entry.admin1 || "").trim();
        const country = String(entry.country || "").trim();
        return {
            name: name,
            label: name + (region && ", " + region) + (country && ` (${country})`),
            latitude: Number(entry.latitude),
            longitude: Number(entry.longitude)
        };
    });
}

// WeatherService fetches once at boot, but two events can request that fetch:
// the saved-location state parsing (when its city differs from the default)
// and the location state finishing its load. Requesting from both fetches
// twice, and CoalescedRun would run the queued second request anyway, so the
// load-completion trigger asks this before polling: it owns the boot fetch
// only when the parse did not already issue one.
function shouldBootPoll(locationPollIssued) {
    return !locationPollIssued;
}
