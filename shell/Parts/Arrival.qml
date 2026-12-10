// The login screen's first moment. The first one since the computer started opens on the boot splash's
// picture (docs/boot.md), the horizon: the tile on the night, a hairline across the screen with a faint glow
// of the accent under it and a light running along it; then the horizon goes out, the tile rises onto the
// emblem above the clock as the sky comes up behind it, and the time, the date and the field follow.
// After a logout the night only fades.
// Leaving (leave(), for Restart and Shut down on the login screen and from the desktop) is the same picture
// coming back, with what is happening (`saying`, "Restarting") under the horizon: the night fades over the
// screen with the tile and the horizon where the splash draws them, holds a beat, and says departed(); the
// splash that shutting down shows is then the same picture. stay() lifts the night again.
import QtQuick
import "../Look"

Item {
    id: arrival
    required property Item target          // the emblem the tile lands on
    property bool fromBoot: false
    property bool ready: false              // the window is on screen
    property bool backdropReady: true       // what the night uncovers has been drawn
    property bool landed: !fromBoot         // the target may show
    property real reveal: fromBoot ? 0 : 1  // the rest of the login screen
    property bool done: false
    property bool leaving: false
    property string saying: ""              // under the horizon while leaving: "Restarting", "Shutting down"
    signal departed()
    visible: !done

    // Where plymouth draws the splash: the 112-pixel watermark (a 96-pixel tile in it) centred across and
    // 40% of the way down, the horizon 62% down, one pixel tall across the screen, its glow 70% as wide and
    // 30% as tall under it, and the 200-pixel light on it; twice the size on a screen at least 1200 pixels
    // tall and denser than 192 dpi.
    readonly property real dpr: Screen.devicePixelRatio
    readonly property int bootScale: Screen.height * dpr >= 1200 && Screen.pixelDensity * 25.4 * dpr > 192 ? 2 : 1
    readonly property real u: bootScale / dpr
    readonly property real splashX: (arrival.width - 112 * arrival.u) / 2 + 8 * arrival.u
    readonly property real splashY: (arrival.height - 112 * arrival.u) * 0.4 + 8 * arrival.u
    readonly property real horizonY: Math.floor(arrival.height * 0.62)

    // The night, a shade lighter towards the bottom, as plymouth's background is.
    Rectangle {
        id: night
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Style.bootNight }
            GradientStop { position: 1; color: Style.bootNightLow }
        }
    }
    Item {
        id: line                                // the horizon, its glow, its light and the word under it
        anchors.fill: parent
        visible: arrival.fromBoot || arrival.leaving
        Image {
            source: "boot-glow.png"
            x: Math.floor(arrival.width * 0.15); y: arrival.horizonY + Math.round(arrival.u)
            width: Math.floor(arrival.width * 0.7); height: Math.floor(arrival.height * 0.3)
            smooth: true
        }
        Rectangle {
            id: horizonLine
            y: arrival.horizonY; width: arrival.width; height: Math.max(1, Math.round(arrival.u))
            color: Style.bootLine
        }
        Rectangle {
            id: light
            property real run: 0
            y: arrival.horizonY; width: 200 * arrival.u; height: horizonLine.height
            x: -width + (arrival.width + width) * run
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#005ad7ff" }
                GradientStop { position: 0.5; color: Style.bootAccent }
                GradientStop { position: 1; color: "#005ad7ff" }
            }
            // Every three seconds, as plymouth runs it: 2.4 running, then 0.6 at rest. Held still with reduced
            // motion: a light resting at the middle.
            SequentialAnimation on run {
                running: line.visible && line.opacity > 0 && Style.continuousMotion
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 1; duration: 2400; easing.type: Easing.InOutSine }
                PauseAnimation { duration: 600 }
            }
            Component.onCompleted: if (!Style.continuousMotion) run = 0.5
        }
        Text {
            visible: arrival.leaving && arrival.saying !== ""
            text: arrival.saying
            y: arrival.horizonY + 18 * arrival.u
            width: arrival.width
            horizontalAlignment: Text.AlignHCenter
            color: Style.bootInk
            opacity: 0.6
            font.family: "Inter"
            font.pixelSize: 16 * arrival.u
        }
    }
    Emblem {
        id: flyer
        visible: arrival.fromBoot || arrival.leaving
        size: Math.round(96 * arrival.u)
        x: arrival.splashX
        y: arrival.splashY
        transformOrigin: Item.TopLeft
        tile: Style.bootAccent
        ink: Style.bootNight
        retint: Style.arrive
    }

    property real toX: 0
    property real toY: 0
    property real toScale: 1
    property bool started: false
    property bool timedOut: false
    // The tile follows the splash's place while it is not rising: a binding, so a window whose size settles
    // after the picture starts (a layer surface's first configure, a fractional scale) never strands it.
    function seatFlyer() {
        if (leaving || !rise.running) {
            flyer.x = Qt.binding(() => arrival.splashX);
            flyer.y = Qt.binding(() => arrival.splashY);
        }
    }
    function go() {
        if (started || !ready || width <= 0 || height <= 0) return;
        started = true;
        patience.stop();
        fromBoot ? beat.start() : fade.start();
    }
    function tryGo() {
        seatFlyer();
        if (started || !ready || width <= 0 || height <= 0) return;
        if (backdropReady || timedOut) go();
        else if (!patience.running) patience.start();
    }
    onReadyChanged: tryGo()
    onBackdropReadyChanged: tryGo()
    onWidthChanged: tryGo()
    onHeightChanged: tryGo()
    Timer { id: patience; interval: 2000; onTriggered: { arrival.timedOut = true; arrival.go(); } }   // a slow sky does not hold the login
    Timer {
        id: beat
        interval: Style.duration(260)       // the splash holds a moment, so the rise reads as the start
        onTriggered: {
            if (arrival.width <= 0 || arrival.height <= 0 || !arrival.target || arrival.target.width <= 0) { beat.restart(); return; }
            const p = arrival.target.mapToItem(arrival, 0, 0);
            // Its width as drawn here: the face may be drawn smaller than it is laid out (LockFace.fit).
            const q = arrival.target.mapToItem(arrival, arrival.target.width, 0);
            arrival.toX = p.x; arrival.toY = p.y; arrival.toScale = (q.x - p.x) / flyer.width;
            // The tile takes the colours of the emblem it lands on (the login screen's is quiet glass).
            flyer.tile = arrival.target.tile ?? Theme.accent; flyer.ink = arrival.target.ink ?? Theme.background;
            rise.start();
        }
    }

    SequentialAnimation {
        id: rise
        ParallelAnimation {
            NumberAnimation { target: line; property: "opacity"; to: 0; duration: Style.gentle(180) }
            NumberAnimation { target: flyer; property: "x"; to: arrival.toX; duration: Style.arrive; easing.type: Easing.InOutCubic }
            NumberAnimation { target: flyer; property: "y"; to: arrival.toY; duration: Style.arrive; easing.type: Easing.InOutCubic }
            NumberAnimation { target: flyer; property: "scale"; to: arrival.toScale; duration: Style.arrive; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                PauseAnimation { duration: Style.duration(160) }
                NumberAnimation { target: night; property: "opacity"; to: 0; duration: Style.gentle(700); easing.type: Easing.OutCubic }
            }
            // The time and the field come once the tile has cleared them.
            SequentialAnimation {
                PauseAnimation { duration: Style.duration(560) }
                NumberAnimation { target: arrival; property: "reveal"; to: 1; duration: Style.gentle(480); easing.type: Easing.OutCubic }
            }
        }
        ScriptAction { script: arrival.landed = true }
        NumberAnimation { target: flyer; property: "opacity"; to: 0; duration: Style.fade }
        ScriptAction { script: arrival.done = true }
    }
    SequentialAnimation {
        id: fade
        PauseAnimation { duration: Style.duration(80) }
        NumberAnimation { target: night; property: "opacity"; to: 0; duration: Style.gentle(420); easing.type: Easing.OutCubic }
        ScriptAction { script: arrival.done = true }
    }

    function leave() {
        if (leaving) return;
        rise.stop(); fade.stop(); beat.stop(); patience.stop(); lift.stop();
        leaving = true;
        seatFlyer();
        flyer.scale = 1;
        flyer.retint = 0; flyer.tile = Style.bootAccent; flyer.ink = Style.bootNight;
        night.opacity = 0; line.opacity = 0; flyer.opacity = 0;
        done = false;
        goodbye.restart();
    }
    function stay() {
        if (!leaving) return;
        goodbye.stop();
        landed = true; reveal = 1;
        lift.restart();
    }
    // Only opacity changes, so Reduce Motion keeps all of it.
    SequentialAnimation {
        id: goodbye
        ParallelAnimation {
            NumberAnimation { target: night; property: "opacity"; to: 1; duration: Style.gentle(420); easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: Style.gentle(160) }
                ParallelAnimation {
                    NumberAnimation { target: flyer; property: "opacity"; to: 1; duration: Style.gentle(260); easing.type: Easing.OutCubic }
                    NumberAnimation { target: line; property: "opacity"; to: 1; duration: Style.gentle(260); easing.type: Easing.OutCubic }
                }
            }
        }
        PauseAnimation { duration: 600 }       // the beat the emblem holds: not motion, so kept with Reduce Motion
        ScriptAction { script: arrival.departed() }
    }
    SequentialAnimation {
        id: lift
        ParallelAnimation {
            NumberAnimation { target: night; property: "opacity"; to: 0; duration: Style.gentle(333); easing.type: Easing.OutCubic }
            NumberAnimation { target: flyer; property: "opacity"; to: 0; duration: Style.gentle(200) }
            NumberAnimation { target: line; property: "opacity"; to: 0; duration: Style.gentle(200) }
        }
        ScriptAction { script: { arrival.leaving = false; arrival.done = true; } }
    }
}
