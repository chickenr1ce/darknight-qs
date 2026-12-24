.pragma library

function isoFor(year, month, day) {
    const m = String(month + 1).padStart(2, "0");
    const d = String(day).padStart(2, "0");
    return year + "-" + m + "-" + d;
}

function monthCells(year, month, todayIso, selectedIso, eventDays) {
    const lead = (new Date(year, month, 1).getDay() + 6) % 7;
    return Array.from({ length: 42 }, (_, i) => {
        const date = new Date(year, month, i - lead + 1);
        const iso = isoFor(date.getFullYear(), date.getMonth(), date.getDate());
        return {
            iso: iso,
            day: date.getDate(),
            inMonth: date.getMonth() === month,
            isToday: iso === todayIso,
            isSelected: iso === selectedIso,
            hasEvents: (eventDays[iso] || []).length > 0
        };
    });
}

function shiftMonth(year, month, delta) {
    const months = year * 12 + month + delta;
    return { year: Math.floor(months / 12), month: ((months % 12) + 12) % 12 };
}

function isStale(nowMs, fetchedAtMs, failed, staleAfterMs) {
    return failed || (fetchedAtMs > 0 && nowMs - fetchedAtMs > staleAfterMs);
}

function zoneLabel(iana) {
    return iana.split("/").pop().replace("_", " ");
}

// HH:mm for a zone `diffMinutes` ahead of the given local time.
function clockAt(date, diffMinutes) {
    const minutes = (date.getHours() * 60 + date.getMinutes() + diffMinutes + 2880) % 1440;
    return `${String(Math.floor(minutes / 60)).padStart(2, "0")}:${String(minutes % 60).padStart(2, "0")}`;
}

function zoneDiff(diff) {
    if ((diff ?? "") === "")
        return "";
    const minutes = Math.abs(Number(diff));
    const sign = diff < 0 ? "-" : "+";
    const rest = minutes % 60 === 0 ? "" : ":" + String(minutes % 60).padStart(2, "0");
    return `(${sign}${Math.floor(minutes / 60)}${rest}h)`;
}

function zoneTitle(label, diff) {
    return diff === "" ? label : label + " " + diff;
}

function withZone(list, iana, max) {
    const zones = list || [];
    const name = String(iana).trim();
    if (name === "" || zones.includes(name) || zones.length >= max)
        return zones;
    return zones.concat([name]);
}

function withoutZone(list, iana) {
    const zones = list || [];
    return zones.includes(iana) ? zones.filter(zone => zone !== iana) : zones;
}
