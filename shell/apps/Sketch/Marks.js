.pragma library
// Sketch's own stroke marks, on the shell's 24 grid and drawn at its 1.6 stroke by Mark.qml, for the tools and verbs
// the shell's set (Look/Icons.js) has no mark for. Takumi's own simple geometry.
var paths = {
    pen:       "M4.5 19.5l1-4.2L15.8 5a2 2 0 0 1 2.8 0l.4.4a2 2 0 0 1 0 2.8L8.7 18.5Z M14 6.8l3.2 3.2",
    marker:    "M4 20h7 M7.5 16.5l-1.8-1.8l8.6-8.6a1.8 1.8 0 0 1 2.5 0l1.1 1.1a1.8 1.8 0 0 1 0 2.5l-8.6 8.6Z M5.7 14.7L4.5 17.6l2.8-1.2",
    eraser:    "M9 20h11 M5 14.6l8.5-8.5a2 2 0 0 1 2.8 0l3 3a2 2 0 0 1 0 2.8L12.6 18.6a3 3 0 0 1 -2.1 .9H9.2a2 2 0 0 1 -1.4 -.6L5 16.4a1.3 1.3 0 0 1 0 -1.8Z M9.2 10.4l5 5",
    shapes:    "M4 11.5h7.5V19H4Z M16.5 11a3.5 3.5 0 1 0 0 -7a3.5 3.5 0 1 0 0 7Z M14 20l6 -6",
    undo:      "M9 14L4.5 9.5L9 5 M4.5 9.5h10a5 5 0 0 1 0 10H11",
    redo:      "M15 14l4.5 -4.5L15 5 M19.5 9.5h-10a5 5 0 0 0 0 10H13",
    plus:      "M12 5v14 M5 12h14",
    copy:      "M9.5 8.5h9a1.5 1.5 0 0 1 1.5 1.5v9a1.5 1.5 0 0 1 -1.5 1.5h-9a1.5 1.5 0 0 1 -1.5 -1.5v-9a1.5 1.5 0 0 1 1.5 -1.5Z M16 8.5V5.5a1.5 1.5 0 0 0 -1.5 -1.5h-9a1.5 1.5 0 0 0 -1.5 1.5v9a1.5 1.5 0 0 0 1.5 1.5H8",
    intoPdf:   "M7.5 3.5h6.5l4.5 4.5v11a1.5 1.5 0 0 1 -1.5 1.5h-9.5a1.5 1.5 0 0 1 -1.5 -1.5V5a1.5 1.5 0 0 1 1.5 -1.5Z M13.5 3.5V8.5h5 M8.5 16.5c1.2 -2 2.2 -2.2 2.8 -1s1.6 1.2 2.6 -.4",
    signature: "M3.5 19.5h17 M4.5 15.5c1.8 -5.5 3.8 -9 5.2 -8s-1.5 6.5 .3 7c1.6 .4 2.6 -3.5 3.8 -3.4s.6 2.6 2 2.6s2.2 -1.4 3.2 -2.2",
    chevronDown: "M7 10l5 5l5 -5"
};
