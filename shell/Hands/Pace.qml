// The time an act is shown before it happens (docs/hands.md, "What it shows you"), as a line fills with it: at a thing
// (Hands/Line.qml), under what is being written (Hands/Drawing.qml) and under words in the Core (Core/HandsFace.qml).
// The engine says since when and for how long; this only tells how much of that is over, and when what stood for it may go.
import QtQuick
import "../Look"

QtObject {
    id: pace

    property string now: "reach"            // reach, hold, teach, stay, act, done, missed, left, failed
    property real at: 0                     // since when, by the clock, and for how long
    property int ms: 0
    property bool lasts: false              // it stays for as long as the act takes, not only until it begins
    readonly property bool stands: ["hold", "teach", "stay"].includes(now)    // nothing runs out: it comes, and waits
    readonly property int standing: 460     // the time one of those takes to stand
    readonly property int whole: all()
    function all() { return ["hold", "teach", "stay"].includes(now) ? standing : Math.max(1, ms); }

    // How much of it is over: all of it once the act runs, and as far as it had come when it let go. With Reduce Motion it
    // goes in quarters, so the time is still told.
    property real clock: 0
    readonly property bool full: now === "act" || now === "done" || now === "failed"
    readonly property real share: full ? 1 : Style.reduceMotion ? (stands ? 1 : Math.floor(4 * clock / whole) / 4) : Math.min(1, clock / whole)

    // Once done it is whole for a moment, then gone; gone at once when what it was at is no longer there.
    property bool over: false
    property Timer leave: Timer { interval: 120; onTriggered: pace.over = true }
    property NumberAnimation run: NumberAnimation { target: pace; property: "clock" }

    onNowChanged: begin()
    onAtChanged: begin()
    onMsChanged: begin()
    Component.onCompleted: begin()
    function begin() {
        run.stop();
        if (now === "missed") { leave.stop(); over = true; return; }
        if (now === "done" || now === "act" && !lasts) { if (!over) leave.restart(); return; }
        leave.stop();
        over = false;
        if (["act", "failed", "left"].includes(now)) return;
        // Reckoned here and not taken from `whole`: when an act and its time change together, that has not followed yet.
        const time = all(), gone = Math.max(0, Date.now() - at);
        clock = Math.min(time, gone);
        if (gone >= time) return;
        run.from = gone; run.to = time; run.duration = time - gone;
        run.start();
    }
}
