.pragma library

// A rescan may invalidate a choice. Only the first scan may suggest a disk.
function afterScan(first, previous, mode, disks) {
    if (first) {
        const usable = disks.filter(d => d.ok && d.identity);
        return (usable.find(d => d.kind !== "usb") || usable[0])?.path || "";
    }
    const current = previous && disks.find(d => d.path === previous.path);
    if (!current || !current.ok || !current.identity || current.identity !== previous.identity) return "";
    return mode === "beside" && !current.beside ? "" : current.path;
}

function confirmation(disk, mode) {
    if (!disk || !disk.ok || !disk.identity || (mode === "beside" && !disk.beside)) return "";
    return JSON.stringify([disk.path, disk.identity, mode]);
}

if (typeof module !== "undefined") module.exports = { afterScan, confirmation };
