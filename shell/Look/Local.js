// Escape each path component once. A literal #, ? or % is part of a file's
// name, even when Qt appends a revision query to the resulting URL.
function fileUrl(path) {
    return path ? "file://" + String(path).split("/").map(encodeURIComponent).join("/") : "";
}
