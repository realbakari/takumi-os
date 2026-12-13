// The companion's face: the emblem (匠 on a tile of the accent) that lives. At rest it breathes, very slowly.
// Called, the tile widens and the glyph gives way to a wave of five bars that follows a voice: yours while it
// listens, its own while it speaks. Moods play once: a little bounce (it worked), a droop (it did not), a tilt
// (it did not understand). Plain rectangles and one glyph: drawn the same with and without a GPU. With reduced
// motion nothing moves by itself; the wave still answers the voice. See docs/voice.md.
import QtQuick
import "../Look"

Item {
    id: face
    property int size: Style.emblemCore
    property real open: 0                  // 0 the emblem, 1 the wave
    property real level: 0                 // 0..1, the voice the wave follows
    property bool breathing: false         // at rest: a slow breath
    property bool busy: false              // writing down or thinking: the bars ripple on their own, gently
    property string mood: ""
    property int moodSerial: 0
    property color tile: Theme.accent
    property color ink: Theme.background

    readonly property real wide: size * 2.6
    implicitWidth: size + (wide - size) * open
    implicitHeight: size
    width: implicitWidth; height: implicitHeight
    Behavior on open { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.spring } }

    // The voice, smoothed: up quickly, down slowly, as a level meter falls.
    property real heard: 0
    onLevelChanged: heard = level <= 0 ? 0 : Math.max(level, heard * 0.6 + level * 0.4)
    Behavior on heard { NumberAnimation { duration: Style.duration(90) } }

    // Each bar takes its own share of the voice, changing a dozen times a second, so the wave is never a
    // row of equal bars. The middle bar is the tallest, the outer ones the least.
    readonly property var reach: [0.55, 0.85, 1.0, 0.8, 0.5]
    property var jitter: [1, 1, 1, 1, 1]
    property real phase: 0
    Timer {
        interval: 80; repeat: true
        running: Style.continuousMotion && face.open > 0.05 && (face.heard > 0.02 || face.busy)
        onTriggered: {
            face.phase += 0.9;
            const j = [];
            for (let i = 0; i < 5; i++) j.push(face.busy && face.heard < 0.05 ? 0.5 + 0.5 * Math.sin(face.phase + i * 0.9)
                                                                             : 0.55 + 0.45 * Math.random());
            face.jitter = j;
        }
    }

    Item {
        id: body
        anchors.fill: parent
        transformOrigin: Item.Bottom
        transform: Translate { id: lift }

        // A breath: six seconds in and out, a few percent, only at rest.
        scale: 1
        SequentialAnimation on scale {
            running: face.breathing && face.open < 0.01 && Style.continuousMotion
            loops: Animation.Infinite
            onRunningChanged: if (!running) body.scale = 1
            NumberAnimation { to: 1.045; duration: 3000; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 3000; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.fill: parent
            radius: face.size * Style.emblemRadius
            color: face.tile
            Behavior on color { ColorAnimation { duration: Style.retint } }
        }
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -face.size * 0.02
            text: "匠"
            color: face.ink
            opacity: 1 - Math.min(1, face.open * 2)
            font.family: Style.cjkFamily
            font.pixelSize: face.size * Style.emblemGlyph
            font.weight: Font.Black
            renderType: Text.NativeRendering
        }
        Row {
            anchors.centerIn: parent
            spacing: Math.max(2, Math.round(face.size * 0.12))
            opacity: Math.max(0, face.open * 2 - 1)
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(2, Math.round(face.size * 0.13))
                    // At rest a bar is a dot; the voice raises it to most of the tile's height.
                    height: Math.max(width, face.size * 0.72 * Math.min(1, (face.busy && face.heard < 0.05 ? 0.42 : face.heard)
                                                                         * face.reach[index] * (Style.continuousMotion ? face.jitter[index] : 1) * 1.25))
                    radius: width / 2
                    color: face.ink
                    Behavior on height { NumberAnimation { duration: Style.duration(80); easing.type: Easing.OutQuad } }
                }
            }
        }
    }

    // Moods, once each time one is set.
    onMoodSerialChanged: {
        happy.stop(); sad.stop(); puzzled.stop();
        lift.y = 0; body.rotation = 0;
        if (Style.reduceMotion) return;
        if (mood === "happy") happy.start();
        else if (mood === "sad") sad.start();
        else if (mood === "puzzled") puzzled.start();
    }
    SequentialAnimation {
        id: happy
        NumberAnimation { target: lift; property: "y"; to: -face.size * 0.22; duration: 140; easing.type: Easing.OutQuad }
        NumberAnimation { target: lift; property: "y"; to: 0; duration: 420; easing.type: Easing.OutBounce }
    }
    SequentialAnimation {
        id: sad
        ParallelAnimation {
            NumberAnimation { target: lift; property: "y"; to: face.size * 0.1; duration: 360; easing.type: Easing.OutCubic }
            NumberAnimation { target: body; property: "rotation"; to: -5; duration: 360; easing.type: Easing.OutCubic }
        }
        PauseAnimation { duration: 900 }
        ParallelAnimation {
            NumberAnimation { target: lift; property: "y"; to: 0; duration: 500; easing.type: Easing.InOutSine }
            NumberAnimation { target: body; property: "rotation"; to: 0; duration: 500; easing.type: Easing.InOutSine }
        }
    }
    SequentialAnimation {
        id: puzzled
        NumberAnimation { target: body; property: "rotation"; to: 11; duration: 260; easing.type: Easing.OutBack }
        PauseAnimation { duration: 700 }
        NumberAnimation { target: body; property: "rotation"; to: 0; duration: 380; easing.type: Easing.InOutSine }
    }
}
