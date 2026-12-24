// Keep focus and navigation synchronous. A panel visited again within a
// few seconds can paint its last reading while the pointer passes through.
// Only defer passive reads. An explicit action or device change stays live.
import QtQuick

Timer {
    required property bool active
    property double lastRead: 0
    property double lastVisit: 0
    signal requested()

    onActiveChanged: {
        if (!active) { stop(); return; }
        // Keep a fast rotation from starting all its probes on the
        // same lap when the original readings turn fifteen seconds old.
        const now = Date.now();
        const age = now - lastRead, gap = now - lastVisit;
        const passing = gap >= 0 && gap < 3000;
        interval = lastRead && age >= 0 && (age < 15000 || passing) ? 160 : 0;
        lastVisit = now;
        restart();
    }
    onTriggered: {
        if (!active) return;
        lastRead = Date.now();
        requested();
    }
}
