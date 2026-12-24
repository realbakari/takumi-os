// The Horizon: today as one line across the Sky, on every workspace with nothing open. Behind you, each stretch you
// worked is a bead on the line, as long as it lasted, with its app standing on it; ahead, what is still to come is
// hollow, with its name on a flag; under the line hangs what was changed for you, each with its Undo. Point at a
// stretch for its minutes; press the line to go back: how your windows stood then, and one button that puts them back.
// What it knows is takumi earlier horizon (lib/horizon.sh): app names and minutes. Titles come only when you go back
// (takumi earlier desks) and leave when you do; while the screen is shared no name shows at all. The picture stays
// itself: names stand on flags of their own, and only the few bare words get a shade. See docs/earlier.md, "The Horizon".
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "../Look/Dates.js" as Dates
import "../Look/Horizon.js" as Line
import "../Look/Undo.js" as Undo

Item {
    id: horizon
    required property bool shown
    required property real lineY            // where the line runs, in the picture when it has a horizon (SkyCanvas.dayLine)
    required property var sky               // the SkyCanvas behind: its picture, and what of it lies behind words
    readonly property bool photo: sky.probed && sky.targetWallpaper !== ""
    readonly property var disc: photo ? null : sky.disc     // the painted sun or moon {x, y, r}: no name is written on it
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
    onShownChanged: { if (shown) read(); else leave(); }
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
    readonly property real scaling: sky.scaling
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
    readonly property int bead: Style.space(4)                  // a stretch, or a thing to come, on the line
    readonly property int face: Style.restAppIcon               // the app standing on it
    readonly property int foot: Style.space(10)                 // between the line and what stands over it
    readonly property int flagHeight: Style.space(30)
    readonly property int tall: foot + face + Style.stepItem    // the line's own room, icons and all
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
        if (!all) return !work.length && ready && day.history === "on" ? Words.tr("What you work on will stand on this line.") : "";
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
        if (sharing || now <= day.from) return;
        at = Math.max(day.from, Math.floor(t / 60) * 60);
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
        undoing = Line.keyOf(c); undoer.what = Words.tr(c.title); undoer.command = c.run; undoer.running = true;
    }
    function whoIs(c) { return c.who === "ask" ? Words.tr("Ask") : Line.who(c.who); }

    // ---- The ground. The picture is read once, small; behind bare words lies a shade of the theme's own background,
    // as deep as the words there need to read at 4.5:1 and no deeper: none at all over a picture that is already quiet
    // there. So the picture stays itself, and any picture of yours works.

    readonly property real quiet: photo ? (1 + Style.textDim) / 2 : Style.textDim      // the second line of a label
    readonly property bool ridged: sky.ridged && photo      // the picture draws a bright line of its own where the day's goes
    onRidgedChanged: heal.look()
    // A picture's own bright line would run on beside the day's, doubled. It is healed: what lies just over it and just
    // under it is drawn on to meet where the day's line covers the join.
    Canvas {
        id: heal
        opacity: horizon.ridged ? 1 : 0         // hidden, a Canvas never gets to load its picture
        y: Math.round(horizon.lineY) - horizon.sky.seam; width: parent.width; height: 2 * horizon.sky.seam
        property url photograph: ""
        function look() {
            if (photograph.toString() !== "") unloadImage(photograph);
            photograph = "";
            if (!available || !horizon.ridged) return;
            photograph = horizon.sky.targetWallpaper;
            if (!isImageLoaded(photograph)) loadImage(photograph);
            if (isImageLoaded(photograph)) requestPaint();      // one already in memory is there at once, and never says so
        }
        onAvailableChanged: look()
        onImageLoaded: requestPaint()
        onPaint: {
            if (photograph.toString() === "" || !isImageLoaded(photograph)) return;
            const ctx = getContext("2d"), pull = height / 4, x0 = (width - horizon.sky.shotW) / 2, y0 = (horizon.height - horizon.sky.shotH) / 2;
            ctx.clearRect(0, 0, width, height);
            // Two rows of it, pulled out over half the strip each.
            for (const [from, to] of [[y, 0], [y + height - 2, height / 2]]) {
                ctx.save(); ctx.beginPath(); ctx.rect(0, to, width, height / 2); ctx.clip();
                ctx.drawImage(photograph, x0, to + (y0 - from) * pull, horizon.sky.shotW, horizon.sky.shotH * pull);
                ctx.restore();
            }
            unloadImage(photograph); photograph = "";
        }
    }
    function hazeAt(x, y, w, h) { return sky.hazeAt(x, y, w, h, quiet); }
    // Two places have bare words, and only they are shaded, each as deep as its hardest spot needs: the sentence, from
    // the picture's corner outwards, and the ground under the line, where the hours are. The sky over the line is the
    // picture's own.
    readonly property real mistTop: hazeAt(words.x, words.y, words.widest, words.height)
    readonly property real mistUnder: hazeAt(margin / 2, lineY + Style.stepBlock, width - margin, Style.stepBlock)
    Shade {
        x: words.x; y: words.y; width: words.widest; height: words.height
        depth: horizon.mistTop; feather: Style.space(130)
        opacity: words.opacity
    }
    Rectangle {
        readonly property real deep: nowWords.y + nowWords.height + Style.stepItem - horizon.lineY       // as deep as the words go
        readonly property real fade: Math.min(Style.space(150), horizon.height - horizon.lineY - deep)
        visible: horizon.mistUnder > 0
        y: Math.round(horizon.lineY); width: parent.width; height: Math.max(1, Math.round(deep + fade))
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.withAlpha(Theme.background, horizon.mistUnder * 0.5) }
            GradientStop { position: 0.08; color: Theme.withAlpha(Theme.background, horizon.mistUnder) }
            GradientStop { position: 0.3; color: Theme.withAlpha(Theme.background, horizon.mistUnder) }
            GradientStop { position: 0.45; color: Theme.withAlpha(Theme.background, horizon.mistUnder * 0.84) }
            GradientStop { position: 0.65; color: Theme.withAlpha(Theme.background, horizon.mistUnder * 0.5) }
            GradientStop { position: 0.85; color: Theme.withAlpha(Theme.background, horizon.mistUnder * 0.14) }
            GradientStop { position: 1; color: Theme.withAlpha(Theme.background, 0) }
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
        Word { shade: horizon.mistTop; text: Words.locale.toString(clock.date, Dates.dayMonth(Words.locale.dateFormat(Locale.LongFormat))); dim: horizon.quiet }
        Word { shade: horizon.mistTop; width: parent.width; text: horizon.sentence; font.pixelSize: Style.display; font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Word { shade: horizon.mistTop; width: parent.width; visible: text !== ""; text: horizon.second; dim: horizon.quiet }
        Word {
            shade: horizon.mistTop; width: parent.width; visible: horizon.allDay.length > 0; dim: horizon.quiet
            text: Words.tr("All day") + " · " + horizon.allDay.map(c => c.title).join(", ")
        }
    }

    MouseArea {
        x: words.x; y: words.y; width: Math.min(words.width, words.widest); height: words.height
        enabled: horizon.ready && !horizon.back && !horizon.sharing
        cursorShape: Qt.PointingHandCursor
        onClicked: horizon.openToday()
        Accessible.role: Accessible.Button
        Accessible.name: Words.tr("Today") + " · " + horizon.sentence
        Accessible.onPressAction: horizon.openToday()
    }

    // ---- The line: the day so far is lit, brightest where it is now, and the rest is still to be drawn

    Item {
        id: line
        y: Math.round(horizon.lineY); width: parent.width; height: 2
        // A hair of the background under it, so it holds over a bright sky as over a dark one.
        Rectangle { visible: horizon.photo; y: -1; width: parent.width; height: 4; color: Theme.withAlpha(Theme.background, 0.3) }
        Rectangle { x: horizon.nowX; width: parent.width - x; height: horizon.thin; y: 1 - height / 2; color: Theme.tint(0.5) }
        Rectangle {
            width: horizon.nowX; height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.accentTint(0.12) }
                GradientStop { position: 1; color: Theme.accent }
            }
        }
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

    // ---- What you worked on: a bead as long as it took, and its app standing on it

    FontMetrics { id: nameSize; font.family: Style.uiFamily; font.pixelSize: Style.body; font.weight: Font.DemiBold }
    FontMetrics { id: smallSize; font.family: Style.uiFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
    // The most a flag needs for its words: the name, then what is said of it, then a word to press. At 1x each letter
    // stands on whole pixels, a little wider than it was drawn, so there is slack; the flag itself takes what it needs.
    function flagWide(name, small, act) {
        const room = (metrics, words) => words ? Math.ceil(metrics.advanceWidth(words) * 1.08) + 2 : 0;
        const words = [room(nameSize, name), room(smallSize, small), act ? room(smallSize, act) + Style.stepItem : 0].filter(w => w > 0);
        return words.reduce((n, w) => n + w, 0) + (words.length - 1) * Style.stepItem + 2 * Style.space(10);
    }
    readonly property var done: {
        const all = work.map(w => ({ x: xOf(w.t), w: Math.max(Style.stepSnug, xOf(w.end) - xOf(w.t)), minutes: w.minutes, name: w.name, icon: w.icon, t: w.t, end: w.end }));
        const at = Line.stand(all, face, Style.stepTight, Style.stepItem, width - Style.stepItem);
        all.forEach((o, i) => o.at = at[i]);
        return all;
    }
    property int overIcon: -1
    onDoneChanged: overIcon = -1
    Repeater {
        model: horizon.done
        Item {
            id: thing
            required property var modelData
            required property int index
            readonly property bool holds: horizon.back && horizon.at >= modelData.t - 60 && horizon.at < modelData.end
            readonly property bool lit: holds || (!horizon.back && (horizon.pointedAt < 0 || horizon.pointedAt === index))
            opacity: lit ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Style.recolor } }
            z: 1
            Bead { x: Math.round(thing.modelData.x); width: Math.round(thing.modelData.w) }
            AppIcon {
                visible: thing.modelData.at !== null
                x: Math.round(thing.modelData.at ?? 0); y: Math.round(horizon.lineY) - horizon.foot - height
                size: horizon.face; name: thing.modelData.name; source: Faces.find(thing.modelData.icon)
                // A short stretch can be narrower than its icon. Always
                // start inside that stretch, then scrub by position.
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: horizon.overIcon = thing.index
                    onExited: if (horizon.overIcon === thing.index) horizon.overIcon = -1
                    onPressed: horizon.goTo(horizon.iconX(thing.modelData))
                    onPositionChanged: mouse => {
                        if (pressed && !containsMouse) horizon.goTo(mouse.x + parent.x);
                    }
                }
            }
        }
    }
    function iconX(stretch) { return xOf((stretch.t + stretch.end) / 2); }
    readonly property int pointedAt: {
        if (!hover.visible) return -1;
        if (overIcon >= 0) return overIcon;
        return done.findIndex(d => pointerX >= d.x && pointerX <= d.x + d.w);
    }

    // ---- What is to come: hollow, for it has not happened, its name on a flag

    readonly property var ahead: {
        void Words.catalog;
        const out = [], next = timed.find(c => c.t > now);
        for (const c of timed) {
            const x = Math.max(nowX, xOf(c.t)), moment = c.end - c.t < 60, name = c.title || Words.tr("Timer");
            const when = c.t <= now ? Words.tr("until {time}", { time: clockOf(c.end) })
                : clockOf(c.t) + (c === next ? " · " + Words.tr("in {time}", { time: minutesWords(Line.minutesTo(c.t, now)) }) : "");
            out.push({ x: x, w: moment ? 0 : Math.max(Style.stepItem, xOf(c.end) - x), up: Style.stepItem, lw: Math.min(Style.space(340), flagWide(name, when)), name: name, small: when, need: true });
        }
        // Beside the sentence there is all of the sky to rise into; under it, up to it.
        const clear = words.x + words.widest + Style.stepRegion, right = width - Style.stepBlock, sky = lineY - topRoom - Style.stepBlock;
        for (const o of out) if (Math.min(o.x, right - o.lw) > clear) o.ceiling = sky;
        const kept = done.filter(d => d.at !== null).map(d => ({ x: d.at, w: face + Style.stepTight, lo: 0, hi: tall }));
        if (disc) kept.push({ x: disc.x - disc.r * 1.4, w: disc.r * 2.8, lo: lineY - disc.y - disc.r * 1.4, hi: lineY - disc.y + disc.r * 1.4 });
        const spots = Line.above(out, flagHeight, Style.stepItem, right, lineY - words.y - words.height - Style.stepRegion, kept);
        out.forEach((o, i) => o.spot = spots[i]);
        return out;
    }
    property int aheadAt: -1
    Repeater {
        model: horizon.ahead
        Item {
            id: coming
            required property var modelData
            required property int index
            readonly property bool own: !!modelData.spot
            readonly property bool pointed: horizon.aheadAt === index
            readonly property bool covered: own && horizon.covers(modelData)
            // One with no room of its own is read by pointing at it on the line.
            readonly property bool said: !covered && (own || pointed)
            z: pointed ? 3 : 2
            Bead { x: Math.round(coming.modelData.x - (still ? width / 2 : 0)); hollow: true; still: coming.modelData.w === 0; width: still ? height : Math.round(coming.modelData.w) }
            Rectangle {     // the staff
                visible: flag.visible
                x: Math.round(coming.modelData.x); y: flag.y + flag.height; width: horizon.thin; height: Math.max(0, Math.round(horizon.lineY) - y - Style.stepTight)
                color: Theme.tint(0.6); opacity: flag.opacity
            }
            Flag {
                id: flag
                x: Math.round(coming.own ? coming.modelData.spot.x : Math.min(coming.modelData.x, horizon.width - width - Style.stepBlock))
                y: Math.round(horizon.lineY - (coming.own ? coming.modelData.spot.lo : horizon.foot) - height)
                most: coming.modelData.lw
                staff: x === Math.round(coming.modelData.x) ? "down" : ""
                name: coming.modelData.name; small: coming.modelData.small
                lit: comingArea.containsMouse
                opacity: coming.said ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Style.fade } }
                MouseArea { id: comingArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: horizon.openToday() }
                Accessible.role: Accessible.Button
                Accessible.name: name + ", " + small
                Accessible.onPressAction: horizon.openToday()
            }
            MouseArea {
                x: coming.modelData.x - Style.stepItem; y: horizon.lineY - Style.stepItem; width: coming.modelData.w + 2 * Style.stepItem; height: 2 * Style.stepItem
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: horizon.aheadAt = containsMouse ? coming.index : horizon.aheadAt === coming.index ? -1 : horizon.aheadAt
                onClicked: horizon.openToday()
            }
        }
    }
    // While you are back, a flag under the card makes way for it.
    function covers(o) {
        return back && !!o.spot && lineY - o.spot.lo - flagHeight < card.y + card.height + Style.stepItem && o.spot.x < card.x + card.width + Style.stepItem && o.spot.x + o.lw > card.x - Style.stepItem;
    }

    // ---- What was changed for you

    readonly property int hangStep: flagHeight + Style.space(10)
    readonly property int hangBase: Style.space(62) + flagHeight        // the first clears the time under the line
    readonly property int hangRoom: Math.max(0, Math.min(4, Math.floor((height - bottomRoom - lineY - hangBase - Style.stepBlock) / hangStep) + 1))
    function wayBack(c) { return c.state === "left" ? (c.stays ? Words.tr("Undo in part") : Words.tr("Undo")) : c.state === "undone" ? Words.tr("Put back") : Undo.title(c.state, Words.tr); }
    // One that goes back in part says what stays at the first press, and goes back at the second (docs/undo.md).
    property string telling: ""             // the change that says so now (Line.keyOf)
    Timer { id: told; interval: 8000; onTriggered: horizon.telling = "" }
    function press(c) {
        const k = Line.keyOf(c);
        if (c.stays && telling !== k) { telling = k; told.restart(); return; }
        telling = ""; undo(c);
    }
    readonly property var hanging: {
        void Words.catalog;
        const some = changes.slice(-hangRoom || changes.length).slice(0, hangRoom);
        const out = some.map(c => {
            const title = Undo.brief(Words.tr(c.title)) + (c.more > 0 ? " " + Words.tr("and {n} more", { n: c.more }) : ""), small = whoIs(c) + ", " + clockOf(c.t), stays = c.stays ? Words.tr(c.stays) : "";
            return { x: xOf(c.t), change: c, title: title, small: small, stays: stays,
                     w: Math.min(Style.space(560), Math.max(flagWide(title, small, wayBack(c)), flagWide(title, small, Words.tr("Putting it back")), c.state === "left" && stays ? flagWide(title, stays, Words.tr("Undo")) : 0)) };
        });
        const spots = Line.below(out, hangBase, hangStep, flagHeight, 0, Style.stepItem, width - Style.stepItem) ?? [];
        out.forEach((o, i) => { o.down = spots[i].down; o.left = spots[i].left; });
        return out;
    }
    Repeater {
        model: horizon.hanging
        Item {
            id: note
            required property var modelData
            readonly property bool open: modelData.change.state === "left"
            readonly property bool busy: horizon.undoing === Line.keyOf(modelData.change)
            readonly property bool telling: open && !busy && horizon.telling === Line.keyOf(modelData.change)
            readonly property bool underNow: modelData.x > nowWords.x - Style.stepItem && modelData.x < nowWords.x + nowWords.width + Style.stepItem
            x: horizon.whole(modelData.x); y: Math.round(horizon.lineY)
            Dot {}
            Rectangle {
                y: note.underNow ? nowWords.y + nowWords.height + Style.stepTight - horizon.lineY : Style.stepItem
                width: horizon.thin; height: Math.max(0, tag.y - y); color: Theme.tint(0.6)
            }
            Flag {
                id: tag
                x: note.modelData.left ? -width + 1 : 0
                y: note.modelData.down - height
                most: note.modelData.w
                staff: note.modelData.left ? "up left" : "up"
                name: note.modelData.title; small: note.telling ? note.modelData.stays : note.modelData.small
                quiet: !note.open
                act: note.busy ? Words.tr("Putting it back") : note.telling ? Words.tr("Undo") : horizon.wayBack(note.modelData.change)
                pressable: note.open && !note.busy
                actName: horizon.wayBack(note.modelData.change) + " · " + note.modelData.title + (note.modelData.stays ? " · " + note.modelData.stays : "")
                onActed: horizon.press(note.modelData.change)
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
        x: Math.round(horizon.nowX); y: Math.round(horizon.lineY) + 1; z: 1
        Dot { across: Style.space(26); color: Theme.accentTint(0.24) }
        Dot { across: Style.stepGroup; color: Theme.accent; border.width: horizon.photo ? 1 : 0; border.color: Theme.withAlpha(Theme.background, 0.4) }
    }
    Row {
        id: nowWords
        x: Math.round(Math.min(horizon.nowX + Style.stepTight, horizon.width - width - horizon.margin))
        y: Math.round(horizon.lineY + Style.stepBlock)
        spacing: Style.stepSnug
        Word { id: hour; text: Style.formatLockTime(clock.date); font.pixelSize: Style.display; font.weight: Font.Medium }
        Word { anchors.baseline: hour.baseline; visible: text !== ""; text: Style.formatMeridiem(clock.date); dim: horizon.quiet }
    }
    MouseArea {
        x: nowWords.x; y: nowWords.y; width: nowWords.width; height: nowWords.height
        cursorShape: Qt.PointingHandCursor; onClicked: horizon.openToday()
        Accessible.role: Accessible.Button
        Accessible.name: Words.tr("Today") + " · " + Style.formatTime(clock.date)
        Accessible.onPressAction: horizon.openToday()
    }

    // ---- The hand on the line

    MouseArea {
        x: horizon.nowX - Style.stepItem; y: horizon.lineY - Style.stepItem
        width: parent.width - x; height: 2 * Style.stepItem
        cursorShape: Qt.PointingHandCursor
        onClicked: horizon.openToday()
    }
    readonly property real pointerX: done[overIcon] ? iconX(done[overIcon]) : held.mouseX + held.x
    MouseArea {
        id: held
        x: horizon.xOf(horizon.day.from); width: Math.max(0, horizon.nowX - x - Style.stepItem)
        y: Math.round(horizon.lineY - horizon.tall); height: horizon.tall + Style.stepBlock
        enabled: !horizon.sharing && horizon.ready
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => horizon.goTo(mouse.x + x)
        onPositionChanged: mouse => { if (pressed) horizon.goTo(mouse.x + x); }
        Accessible.role: Accessible.Button
        Accessible.name: Words.tr("Go back along the day")
    }
    Item {      // where a press would take you, and what you did then
        id: hover
        visible: (held.containsMouse || !!horizon.done[horizon.overIcon]) && !horizon.back
        x: Math.round(horizon.pointerX); y: Math.round(horizon.lineY) + 1
        z: 3
        Dot { across: Style.stepGroup }
        Flag {
            x: Math.round(Math.max(Style.stepItem, Math.min(horizon.width - width - Style.stepItem, horizon.pointerX - width / 2)) - hover.x); y: Style.stepBlock - 1
            name: horizon.clockOf(horizon.timeAt(horizon.pointerX)); small: Words.tr("press to go back")
        }
        Flag {
            readonly property var what: horizon.done[horizon.pointedAt] ?? null
            visible: !!what
            x: Math.round((what ? Math.max(Style.stepItem, Math.min(horizon.width - width - Style.stepItem, what.x + (what.w - width) / 2)) : 0) - hover.x); y: -horizon.tall - height
            name: what?.name ?? ""; small: what ? horizon.minutesWords(what.minutes) + " · " + Words.tr("{from} to {to}", { from: horizon.clockOf(what.t), to: horizon.clockOf(what.end) }) : ""
        }
    }
    Item {      // the moment held
        visible: horizon.back
        x: horizon.whole(horizon.xOf(horizon.at)); y: Math.round(horizon.lineY) + 1
        Rectangle { y: card.y + card.height - parent.y; width: horizon.thin; height: -y; color: Theme.tint(0.7) }
        Dot { across: Style.space(16) }
    }
    Rectangle {
        id: card
        readonly property int pad: Style.stepBlock
        readonly property real stage: Math.min(Style.space(190), horizon.lineY - horizon.topRoom - horizon.tall - deed.height - 2 * pad - Style.space(52))
        readonly property real full: Math.min(horizon.lane, Style.space(480))
        readonly property var shown: horizon.desk ? Line.miniature(horizon.desk.w.slice(0, 6), full - 2 * pad, stage, Style.stepItem) : []
        visible: horizon.back
        z: 4
        // Alone with a moment and no windows it is as wide as its words.
        width: shown.length ? full : Math.min(horizon.lane, when.implicitWidth + howMany.implicitWidth + earlier.width + Style.space(28) + 2 * pad)
        height: (shown.length ? stage + Style.stepGroup : 0) + deed.height + 2 * pad
        x: Math.round(Math.max(horizon.margin, Math.min(horizon.width - horizon.margin - width, horizon.xOf(horizon.at) - width / 2)))
        y: Math.round(horizon.topRoom + Style.stepRegionWide + (shown.length ? 0 : stage + Style.stepGroup))
        radius: Style.coreOpenRadius; color: Theme.withAlpha(Theme.surface, Style.coreFillOpen)
        border.width: Style.hairline; border.color: Theme.tint(Style.rimTop)
        Elevation { z: -1; anchors.fill: parent; level: 8; radius: card.radius }
        HoverHandler { id: overCard }
        MouseArea { anchors.fill: parent }      // a press on the card is not a press beside it
        Repeater {
            model: card.shown
            Rectangle {
                id: pane
                required property var modelData
                x: card.pad + Math.round(modelData.x); y: card.pad + Math.round(modelData.y); width: Math.round(modelData.w); height: Math.round(modelData.h)
                radius: Style.slotRadius; color: Theme.tint(modelData.front ? Style.fillCurrent : Style.fillField)
                border.width: Style.hairline; border.color: Theme.tint(modelData.front ? 0.4 : Style.lineHair)
                readonly property bool low: height < Style.space(112)
                AppIcon {
                    id: appFace
                    x: Style.stepGroup; y: pane.low ? Math.round((pane.height - height) / 2) : Style.stepGroup
                    size: pane.low ? Style.iconSlot : Style.space(36); name: pane.modelData.name
                    source: Faces.find(pane.modelData.icon)
                }
                Column {
                    x: pane.low ? appFace.x + appFace.width + Style.stepItem : Style.stepGroup
                    y: pane.low ? Math.round((pane.height - height) / 2) : pane.height - height - Style.stepGroup
                    width: pane.width - x - Style.stepGroup
                    Label {
                        width: parent.width; font.weight: Font.DemiBold
                        text: Line.bare(pane.modelData.title, pane.modelData.name) || pane.modelData.name
                        wrapMode: Text.Wrap; maximumLineCount: pane.low ? 1 : 3
                    }
                    Label { width: parent.width; visible: text !== "" && !pane.low; text: (Line.bare(pane.modelData.title, pane.modelData.name) || pane.modelData.name) !== pane.modelData.name ? pane.modelData.name : ""; font.pixelSize: Style.caption; dim: Style.textDim }
                }
            }
        }
        Item {
            id: deed
            x: card.pad; y: parent.height - height - card.pad; width: parent.width - 2 * card.pad; height: Style.menuRow
            Label { id: when; anchors.verticalCenter: parent.verticalCenter; text: horizon.clockOf(horizon.at); font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
            Label {     // the windows name themselves over it: here it is how many
                id: howMany
                anchors { left: when.right; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                dim: Style.textDim
                text: !horizon.desksRead ? "" : horizon.desk?.w.length ? Words.n(horizon.desk.w.length, "{n} window", "{n} windows")
                    : Line.busyAt(horizon.day.work, horizon.at) ? Words.tr("The windows were not noted") : Words.tr("Nothing was in front")
            }
            AppAction {
                id: earlier
                anchors { right: again.visible ? again.left : parent.right; rightMargin: again.visible ? Style.stepSnug : 0; verticalCenter: parent.verticalCenter }
                width: earlierWord.implicitWidth + Style.space(24); height: parent.height; flat: true
                accessibleName: Words.tr("Show this moment in Earlier")
                Label { id: earlierWord; anchors.centerIn: parent; text: Words.tr("Earlier") }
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

    // Words that lie on the picture. The shade answers for the ground; where one was needed, a star, a branch or a
    // thread of gold that runs right under a letter is parted from it by a hair of the background as well.
    component Word: Label {
        property real shade: horizon.mistUnder
        style: horizon.disc || shade > 0 ? Text.Outline : Text.Normal
        styleColor: Theme.withAlpha(Theme.background, 0.5)
    }
    // A mark on the line, its middle on the line's own: odd across, as the line is one or three.
    component Dot: Rectangle {
        property int across: Style.stepItem
        width: across | 1; height: width; radius: width / 2
        x: -(width - 1) / 2; y: x; color: Theme.foreground
    }

    // A stretch of the day on the line, solid when it was and hollow while it is to come; a moment is a ring.
    component Bead: Rectangle {
        property bool hollow: false
        property bool still: false
        height: still ? Style.space(10) : hollow ? Style.stepItem : horizon.bead
        y: Math.round(horizon.lineY + 1 - height / 2)
        radius: height / 2
        color: hollow ? Theme.background : Theme.foreground
        border.width: hollow ? Style.hairline * 1.5 : 0; border.color: Theme.foreground
        Rectangle { z: -1; visible: horizon.photo; anchors.fill: parent; anchors.margins: -1; radius: height / 2; color: Theme.withAlpha(Theme.background, 0.45) }
    }
    // Words on a body of the shell's own, so they read over any picture and leave it as it is. The corner its staff
    // comes to is square, as a flag's is. `act` is a word at its end, and something to press when `pressable`.
    component Flag: Rectangle {
        id: body
        property string name: ""
        property string small: ""
        property string act: ""
        property string actName: act
        property bool pressable: false
        property bool quiet: false          // done with: its name steps back
        property bool lit: false
        property string staff: ""           // "down" from its lower left, "up" from its upper left, "up left" from its upper right
        property real most: Infinity        // the widest it may be: then its name gives way
        readonly property int pad: Style.space(10)
        readonly property real rest: 2 * pad + (flagSmall.visible ? flagSmall.implicitWidth + Style.stepItem : 0) + (act !== "" ? flagAct.implicitWidth + 2 * Style.stepItem : 0)
        signal acted()
        width: Math.ceil(Math.min(most, flagName.implicitWidth + rest)); height: horizon.flagHeight
        radius: Style.slotRadius
        topLeftRadius: staff === "up" ? 0 : radius
        topRightRadius: staff === "up left" ? 0 : radius
        bottomLeftRadius: staff === "down" ? 0 : radius
        color: Theme.withAlpha(Theme.surface, Style.coreFill)
        border.width: Style.hairline; border.color: Theme.tint(lit ? 0.4 : Style.rimTop)
        Label {
            id: flagName
            x: body.pad; anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.max(0, body.most - body.rest))
            text: body.name; font.weight: Font.DemiBold; dim: body.quiet ? Style.textDim : 1
        }
        Label {
            id: flagSmall
            anchors { left: flagName.right; leftMargin: Style.stepItem; baseline: flagName.baseline }
            visible: body.small !== ""
            text: body.small; font.pixelSize: Style.caption; dim: Style.textDim
        }
        Rectangle {
            visible: body.pressable
            anchors { right: parent.right; rightMargin: flagAct.implicitWidth + body.pad + Style.stepItem; top: parent.top; bottom: parent.bottom }
            width: horizon.thin; color: Theme.tint(Style.lineHair)
        }
        Rectangle {
            visible: actArea.containsMouse
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 1 }
            width: flagAct.implicitWidth + body.pad + Style.stepItem - 2
            topRightRadius: Math.max(0, body.topRightRadius - 1); bottomRightRadius: body.radius - 1
            color: Theme.tint(actArea.pressed ? Style.fillPressed : Style.fillHover)
        }
        Label {
            id: flagAct
            anchors { right: parent.right; rightMargin: body.pad; baseline: flagName.baseline }
            visible: body.act !== ""
            text: body.act; font.pixelSize: Style.caption; font.weight: body.pressable ? Font.DemiBold : Font.Medium
            dim: body.pressable ? 1 : Style.textFaint
            Accessible.role: body.pressable ? Accessible.Button : Accessible.StaticText
            Accessible.name: body.actName
            Accessible.onPressAction: if (body.pressable) body.acted()
        }
        MouseArea {
            id: actArea
            enabled: body.pressable; visible: enabled
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: flagAct.implicitWidth + body.pad + Style.stepItem
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: body.acted()
        }
    }
}
