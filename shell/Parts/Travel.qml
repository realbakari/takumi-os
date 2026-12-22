// What moves a page taller than its room: the wheel, two fingers on the touchpad, or one finger on the screen. It
// lies under what the page holds, so a list inside the page takes its own wheel first, and it says where to
// (moved); the page keeps its place itself. Under a finger the page follows, then runs on a little and slows, as fast
// as it was let go; it stops at its ends, and at once under the next touch. With Reduce Motion it stops with the
// finger. A press on something inside still lands: only a finger that travels takes it over.
import QtQuick
import "../Look"

Item {
    id: travel
    property real at: 0              // how far down the page is
    property real room: 0            // and how far down it goes
    signal moved(real to)
    readonly property int coast: 1200        // how long a page let go keeps moving, at most
    readonly property int rested: 80         // a finger that lay still this long before it left lets nothing go
    anchors.fill: parent
    z: -1
    function go(to) {
        const next = Math.max(0, Math.min(room, to));
        if (next !== at) moved(next);
        return next === to;
    }
    onRoomChanged: if (at > room) run.stop()

    WheelHandler {
        enabled: travel.room > 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            run.stop();
            travel.go(travel.at - (event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2));
        }
    }
    DragHandler {
        id: finger
        property real from: 0
        property real speed: 0
        property double last: 0
        enabled: travel.room > 0
        acceptedDevices: PointerDevice.TouchScreen
        target: null
        xAxis.enabled: false
        // A finger that lands watches first (a passive grab): that alone stops a page still running on
        onGrabChanged: (change, point) => { if (change === PointerDevice.GrabPassive) run.stop(); }
        onActiveChanged: {
            if (active) { from = travel.at; speed = 0; return; }
            if (Style.reduceMotion || Math.abs(speed) < 60 || Date.now() - last > travel.rested) return;
            // Slowing evenly from the finger's own speed: three times the way over the time is where this curve starts
            run.from = travel.at; run.to = travel.at - speed * travel.coast / 3000;
            run.restart();
        }
        onActiveTranslationChanged: {
            if (!active) return;
            speed = centroid.velocity.y; last = Date.now();
            travel.go(from - activeTranslation.y);
        }
    }
    property real place: 0
    onPlaceChanged: if (run.running && !go(place)) run.stop()
    onAtChanged: if (run.running && Math.abs(at - Math.max(0, Math.min(room, place))) > 1) run.stop()   // the page went elsewhere
    NumberAnimation { id: run; target: travel; property: "place"; duration: travel.coast; easing.type: Easing.OutCubic }
}
