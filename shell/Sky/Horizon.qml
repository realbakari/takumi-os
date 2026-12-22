// The Horizon: today as one line across the Sky, on every workspace with nothing open. Behind you stands what you
// worked on, each stretch as wide as it lasted and as high as the minutes it had; ahead, in dashes, what is still to
// come; under the line, what was changed for you, each with its Undo. Press the line to go back: how your windows
// stood then, and one button that puts them back. What it knows is takumi earlier horizon (lib/horizon.sh): app
// names and minutes. Titles come only when you go back (takumi earlier desks) and leave when you do; while the
// screen is shared no name shows at all. See docs/earlier.md, "The Horizon".
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "../Look/Dates.js" as Dates
import "../Look/Horizon.js" as Line

Item {
    id: horizon
    required property bool shown
    required property real lineY            // where the line runs, in the picture when it has a horizon (SkyCanvas.dayLine)
    property bool photo: false
    property var disc: null                 // the painted sun or moon {x, y, r}: no name is written on it
    property string picture: ""             // the picture behind, "" for the painted sky, and how far it is enlarged
    property real pictureScale: 1
    property real pictureShape: 16 / 9      // its width over its height
    property bool sharing: false
    property var core: null
    property int topRoom: 0                 // kept free at the top and the bottom for the Core
    property int bottomRoom: 0
    signal openToday()

    enabled: shown
    visible: opacity > 0
    opacity: shown && ready ? 1 : 0         // until the day is read there is no place for now on the line
    Behavior on opacity { NumberAnimation { duration: Style.calmFade } }

    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: if (horizon.shown) horizon.read() }
    onShownChanged: { if (shown) { read(); if (!seen) eye.look(); } else leave(); }
    onSharingChanged: if (sharing) leave()
    Component.onCompleted: if (shown) read()

    // ---- What is known

    property var day: ({ start: 0, end: 0, from: 0, minutes: 0, history: "on", work: [], changes: [], coming: [] })
    property bool ready: false              // read once: nothing is said of the day before that
    function read() { if (!reader.running) reader.running = true; }
    Process {
        id: reader
        command: ["takumi", "earlier", "horizon"]
        stdout: StdioCollector {
            onStreamFinished: { try { horizon.day = JSON.parse(this.text); horizon.ready = true; } catch (e) {} }   // stopped, or an older Takumi: what was read stays
        }
    }
    // One line of the screen's own pixels: at 125% a width of 1 would come out as one pixel here and two there.
    // The window knows its true scale; Screen rounds 1.25 up to 2.
    property real scaling: Screen.devicePixelRatio
    readonly property real thin: Math.max(1, Math.round(scaling * 0.9)) / scaling
    function whole(v) { return Math.round(v * scaling) / scaling; }
    readonly property real now: clock.date.getTime() / 1000
    readonly property var work: sharing ? [] : day.work
    readonly property var timed: sharing ? [] : day.coming.filter(c => !c.allday && c.end > now)
    readonly property var allDay: sharing ? [] : day.coming.filter(c => c.allday)
    readonly property var changes: sharing ? [] : day.changes

    // ---- The scale

    readonly property int margin: Math.max(Style.space(28), Math.round(width * 0.042))
    readonly property real lane: width - 2 * margin
    function xOf(t) { return day.end > day.from ? margin + (Math.min(day.end, Math.max(day.from, t)) - day.from) / (day.end - day.from) * lane : margin; }
    function timeAt(x) { return day.from + Math.max(0, Math.min(1, (x - margin) / lane)) * (day.end - day.from); }
    readonly property real nowX: xOf(now)
    readonly property int tallest: Math.round(Math.min(height * 0.17, Style.space(190)))
    function upOf(minutes) { return Math.max(Style.space(14), Math.round(Math.min(1, minutes / 120) * tallest)); }
    function clockOf(t) { return Style.formatTime(new Date(t * 1000)); }
    function minutesWords(m) {
        return m < 60 ? Words.tr("{n} min", { n: m }) : m % 60 ? Words.tr("{h} h {m} min", { h: Math.floor(m / 60), m: m % 60 }) : Words.tr("{n} h", { n: m / 60 });
    }

    // ---- The sentence

    readonly property string sentence: {
        if (sharing) return Words.tr("Your day is hidden.");
        const ahead = timed.length, m = day.minutes;
        const next = ahead ? Words.n(ahead, "{n} thing ahead", "{n} things ahead") : Words.tr("nothing else today");
        if (day.history !== "on" || m < 1) return ahead ? Words.n(ahead, "{n} thing ahead today.", "{n} things ahead today.") : Words.tr("Nothing else today.");
        const spent = m < 60 ? Words.n(m, "{n} minute in", "{n} minutes in") : Words.n(Math.round(m / 60), "{n} hour in", "{n} hours in");
        return Words.tr("{spent}, {next}.", { spent: spent, next: next });
    }
    readonly property string second: {
        if (sharing) return Words.tr("Names stay off the screen while it is shared.");
        const all = changes.length, left = changes.filter(c => c.state === "left").length;
        if (!all) return work.length ? Words.tr("Press the line to go back to a moment.") : day.history === "on" ? Words.tr("What you work on will stand on this line.") : "";
        if (left === all) return Words.n(all, "{n} thing was changed for you. It can be put back.", "{n} things were changed for you. All of them can be put back.");
        const said = Words.n(all, "{n} thing was changed for you.", "{n} things were changed for you.");
        return left ? said + " " + Words.n(left, "{n} can be put back.", "{n} can be put back.") : said;
    }

    // ---- Going back

    property real at: 0                     // the moment held, 0 when it is now
    readonly property bool back: at > 0
    property var desks: []
    property bool desksRead: false
    readonly property var desk: back && Line.busyAt(day.work, at) ? Line.deskAt(desks, at) : null
    function goTo(x) {
        const t = Math.min(now, timeAt(x));
        if (sharing || t <= day.from) return;
        at = Math.floor(t / 60) * 60;
        if (!desksRead && !deskReader.running) deskReader.running = true;
        linger.restart();
    }
    function leave() { at = 0; desks = []; desksRead = false; linger.stop(); }
    Timer { id: linger; interval: 30000; onTriggered: if (held.pressed || overCard.hovered) restart(); else horizon.leave() }
    Process {
        id: deskReader
        command: ["takumi", "earlier", "desks"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!horizon.back || horizon.sharing) return;
                try { horizon.desks = JSON.parse(this.text); } catch (e) { horizon.desks = []; }
                horizon.desksRead = true;
            }
        }
    }
    Process {
        id: opener
        property string last: ""
        stdout: SplitParser { onRead: line => opener.last = line }
        onStarted: last = ""
        onExited: code => {
            if (code === 0 || !horizon.core) return;
            const m = opener.last.match(/^(\d+) of (\d+) back\. Not here: (.*)$/);
            if (m) horizon.core.announce("history", Words.tr("{n} of {all} windows are back", { n: m[1], all: m[2] }), Words.tr("Not here: {apps}", { apps: m[3] }), 8);
            else horizon.core.announce("warn", Words.tr("The windows did not come back"), "", 6);
        }
    }

    // ---- Putting back what was changed

    property string undoing: ""             // the change being put back, by when it ran and what
    function keyOf(c) { return c.t + "|" + c.ran; }
    Process {
        id: undoer
        property string what: ""
        onExited: code => {
            horizon.undoing = "";
            horizon.read();
            if (code !== 0 && horizon.core) horizon.core.announce("warn", Words.tr("Not put back"), undoer.what, 6);
        }
    }
    function undo(c) {
        if (undoer.running || c.state !== "left") return;
        undoing = keyOf(c); undoer.what = Words.tr(c.title); undoer.command = c.run; undoer.running = true;
    }
    function whoIs(c) { return ({ ask: Words.tr("Ask"), hands: "Hands", claude: "Claude", codex: "Codex", opencode: "OpenCode" })[c.who] ?? c.who; }

    // ---- The ground. The picture is read once, small; behind the words lies a mist of the theme's own
    // background, as deep as the words there need to read at 4.5:1 and no deeper: none at all over a picture that is
    // already quiet there. So the picture stays itself, and any picture of yours works.

    readonly property real quiet: photo ? (1 + Style.textDim) / 2 : Style.textDim      // the second line of a label
    property var seen: null                 // {w, h, px}: the picture's pixels, 0 to 255
    property bool ridged: false             // the picture draws a bright line of its own where the day's goes
    // Where the picture lies on the screen, as Image.PreserveAspectCrop puts it.
    readonly property real shotH: Math.max(height, width / pictureShape) * pictureScale
    readonly property real shotW: shotH * pictureShape
    readonly property int seam: Style.stepGroup + 2     // how far to each side of the line it is looked at, and healed
    Canvas {
        id: eye
        property url photograph: ""               // the picture loaded into it, let go of once it is read
        readonly property bool holds: photograph.toString() !== ""
        x: -width; width: 128; height: 128 + 2 * horizon.seam     // the whole picture, and under it the strip along the line
        function look() {
            if (holds) unloadImage(photograph);
            photograph = ""; horizon.seen = null; horizon.ridged = false;
            if (!available || horizon.picture.toString() === "" || !horizon.shown || horizon.width <= 0) return;
            photograph = horizon.picture;
            if (!isImageLoaded(photograph)) loadImage(photograph);
            if (isImageLoaded(photograph)) requestPaint();      // one already in memory is there at once, and never says so
        }
        onAvailableChanged: look()
        onImageLoaded: requestPaint()
        onPaint: {
            if (!holds || !isImageLoaded(photograph)) return;
            const ctx = getContext("2d"), w = width, h = Math.max(1, Math.min(128, Math.round(w / horizon.pictureShape)));
            ctx.clearRect(0, 0, width, height);
            // A Canvas draws at the screen's scale and is read back in its own pixels: drawn that much smaller, one is one.
            ctx.save(); ctx.scale(1 / horizon.scaling, 1 / horizon.scaling);
            ctx.drawImage(photograph, 0, 0, w, h);
            horizon.seen = { w: w, h: h, px: Array.from(ctx.getImageData(0, 0, w, h).data) };
            const rows = 2 * horizon.seam, k = w / horizon.width;
            ctx.save(); ctx.beginPath(); ctx.rect(0, 128, w, rows); ctx.clip();
            ctx.drawImage(photograph, (horizon.width - horizon.shotW) / 2 * k, 128 + (horizon.height - horizon.shotH) / 2 - (Math.round(horizon.lineY) - horizon.seam), horizon.shotW * k, horizon.shotH);
            ctx.restore(); ctx.restore();
            horizon.ridged = Line.ridged(Array.from(ctx.getImageData(0, 128, w, rows).data), w, rows);
            unloadImage(photograph); photograph = "";
        }
    }
    onPictureChanged: eye.look()
    onLineYChanged: eye.look()
    onWidthChanged: eye.look()
    onScalingChanged: eye.look()
    onRidgedChanged: heal.look()
    // A picture's own bright line would run on beside the day's, doubled. It is healed: what lies just over it and just
    // under it is drawn on to meet where the day's line covers the join.
    Canvas {
        id: heal
        opacity: horizon.ridged ? 1 : 0         // hidden, a Canvas never gets to load its picture
        y: Math.round(horizon.lineY) - horizon.seam; width: parent.width; height: 2 * horizon.seam
        property url photograph: ""
        function look() {
            if (photograph.toString() !== "") unloadImage(photograph);
            photograph = "";
            if (!available || !horizon.ridged) return;
            photograph = horizon.picture;
            if (!isImageLoaded(photograph)) loadImage(photograph);
            if (isImageLoaded(photograph)) requestPaint();      // one already in memory is there at once, and never says so
        }
        onAvailableChanged: look()
        onImageLoaded: requestPaint()
        onPaint: {
            if (photograph.toString() === "" || !isImageLoaded(photograph)) return;
            const ctx = getContext("2d"), pull = height / 4, x0 = (width - horizon.shotW) / 2, y0 = (horizon.height - horizon.shotH) / 2;
            ctx.clearRect(0, 0, width, height);
            // Two rows of it, pulled out over half the strip each.
            for (const [from, to] of [[y, 0], [y + height - 2, height / 2]]) {
                ctx.save(); ctx.beginPath(); ctx.rect(0, to, width, height / 2); ctx.clip();
                ctx.drawImage(photograph, x0, to + (y0 - from) * pull, horizon.shotW, horizon.shotH * pull);
                ctx.restore();
            }
            unloadImage(photograph); photograph = "";
        }
    }
    function hazeAt(x, y, w, h) {
        if (!photo) return 0;
        if (!seen) return 0.6;
        const s = Math.max(width / seen.w, height / seen.h) * pictureScale, px = [];
        const col = v => Math.max(0, Math.min(seen.w - 1, Math.floor((v - width / 2) / s + seen.w / 2)));
        const row = v => Math.max(0, Math.min(seen.h - 1, Math.floor((v - height / 2) / s + seen.h / 2)));
        for (let j = row(y); j <= row(y + h); j++) for (let i = col(x); i <= col(x + w); i++) {
            const at = 4 * (j * seen.w + i);
            px.push(seen.px[at] / 255, seen.px[at + 1] / 255, seen.px[at + 2] / 255);
        }
        const b = Theme.background, f = Theme.foreground;
        return Line.haze(px, [b.r, b.g, b.b], [f.r, f.g, f.b], quiet, 0.9);
    }
    // From edge to edge, as mist lies: over the sentence, and along the line from the highest label over it to the
    // lowest note under it, each part as deep as the hardest place for words in it, thinner between.
    readonly property real mistTop: standing.reduce((n, s) => s.spot && s.lw && lineY - s.spot.lo - labelHeight < words.y + words.height ? Math.max(n, hazeAt(s.spot.x, lineY - s.spot.lo - labelHeight, s.lw, labelHeight)) : n,
        hazeAt(words.x, words.y, words.widest, words.height))
    readonly property real mistOver: standing.reduce((n, s) => s.spot && s.lw ? Math.max(n, hazeAt(s.spot.x, lineY - s.spot.lo - labelHeight, s.lw, labelHeight)) : n, 0)
    readonly property real mistUnder: hanging.reduce((n, h) => Math.max(n, hazeAt(h.x + (h.left ? -h.w - Style.stepItem : Style.stepItem), lineY + h.down - labelHeight, h.w, labelHeight)),
        hazeAt(margin / 2, lineY + Style.stepBlock, width - margin, Style.stepBlock))
    readonly property real peak: standing.reduce((n, s) => s.spot ? Math.max(n, s.spot.lo + labelHeight) : n, Style.space(60))
    readonly property real deepest: hanging.reduce((n, h) => Math.max(n, h.down), Style.space(96))
    Rectangle {
        id: mist
        readonly property int feather: Style.space(170)
        // Where it changes, in pixels from the top; each kept below the one before it, whatever the day holds. It never
        // changes at an edge: with little room between the sentence and the labels, the deeper of the two gives way
        // slowly inside its own side, where more of it does no harm.
        readonly property real said: words.y + words.height + Style.stepItem
        readonly property real first: Math.max(said + 2, horizon.lineY - horizon.peak - Style.stepItem)
        readonly property real shore: Math.max(first + 8, horizon.lineY - Style.space(20))
        readonly property real last: Math.max(shore + Style.space(33), horizon.lineY + horizon.deepest + Style.stepItem)
        readonly property bool deeper: horizon.mistOver >= horizon.mistTop
        readonly property real from: deeper ? Math.max(1, Math.min(said, first - feather)) : said
        readonly property real to: Math.max(from + 4, deeper ? first : Math.min(shore - 2, Math.max(first, said + feather)))
        readonly property real between: (horizon.mistTop + horizon.mistOver) / 2 * Math.max(0.36, Math.min(1, 1.4 - (to - from) / feather * 0.4))
        readonly property real fade: Math.max(Style.space(120), Math.min(Style.space(280), horizon.height - last))
        function deep(v) { return Theme.withAlpha(Theme.background, v); }
        visible: horizon.mistTop > 0 || horizon.mistOver > 0 || horizon.mistUnder > 0
        width: parent.width; height: Math.round(last + fade)
        gradient: Gradient {
            GradientStop { position: 0; color: mist.deep(horizon.mistTop) }
            GradientStop { position: mist.from / mist.height; color: mist.deep(horizon.mistTop) }
            GradientStop { position: (mist.from * 3 + mist.to) / 4 / mist.height; color: mist.deep(horizon.mistTop * 0.69 + mist.between * 0.31) }
            GradientStop { position: (mist.from + mist.to) / 2 / mist.height; color: mist.deep(mist.between) }
            GradientStop { position: (mist.from + mist.to * 3) / 4 / mist.height; color: mist.deep(horizon.mistOver * 0.69 + mist.between * 0.31) }
            GradientStop { position: mist.to / mist.height; color: mist.deep(horizon.mistOver) }
            GradientStop { position: mist.shore / mist.height; color: mist.deep(horizon.mistOver) }
            GradientStop { position: (mist.shore + Style.space(32)) / mist.height; color: mist.deep(horizon.mistUnder) }
            GradientStop { position: mist.last / mist.height; color: mist.deep(horizon.mistUnder) }
            GradientStop { position: (mist.last + mist.fade * 0.25) / mist.height; color: mist.deep(horizon.mistUnder * 0.84) }
            GradientStop { position: (mist.last + mist.fade * 0.5) / mist.height; color: mist.deep(horizon.mistUnder * 0.5) }
            GradientStop { position: (mist.last + mist.fade * 0.75) / mist.height; color: mist.deep(horizon.mistUnder * 0.16) }
            GradientStop { position: 1; color: mist.deep(0) }
        }
    }

    // A press beside everything lets go of the moment held.
    MouseArea { anchors.fill: parent; enabled: horizon.back; onClicked: horizon.leave() }

    // ---- The words

    Column {
        id: words
        x: horizon.margin
        y: Math.max(horizon.topRoom + Style.stepBlock, Math.round(parent.height * 0.05))
        width: Math.min(horizon.lane, Style.space(720))
        spacing: Style.stepSnug
        readonly property real widest: { let w = 0; for (const c of children) if (c.visible) w = Math.max(w, c.contentWidth ?? 0); return w; }
        opacity: horizon.ready && !horizon.back ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        Word { text: Words.locale.toString(clock.date, Dates.dayMonth(Words.locale.dateFormat(Locale.LongFormat))); dim: horizon.quiet }
        Word { width: parent.width; text: horizon.sentence; font.pixelSize: Style.display; font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Word { width: parent.width; visible: text !== ""; text: horizon.second; dim: horizon.quiet }
        Word {
            width: parent.width; visible: horizon.allDay.length > 0; dim: horizon.quiet
            text: Words.tr("All day") + " · " + horizon.allDay.map(c => c.title).join(", ")
        }
    }

    // ---- The line: the day so far is lit, the rest is still to be drawn

    Item {
        id: line
        y: Math.round(horizon.lineY); width: parent.width; height: 1
        Glow { width: horizon.nowX }
        Repeater {      // the light goes out past now, not at an edge
            model: 20
            Glow { required property int index; x: horizon.nowX + index * width; width: 2; opacity: Math.pow(1 - (index + 1) / 21, 2) }
        }
        Rectangle { x: horizon.nowX; width: parent.width - x; height: horizon.thin; color: Theme.tint(0.34) }
        Rectangle { y: -1; width: horizon.nowX; height: 3; color: Theme.accent }
        Rectangle { width: horizon.nowX; height: horizon.thin; color: Theme.tint(Theme.mode === "light" ? 0 : 0.5) }
    }
    Repeater {
        model: horizon.day.end ? Line.hours(horizon.day.from, horizon.day.end, horizon.day.start) : []
        Word {
            required property int modelData
            readonly property real mark: horizon.xOf(horizon.day.start + modelData * 3600)
            x: Math.round(Math.max(Style.stepItem, Math.min(horizon.width - width - Style.stepItem, mark - width / 2)))
            y: Math.round(horizon.lineY + Style.stepBlock)
            text: Style.twelveHour ? ((modelData + 11) % 12 + 1) + (modelData % 24 < 12 ? " AM" : " PM") : String(modelData % 24).padStart(2, "0")
            font.pixelSize: Style.micro; dim: horizon.photo ? horizon.quiet : Style.textFaint
            // The time now and a leader have the place first.
            // Nor is one drawn where the picture would not let it be read: the day is told by the others.
            visible: horizon.hazeAt(x, y, width, height) <= horizon.mistUnder + 0.1 && (x > nowWords.x + nowWords.width + Style.stepItem || x + width < nowWords.x - Style.stepItem)
                && !hanging.some(h => Math.abs(h.x - mark) < width / 2 + Style.stepItem)
        }
    }

    // ---- What you worked on, and what is to come

    FontMetrics { id: nameSize; font.family: Style.uiFamily; font.pixelSize: Style.body; font.weight: Font.DemiBold }
    FontMetrics { id: smallSize; font.family: Style.uiFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
    function wide(name, small, most) {
        return Math.min(most ?? Style.space(200), Math.ceil(Math.max(nameSize.advanceWidth(name), smallSize.advanceWidth(small))) + 1);
    }
    readonly property int labelHeight: Math.ceil(Style.body * 1.3 + Style.caption * 1.35)
    readonly property var standing: {
        void Words.catalog;
        const out = [];
        for (const w of work) {
            const x = xOf(w.t), small = minutesWords(w.minutes);
            out.push({ past: true, x: x, w: Math.max(Style.stepSnug, xOf(w.end) - x), up: upOf(w.minutes), name: w.name, small: small, need: false, t: w.t, end: w.end, id: w.id });
        }
        for (const c of timed) {
            const x = Math.max(nowX, xOf(c.t)), m = Math.round((c.end - c.t) / 60);
            const small = c.t <= now ? Words.tr("until {time}", { time: clockOf(c.end) }) : clockOf(c.t);
            out.push({ past: false, x: x, w: m < 1 ? thin : Math.max(Style.stepBlock, xOf(c.end) - x), up: upOf(Math.max(20, m)), point: m < 1, name: c.title || Words.tr("Timer"), small: small, need: true, t: c.t, end: c.end, id: "" });
        }
        for (const o of out) o.lw = wide(o.name, o.small, Style.space(o.past ? 200 : 340));      // what is to come is told in full where it can be
        // Beside the sentence there is all of the sky to rise into; under it, up to it.
        const clear = words.x + words.widest + Style.stepRegion, sky = lineY - topRoom - Style.stepBlock;
        for (const o of out) if (Math.min(o.x, width - Style.stepBlock - o.lw) > clear) o.ceiling = sky;
        const spots = Line.above(out, labelHeight, Style.stepItem, width - Style.stepBlock, lineY - words.y - words.height - Style.stepRegion,
            disc ? [{ x: disc.x - disc.r * 1.4, w: disc.r * 2.8, lo: lineY - disc.y - disc.r * 1.4, hi: lineY - disc.y + disc.r * 1.4 }] : []);
        out.forEach((o, i) => o.spot = spots[i]);
        return out;
    }
    Repeater {
        model: horizon.standing
        Item {
            id: thing
            required property var modelData
            required property int index
            readonly property bool lit: horizon.pointedAt === index || holds
            readonly property bool holds: horizon.back && modelData.past && horizon.at >= modelData.t - 60 && horizon.at < modelData.end
            x: Math.round(modelData.x); width: Math.round(modelData.w)
            y: Math.round(horizon.lineY - modelData.up); height: modelData.up
            Rectangle {
                visible: thing.modelData.past
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.tint(Theme.mode === "light" ? (thing.lit ? 0.2 : 0.12) : thing.lit ? 0.28 : 0.19) }
                    GradientStop { position: 0.6; color: Theme.withAlpha(Qt.tint(Theme.foreground, Theme.accentTint(0.5)), thing.lit ? 0.27 : 0.18) }
                    GradientStop { position: 1; color: Theme.accentTint(thing.lit ? 0.44 : 0.32) }
                }
                Rectangle { width: parent.width; height: horizon.thin; color: Theme.tint(0.46) }
                Rectangle { width: horizon.thin; height: parent.height; color: Theme.tint(0.3) }
                Rectangle { x: parent.width - width; width: horizon.thin; height: parent.height; color: Theme.tint(0.2) }
            }
            // The same light on the water under it.
            Rectangle {
                visible: thing.modelData.past
                y: parent.height + 2; width: parent.width; height: Math.round(parent.height * 0.4)
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.accentTint(0.2) }
                    GradientStop { position: 1; color: Theme.accentTint(0) }
                }
            }
            Dashes { visible: !thing.modelData.past; anchors.fill: parent; point: thing.modelData.point === true }
            Rectangle {     // a label raised over its neighbours keeps a leader to its own
                visible: !!thing.modelData.spot && thing.modelData.spot.led && !horizon.covers(thing.modelData)
                x: 0; width: horizon.thin; color: Theme.tint(0.3)
                height: visible ? thing.modelData.spot.lo - thing.modelData.up - Style.stepTight : 0; y: -height
            }
            MouseArea {
                id: thingArea
                anchors.fill: parent; anchors.leftMargin: thing.modelData.point ? -Style.stepItem : 0; anchors.rightMargin: anchors.leftMargin
                enabled: !thing.modelData.past
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: horizon.aheadAt = containsMouse ? thing.index : horizon.aheadAt === thing.index ? -1 : horizon.aheadAt
                onClicked: horizon.openToday()
            }
        }
    }
    Repeater {
        model: horizon.standing
        Column {
            id: label
            required property var modelData
            required property int index
            readonly property bool pointed: horizon.pointedAt === index
            // One with no room of its own is read by pointing at its block, and the others make way for it.
            readonly property bool own: !!modelData.spot
            x: Math.round(own ? modelData.spot.x : Math.min(modelData.x, horizon.width - modelData.lw - Style.stepBlock))
            y: Math.round(horizon.lineY - (own ? modelData.spot.lo : modelData.up + Style.stepItem) - height)
            width: modelData.lw + Style.stepTight       // a hair of slack, so a name that fits is never cut
            readonly property bool covered: own && horizon.covers(modelData)
            opacity: covered ? 0 : pointed ? 1 : own && !horizon.pointedHidden ? 1 : own ? 0.25 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
            Word { width: parent.width; text: label.modelData.name; font.weight: Font.DemiBold }
            Word { width: parent.width; text: label.modelData.small; font.pixelSize: Style.caption; dim: horizon.quiet }
        }
    }
    // While you are back, what is under the card or the moment's own line makes way for it.
    function covers(o) {
        if (!back || !o.spot) return false;
        const x = o.spot.x, top = lineY - o.spot.lo - labelHeight, here = xOf(at);
        return (here > x - Style.stepTight && here < x + o.lw) || (top < card.y + card.height + Style.stepItem && x < card.x + card.width + Style.stepItem && x + o.lw > card.x - Style.stepItem);
    }
    // The block under the pointer, in standing, or -1; and whether its words had no room of their own.
    property int aheadAt: -1
    readonly property int pointedAt: aheadAt >= 0 ? aheadAt : hover.visible ? standing.findIndex(s => s.past && pointerX >= s.x && pointerX <= s.x + s.w) : -1
    readonly property bool pointedHidden: pointedAt >= 0 && !standing[pointedAt]?.spot

    // ---- What was changed for you

    readonly property int hangBase: Style.space(128)
    readonly property int hangStep: Style.space(56)
    readonly property int hangRoom: Math.max(0, Math.min(4, Math.floor((height - bottomRoom - lineY - hangBase - Style.stepBlock) / hangStep) + 1))
    readonly property var hanging: {
        void Words.catalog;
        const some = changes.slice(-hangRoom || changes.length).slice(0, hangRoom);
        const out = some.map(c => {
            const title = Words.tr(c.title) + (c.more > 0 ? " " + Words.tr("and {n} more", { n: c.more }) : "");
            return { x: xOf(c.t), change: c, title: title, small: whoIs(c) + ", " + clockOf(c.t), w: Math.max(wide(title, ""), wide("", whoIs(c) + ", " + clockOf(c.t)) + Style.space(104)) };
        });
        const spots = Line.below(out, hangBase, hangStep, labelHeight, Style.stepItem, Style.stepItem, width - Style.stepItem) ?? [];
        out.forEach((o, i) => { o.down = spots[i].down; o.left = spots[i].left; });
        return out;
    }
    Repeater {
        model: horizon.hanging
        Item {
            id: note
            required property var modelData
            readonly property bool open: modelData.change.state === "left"
            readonly property bool busy: horizon.undoing === horizon.keyOf(modelData.change)
            readonly property bool underNow: modelData.x > nowWords.x - Style.stepItem && modelData.x < nowWords.x + nowWords.width + Style.stepItem
            x: horizon.whole(modelData.x); y: Math.round(horizon.lineY)
            Dot {}
            Rectangle {
                y: note.underNow ? nowWords.y + nowWords.height + Style.stepTight - horizon.lineY : Style.stepItem
                width: horizon.thin; height: Math.max(0, note.modelData.down - y); color: Theme.tint(0.34)
            }
            Column {
                x: note.modelData.left ? -note.modelData.w - Style.stepItem : Style.stepItem
                y: note.modelData.down - horizon.labelHeight
                width: note.modelData.w
                Word { width: parent.width; text: note.modelData.title; font.weight: Font.DemiBold; dim: note.open ? 1 : horizon.quiet }
                Row {
                    spacing: Style.stepGroup
                    Word { id: byWhom; text: note.modelData.small; font.pixelSize: Style.caption; dim: horizon.quiet }
                    Word {
                        anchors.baseline: byWhom.baseline
                        visible: !note.open || note.busy
                        text: note.busy ? Words.tr("Putting it back") : note.modelData.change.state === "never" ? Words.tr("Cannot be taken back") : Words.tr("Put back")
                        font.pixelSize: Style.caption; dim: horizon.photo ? horizon.quiet : Style.textFaint
                    }
                    Word {
                        anchors.baseline: byWhom.baseline
                        visible: note.open && !note.busy
                        text: Words.tr("Undo"); font.pixelSize: Style.caption; font.weight: Font.DemiBold
                        font.underline: undoArea.containsMouse
                        opacity: undoArea.pressed ? Style.textDim : 1
                        Rectangle { y: parent.height; width: parent.width; height: horizon.thin; color: Theme.tint(0.5); visible: !undoArea.containsMouse }
                        Accessible.role: Accessible.Button
                        Accessible.name: Words.tr("Undo") + " · " + note.modelData.title
                        Accessible.onPressAction: horizon.undo(note.modelData.change)
                        MouseArea {
                            id: undoArea
                            anchors.fill: parent; anchors.margins: -Style.stepItem
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: horizon.undo(note.modelData.change)
                        }
                    }
                }
            }
        }
    }
    // More than hang here are in Earlier.
    Word {
        id: more
        visible: horizon.changes.length > horizon.hanging.length && horizon.ready
        x: horizon.margin; y: Math.round(horizon.height - horizon.bottomRoom - height - Style.stepItem)
        text: Words.n(horizon.changes.length - horizon.hanging.length, "{n} earlier change", "{n} earlier changes")
        font.pixelSize: Style.caption; dim: horizon.quiet; font.underline: moreArea.containsMouse
        MouseArea { id: moreArea; anchors.fill: parent; anchors.margins: -Style.stepItem; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["takumi", "earlier", "open", "today"]) }
    }

    // ---- Now

    Item {
        x: Math.round(horizon.nowX); y: Math.round(horizon.lineY)
        Dot { across: Style.space(28); color: Theme.accentTint(0.26) }
        Dot { across: Style.stepGroup; color: Theme.accent }
    }
    Column {
        id: nowWords
        x: Math.round(Math.min(horizon.nowX + Style.stepTight, horizon.width - width - horizon.margin))
        y: Math.round(horizon.lineY + Style.stepBlock)
        Row {
            spacing: Style.stepSnug
            Word { id: hour; text: Style.formatLockTime(clock.date); font.pixelSize: Style.display; font.weight: Font.Medium }
            Word { anchors.baseline: hour.baseline; visible: text !== ""; text: Style.formatMeridiem(clock.date); dim: horizon.quiet }
        }
        Word {
            id: until
            readonly property var next: horizon.timed.find(c => c.t > horizon.now) ?? null
            readonly property int wait: next ? Math.ceil((next.t - horizon.now) / 60) : 0
            readonly property int most: Style.space(320)
            // A long name gives way, never the minutes: they are what the line is for.
            function told(what) { return Words.tr("{what} in {time}", { what: what, time: horizon.minutesWords(wait) }); }
            readonly property string what: next ? next.title || Words.tr("Timer") : ""
            visible: !!next; width: Math.min(implicitWidth, most)
            text: next ? told(untilSize.elidedText(what, Text.ElideRight, most - Style.stepTight - untilSize.advanceWidth(told("")))) : ""
            dim: horizon.quiet
            FontMetrics { id: untilSize; font: until.font }
        }
    }
    MouseArea {
        x: nowWords.x; y: nowWords.y; width: nowWords.width; height: nowWords.height
        cursorShape: Qt.PointingHandCursor; onClicked: horizon.openToday()
        Accessible.role: Accessible.Button
        Accessible.name: Words.tr("Today") + " · " + Style.formatTime(clock.date)
        Accessible.onPressAction: horizon.openToday()
    }

    // ---- The hand on the line

    readonly property real pointerX: held.mouseX + held.x
    MouseArea {
        id: held
        x: horizon.xOf(horizon.day.from); width: Math.max(0, horizon.nowX - x - Style.stepItem)
        y: Math.round(horizon.lineY - horizon.tallest); height: horizon.tallest + Style.stepBlock
        enabled: !horizon.sharing && horizon.ready
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => horizon.goTo(mouse.x + x)
        onPositionChanged: mouse => { if (pressed) horizon.goTo(mouse.x + x); }
        Accessible.role: Accessible.Button
        Accessible.name: Words.tr("Go back along the day")
    }
    Item {      // where a press would take you
        id: hover
        visible: held.containsMouse && !horizon.back
        x: Math.round(horizon.pointerX); y: Math.round(horizon.lineY)
        Dot { across: Style.stepGroup }
        Rectangle {
            x: Math.round(-width / 2); y: Style.stepBlock - Style.stepHair; width: hoverTime.implicitWidth + Style.stepBlock; height: hoverTime.implicitHeight + Style.stepSnug
            radius: Style.slotRadius; color: Theme.surface; border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
            Label { id: hoverTime; anchors.centerIn: parent; text: horizon.clockOf(horizon.timeAt(horizon.pointerX)); font.pixelSize: Style.caption }
        }
    }
    Item {      // the moment held
        visible: horizon.back
        x: horizon.whole(horizon.xOf(horizon.at)); y: Math.round(horizon.lineY)
        Rectangle { y: card.y + card.height + Style.stepTight - horizon.lineY; width: horizon.thin; height: -y; color: Theme.foreground }
        Dot { across: Style.space(18) }
    }
    Item {
        id: card
        readonly property real stage: Math.min(Style.space(190), horizon.lineY - horizon.topRoom - horizon.tallest * 0.5 - deed.height - Style.space(60))
        readonly property real full: Math.min(horizon.lane, Style.space(460))
        readonly property var shown: horizon.desk ? Line.miniature(horizon.desk.w.slice(0, 6), full, stage, Style.stepItem) : []
        visible: horizon.back
        // Alone with a moment and no windows it is as wide as its words.
        width: shown.length ? full : Math.min(horizon.lane, when.implicitWidth + howMany.implicitWidth + earlier.width + Style.space(28))
        height: (shown.length ? stage + Style.stepGroup : 0) + deed.height
        x: Math.round(Math.max(horizon.margin, Math.min(horizon.width - horizon.margin - width, horizon.xOf(horizon.at) - width / 2)))
        y: Math.round(horizon.topRoom + Style.space(28) + (shown.length ? 0 : stage + Style.stepGroup))
        HoverHandler { id: overCard }
        MouseArea { anchors.fill: parent }      // a press on the card is not a press beside it
        Repeater {
            model: card.shown
            Rectangle {
                id: pane
                required property var modelData
                x: Math.round(modelData.x); y: Math.round(modelData.y); width: Math.round(modelData.w); height: Math.round(modelData.h)
                radius: Style.rowRadius; color: Theme.surface
                border.width: Style.hairline; border.color: Theme.tint(modelData.front ? 0.5 : 0.18)
                readonly property bool low: height < Style.space(112)
                AppIcon {
                    id: face
                    x: Style.stepGroup; y: pane.low ? Math.round((pane.height - height) / 2) : Style.stepGroup
                    size: pane.low ? Style.iconSlot : Style.space(36); name: pane.modelData.name
                    source: horizon.iconFor(pane.modelData.icon)
                }
                Column {
                    x: pane.low ? face.x + face.width + Style.stepItem : Style.stepGroup
                    y: pane.low ? Math.round((pane.height - height) / 2) : pane.height - height - Style.stepGroup
                    width: pane.width - x - Style.stepGroup
                    Label {
                        width: parent.width; font.weight: Font.DemiBold
                        text: Line.bare(pane.modelData.title, pane.modelData.name) || pane.modelData.name
                        wrapMode: Text.Wrap; maximumLineCount: pane.low ? 1 : 3
                    }
                    Label { width: parent.width; visible: text !== "" && !pane.low; text: (Line.bare(pane.modelData.title, pane.modelData.name) || pane.modelData.name) !== pane.modelData.name ? pane.modelData.name : ""; font.pixelSize: Style.caption; dim: horizon.quiet }
                }
            }
        }
        Item {
            id: deed
            y: parent.height - height; width: parent.width; height: Style.menuRow
            Word { id: when; anchors.verticalCenter: parent.verticalCenter; text: horizon.clockOf(horizon.at); font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
            Word {     // the windows name themselves over it: here it is how many
                id: howMany
                anchors { left: when.right; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                dim: horizon.quiet
                text: !horizon.desksRead ? "" : horizon.desk?.w.length ? Words.n(horizon.desk.w.length, "{n} window", "{n} windows")
                    : Line.busyAt(horizon.day.work, horizon.at) ? Words.tr("The windows were not noted") : Words.tr("Nothing was in front")
            }
            AppAction {
                id: earlier
                anchors { right: again.visible ? again.left : parent.right; rightMargin: again.visible ? Style.stepSnug : 0; verticalCenter: parent.verticalCenter }
                width: earlierWord.implicitWidth + Style.space(24); height: parent.height; flat: true
                accessibleName: Words.tr("Show this moment in Earlier")
                Word { id: earlierWord; anchors.centerIn: parent; text: Words.tr("Earlier") }
                onClicked: { Quickshell.execDetached(["takumi", "earlier", "open", "today " + Qt.formatTime(new Date(horizon.at * 1000), "HH:mm")]); horizon.leave(); }
            }
            AppAction {
                id: again
                visible: card.shown.length > 0
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: againWord.implicitWidth + Style.space(28); height: parent.height; primary: true
                accessibleName: againWord.text
                Label { id: againWord; anchors.centerIn: parent; text: Words.tr("Open it like this"); color: again.ink; font.weight: Font.DemiBold }
                onClicked: { opener.command = ["takumi", "earlier", "reopen", String(horizon.at)]; opener.running = true; horizon.leave(); }
            }
        }
    }
    function iconFor(icon) { return !icon ? "" : icon.startsWith("/") ? "file://" + icon : Quickshell.hasThemeIcon(icon) ? Quickshell.iconPath(icon, true) : ""; }

    // Words that lie on the picture. The mist answers for the ground; a star, a branch or a thread of gold that runs
    // right under a letter is parted from it by a hair of the background, not seen where there is none.
    component Word: Label {
        style: horizon.photo || horizon.disc ? Text.Outline : Text.Normal
        styleColor: Theme.withAlpha(Theme.background, 0.6)
    }
    component Glow: Rectangle {
        y: -Style.space(32); height: Style.space(64)
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.accentTint(0) }
            GradientStop { position: 0.42; color: Theme.accentTint(0.16) }
            GradientStop { position: 0.5; color: Theme.accentTint(0.62) }
            GradientStop { position: 0.58; color: Theme.accentTint(0.16) }
            GradientStop { position: 1; color: Theme.accentTint(0) }
        }
    }
    // A mark on the line, its middle on the line's own: odd across, as the line is one or three.
    component Dot: Rectangle {
        property int across: Style.stepItem
        width: across | 1; height: width; radius: width / 2
        x: -(width - 1) / 2; y: x; color: Theme.foreground
    }

    // A dashed outline without a floor: a thing that has not happened yet does not stand on the line.
    component Dashes: Item {
        id: dashes
        readonly property int dash: Style.stepTight
        property bool point: false      // a moment, a reminder: one stem
        // Whole dashes only, one in each corner and one on the line: the gaps give way.
        readonly property var across: Line.dashes(width, dash)
        readonly property var down: Line.dashes(height, dash)
        Repeater { model: dashes.point ? [] : dashes.across
            Rectangle { required property real modelData; x: modelData; width: Math.min(dashes.dash, dashes.width); height: horizon.thin; color: Theme.tint(0.6) } }
        Repeater { model: dashes.down
            Item {
                required property real modelData
                y: modelData; width: dashes.width; height: Math.min(dashes.dash, dashes.height)
                Rectangle { width: horizon.thin; height: parent.height; color: Theme.tint(0.6) }
                Rectangle { visible: !dashes.point; x: parent.width - width; width: horizon.thin; height: parent.height; color: Theme.tint(0.6) }
            } }
    }
}
