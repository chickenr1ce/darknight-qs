.pragma library
.import "Json.js" as Json

// Pure parsing plus formatting for SystemInfo and SystemMonitor. The services
// import this file and keep the property writes, the FileView and Process
// handling, and the previous-sample bookkeeping; everything that is a plain
// string or number transform lives here so the dashboard-data tests can run it
// under node.

function parseFastfetch(text) {
    const parsed = Json.parse(text);
    const entries = Array.isArray(parsed) ? parsed.filter(entry => entry?.result) : [];
    const result = type => entries.filter(entry => entry.type === type).pop()?.result ?? {};
    return {
        distro: result("OS").prettyName || result("OS").name || "",
        compositor: result("WM").prettyName || result("WM").processName || "",
        kernel: result("Kernel").release || "",
        packages: Number(result("Packages").all) || 0,
        uptimeMs: Number(result("Uptime").uptime) || 0
    };
}

function formatKernel(release) {
    return release.split("-")[0];
}

function formatShell(path) {
    return path.slice(path.lastIndexOf("/") + 1);
}

function formatPackages(count) {
    if (count <= 0)
        return "";
    return count < 1000 ? `${count}` : (count / 1000).toFixed(1) + "k";
}

function formatUptime(ms) {
    const totalMinutes = Math.floor((Number(ms) || 0) / 60000);
    if (totalMinutes <= 0)
        return "";
    const days = Math.floor(totalMinutes / 1440);
    const hours = Math.floor((totalMinutes % 1440) / 60);
    const minutes = totalMinutes % 60;
    if (days > 0)
        return `${days}d ${hours}h`;
    if (hours > 0)
        return `${hours}h ${minutes}m`;
    return `${minutes}m`;
}

function parseCpuSample(text) {
    const fields = String(text).split("\n", 1)[0].trim().split(/\s+/).slice(1).map(Number);
    if (fields.length < 4)
        return null;
    return { total: fields.reduce((sum, field) => sum + (field || 0), 0), idle: fields[3] + (fields[4] || 0) };
}

// cpuPercent returns the usage between two samples, or null when there is no
// previous sample or the counters did not advance. The caller keeps the
// previous-total/idle bookkeeping.
function cpuPercent(prevTotal, prevIdle, sample) {
    const deltaTotal = sample ? sample.total - prevTotal : 0;
    if (!(prevTotal >= 0) || !(deltaTotal > 0))
        return null;
    return Math.max(0, Math.min(100, (1 - (sample.idle - prevIdle) / deltaTotal) * 100));
}

// parseThreadSamples reads the per-thread cpuN lines of /proc/stat, keyed by
// name so a thread that goes offline between samples is simply skipped.
function parseThreadSamples(text) {
    const samples = {};
    for (const line of String(text).match(/^cpu\d+\s.*$/gm) ?? []) {
        const sample = parseCpuSample(line);
        if (sample !== null)
            samples[line.split(/\s/, 1)[0]] = sample;
    }
    return samples;
}

// peakThreadPercent returns the busiest thread's usage between two samples, or
// null when no thread has a usable previous sample.
function peakThreadPercent(previous, samples) {
    const percents = Object.keys(samples).filter(name => previous[name])
        .map(name => cpuPercent(previous[name].total, previous[name].idle, samples[name]))
        .filter(percent => percent !== null);
    return percents.length === 0 ? null : Math.max(...percents);
}

function parseRamSample(text) {
    const kib = key => Number(new RegExp(`^\\s*${key}\\s*:\\s*(\\d+)`, "m").exec(text)?.[1] ?? -1);
    const total = kib("MemTotal");
    const available = kib("MemAvailable");
    if (total <= 0 || available < 0)
        return { usedBytes: 0, totalBytes: 0 };
    return { usedBytes: (total - available) * 1024, totalBytes: total * 1024 };
}

function parseRamPercent(text) {
    const sample = parseRamSample(text);
    return Math.max(0, Math.min(100, sample.usedBytes / sample.totalBytes * 100)) || 0;
}

function parseTemp(text) {
    return Math.max(0, parseFloat(text)) / 1000 || 0;
}

function parsePercent(text) {
    return Math.max(0, Math.min(100, parseFloat(text))) || 0;
}

function parseNetSample(text) {
    let rx = 0;
    let tx = 0;
    for (const line of String(text).split("\n")) {
        const colon = line.indexOf(":");
        const iface = line.slice(0, Math.max(0, colon)).trim();
        const fields = line.slice(colon + 1).trim().split(/\s+/);
        if (iface === "" || iface === "lo" || fields.length < 9)
            continue;
        rx += Number(fields[0]) || 0;
        tx += Number(fields[8]) || 0;
    }
    return { rx: rx, tx: tx };
}

// netRates returns the per-second byte rates between two samples, or null when
// there is no previous sample. The caller keeps the previous-rx/tx bookkeeping.
function netRates(prevRx, prevTx, sample, seconds) {
    if (prevRx < 0)
        return null;
    return { rx: byteRate(prevRx, sample.rx, seconds), tx: Math.max(0, (sample.tx - prevTx) / seconds) };
}

// parseDiskSample sums the read and written bytes of whole disks in
// /proc/diskstats. Partitions, loop devices, and device-mapper volumes repeat
// bytes a whole disk already counts, so they are skipped.
function parseDiskSample(text) {
    let read = 0;
    let written = 0;
    for (const line of String(text).split("\n")) {
        const fields = line.trim().split(/\s+/);
        if (fields.length < 10 || !/^(nvme\d+n\d+|mmcblk\d+|xvd[a-z]+|[shv]d[a-z]+)$/.test(fields[2]))
            continue;
        read += (Number(fields[5]) || 0) * 512;
        written += (Number(fields[9]) || 0) * 512;
    }
    return { read: read, written: written };
}

// byteRate returns the per-second rate between two counter readings, or null
// when there is no previous reading. A counter that went backwards reads as 0.
function byteRate(previous, current, seconds) {
    return previous >= 0 ? Math.max(0, (current - previous) / seconds) : null;
}

function formatGib(bytes) {
    const gib = (Number(bytes) || 0) / (1024 * 1024 * 1024);
    return gib >= 10 ? Math.round(gib).toString() : gib.toFixed(1);
}

function formatRate(bytesPerSec) {
    const value = Number(bytesPerSec) || 0;
    if (value >= 1024 * 1024)
        return (value / (1024 * 1024)).toFixed(1) + " MB/s";
    if (value >= 1024)
        return Math.round(value / 1024) + " KB/s";
    return Math.round(value) + " B/s";
}
