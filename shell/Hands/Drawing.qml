// What Hands draws on one screen (docs/hands.md, "What it shows you"). There is one line and there are words, nothing
// else: no pointer of its own, no ring, no card, no badge, no glow. The line lies under things (Hands/Line.qml,
// Hands/Rule.qml); the words stand on the plain page beside what they are about, in its size and on its baseline where
// they finish its name, and on a quiet plate only where the page is not plain. Each item is one of draw.json's, in this output's logical pixels; Hands/Overlay.qml
// puts this on a layer above every window.
//
// Nothing here is on show for longer than it is true: an act's line is there until the act, a lesson's until you have
// done it. What comes fades in as the line passes, what goes fades out in place (Style.gentle), with Reduce Motion too.
import QtQuick
import QtQuick.Shapes
import "../Look"
import "Line.js" as Geometry

Item {
    id: drawing
    property var items: []                 // this output's items, as draw.json gives them
    property var map: null                 // where something is on it (Geometry.busy)
    property var under: null               // where your words stand in the Core: {x0, x1, y}; null when it is on another screen

    // The kinds this draws; anything else in draw.json is left out, so a newer engine cannot break the overlay.
    readonly property var kinds: ["next", "teach", "words", "notes", "label", "mark", "arrow", "list", "sketch", "looks"]

    // Where the line may leave from: either end of the words under way, or the middle of the screen's near edge when the
    // Core is on another screen.
    readonly property var starts: under ? [{ x: under.x1, y: under.y, way: 1 }, { x: under.x0, y: under.y, way: -1 }]
        : [{ x: width / 2, y: Style.coreTop ? -8 : height + 8, way: 1 }, { x: width / 2, y: Style.coreTop ? -8 : height + 8, way: -1 }]

    // The words drawn now, which a line goes round.
    readonly property var avoid: (items ?? []).filter(i => (i.kind === "words" || i.kind === "notes" || i.kind === "list") && i.w > 0)

    // Either end of the line under a thing, for one that goes on from there.
    function ends(h) { const r = Geometry.rule(h, null); return [{ x: r.x1, y: r.y, way: 1 }, { x: r.x0, y: r.y, way: -1 }]; }

    // Items keep their delegate by id from one rev to the next, so a label that stays does not arrive again and the
    // line goes on from one act to the next. One gone from draw.json fades out, then its delegate is removed.
    property var byId: ({})
    ListModel { id: shown }
    onItemsChanged: sync()
    Component.onCompleted: sync()
    function sync() {
        const next = {};
        for (const it of (items || [])) if (it && kinds.includes(String(it.kind))) next[String(it.id)] = it;
        const kept = Object.assign({}, byId);
        const now = Date.now();
        for (let i = shown.count - 1; i >= 0; i--) {
            const row = shown.get(i);
            if (row.iid in next) { if (row.gone) shown.setProperty(i, "gone", false); }
            else if (!row.gone) { shown.setProperty(i, "gone", true); shown.setProperty(i, "goneAt", now); }
        }
        for (const k in next) {
            let found = false;
            for (let i = 0; i < shown.count; i++) if (shown.get(i).iid === k) { found = true; break; }
            if (!found) shown.append({ iid: k, gone: false, goneAt: 0 });
        }
        byId = Object.assign(kept, next);
        // Never postpone an old item's removal for another frame.
        if (!sweep.running)
            for (let i = 0; i < shown.count; i++) if (shown.get(i).gone) { sweep.start(); break; }
    }
    Timer {
        id: sweep
        interval: drawing.exitFade + 40
        onTriggered: {
            const now = Date.now(), kept = Object.assign({}, drawing.byId);
            for (let i = shown.count - 1; i >= 0; i--) {
                const row = shown.get(i);
                if (row.gone && now - row.goneAt >= drawing.exitFade) { delete kept[row.iid]; shown.remove(i); }
            }
            drawing.byId = kept;
            for (let i = 0; i < shown.count; i++) if (shown.get(i).gone) { restart(); break; }
        }
    }
    readonly property bool busy: shown.count > 0

    readonly property int enterFade: Style.gentle(167)
    readonly property int exitFade: Style.gentle(133)
    readonly property int thick: Theme.highContrast || Style.fontScale >= 1.5 ? 3 : 2
    readonly property color plate: Theme.withAlpha(Theme.surface, Theme.glassAllowed ? 0.97 : 1)

    // A colour as it reads on what is behind it: 3:1 for a line, 4.5:1 for words, more with high contrast.
    function fitted(c, behind, line) {
        const g = Qt.color(behind), r = Theme.highContrast ? (line ? 4.5 : 7) : (line ? 3 : 4.5);
        const m = Geometry.fit([c.r, c.g, c.b], [g.r, g.g, g.b], r);
        return Qt.rgba(m[0], m[1], m[2], 1);
    }
    // One asked for by name: the theme's ink unless the engine named the accent or one of the theme's colours.
    function named(name) {
        switch (String(name ?? "")) {
        case "accent": return Theme.accent;
        case "red": return Theme.danger;
        case "yellow": return Theme.waiting;
        case "green": case "cyan": case "blue": case "magenta": case "muted": return Theme[String(name)];
        default: return Theme.foreground;
        }
    }

    Repeater {
        model: shown
        delegate: Item {
            id: slot
            required property string iid
            required property bool gone
            readonly property var d: drawing.byId[iid] ?? ({})
            readonly property string kind: String(d.kind ?? "")
            anchors.fill: parent
            z: kind === "words" || kind === "notes" || kind === "list" ? 2 : 1
            property bool live: false
            Component.onCompleted: Qt.callLater(() => slot.live = Qt.binding(() => !slot.gone))
            opacity: live && (kind === "next" || ![d, d.hold, d.hold2, d.tail].some(drawing.beneath)) ? 1 : 0
            Behavior on opacity { id: fading; NumberAnimation { duration: fading.targetValue > 0 ? drawing.enterFade : drawing.exitFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeExit } }
            Loader {
                anchors.fill: parent
                sourceComponent: slot.kind === "next" ? nextKind : slot.kind === "teach" ? teachKind : slot.kind === "words" ? wordsKind : slot.kind === "notes" ? notesKind
                    : slot.kind === "label" ? labelKind : slot.kind === "mark" ? markKind : slot.kind === "arrow" ? arrowKind
                    : slot.kind === "list" ? listKind : slot.kind === "sketch" ? sketchKind : slot.kind === "looks" ? looksKind : null
                onLoaded: item.d = Qt.binding(() => slot.d)
            }
        }
    }

    // Whether a box lies under the Core while that is higher than its row, with a question or an answer on it.
    function beneath(b) {
        const c = under?.card;
        return !!c && !!b && b.x < c.x + c.w && b.x + (b.w ?? 0) > c.x && b.y < c.y + c.h && b.y + (b.h ?? 0) > c.y;
    }

    // --- The pieces they are made of

    // Words of Takumi's. With a `room` they stay on one line and give way at its end; without one the user of them
    // says how wide they are. Their size is the engine's, which has the text size the person chose in it already.
    component Said: Text {
        id: said
        property string behind: String(Theme.background)
        property color hue: Theme.foreground
        property int size: Style.body
        property real room: -1
        font.family: Style.uiFamily; font.weight: 500; font.pixelSize: size
        font.letterSpacing: Style.tracking(size) * size
        color: drawing.fitted(hue, behind, false)
        textFormat: Text.PlainText
        elide: room >= 0 ? Text.ElideRight : Text.ElideNone
        width: room >= 0 ? Math.min(Math.ceil(natural.advanceWidth) + 1, room) : implicitWidth
        TextMetrics { id: natural; font: said.font; text: said.room >= 0 ? said.text : "" }      // a Text of no width never learns its own
    }
    // The accent a step back, for what comes after what is now.
    function later(behind) { const g = Qt.color(behind); return Qt.tint(Theme.accent, Qt.rgba(g.r, g.g, g.b, 0.28)); }
    // The ink a step back from the words that count.
    function quiet(behind) { const g = Qt.color(behind); return Qt.tint(Theme.foreground, Qt.rgba(g.r, g.g, g.b, 0.3)); }

    // What words stand on where the page is not plain.
    component Plate: Rectangle {
        property Item about: null
        property real wide: about ? about.width : 0
        property real tall: about ? about.height : 0
        property real pad: 12
        x: (about ? about.x : 0) - pad; y: (about ? about.y : 0) - pad + 2
        width: wide + 2 * pad; height: tall + 2 * pad - 4
        radius: Style.rowRadius
        color: drawing.plate
        border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
    }

    // The line under a thing's words: along its own line, as long as they are.
    component Under: Rule {
        property var hold: null
        property real much: 1
        property real drawn: 0
        readonly property var r: hold ? Geometry.rule(hold, null) : null
        from: r ? r.x0 : 0; to: r ? r.x1 : 0; at: r ? r.y : 0
        share: drawing.beneath(hold) ? 0 : much * drawn
        behind: String(hold?.ground ?? "") || String(Theme.background)
        edged: hold?.busy === true
        Component.onCompleted: drawn = 1
        Behavior on drawn { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
        Behavior on much { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
    }

    // A thin line from a thing to the words about it, as the engine reckoned it (lib/hands/show.py, joined()).
    component Leads: Shape {
        id: leads
        property var lead: null
        property color hue: Theme.accent
        property real drawn: 0
        readonly property var p: lead ?? [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        visible: lead !== null
        preferredRendererType: Shape.CurveRenderer
        Component.onCompleted: drawn = 1
        Behavior on drawn { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
        ShapePath {
            strokeWidth: drawing.thick; strokeColor: leads.hue; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            trim.end: leads.drawn
            startX: leads.p[0]; startY: leads.p[1]
            PathLine { x: leads.p[2]; y: leads.p[3] }
            PathCubic { control1X: leads.p[4]; control1Y: leads.p[5]; control2X: leads.p[6]; control2Y: leads.p[7]; x: leads.p[8]; y: leads.p[9] }
        }
    }

    // --- The next act: before it, while it waits for your yes, and as it happens
    Component {
        id: nextKind
        Item {
            id: act
            property var d: ({})
            readonly property string how: String(d.how ?? "")
            readonly property string now: String(d.now ?? "reach")
            readonly property bool writes: d.pen !== undefined && d.pen !== null

            readonly property bool drags: how === "drag" && d.hold !== undefined && d.hold2 !== undefined
            Line {
                anchors.fill: parent
                visible: !act.writes && act.d.hold !== undefined && ![act.d.hold, act.d.hold2].some(drawing.beneath)
                hold: act.writes ? null : act.drags ? act.d.hold2 : act.d.hold ?? null
                tail: act.drags ? null : act.d.tail ?? null
                map: drawing.map; avoid: drawing.avoid
                // After the first of several the line goes on from where it was; a drag begins at what is dragged.
                starts: act.drags ? drawing.ends(act.d.hold) : act.before.length ? act.before : drawing.starts
                goes: act.drags
                now: act.now
                at: Number(act.d.at ?? 0); ms: Number(act.d.ms ?? 0)
            }
            property var before: []
            property var last: null
            onDChanged: {
                if (now === "reach" && Number(d.n ?? 1) > 1 && last && last.at !== d.at) before = drawing.ends(last.hold);
                else if (now === "reach" && Number(d.n ?? 1) <= 1) before = [];
                if (d.hold) last = { at: d.at, hold: d.hold };
            }
            Under { visible: act.drags; hold: act.drags ? act.d.hold : null; opacity: act.now === "done" || act.now === "missed" ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Style.gentle(133) } } }

            // What your yes covers besides the button: who gets it, what goes, how much.
            Repeater {
                model: act.now === "hold" ? act.d.under ?? [] : []
                Under { required property var modelData; hold: modelData; hue: Theme.waiting }
            }

            // Writing: what will stand there, in quiet ink, and the line drawn under it, line by line, in the time there is.
            Item {
                id: pen
                visible: act.writes
                readonly property var p: act.d.pen ?? ({ x: 0, y: 0, w: 0, h: 0 })
                readonly property bool tall: p.h > 52
                readonly property string behind: String(p.ground ?? "") || String(Theme.background)
                Said {
                    id: ghost
                    property var lines: []              // {w, y} of each, as it was laid out
                    x: pen.p.x; y: pen.tall ? pen.p.y : Math.round(pen.p.y + pen.p.h / 2 - height / 2)
                    width: Math.max(1, pen.p.w)
                    text: act.writes ? String(act.d.text ?? "") : ""
                    size: Number(act.d.size ?? Style.body)
                    wrapMode: pen.tall ? Text.Wrap : Text.NoWrap
                    maximumLineCount: pen.tall ? 5 : 1
                    elide: Text.ElideRight
                    behind: pen.behind
                    hue: drawing.quiet(pen.behind)
                    opacity: act.now === "reach" || act.now === "hold" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Style.fade } }
                    property var laid: []
                    onLineLaidOut: line => {
                        if (line.number === 0) laid = [];
                        laid[line.number] = { w: Math.min(line.implicitWidth, width), y: line.y + line.height };
                        if (line.isLast) lines = laid.slice(0, maximumLineCount);
                    }
                }
                Pace { id: pace; now: act.now; at: Number(act.d.at ?? 0); ms: Number(act.d.ms ?? 0) }
                Repeater {
                    model: ghost.lines
                    Rule {
                        required property var modelData
                        required property int index
                        readonly property real all: ghost.lines.reduce((n, l) => n + l.w, 0)
                        readonly property real gone: ghost.lines.slice(0, index).reduce((n, l) => n + l.w, 0)
                        from: ghost.x; to: ghost.x + modelData.w; at: ghost.y + modelData.y + 1
                        share: (all * pace.share - gone) / Math.max(1, modelData.w)
                        hue: act.now === "hold" ? Theme.waiting : act.now === "left" ? quiet : Theme.accent
                        behind: pen.behind; rest: act.now === "reach"
                        lit: act.now === "reach" && share > 0 && share < 1 && Style.continuousMotion
                    }
                }
                opacity: pace.over ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Style.gentle(133) } }
            }

            // The ones after it, told on the things themselves where the engine has words for them: Takumi's words too, so in
            // the accent, a step back from the one that is now.
            Repeater {
                model: act.now === "reach" || act.now === "act" ? (act.d.ahead ?? []).filter(a => a.tail && a.hold) : []
                Said {
                    required property var modelData
                    readonly property var t: modelData.tail
                    text: String(t.text); behind: String(t.ground ?? Theme.background)
                    size: Number(t.size ?? Style.body); room: t.w
                    hue: drawing.later(behind)
                    x: t.side === "before" ? t.x - width : t.x
                    y: t.base ? t.base - Math.round(baselineOffset) : Math.round(modelData.hold.y + modelData.hold.h / 2 - height / 2)
                }
            }
        }
    }

    // --- A step shown, not done: the line stops before your part
    Component {
        id: teachKind
        Line {
            property var d: ({})
            hold: d.hold ?? null; tail: d.tail ?? null
            starts: drawing.starts; map: drawing.map; avoid: drawing.avoid
            now: "teach"; at: Number(d.at ?? 0)
        }
    }

    // --- Words beside the work
    Component {
        id: wordsKind
        Item {
            id: say
            property var d: ({})
            readonly property bool plain: d.plain !== false
            readonly property string behind: plain ? String(d.ground ?? "") || String(Theme.background) : String(Theme.surface)
            Plate { visible: !say.plain; about: words; wide: words.contentWidth }
            Said {
                id: words
                text: String(say.d.text ?? "")
                size: Number(say.d.size ?? Style.title)
                lineHeight: 1.12
                wrapMode: Text.Wrap
                width: Math.max(1, Number(say.d.w ?? 1))
                // Before a thing they lie against it; after, under or over it they begin where their place does.
                x: Number(say.d.x ?? 0) + (say.d.side === "before" ? Math.max(0, width - contentWidth) : 0)
                y: Number(say.d.y ?? 0)
                behind: say.behind
                hue: drawing.named(say.d.color)
            }
            Loader {
                active: say.d.lead !== undefined
                sourceComponent: Item {
                    Under { visible: !say.d.hold?.point; hold: say.d.hold ?? null }
                    Leads { lead: say.d.lead ?? null; hue: Theme.withAlpha(drawing.fitted(Theme.accent, String(say.d.hold?.ground ?? "") || say.behind, true), 0.7) }
                }
            }
        }
    }

    // --- Several things explained at once: one column, in the order that keeps the lines apart. Each comes as you would
    // write it: the line under the thing, on to the margin, then its words.
    Component {
        id: notesKind
        Item {
            id: notes
            property var d: ({})
            readonly property bool plain: d.plain !== false
            readonly property string behind: plain ? String(d.ground ?? "") || String(Theme.background) : String(Theme.surface)
            Item { id: column; x: Number(notes.d.x ?? 0); y: Number(notes.d.y ?? 0); width: Number(notes.d.w ?? 0); height: Number(notes.d.h ?? 0) }
            Repeater {
                model: notes.d.rows ?? []
                Item {
                    id: note
                    required property var modelData
                    required property int index
                    property bool here: false
                    Component.onCompleted: if (Style.reduceMotion) here = true; else begin.start()
                    Timer { id: begin; interval: 40 + note.index * Style.duration(167); onTriggered: note.here = true }
                    Loader {
                        active: note.here
                        sourceComponent: Item {
                            Under { visible: !note.modelData.hold?.point; hold: note.modelData.hold ?? null }
                            Leads { lead: note.modelData.lead ?? null; hue: Theme.withAlpha(drawing.fitted(Theme.accent, String(note.modelData.hold?.ground ?? "") || notes.behind, true), 0.7) }
                        }
                    }
                }
            }
            Plate { visible: !notes.plain && notes.d.rows !== undefined; about: column }
            Repeater {
                model: notes.d.rows ?? []
                Said {
                    required property var modelData
                    required property int index
                    x: modelData.x; y: modelData.y; width: Math.max(1, modelData.w)
                    text: String(modelData.text); size: Number(notes.d.size ?? Style.subtitle)
                    lineHeight: 1.12; wrapMode: Text.Wrap
                    behind: notes.behind
                    opacity: 0
                    Component.onCompleted: opacity = 1
                    Behavior on opacity { SequentialAnimation { PauseAnimation { duration: Style.duration(167) * (index + 1) } NumberAnimation { duration: Style.gentle(167) } } }
                }
            }
        }
    }

    // --- Words that finish a thing's name, and the line under it, as long as the answer
    Component {
        id: labelKind
        Item {
            id: label
            property var d: ({})
            readonly property bool shares: d.share !== undefined
            Under {
                // Of the whole: from where its own words begin to as far from its other end.
                readonly property real inset: label.shares && label.d.hold ? Math.max(0, label.d.hold.x - label.d.x) : 0
                hold: !label.d.hold ? null : label.shares ? { x: label.d.x + inset, y: label.d.hold.y, w: label.d.w - 2 * inset, h: label.d.hold.h, own: label.d.hold.own, ground: label.d.hold.ground } : label.d.hold
                much: label.shares ? Number(label.d.share) : 1
                rest: label.shares
            }
            Said {
                readonly property var t: label.d.tail ?? ({ x: 0, w: 0, side: "after" })
                visible: label.d.tail !== undefined
                text: visible ? String(t.text) : ""
                behind: String(t.ground ?? Theme.background); hue: Theme.accent
                size: Number(t.size ?? Style.body); room: t.w
                x: t.side === "before" ? t.x - width : t.x
                y: t.base ? t.base - Math.round(baselineOffset) : label.d.hold ? Math.round(label.d.hold.y + label.d.hold.h / 2 - height / 2) : 0
            }
        }
    }

    // --- Who is shown the screen now: quiet words on the window's own upper edge, and a line under them that fades out
    Component {
        id: looksKind
        Item {
            id: looks
            property var d: ({})
            readonly property string behind: String(d.ground ?? "") || String(Theme.background)
            Said { id: who; x: Number(looks.d.x ?? 0); y: Number(looks.d.y ?? 0); text: String(looks.d.text ?? ""); size: Number(looks.d.size ?? Style.caption); behind: looks.behind; hue: drawing.quiet(looks.behind) }
            Rectangle {
                x: who.x; y: who.y + who.height + 1; width: who.width; height: drawing.thick
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.withAlpha(Theme.accent, 0) }
                    GradientStop { position: 1; color: Theme.withAlpha(Theme.accent, 0.5) }
                }
            }
        }
    }

    // --- This one: the line under a thing
    Component {
        id: markKind
        Item { id: mark; property var d: ({}); Under { hold: mark.d.hold ?? null } }
    }

    // --- From one thing to another: under the first, on to the second and under it
    Component {
        id: arrowKind
        Item {
            id: from
            property var d: ({})
            readonly property var h: d.hold ?? null
            Under { hold: from.h }
            Line {
                anchors.fill: parent
                hold: from.d.hold2 ?? null; map: drawing.map; avoid: drawing.avoid; now: "stay"; goes: true
                starts: from.h ? drawing.ends(from.h) : []
            }
        }
    }

    // --- A plan: plain words under one another, the line under the one being worked on
    Component {
        id: listKind
        Item {
            id: list
            property var d: ({})
            readonly property bool plain: d.plain !== false
            readonly property string behind: plain ? String(d.ground ?? "") || String(Theme.background) : String(Theme.surface)
            Plate { visible: !list.plain && list.d.rows !== undefined; about: rows; wide: Number(list.d.w ?? 0); pad: 14 }
            Column {
                id: rows
                x: Number(list.d.x ?? 0); y: Number(list.d.y ?? 0)
                spacing: Style.stepGroup
                Said { text: String(list.d.title ?? ""); visible: text !== ""; behind: list.behind; size: Style.caption; hue: drawing.quiet(list.behind); room: Number(list.d.w ?? 0) }
                Repeater {
                    model: list.d.rows ?? []
                    Said {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool done: modelData.done === true
                        readonly property bool here: index === Number(list.d.now ?? 0) && !done
                        text: String(modelData.text ?? "")
                        size: Number(list.d.size ?? Style.title)
                        width: Math.max(1, Number(list.d.w ?? 1)); wrapMode: Text.Wrap
                        behind: list.behind
                        hue: here ? Theme.foreground : drawing.quiet(list.behind)
                        Rectangle {
                            y: row.height + Style.space(1); height: drawing.thick; radius: height / 2
                            width: row.done || row.here ? row.contentWidth : 0
                            color: row.here ? drawing.fitted(Theme.accent, list.behind, true) : Theme.withAlpha(Theme.foreground, 0.5)
                            Behavior on width { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
                            Behavior on color { ColorAnimation { duration: Style.gentle(167) } }
                        }
                    }
                }
            }
        }
    }

    // --- An idea, as simple strokes and boxes
    Component {
        id: sketchKind
        Item {
            id: sketch
            property var d: ({})
            readonly property color hue: d.color === "ink" ? Theme.foreground : Theme.accent
            readonly property string path: {
                const out = [];
                for (const s of d.strokes ?? []) if (s.length > 1) out.push(s.map((p, i) => (i ? "L" : "M") + p[0] + " " + p[1]).join(""));
                for (const b of d.boxes ?? []) {
                    const r = Math.min(Style.rowRadius, b.w / 2, b.h / 2);
                    out.push("M" + (b.x + r) + " " + b.y + "h" + (b.w - 2 * r) + "a" + r + " " + r + " 0 0 1 " + r + " " + r + "v" + (b.h - 2 * r) + "a" + r + " " + r + " 0 0 1 " + -r + " " + r
                        + "h" + -(b.w - 2 * r) + "a" + r + " " + r + " 0 0 1 " + -r + " " + -r + "v" + -(b.h - 2 * r) + "a" + r + " " + r + " 0 0 1 " + r + " " + -r + "z");
                }
                return out.join("");
            }
            property real drawn: Style.reduceMotion ? 1 : 0
            Component.onCompleted: drawn = 1
            Behavior on drawn { NumberAnimation { duration: Style.morph * 2; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: drawing.thick + 3; strokeColor: Theme.withAlpha(Theme.background, 0.6); fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; trim.end: sketch.drawn
                    PathSvg { path: sketch.path }
                }
                ShapePath {
                    strokeWidth: drawing.thick; strokeColor: sketch.hue; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; trim.end: sketch.drawn
                    PathSvg { path: sketch.path }
                }
            }
        }
    }
}
