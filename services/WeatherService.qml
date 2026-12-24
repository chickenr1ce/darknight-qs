pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "WeatherLogic.js" as WeatherLogic

Singleton {
    id: root

    property string locationName: "Berlin"
    property real latitude: 52.52
    property real longitude: 13.41
    readonly property int pollMs: 30 * 60 * 1000
    readonly property int staleAfterMs: 60 * 60 * 1000
    readonly property string city: root.locationName

    property string searchQuery: ""
    property var locationResults: []
    property bool locationSearched: false
    readonly property bool searchBusy: idGeocodeRun.busy

    property real temperatureC: 0
    property int weatherCode: -1
    property real precipProb: -1
    property real highC: 0
    property real lowC: 0
    property double fetchedAtMs: 0
    property bool lastPollFailed: false
    property bool locationPollIssued: false
    readonly property bool hasData: root.fetchedAtMs > 0
    readonly property bool stale: WeatherLogic.isStale(idClock.date.getTime(), root.fetchedAtMs, root.lastPollFailed, root.staleAfterMs)
    readonly property string tempText: root.hasData ? WeatherLogic.formatTemp(root.temperatureC) : ""
    readonly property string precipText: root.hasData ? WeatherLogic.formatPrecip(root.precipProb) : ""
    readonly property string highText: root.hasData ? WeatherLogic.formatTemp(root.highC) : ""
    readonly property string lowText: root.hasData ? WeatherLogic.formatTemp(root.lowC) : ""
    readonly property string glyph: Icons[WeatherLogic.glyphKeyFor(root.hasData ? root.weatherCode : -1)]

    Timer {
        interval: root.pollMs
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    SystemClock {
        id: idClock

        precision: SystemClock.Minutes
    }

    QueuedProcess {
        id: idWeatherRun

        command: root.fetchCommand("https://api.open-meteo.com/v1/forecast?latitude=" + root.latitude + "&longitude=" + root.longitude
            + "&current=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=1")
        onDone: ok => {
            if (ok)
                root.applyPayload(idWeatherRun.text);
            else {
                root.lastPollFailed = true;
                console.warn("weather fetch failed: " + idWeatherRun.errorText);
            }
        }
    }

    StateFile {
        id: idWeatherState

        name: "weather.json"
        inCache: true
        onParsed: text => root.applyCache(text)
    }

    QueuedProcess {
        id: idGeocodeRun

        command: root.fetchCommand("https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(root.searchQuery) + "&count=5&language=en&format=json")
        onDone: ok => {
            if (ok) {
                root.locationResults = WeatherLogic.parseLocations(idGeocodeRun.text);
                root.locationSearched = true;
            } else {
                console.warn("weather geocode failed: " + idGeocodeRun.errorText);
            }
        }
    }

    StateFile {
        id: idLocationState

        name: "weather-location"
        onParsed: text => root.applyLocation(text)
        onLoadedChanged: {
            if (idLocationState.loaded)
                Qt.callLater(root.bootPoll);
        }
    }

    function fetchCommand(url: string): var {
        return ["curl", "-sS", "--max-time", "10", url];
    }

    function refresh(): void {
        idWeatherRun.request();
    }

    // Boot fetches once. The saved-location parse already issues the fetch
    // when its city differs from the default, so the load-completion trigger
    // asks WeatherLogic whether it still owns the boot fetch.
    function bootPoll(): void {
        if (WeatherLogic.shouldBootPoll(root.locationPollIssued))
            root.refresh();
    }

    function applyPayload(text: string): void {
        const parsed = WeatherLogic.parseWeather(text);
        if (parsed === null) {
            root.lastPollFailed = true;
            return;
        }
        root.showReading(parsed);
        root.fetchedAtMs = Date.now();
        root.lastPollFailed = false;
        root.saveCache();
    }

    function showReading(reading): void {
        root.temperatureC = reading.temperatureC;
        root.weatherCode = reading.weatherCode;
        root.precipProb = reading.precipProb;
        root.highC = reading.highC;
        root.lowC = reading.lowC;
    }

    function applyCache(text: string): void {
        const reading = WeatherLogic.parseCache(text, root.latitude, root.longitude);
        if (reading === null)
            return;
        root.showReading(reading);
        root.fetchedAtMs = reading.fetchedAtMs;
    }

    function saveCache(): void {
        idWeatherState.saveJson({
            fetchedAtMs: root.fetchedAtMs,
            latitude: root.latitude,
            longitude: root.longitude,
            temperatureC: root.temperatureC,
            weatherCode: root.weatherCode,
            precipProb: root.precipProb,
            highC: root.highC,
            lowC: root.lowC
        });
    }

    function searchLocations(query: string): void {
        const q = query.trim();
        if (q === "")
            return;
        root.searchQuery = q;
        idGeocodeRun.request();
    }

    function selectLocation(index: int): void {
        const entry = root.locationResults[index];
        if (!entry)
            return;
        root.moveTo(entry);
        root.locationResults = [];
        root.locationSearched = false;
        idLocationState.saveJson({ name: root.locationName, latitude: root.latitude, longitude: root.longitude });
    }

    function applyLocation(text: string): void {
        const saved = WeatherLogic.parseLocation(text);
        if (saved === null)
            return;
        if (saved.name === root.locationName && saved.latitude === root.latitude && saved.longitude === root.longitude)
            return;
        root.locationPollIssued = true;
        root.moveTo(saved);
    }

    function moveTo(location): void {
        root.locationName = location.name;
        root.latitude = location.latitude;
        root.longitude = location.longitude;
        root.refresh();
    }
}
