// Keep focus and navigation synchronous. A panel visited again within a
// few seconds can paint its last reading while the pointer passes through.
// Only defer passive reads. An explicit action or device change stays live.
import QtQuick

Timer {
    required property bool active
    property double lastRead: 0
    signal requested()

    onActiveChanged: {
        if (!active) { stop(); return; }
        const age = Date.now() - lastRead;
        interval = age >= 0 && age < 15000 ? 160 : 0;
        restart();
    }
    onTriggered: {
        if (!active) return;
        lastRead = Date.now();
        requested();
    }
}
