// The painted sky as an item, used by the background (Sky.qml) and the lock screen. A theme's own
// background image, when it ships one, wins. Changes crossfade: the current scene is captured, held on
// top, and faded out once the new sky or wallpaper is ready. Choosing a theme is the one exception: the
// captured scene parts along its horizon, its halves drawing away up and down with the new accent's light
// on their edges, and the new sky is underneath (the opening). Previews and new phases only crossfade.
// Behind your windows the sky holds still. Its stars twinkle only where the sky is what is being looked at and does
// not stay for long (`alive`: the screensaver, the Lock, the login screen), and not there either on battery
// (`poll`), with reduced motion or when drawing on the CPU (which also keep it from drifting as the strip moves).
import QtQuick
import "../Look/Local.js" as Local
import Quickshell
import Quickshell.Io
import "../Look"
import "../Look/Sky.js" as SkyPaint
import "../Look/Horizon.js" as Line

Item {
    id: sky
    property var niri: null
    property string output: ""
    readonly property string wallpaperPath: Quickshell.env("TAKUMI_WALLPAPER") || (Quickshell.env("HOME") + "/.local/state/takumi/look/sky")
    readonly property string effectiveTheme: Theme.previewing !== "" ? Theme.previewing : Theme.name
    // Strip-coupled subtle depth parallax: shifts midground smoothly as you glide along niri's columns.
    // Pure GPU transform (zero Canvas repaints, zero GPU cost when idle).
    readonly property bool parallaxActive: !!niri && output !== "" && Style.continuousMotion
    // On battery, as Poll reads it (Sources/Poll.qml, handed in by Sky.qml and the Lock): a battery that is not
    // charging. A battery held at its charge limit on power counts too, which only means the stars rest.
    property var poll: null
    readonly property bool unplugged: !!poll && poll.battery >= 0 && !poll.charging
    property bool alive: false
    readonly property bool still: !alive || !Style.continuousMotion || unplugged
    // Where the painted horizon falls on this item, and the highest the painting rises above it in the
    // middle of the screen (its ridges reach 175 of the painting's 1000 units): the Lock and the login screen
    // keep their face off both (Parts/LockFace.qml). A picture's horizon is not known, so then it is -1 (the
    // face sits centred), and so it is until the probe has said whether there is a picture.
    property bool probed: false
    readonly property real horizonY: width <= 0 || height <= 0 || !probed || targetWallpaper !== "" ? -1
        : SkyPaint.horizon(width, height, effectiveTheme)
    readonly property real ridgeTop: horizonY < 0 ? -1 : horizonY - 180 * Math.max(width / 1600, height / 1000)
    // The horizon the Lock and the login screen keep off: the painted one, or the one the theme's own picture has.
    readonly property bool ownPicture: Theme.horizon > 0 && wallpaper.implicitWidth > 0
        && (targetWallpaper.indexOf("/themes/" + effectiveTheme + "/skies/") >= 0 || Quickshell.env("TAKUMI_SKY_OWN") === "1")
    readonly property real groundY: horizonY >= 0 ? horizonY : ownPicture ? dayLine : -1
    // Where the day is drawn (Sky/Horizon.qml): on the horizon the painter drew, or on the one the theme's own picture
    // has, which its theme.toml says ([meta] horizon, a share of the picture's height). Any other picture, and one
    // whose horizon leaves no room over or under it, gets the line three fifths down.
    readonly property real dayLine: {
        const usual = height * 0.59;
        let y = usual;
        if (targetWallpaper === "") y = horizonY < 0 ? usual : horizonY;
        else if (ownPicture) {
            const s = Math.max(width / wallpaper.implicitWidth, height / wallpaper.implicitHeight), h = wallpaper.implicitHeight * s;
            y = height / 2 + ((height - h) / 2 + Theme.horizon * h - height / 2) * stage.scale;
        }
        return Math.round(y < height * 0.4 || y > height * 0.7 ? usual : y);
    }
    readonly property real pictureScale: stage.scale
    property var disc: null                 // the painted sun or moon {x, y, r}, null before the first painting
    readonly property real pictureShape: wallpaper.implicitHeight > 0 ? wallpaper.implicitWidth / wallpaper.implicitHeight : 16 / 9
    // ---- Words on the sky
    // How deep the ground must lie over a part of it (x, y, w, h on this item) for words of a strength to read there at
    // 4.5:1, or at the ratio asked for (3 for a clock's large figures) (Look/Horizon.js, haze): not at all over the painting, whose colours every theme keeps readable; over a
    // picture as deep as that part of it needs. The picture is read once, small, when words are to stand on it (measured).
    property bool measured: false
    property real scaling: Screen.devicePixelRatio
    property size screen: Qt.size(Screen.width, Screen.height)      // of the screen it is on, when the window spans several (greeter.qml)
    property var seen: null                 // {w, h, px}: the picture's pixels, 0 to 255
    property bool ridged: false             // the picture draws a bright line of its own where the day's goes
    readonly property int seam: Style.stepGroup + 2     // how far to each side of that line it is looked at
    // Where the picture lies on this item, as Image.PreserveAspectCrop puts it.
    readonly property real shotH: Math.max(height, width / pictureShape) * pictureScale
    readonly property real shotW: shotH * pictureShape
    function hazeAt(x, y, w, h, strength, ratio) {
        if (!probed || targetWallpaper === "") return 0;
        if (!seen) return 0.6;
        const s = Math.max(width / seen.w, height / seen.h) * pictureScale, px = [];
        const col = v => Math.max(0, Math.min(seen.w - 1, Math.floor((v - width / 2) / s + seen.w / 2)));
        const row = v => Math.max(0, Math.min(seen.h - 1, Math.floor((v - height / 2) / s + seen.h / 2)));
        for (let j = row(y); j <= row(y + h); j++) for (let i = col(x); i <= col(x + w); i++) {
            const at = 4 * (j * seen.w + i);
            px.push(seen.px[at] / 255, seen.px[at + 1] / 255, seen.px[at + 2] / 255);
        }
        const b = Theme.background, f = Theme.foreground;
        return Line.haze(px, [b.r, b.g, b.b], [f.r, f.g, f.b], strength, 0.9, ratio);
    }
    Canvas {
        id: eye
        property url photograph: ""               // the picture loaded into it, let go of once it is read
        readonly property bool holds: photograph.toString() !== ""
        x: -width; width: 128; height: 128 + 2 * sky.seam     // the whole picture, and under it the strip along the line
        function look() {
            if (holds) unloadImage(photograph);
            photograph = ""; sky.seen = null; sky.ridged = false;
            if (!available || !sky.measured || !sky.probed || sky.targetWallpaper === "" || sky.width <= 0) return;
            photograph = sky.targetWallpaper;
            if (!isImageLoaded(photograph)) loadImage(photograph);
            if (isImageLoaded(photograph)) requestPaint();      // one already in memory is there at once, and never says so
        }
        onAvailableChanged: look()
        onImageLoaded: requestPaint()
        onPaint: {
            if (!holds || !isImageLoaded(photograph)) return;
            const ctx = getContext("2d"), w = width, h = Math.max(1, Math.min(128, Math.round(w / sky.pictureShape)));
            ctx.clearRect(0, 0, width, height);
            // A Canvas draws at the screen's scale and is read back in its own pixels: drawn that much smaller, one is one.
            ctx.save(); ctx.scale(1 / sky.scaling, 1 / sky.scaling);
            ctx.drawImage(photograph, 0, 0, w, h);
            sky.seen = { w: w, h: h, px: Array.from(ctx.getImageData(0, 0, w, h).data) };
            const rows = 2 * sky.seam, k = w / sky.width;
            ctx.save(); ctx.beginPath(); ctx.rect(0, 128, w, rows); ctx.clip();
            ctx.drawImage(photograph, (sky.width - sky.shotW) / 2 * k, 128 + (sky.height - sky.shotH) / 2 - (sky.dayLine - sky.seam), sky.shotW * k, sky.shotH);
            ctx.restore(); ctx.restore();
            sky.ridged = Line.ridged(Array.from(ctx.getImageData(0, 128, w, rows).data), w, rows);
            unloadImage(photograph); photograph = "";
        }
    }
    onMeasuredChanged: if (!seen) eye.look()
    onProbedChanged: eye.look()
    onTargetWallpaperChanged: eye.look()
    onWidthChanged: eye.look()
    onDayLineChanged: eye.look()
    onScalingChanged: eye.look()
    onPictureShapeChanged: eye.look()
    readonly property real parallaxOffset: {
        if (!parallaxActive) return 0;
        const cols = niri.columnsOn(output);
        if (cols.length < 2) return 0;
        const idx = cols.findIndex(c => c.focused);
        if (idx < 0) return 0;
        const centered = idx - (cols.length - 1) / 2;
        return Math.max(-Style.parallaxMax, Math.min(Style.parallaxMax, -centered * Style.parallaxStep));
    }
    property var sched: ({ dawn: 330, day: 480, dusk: 1050, night: 1230 })
    property var grab: null             // keeps the captured image alive while it fades
    property bool drawn: false          // the first painting (or the theme's picture) is on screen
    property string committedWallpaper: ""
    property string shownWallpaper: ""
    property string lastPhoto: ""  // Keep the last decoded image until the first painted frame is ready.
    readonly property string targetWallpaper: Theme.previewing !== ""
        ? (Theme.previewWallpaper !== "" ? Local.fileUrl(Theme.previewWallpaper) : "")
        : committedWallpaper
    property int retintToken: 0
    property string committedName: ""   // the chosen theme the last transition went to
    property string paintedName: ""     // the theme whose sky the canvas last painted
    property bool opening: false        // this transition is a theme being chosen
    property real openAt: 0             // where the captured scene parts: its horizon
    property real gap: 0                // how far each half has drawn away from it
    property bool probeQueued: false
    onVisibleChanged: if (visible && probed && targetWallpaper === "" && shownWallpaper === "") canvas.requestPaint()

    function minutes(s, fallback) { const m = /^(\d{1,2}):(\d{2})$/.exec(s ?? ""); return m ? Number(m[1]) * 60 + Number(m[2]) : fallback; }

    FileView {
        path: Quickshell.env("TAKUMI_PHASE_FILE") || (Quickshell.env("HOME") + "/.config/takumi/phase.toml")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const t = text(), get = k => (t.match(new RegExp("^" + k + "\\s*=\\s*\"([^\"]*)\"", "m")) || [])[1];
            sky.sched = { dawn: sky.minutes(get("dawn"), 330), day: sky.minutes(get("day"), 480),
                          dusk: sky.minutes(get("dusk"), 1050), night: sky.minutes(get("night"), 1230) };
            if (sky.probed && sky.targetWallpaper === "" && sky.shownWallpaper === "") canvas.requestPaint();
        }
    }

    // Resolve ~/.local/state/takumi/look/sky (or TAKUMI_WALLPAPER) to the real file path so
    // Image caching works cleanly and removed symlinks fall back to the Sky.
    Process {
        id: probe
        // A link that is there but whose picture is not yet (being swapped, a room still mounting) is waited for,
        // up to two seconds: painting the drawn sky then would flash it before the photo.
        command: ["sh", "-c", 'for i in 1 2 3 4 5 6 7 8 9 10; do p=$(readlink -f "$1" 2>/dev/null || true); if [ -f "$p" ]; then printf "%s" "$p"; exit 0; fi; [ -L "$1" ] || exit 0; sleep 0.2; done', "_", sky.wallpaperPath]
        running: true
        property string out: ""
        stdout: SplitParser { onRead: line => probe.out += line }
        onStarted: { probe.out = ""; sky.probeQueued = false; }
        onExited: code => {
            const p = probe.out.trim();
            if (sky.probeQueued) { probe.running = true; return; }
            sky.committedWallpaper = p ? Local.fileUrl(p) + "?r=" + Theme.revision : "";
            sky.probed = true;
            if (Theme.previewing === "") sky.beginTransition();
        }
    }

    // The first photo decodes asynchronously. Supply the same ground
    // on the lock screen as on the desktop until we have a real frame.
    Rectangle {
        anchors.fill: parent
        visible: !sky.drawn
        color: Theme.background
    }

    Item {
        id: stage
        anchors.fill: parent
        scale: sky.parallaxActive ? 1.05 : 1.0
        transform: Translate {
            x: sky.parallaxOffset
            Behavior on x { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        }

        Image {
            id: wallpaper
            anchors.fill: parent
            z: 1
            source: sky.shownWallpaper || sky.lastPhoto
            retainWhileLoading: true
            cache: true
            asynchronous: true
            sourceSize: sky.screen.width > 0 && sky.screen.height > 0
                ? Qt.size(Math.ceil(sky.screen.width * Screen.devicePixelRatio), Math.ceil(sky.screen.height * Screen.devicePixelRatio))
                : undefined
            fillMode: Image.PreserveAspectCrop
            visible: source.toString() !== "" && status !== Image.Error
            onStatusChanged: {
                if (sky.shownWallpaper === "") return;
                if (status === Image.Ready) {
                    sky.lastPhoto = sky.shownWallpaper;
                    sky.drawn = true;
                    if (previous.visible && !fade.running) sky.reveal();
                } else if (status === Image.Error) {
                    if (sky.committedWallpaper === sky.shownWallpaper) sky.committedWallpaper = "";
                    sky.lastPhoto = "";
                    sky.shownWallpaper = "";
                    canvas.requestPaint();
                }
            }
        }

        Canvas {
            id: canvas
            anchors.fill: parent
            // Never paint the procedural sky before the initial wallpaper probe finishes or whenever a wallpaper
            // is targeted or decoding: otherwise boot and login flash the painted mountains over it.
            // A requested photo is not a frame. Keep the painting underneath until decode completes.
            visible: sky.probed && (sky.drawn || sky.targetWallpaper === "") && (sky.shownWallpaper === "" || wallpaper.status === Image.Loading)
            onPaint: {
                if (!sky.probed || sky.shownWallpaper !== "" || (!sky.drawn && sky.targetWallpaper !== "")) return;
                sky.paintedName = sky.effectiveTheme;
                const now = new Date(), m = now.getHours() * 60 + now.getMinutes();
                const follows = SkyPaint.phaseAt(m, sky.sched) === Theme.phase, way = SkyPaint.arc(Theme.phase, m, sky.sched, follows);
                sky.disc = SkyPaint.disc(width, height, sky.effectiveTheme, Theme.phase, way);
                SkyPaint.paint(getContext("2d"), width, height,
                    { accent: Theme.hex(Theme.accent), background: Theme.hex(Theme.background),
                      surface: Theme.hex(Theme.surface), foreground: Theme.hex(Theme.foreground),
                      muted: Theme.hex(Theme.muted), cyan: Theme.hex(Theme.cyan),
                      blue: Theme.hex(Theme.blue), magenta: Theme.hex(Theme.magenta),
                      yellow: Theme.hex(Theme.yellow), green: Theme.hex(Theme.green),
                      red: Theme.hex(Theme.red) },
                    Theme.phase, way, sky.effectiveTheme);
            }
            onPainted: {
                if (!sky.probed || sky.shownWallpaper !== "") return;
                sky.lastPhoto = "";
                sky.drawn = true;
                if (previous.visible && !fade.running) sky.reveal();
            }
            onWidthChanged: if (visible) requestPaint()
            onHeightChanged: if (visible) requestPaint()
        }

        // At night, on non-wallpaper dark skies, stars twinkle over the painting, where the sky is alive.
        Repeater {
            model: canvas.visible && Theme.mode === "dark" && Theme.phase === "night" && !sky.still
                ? SkyPaint.twinkles(sky.width, sky.height, sky.effectiveTheme) : []
            delegate: Rectangle {
                required property var modelData
                x: modelData.x; y: modelData.y; width: modelData.size; height: width; radius: width / 2
                color: Theme.foreground
                opacity: 0.2
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    PauseAnimation { duration: modelData.delay }
                    NumberAnimation { to: 0.9; duration: modelData.period / 2; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.15; duration: modelData.period / 2; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    Image { id: previous; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; visible: false }

    // The opening: the captured scene in two halves, parting at openAt by gap each way.
    Item {
        id: parted
        anchors.fill: parent
        visible: false
        Item {
            width: parent.width; height: Math.max(0, sky.openAt - sky.gap)
            clip: true
            Image { width: sky.width; height: sky.height; source: previous.source; fillMode: Image.PreserveAspectCrop }
        }
        Item {
            id: lowerHalf
            y: Math.min(sky.height, sky.openAt + sky.gap)
            width: parent.width; height: Math.max(0, sky.height - y)
            clip: true
            Image { y: -lowerHalf.y; width: sky.width; height: sky.height; source: previous.source; fillMode: Image.PreserveAspectCrop }
        }
        // On each edge, the new accent: a bright line, and its glow falling into the new sky.
        Repeater {
            model: 2
            Item {
                id: edge
                required property int index
                readonly property bool upper: index === 0
                // Never more glow than there is opening: at first a bright slit, then light falling in.
                width: sky.width; height: Math.min(Style.space(110), Math.max(Style.space(2), sky.gap))
                y: upper ? sky.openAt - sky.gap : sky.openAt + sky.gap - height
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.accentTint(edge.upper ? 0.26 : 0) }
                        GradientStop { position: 1; color: Theme.accentTint(edge.upper ? 0 : 0.26) }
                    }
                }
                Rectangle {
                    y: edge.upper ? 0 : edge.height - height
                    width: edge.width; height: Style.space(2)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accentTint(0.35) }
                        GradientStop { position: 0.5; color: Qt.lighter(Theme.accent, 1.4) }
                        GradientStop { position: 1; color: Theme.accentTint(0.35) }
                    }
                }
            }
        }
    }
    SequentialAnimation {
        id: part
        PropertyAction { target: sky; property: "gap"; value: 0 }
        NumberAnimation {
            target: sky; property: "gap"; to: Math.max(sky.openAt, sky.height - sky.openAt) + Style.space(110)
            duration: Style.duration(1150); easing.type: Easing.InOutCubic
        }
        ScriptAction { script: { parted.visible = false; previous.source = ""; sky.grab = null; sky.opening = false; } }
    }
    function clearTransition() {
        revealGuard.stop(); fade.stop(); part.stop();
        previous.visible = false; previous.source = "";
        parted.visible = false;
        sky.grab = null; sky.opening = false;
    }
    Timer {
        id: revealGuard
        interval: 450
        onTriggered: {
            if (!previous.visible || fade.running || part.running) return;
            if (wallpaper.status === Image.Loading) restart();
            else sky.reveal();
        }
    }
    function reveal() {
        revealGuard.stop();
        if (!opening) { fade.restart(); return; }
        parted.visible = true; previous.visible = false;
        part.restart();
    }
    NumberAnimation {
        id: fade
        target: previous; property: "opacity"; from: 1; to: 0
        duration: Theme.previewing !== "" ? Math.min(Style.retint, Style.quick) : Style.retint; easing.type: Easing.InOutQuad
        onFinished: { previous.visible = false; previous.source = ""; sky.grab = null; }
    }

    function beginTransition() {
        const nextUrl = targetWallpaper;
        const tok = ++retintToken;
        const fresh = Theme.previewing === "" && committedName !== "" && Theme.name !== committedName;
        if (Theme.previewing === "") committedName = Theme.name;
        // Choosing a theme changes the palette more than once (rendered, then reloaded): while the opening
        // is under way the later changes only bring the newest scene, under the parting halves.
        if (!fresh && (part.running || parted.visible || (sky.opening && previous.visible))) {
            if (shownWallpaper !== nextUrl) shownWallpaper = nextUrl;
            if (nextUrl === "") canvas.requestPaint();
            return;
        }
        // A newer change while a chosen theme's scene is still being captured keeps it an opening.
        const chosen = fresh || sky.opening;
        sky.opening = chosen;
        if (stage.width <= 0 || Style.retint === 0 || !sky.drawn) {
            clearTransition();
            shownWallpaper = nextUrl;
            if (nextUrl === "") canvas.requestPaint();
            return;
        }
        // Interrupted fades start from the visible composite, including the previous frame.
        const capture = previous.visible ? sky : stage;
        const ok = capture.grabToImage(result => {
            if (tok !== sky.retintToken) return;
            sky.grab = result;
            revealGuard.stop(); fade.stop(); part.stop(); parted.visible = false;
            // A picture's horizon is not known: most sit near three fifths down.
            sky.openAt = sky.shownWallpaper !== "" ? sky.height * 0.6 : SkyPaint.horizon(sky.width, sky.height, sky.paintedName);
            previous.source = result.url;
            previous.opacity = 1;
            previous.visible = true;
            sky.shownWallpaper = nextUrl;
            if (nextUrl === "") { canvas.requestPaint(); revealGuard.restart(); }
            else if (wallpaper.status === Image.Ready) sky.reveal();
            else revealGuard.restart();
        });
        if (!ok) {
            clearTransition();
            shownWallpaper = nextUrl;
            if (nextUrl === "") canvas.requestPaint();
        }
    }

    function retint() {
        if (Theme.previewing !== "") beginTransition();
        else if (probe.running) probeQueued = true;
        else probe.running = true;
    }

    Connections { target: Theme; function onRevisionChanged() { debounce.restart(); } }
    Timer { id: debounce; interval: 40; onTriggered: sky.retint() }
    // The disc moves through the day; repaint every five minutes, without a crossfade.
    Timer { interval: 300000; running: true; repeat: true; onTriggered: if (sky.probed && sky.targetWallpaper === "" && sky.shownWallpaper === "") canvas.requestPaint() }
}
