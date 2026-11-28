.pragma library
// The day's arc in Today (shell/Core/Today.qml): where a minute of the day sits on the sun's path. Plain
// JavaScript, so test/logic.js runs the same code under node.

// m: minutes after midnight. up: when dawn starts, the sun leaves the horizon. down: when night starts, it
// meets the horizon again. w, h: the arc's size; the horizon is at 60% of h. gap: the room kept above the
// highest point and below the lowest. The path rises from up to down and sinks through the night, each
// half a sine wave, so the top is halfway from dawn to night and the bottom halfway through the night.
function at(m, up, down, w, h, gap) {
    const horizon = h * 0.6, rise = horizon - gap, sink = h - horizon - gap;
    const day = Math.max(1, down - up), night = 1440 - day;
    const y = m >= up && m < down ? horizon - rise * Math.sin(Math.PI * (m - up) / day)
                                  : horizon + sink * Math.sin(Math.PI * (((m - down) + 1440) % 1440) / night);
    return { x: w * m / 1440, y: y };
}

if (typeof module !== "undefined") module.exports = { at: at };
