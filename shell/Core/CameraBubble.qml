// The camera as a round bubble in a corner of what is being recorded (takumi screen record --camera). One
// window on the overlay layer, as big as the screen it is on, clear, and taking input only on the bubble, so the
// windows under it keep their clicks. Drag the bubble anywhere inside the recorded area; the wheel over it, or
// + and -, makes it bigger or smaller; Esc hides it and lets the camera go. shell.qml starts and stops it over
// IPC (qs -c takumi ipc call camera place <x> <y> <width> <height> | hide), the area in the layout's coordinates,
// as slurp and niri give it.
//
// Recording yourself (takumi video camera) uses the same window: the camera shows as a wide picture with rounded
// corners in the bottom right of the screen in front, as a mirror shows you, while Qt Multimedia records what the
// camera sees, and the microphone, into a file (record, finish and progress over the same IPC target). Esc there
// stops the recording, the way the Core's red mark does. See docs/capture.md.
import QtQuick
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"

PanelWindow {
    id: bubble
    property bool shown: false
    property rect area: Qt.rect(0, 0, 0, 0)    // what is recorded, in this screen's own coordinates
    property real diameter: Style.space(160)   // the bubble across; recording yourself, the picture's width
    readonly property real smallest: Style.space(88)
    readonly property real largest: Math.max(smallest, Math.min(area.width, area.height) * (filming ? 0.9 : 0.6))
    // Recording yourself: what the recording is doing, as progress() says it: idle, recording, saving, saved, failed.
    property bool filming: false
    property string film: "idle"
    property bool withMic: true
    readonly property real faceWidth: diameter
    readonly property real faceHeight: filming ? Math.round(diameter * 9 / 16) : diameter
    readonly property real faceRadius: filming ? Style.tileRadius : diameter / 2

    // The area in the layout: the bubble goes to the screen holding its middle, in its bottom right corner.
    function showIn(x, y, w, h) {
        const cx = x + w / 2, cy = y + h / 2;
        const s = Quickshell.screens.find(o => cx >= o.x && cx < o.x + o.width && cy >= o.y && cy < o.y + o.height) ?? Quickshell.screens[0];
        if (!s) return;
        screen = s;
        area = Qt.rect(x - s.x, y - s.y, w, h);
        diameter = filming ? Math.max(smallest, Math.min(Style.space(420), Math.round(w * 0.3)))
                           : Math.max(smallest, Math.min(Style.space(240), Math.round(Math.min(w, h) * 0.24)));
        face.x = area.x + area.width - faceWidth - Style.space(24);
        face.y = area.y + area.height - faceHeight - Style.space(24);
        keepInside();
        shown = true;
    }
    function hide() { if (!filming) shown = false; }
    function keepInside() {
        face.x = Math.max(area.x, Math.min(face.x, area.x + area.width - faceWidth));
        face.y = Math.max(area.y, Math.min(face.y, area.y + area.height - faceHeight));
    }
    // Bigger or smaller about its middle.
    function grow(by) {
        const d = Math.max(smallest, Math.min(largest, diameter + by));
        const w = faceWidth, h = faceHeight;
        diameter = d;
        face.x -= (faceWidth - w) / 2;
        face.y -= (faceHeight - h) / 2;
        keepInside();
    }

    // Recording yourself into <path> (a local file), seen on the screen holding that area. False while another
    // recording of the camera runs.
    function filmIn(x, y, w, h, path, mic) {
        if (film === "recording" || film === "saving") return false;
        filming = true;
        withMic = mic;
        pickFormat();
        recorder.outputLocation = "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F");
        film = "recording";
        showIn(x, y, w, h);
        rolling.restart();
        return true;
    }
    // Stop recording; the file is whole once progress() says saved.
    function finishFilm() {
        rolling.stop();
        if (film !== "recording") return film;
        film = "saving";
        if (recorder.recorderState === MediaRecorder.StoppedState) filmEnded("saved");
        else recorder.stop();
        return film;
    }
    function filmEnded(how) {
        film = how;
        filming = false;
        shown = false;
    }
    // The camera's first pictures, then the recording.
    Timer { id: rolling; interval: 700; onTriggered: if (bubble.film === "recording") recorder.record() }
    // A picture just big enough for the bubble, at the camera's steadiest rate: less work for the camera and
    // for the shell than its largest picture. Recording yourself: 720 lines (or the nearest above, else the
    // largest), at 24 pictures a second or more where the camera can.
    function pickFormat() {
        let best = null;
        const least = filming ? 720 : 360;
        for (const f of camera.cameraDevice.videoFormats) {
            const h = f.resolution.height;
            if (h < least) continue;
            const smooth = f.maxFrameRate >= 24, bestSmooth = best && best.maxFrameRate >= 24;
            if (filming && best && bestSmooth && !smooth) continue;
            if (!best || (filming && !bestSmooth && smooth) || h < best.resolution.height
                || (h === best.resolution.height && f.maxFrameRate > best.maxFrameRate)) best = f;
        }
        if (!best && filming) {
            for (const f of camera.cameraDevice.videoFormats)
                if (!best || f.resolution.height > best.resolution.height) best = f;
        }
        if (best) camera.cameraFormat = best;
    }
    Component.onCompleted: pickFormat()

    visible: shown
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-camera"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    mask: Region { item: face }

    CaptureSession {
        camera: Camera {
            id: camera
            active: bubble.shown
            onCameraDeviceChanged: bubble.pickFormat()
            onErrorOccurred: (error, errorString) => {
                if (!bubble.shown) return;
                if (bubble.filming) { bubble.filmEnded("failed"); return; }   // takumi video camera says so
                bubble.shown = false;
                Quickshell.execDetached(["takumi", "notice", "warn", Words.tr("The camera did not start"), Words.tr("another app may be using it")]);
            }
        }
        videoOutput: video
        audioInput: bubble.filming && bubble.withMic ? bubble.microphone : null
        // H.264 and AAC in an MP4, which every phone, mail and chat app plays.
        recorder: MediaRecorder {
            id: recorder
            quality: MediaRecorder.HighQuality
            mediaFormat {
                fileFormat: MediaFormat.MPEG4
                videoCodec: MediaFormat.VideoCodec.H264
                audioCodec: MediaFormat.AudioCodec.AAC
            }
            onRecorderStateChanged: if (recorderState === MediaRecorder.StoppedState && bubble.film === "saving") bubble.filmEnded("saved")
            onErrorOccurred: (error, errorString) => { if (bubble.film === "recording" || bubble.film === "saving") bubble.filmEnded("failed"); }
        }
    }
    property AudioInput microphone: AudioInput {}

    Item {
        id: face
        width: bubble.faceWidth; height: bubble.faceHeight
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape && bubble.filming) Quickshell.execDetached(["takumi", "screen", "record", "stop"]);
            else if (event.key === Qt.Key_Escape) bubble.hide();
            else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) bubble.grow(Style.space(24));
            else if (event.key === Qt.Key_Minus) bubble.grow(-Style.space(24));
            else return;
            event.accepted = true;
        }

        RectangularShadow {
            visible: Style.glow
            anchors.fill: parent
            radius: bubble.faceRadius
            blur: Style.space(24)
            offset.y: Style.space(6)
            color: Qt.rgba(0, 0, 0, Style.shadow)
        }
        // Until the first picture: a quiet disc with a person in it.
        Rectangle {
            anchors.fill: parent
            radius: bubble.faceRadius
            color: Theme.surface
            Icon { anchors.centerIn: parent; name: "person"; size: Style.space(28); color: Theme.tint(0.5) }
        }
        VideoOutput {
            id: video
            anchors.fill: parent
            // Drawn without a GPU there are no shaders to cut a circle with: a square inside the ring instead.
            anchors.margins: Style.glow || bubble.filming ? 0 : Math.round(width * 0.147)
            fillMode: VideoOutput.PreserveAspectCrop
            // As in a mirror, the way people see themselves on a call.
            transform: Scale { origin.x: video.width / 2; xScale: -1 }
            layer.enabled: Style.glow
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: disc
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }
        Item {
            id: disc
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; radius: bubble.faceRadius; color: "black" }
        }
        Rectangle {
            anchors.fill: parent
            radius: bubble.faceRadius
            color: "transparent"
            border.width: Style.space(3)
            border.color: Theme.withAlpha(Theme.codePaper, grab.containsMouse ? 1 : 0.85)
            Behavior on border.color { ColorAnimation { duration: Style.quick } }
        }
        MouseArea {
            id: grab
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: face
            drag.minimumX: bubble.area.x
            drag.maximumX: bubble.area.x + bubble.area.width - face.width
            drag.minimumY: bubble.area.y
            drag.maximumY: bubble.area.y + bubble.area.height - face.height
            onPressed: face.forceActiveFocus()
        }
        WheelHandler {
            onWheel: event => bubble.grow(event.angleDelta.y > 0 ? Style.space(16) : -Style.space(16))
        }
    }
}
