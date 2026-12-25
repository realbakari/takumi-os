// The login screen's first moment. The first one since the computer started opens on the start screen's picture
// (docs/boot.md): the mark, and under it the line with a light running along it, on the night. Then the mark goes
// out, the sky comes up, and the line, the one thing that moves, travels to its place on the login screen, where
// it is the field the password is typed on; the time, the date and the name follow. After a logout the night only
// fades.
// Leaving (leave(), for Restart and Shut down on the login screen and from the desktop) is the same picture
// coming back, with what is happening (`saying`, "Restarting") on the line: the night fades over the screen, the
// mark and the line come up where the splash draws them, hold a beat, and say departed(); the splash that shutting
// down shows is then the same picture. stay() lifts the night again.
import QtQuick
import "../Look"

Item {
    id: arrival
    required property Item target          // the line on the login screen that this one becomes
    property bool fromBoot: false
    property bool ready: false              // the window is on screen
    property bool backdropReady: true       // what the night uncovers has been drawn
    property bool landed: !fromBoot         // the target may show
    property real reveal: fromBoot ? 0 : 1  // the rest of the login screen
    property bool done: false
    property bool leaving: false
    property string saying: ""              // on the line while leaving: "Restarting", "Shutting down"
    readonly property alias dark: night.opacity     // for the screens beside this one (greeter.qml)
    signal departed()
    visible: !done

    // The sizes and places plymouth draws at (default/plymouth/takumi/takumi.script): the line 62% down, all else
    // measured from it, in units of u: 1 on a laptop's panel, 1.5 from 1000 lines, 2 from 1400. On a screen at least
    // 1200 pixels tall and denser than 192 dpi plymouth doubles everything itself and counts half the lines.
    property real screenHeight: Screen.height           // of the screen it is on, when the window spans several (greeter.qml)
    property real density: Screen.pixelDensity
    readonly property real dpr: Screen.devicePixelRatio
    readonly property int bootScale: screenHeight * dpr >= 1200 && density * 25.4 * dpr > 192 ? 2 : 1
    readonly property real lines: screenHeight * dpr / bootScale
    readonly property string bootSize: lines >= 1400 ? "2" : lines >= 1000 ? "15" : "1"
    readonly property real step: bootSize === "2" ? 2 : bootSize === "15" ? 1.5 : 1
    readonly property real px: bootScale / dpr          // one of plymouth's pixels here
    readonly property real u: step * px
    readonly property real lineY: Math.floor(arrival.height * 0.62)
    readonly property real lineW: 360 * u
    readonly property real lineX: Math.floor((arrival.width - lineW) / 2)
    readonly property real thick: Math.round(1.5 * step) * px

    Rectangle {
        id: night
        anchors.fill: parent
        color: Style.bootNight
    }
    // The glow is opaque, on the night's own colour (install/plymouth/glow.py), so it only shows over a whole night.
    Image {
        id: glow
        visible: arrival.fromBoot || arrival.leaving
        source: "boot-glow-" + arrival.bootSize + ".png"
        width: 480 * arrival.u; height: 120 * arrival.u
        x: Math.floor((arrival.width - width) / 2); y: Math.floor(arrival.lineY + (arrival.thick - height) / 2)
        smooth: arrival.px !== 1
    }
    Emblem {
        id: mark
        visible: arrival.fromBoot || arrival.leaving
        size: 64 * arrival.u
        glyph: 0.62
        x: Math.floor((arrival.width - size) / 2)
        y: arrival.lineY - Math.floor(180 * arrival.step) * arrival.px
        tile: Theme.withAlpha(Style.bootGlass, 0.9)
        ink: Style.bootInk
        rim: Theme.withAlpha(Style.bootInk, 0.16)
        rimWidth: Math.floor(arrival.step) * arrival.px
    }
    // The line: quiet ink with a light running along it, and over it the colour of the field it becomes.
    Item {
        id: line
        visible: arrival.fromBoot || arrival.leaving
        x: arrival.lineX; y: arrival.lineY
        width: arrival.lineW; height: arrival.thick
        property real lit: 0
        FadedLine { anchors.fill: parent; hue: Style.bootInk; strength: 0.22 * (1 - line.lit) }
        FadedLine { anchors.fill: parent; hue: Theme.accent; strength: line.lit; visible: strength > 0 }
        Rectangle {
            id: light
            property real run: 0
            readonly property real eased: run * run * (3 - 2 * run)
            width: 120 * arrival.u; height: parent.height
            x: (line.width - width) * eased
            opacity: Math.sin(run * Math.PI) * (1 - line.lit)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.withAlpha(Style.bootAccent, 0) }
                GradientStop { position: 0.5; color: Style.bootAccent }
                GradientStop { position: 1; color: Theme.withAlpha(Style.bootAccent, 0) }
            }
            // Every three seconds, as plymouth runs it: 2.4 running, then 0.6 at rest. Held still with reduced
            // motion: a light resting at the middle.
            SequentialAnimation on run {
                running: line.visible && line.opacity > 0 && line.lit === 0 && Style.continuousMotion
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 1; duration: 2400 }
                PauseAnimation { duration: 600 }
            }
            Component.onCompleted: if (!Style.continuousMotion) run = 0.5
        }
    }
    Text {
        id: word
        visible: arrival.leaving && arrival.saying !== ""
        text: arrival.saying
        x: 0; width: arrival.width
        y: Math.round(arrival.lineY - 22 * arrival.u - height / 2)
        horizontalAlignment: Text.AlignHCenter
        color: Style.bootInk
        opacity: 0.72 * line.opacity
        font.family: "Inter"
        font.pixelSize: 16 * arrival.u
    }

    property real toX: 0
    property real toY: 0
    property real toW: 0
    property real toH: 1
    property bool started: false
    property bool timedOut: false
    // The line follows the splash's place while it is not travelling: a binding, so a window whose size settles
    // after the picture starts (a layer surface's first configure, a fractional scale) never strands it.
    function seatLine() {
        if (leaving || !rise.running) {
            line.x = Qt.binding(() => arrival.lineX);
            line.y = Qt.binding(() => arrival.lineY);
            line.width = Qt.binding(() => arrival.lineW);
            line.height = Qt.binding(() => arrival.thick);
        }
    }
    function go() {
        if (started || !ready || width <= 0 || height <= 0) return;
        started = true;
        patience.stop();
        fromBoot ? beat.start() : fade.start();
    }
    function tryGo() {
        seatLine();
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
        interval: Style.duration(260)       // the splash holds a moment, so the change reads as the start
        onTriggered: {
            if (arrival.width <= 0 || arrival.height <= 0 || !arrival.target || arrival.target.width <= 0) { beat.restart(); return; }
            // Where it is and how large, as drawn here: the face may be drawn smaller than it is laid out (LockFace.fit).
            const p = arrival.target.mapToItem(arrival, 0, 0), q = arrival.target.mapToItem(arrival, arrival.target.width, arrival.target.height);
            arrival.toX = p.x; arrival.toY = p.y; arrival.toW = q.x - p.x; arrival.toH = q.y - p.y;
            rise.start();
        }
    }

    SequentialAnimation {
        id: rise
        ParallelAnimation {
            NumberAnimation { target: mark; property: "opacity"; to: 0; duration: Style.gentle(240); easing.type: Easing.OutCubic }
            NumberAnimation { target: glow; property: "opacity"; to: 0; duration: Style.gentle(160) }
            NumberAnimation { target: line; property: "x"; to: arrival.toX; duration: Style.arrive; easing.type: Easing.InOutCubic }
            NumberAnimation { target: line; property: "y"; to: arrival.toY; duration: Style.arrive; easing.type: Easing.InOutCubic }
            NumberAnimation { target: line; property: "width"; to: arrival.toW; duration: Style.arrive; easing.type: Easing.InOutCubic }
            NumberAnimation { target: line; property: "height"; to: arrival.toH; duration: Style.arrive; easing.type: Easing.InOutCubic }
            NumberAnimation { target: line; property: "lit"; to: 1; duration: Style.gentle(480) }
            SequentialAnimation {
                PauseAnimation { duration: 160 }        // the glow is out first: it is made for a whole night
                NumberAnimation { target: night; property: "opacity"; to: 0; duration: Style.gentle(660); easing.type: Easing.OutCubic }
            }
            // The time and the name come once the line has passed the place of the word that will stand on it.
            SequentialAnimation {
                PauseAnimation { duration: Style.duration(660) }
                NumberAnimation { target: arrival; property: "reveal"; to: 1; duration: Style.gentle(340); easing.type: Easing.OutCubic }
            }
        }
        ScriptAction { script: { arrival.landed = true; arrival.done = true; } }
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
        seatLine();
        line.lit = 0;
        night.opacity = 0; line.opacity = 0; mark.opacity = 0; glow.opacity = 0;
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
            NumberAnimation { target: night; property: "opacity"; to: 1; duration: Style.gentle(360); easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: Style.gentle(160) }
                ParallelAnimation {
                    NumberAnimation { target: mark; property: "opacity"; to: 1; duration: Style.gentle(260); easing.type: Easing.OutCubic }
                    NumberAnimation { target: line; property: "opacity"; to: 1; duration: Style.gentle(260); easing.type: Easing.OutCubic }
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: Style.gentle(360) }
                NumberAnimation { target: glow; property: "opacity"; to: 1; duration: Style.gentle(300) }
            }
        }
        PauseAnimation { duration: 500 }       // the beat the picture holds: not motion, so kept with Reduce Motion
        ScriptAction { script: arrival.departed() }
    }
    SequentialAnimation {
        id: lift
        ParallelAnimation {
            NumberAnimation { target: glow; property: "opacity"; to: 0; duration: Style.gentle(100) }
            NumberAnimation { target: mark; property: "opacity"; to: 0; duration: Style.gentle(200) }
            NumberAnimation { target: line; property: "opacity"; to: 0; duration: Style.gentle(200) }
            SequentialAnimation {
                PauseAnimation { duration: Style.gentle(100) }
                NumberAnimation { target: night; property: "opacity"; to: 0; duration: Style.gentle(260); easing.type: Easing.OutCubic }
            }
        }
        ScriptAction { script: { arrival.leaving = false; arrival.done = true; } }
    }
}
