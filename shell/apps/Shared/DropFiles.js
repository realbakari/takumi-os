// A remote authority is never a local path. Skip individual malformed drops
// so they cannot block the rest or turn into extra paths in line-based jobs.
function paths(urls) {
    const files = [];
    for (const url of urls ?? []) {
        const match = /^file:\/\/(?:localhost)?(\/[^?#]*)$/i.exec(String(url));
        if (!match) continue;
        let path;
        try { path = decodeURIComponent(match[1]); } catch (e) { continue; }
        if (!/[\0\r\n]/.test(path)) files.push(path);
    }
    return files;
}
