.pragma library
// A sound device's short name, for the narrow places that show it: Quick settings' sound level and the Sound
// deck's rows. lib/audio.sh gives each output and input a plain name ("Speakers", "HDMI 2", "Bluetooth: Sony
// WH-1000XM4", or a card's own description when its route says nothing); this keeps what tells one device
// from another and drops what every device says: "Bluetooth: " (its glyph says that), the driver's words
// ("Analog Stereo", "High Definition Audio Controller"), the maker's corporate words. A long name that ends
// in what the device is ("MacBook Pro Speakers") becomes that ("Speakers"), in English: whoever shows it says it through
// Words. test/sound runs it under node.

var KINDS = ["Speakers", "Speaker", "Headphones", "Headset", "Earbuds", "Microphone", "Line out", "Line in"];
var NOISE = [/\b(analog|digital) (stereo|surround \S+|mono)\b/gi, /\(IEC958\)/gi, /\bhigh definition audio( controller)?\b/gi,
             /\bbuilt-in audio\b/gi, /\baudio( controller| device| adapter)?\b/gi, /\b(corporation|corp\.?|inc\.?|co\.,? ltd\.?|ltd\.?|gmbh)\b/gi,
             /\bfamily\b/gi, /\[[^\]]*\]/g, /\([^)]*\)/g];
var ROOM = 12;   // characters that fit the level's name column at the default text size

function shortName(plain, dir) {
    var s = String(plain === undefined || plain === null ? "" : plain).replace(/^Bluetooth:\s*/, "").trim();
    if (s.length <= ROOM) return s;
    var t = s;
    for (var i = 0; i < NOISE.length; i++) t = t.replace(NOISE[i], " ");
    t = t.replace(/\s+/g, " ").replace(/^[\s\-·,]+|[\s\-·,]+$/g, "");
    if (t === "") return dir === "in" ? "Built-in microphone" : "Speakers";
    if (t.length <= ROOM) return t;
    for (var k = 0; k < KINDS.length; k++) {
        var kind = KINDS[k];
        if (t.toLowerCase().endsWith(" " + kind.toLowerCase())) return kind;
    }
    return t;
}

if (typeof module !== "undefined") module.exports = { shortName: shortName };
