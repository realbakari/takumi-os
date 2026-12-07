.pragma library
// Capture Studio's own stroke marks, on the shell's 24 grid and drawn at its 1.6 stroke by Mark.qml, for the verbs
// the shell's set (Look/Icons.js) has no mark for. Takumi's own simple geometry: rectangles, arcs and lines.
var paths = {
    copy:    "M9.5 8.5h9a1.5 1.5 0 0 1 1.5 1.5v9a1.5 1.5 0 0 1 -1.5 1.5h-9a1.5 1.5 0 0 1 -1.5 -1.5v-9a1.5 1.5 0 0 1 1.5 -1.5Z M16 8.5V5.5a1.5 1.5 0 0 0 -1.5 -1.5h-9a1.5 1.5 0 0 0 -1.5 1.5v9a1.5 1.5 0 0 0 1.5 1.5H8",
    trash:   "M4 6.5h16 M9.5 6.5V4.5h5v2 M6 6.5l1 12.5a1.8 1.8 0 0 0 1.8 1.5h6.4a1.8 1.8 0 0 0 1.8 -1.5l1 -12.5 M10 10.5v6 M14 10.5v6",
    blur:    "M12 3a9 9 0 1 0 0 18 M12 3v18 M15 5.5h2v2h-2Z M15 11h2v2h-2Z M15 16.5h2v2h-2Z M18.5 8.25h1.5v1.5h-1.5Z M18.5 13.75h1.5v1.5h-1.5Z",
    area:    "M4 9V5.5A1.5 1.5 0 0 1 5.5 4H9 M15 4h3.5A1.5 1.5 0 0 1 20 5.5V9 M20 15v3.5a1.5 1.5 0 0 1 -1.5 1.5H15 M9 20H5.5A1.5 1.5 0 0 1 4 18.5V15",
    window:  "M5.5 4.5h13a2 2 0 0 1 2 2v11a2 2 0 0 1 -2 2h-13a2 2 0 0 1 -2 -2v-11a2 2 0 0 1 2 -2Z M3.5 9h17",
    record:  "M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0 M8.5 12a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0",
    trim:    "M3.5 6.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0 M3.5 17.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0 M8 8L20 18 M8 16L20 6",
    smaller: "M4 14h6v6 M10 14l-6 6 M20 10h-6V4 M14 10l6 -6"
};
