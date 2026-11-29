.pragma library
// Is Super+Space held? (shell/Sources/Companion.qml, docs/voice.md) niri runs a key's action when it goes down and
// repeats it while it is held: the first time 280 ms later, then every 25 ms. Nothing comes when it goes up. So
// each press of the key is judged by the one before it. Plain JavaScript, so test/companion runs the same code
// under node.
//
// state: { pressAt, lastKey, letGo, repeats }: when the press that opened the Palette came, when the last one
// came, whether a key went up (or another was typed) since, and the repeats counted while the Palette is open.
// open: the Palette is open. listening: the Core already listens to the held key.
// Returns { action, state }. action: "open" (a new press: open the Palette, as a tap always has), "wait" (one
// repeat: the next decides), "listen" (held: listen), "keep" (still held while listening), "close" (a new press
// while it is open).
var gapMax = 700;     // ms between two presses of a held key: a computer drawing without a GPU runs niri's repeats late
var holdMax = 4000;   // ms after the first press that repeats still count as holding it

function press(state, now, open, listening) {
    var gap = now - state.lastKey;
    var next = { pressAt: state.pressAt, lastKey: now, letGo: state.letGo, repeats: state.repeats };
    if (listening) return { action: "keep", state: next };
    var held = !state.letGo && gap < gapMax && now - state.pressAt < holdMax;
    if (held && (state.repeats >= 1 || !open)) return { action: "listen", state: next };
    if (held) { next.repeats = state.repeats + 1; return { action: "wait", state: next }; }
    if (!open) { next.pressAt = now; next.repeats = 0; next.letGo = false; return { action: "open", state: next }; }
    return { action: "close", state: next };
}

function fresh() { return { pressAt: 0, lastKey: 0, letGo: true, repeats: 0 }; }

if (typeof module !== "undefined") module.exports = { press: press, fresh: fresh, gapMax: gapMax, holdMax: holdMax };
