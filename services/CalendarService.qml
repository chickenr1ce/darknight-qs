pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "CalendarLogic.js" as CalendarLogic
import "StateParsers.js" as StateParsers

PanelService {
    id: root

    readonly property int eventsPollMs: 15 * 60 * 1000
    readonly property int eventsStaleAfterMs: 30 * 60 * 1000
    readonly property string eventsUrlFile: idEventsState.stateFile("calendar-url")
    readonly property string eventsCachePath: idEventsState.path
    property var eventsCache: StateParsers.parseEventsCache("")
    readonly property var eventDays: root.eventsCache.days
    readonly property string eventsFetchedAt: root.eventsCache.fetchedAt || ""
    readonly property double eventsFetchedAtMs: Date.parse(root.eventsFetchedAt) || 0
    readonly property bool eventsStale: CalendarLogic.isStale(root.now.getTime(), root.eventsFetchedAtMs, root.eventsLastPollFailed, root.eventsStaleAfterMs)
    readonly property var selectedDayEvents: root.eventDays[root.selectedIso] || []

    property bool eventsLastPollFailed: false

    property var hiddenCalendars: []
    readonly property var eventCalendars: Array.isArray(root.eventsCache.calendars) ? root.eventsCache.calendars : []

    readonly property date now: idClock.date
    readonly property string todayIso: Qt.formatDate(root.now, "yyyy-MM-dd")
    property int viewYear: root.now.getFullYear()
    property int viewMonth: root.now.getMonth()

    property string selectedIso: root.todayIso

    property var worldZones: ["UTC", "America/New_York", "Europe/Berlin", "Asia/Tokyo"]
    readonly property var commonZones: ["UTC", "America/New_York", "America/Chicago", "America/Los_Angeles", "Europe/London", "Europe/Berlin", "Asia/Tokyo", "Australia/Sydney"]
    readonly property int maxZones: 6
    readonly property string zonesListPath: Quickshell.shellDir + "/assets/iana-zones.json"
    readonly property var ianaZones: StateParsers.parseZoneList(idZoneListState.text)

    readonly property var monthCells: CalendarLogic.monthCells(root.viewYear, root.viewMonth, root.todayIso, root.selectedIso, root.eventDays)

    property var zoneTimes: ({})

    // Zone offsets only move at a daylight-saving switch, always on the hour or
    // half hour.
    readonly property int halfHour: Math.floor(root.now.getTime() / (30 * 60 * 1000))
    onHalfHourChanged: root.repollZoneTimes()
    onWorldZonesChanged: Qt.callLater(root.repollZoneTimes)

    IpcHandler {
        target: "calendar"

        function toggle(): string {
            return root.togglePanel("clock");
        }

        function close(): string {
            return root.closePanel();
        }
    }

    // Seconds, not minutes: the clock's timer stops during suspend, so a minute
    // tick would leave the bar's time wrong for up to a minute after resume.
    SystemClock {
        id: idClock

        precision: SystemClock.Seconds
    }

    QueuedProcess {
        id: idZoneRun

        command: ["python3", Quickshell.shellDir + "/scripts/calendar-clock.py"].concat(root.worldZones)
        onDone: root.zoneTimes = StateParsers.parseZoneTimes(idZoneRun.text)
    }

    Timer {
        interval: root.eventsPollMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.repollEvents()
    }

    QueuedProcess {
        id: idEventsRun

        command: ["python3", Quickshell.shellDir + "/scripts/calendar-fetch.py", "--url-file", root.eventsUrlFile, "--cache-file", root.eventsCachePath]
            .concat(...root.hiddenCalendars.map(name => ["--gcalcli-ignore-calendar", name]))
        onDone: ok => {
            root.eventsLastPollFailed = !ok;
            if (ok)
                idEventsState.reload();
            else
                console.warn("calendar-fetch failed: " + idEventsRun.errorText);
        }
    }

    StateFile {
        id: idEventsState

        name: "calendar-events.json"
        inCache: true
        onParsed: text => root.eventsCache = StateParsers.parseEventsCache(text)
    }

    StateFile {
        id: idHiddenState

        name: "calendar-hidden"
        onParsed: text => {
            const next = StateParsers.parseHiddenCalendars(text);
            if (!StateParsers.sameStringList(root.hiddenCalendars, next))
                root.hiddenCalendars = next;
        }
    }

    StateFile {
        id: idZonesState

        name: "calendar-zones"
        onLoadedChanged: Qt.callLater(root.repollZoneTimes)
        onParsed: text => {
            const next = StateParsers.parseZones(text, root.maxZones);
            if (!StateParsers.sameStringList(root.worldZones, next))
                root.worldZones = next;
        }
    }

    StateFile {
        id: idZoneListState

        path: root.zonesListPath
    }

    function staleLabel(): string {
        if (root.eventsFetchedAt.length === 0)
            return qsTr("Stale · never synced");
        const mins = Math.max(0, Math.floor((root.now.getTime() - root.eventsFetchedAtMs) / 60000));
        if (mins < 60)
            return qsTr("Stale · synced %1m ago").arg(mins);
        return qsTr("Stale · synced %1h ago").arg(Math.floor(mins / 60));
    }

    function dateLabel(iso: string): string {
        const parts = iso.split("-");
        if (parts.length !== 3)
            return iso;
        return Qt.formatDateTime(new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])), "dddd, d MMMM");
    }

    function showToday() {
        root.viewYear = root.now.getFullYear();
        root.viewMonth = root.now.getMonth();
        root.selectedIso = root.todayIso;
    }

    function shiftMonth(delta: int) {
        const next = CalendarLogic.shiftMonth(root.viewYear, root.viewMonth, delta);
        root.viewMonth = next.month;
        root.viewYear = next.year;
    }

    function zoneLabel(iana: string): string {
        return CalendarLogic.zoneLabel(iana);
    }

    function zoneTime(iana: string): string {
        const zone = root.zoneTimes[iana];
        return zone?.t ? CalendarLogic.clockAt(root.now, Number(zone.d)) : "";
    }

    function zoneDiff(iana: string): string {
        return CalendarLogic.zoneDiff(root.zoneTimes[iana]?.d ?? null);
    }

    function zoneTitle(iana: string): string {
        return CalendarLogic.zoneTitle(root.zoneLabel(iana), root.zoneDiff(iana));
    }

    function saveZones() {
        idZonesState.save(root.worldZones.map(zone => zone + "\n").join(""));
    }

    function saveHiddenCalendars() {
        idHiddenState.save(root.hiddenCalendars.map(name => name + "\n").join(""));
    }

    function setCalendarHidden(name: string, hide: bool) {
        const others = root.hiddenCalendars.filter(other => other !== name);
        root.hiddenCalendars = hide ? others.concat([name]) : others;
        root.saveHiddenCalendars();
        Qt.callLater(root.repollEvents);
    }

    function repollEvents() {
        idEventsRun.request();
    }

    function repollZoneTimes() {
        if (idZonesState.loaded)
            idZoneRun.request();
    }

    function isValidZoneName(name: string): bool {
        return StateParsers.isValidZoneName(name);
    }

    function addZone(iana: string) {
        const name = iana.trim();
        if (!root.isValidZoneName(name))
            return;
        const next = CalendarLogic.withZone(root.worldZones, name, root.maxZones);
        if (next.length === root.worldZones.length)
            return;
        root.worldZones = next;
        root.saveZones();
    }

    function removeZone(iana: string) {
        const next = CalendarLogic.withoutZone(root.worldZones, iana);
        if (next.length === root.worldZones.length)
            return;
        root.worldZones = next;
        root.saveZones();
    }

    function selectDay(iso: string) {
        root.selectedIso = iso;
    }
}
