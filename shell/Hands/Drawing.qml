// What Hands draws on one screen (docs/hands.md, "What it shows you"): words, a label above a place, a ring round
// what to press, an arrow from one place to another, a list it ticks as it goes, a sketch of lines and boxes, and
// its own pointer. Each item is
// one of draw.json's, in this output's logical pixels; Hands/Overlay.qml puts this on a layer above every window.
//
// The look is the theme's: ink on a quiet ground of the surface with the Core's own double hairline (so a box
// keeps its edge over a white window or a black one), and the accent for what to look at (the ring, the arrow,
// a ticked row, Hands' pointer). No shadow. Items arrive from 0.96 and transparent, decelerating (Style.enter),
// and leave a little quicker; with Reduce Motion they fade in place, and the pointer stands still until the
// engine has put it where it is going, then appears there. Otherwise the pointer is exactly where the engine
// last wrote it: it travels by the engine's positions, with no easing of its own.
import QtQuick
import QtQuick.Shapes
import "../Look"
import "../Look/Horizon.js" as Horizon
import "../Parts"

Item {
    id: drawing
    property var items: []                 // this output's items, as draw.json gives them
    readonly property bool coreAtTop: Style.coreTop

    // The kinds this draws; anything else in draw.json is left out, so a newer engine cannot break the overlay.
    readonly property var kinds: ["words", "label", "ring", "arrow", "list", "sketch", "pointer"]

    // Items keep their delegate by id from one rev to the next, so a label that stays does not arrive again and the
    // pointer moves instead of being drawn anew. One gone from draw.json fades out, then its delegate is removed.
    property var byId: ({})
    ListModel { id: shown }
    onItemsChanged: sync()
    Component.onCompleted: sync()
    function sync() {
        const next = {};
        for (const it of (items || [])) if (it && kinds.includes(String(it.kind))) next[String(it.id)] = it;
        // Keep the guide's geometry with its words until both finish
        // fading. The live item list no longer has a target during exit.
        if (next.w?.kind === "words" && next.t?.kind === "ring")
            next.w = Object.assign({}, next.w, { guide: next.t });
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
        // Pointer positions arrive faster than a fade. Never postpone an old item's
        // removal for another frame, nor start a timer for pointer-only updates.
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

    // A colour asked for by name: the theme's ink unless the engine named the accent or one of the theme's colours.
    function colorFor(name) {
        let c;
        switch (String(name ?? "")) {
        case "accent": c = Theme.accentText; break;
        case "red": c = Theme.dangerText; break;
        case "yellow": c = Theme.waitingText; break;
        case "green": case "cyan": case "blue": case "magenta": case "muted":
            c = Theme[String(name)]; break;
        default: return Theme.foreground;
        }
        // Even fitted text roles assume a solid surface. A window behind
        // the guide can shift its luminance anywhere between these bounds.
        const a = ground.a;
        const composite = behind => Horizon.light(ground.r * a + behind, ground.g * a + behind, ground.b * a + behind);
        const low = composite(0), high = composite(1 - a);
        const minimum = Theme.highContrast ? 7 : 4.5;
        for (let i = 0; i < 10; i++) {
            const ink = Qt.tint(c, Theme.tint(i / 10));
            const value = Horizon.light(ink.r, ink.g, ink.b);
            // Leave room for 8-bit rounding when either colour is blended.
            const target = a < 1 || i > 0 ? minimum + 0.05 : minimum;
            if (Horizon.contrast(drawing.clamp(value, low, high), value) >= target) return ink;
        }
        return Theme.foreground;
    }
    // The fades Reduce Motion keeps (opacity explains the change and moves nothing): in at the arrival's time, out
    // about a fifth quicker.
    readonly property int enterFade: Style.gentle(167)
    readonly property int exitFade: Style.gentle(133)
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
    function lineWidth(metrics, value) {
        return Math.ceil(value.split("\n").reduce((w, line) => Math.max(w, metrics.advanceWidth(line)), 0));
    }
    readonly property int margin: Style.gap
    readonly property real usableWidth: Math.max(1, width - 2 * margin)
    readonly property real topEdge: margin + (coreAtTop ? Style.coreHeight + Style.stepGroup : 0)
    readonly property real bottomEdge: height - margin - (coreAtTop ? 0 : Style.coreHeight + Style.stepGroup)
    readonly property real usableHeight: Math.max(1, bottomEdge - topEdge)
    // The quiet ground under words, a label and a list: the surface, nearly opaque, its hairline and the dark
    // contour just outside it.
    readonly property color ground: Theme.withAlpha(Theme.surface, Theme.glassAllowed && !Theme.highContrast ? 0.97 : 1)
    readonly property color contour: Qt.rgba(0, 0, 0, Theme.mode === "light" ? 0.11 : 0.42)
    // What keeps a line in the accent visible over a window of the same colour: a thin edge of the background.
    readonly property color halo: Theme.withAlpha(Theme.background, Theme.highContrast ? 1 : 0.88)

    Repeater {
        model: shown
        delegate: Item {
            id: slot
            required property string iid
            required property bool gone
            readonly property var d: drawing.byId[iid] ?? ({})
            readonly property string kind: String(d.kind ?? "")
            anchors.fill: parent
            z: kind === "pointer" ? 10 : kind === "words" ? 2 : 1
            // Arriving: from 0.96 and transparent; leaving: back to both, a little quicker. Reduce Motion: a fade.
            property bool live: false
            Component.onCompleted: Qt.callLater(() => slot.live = Qt.binding(() => !slot.gone))
            // Not sized: a Loader with a size gives it to its item, and each kind places and sizes itself.
            Loader {
                id: body
                sourceComponent: slot.kind === "words" ? wordsKind : slot.kind === "label" ? labelKind : slot.kind === "ring" ? ringKind
                    : slot.kind === "arrow" ? arrowKind : slot.kind === "list" ? listKind : slot.kind === "sketch" ? sketchKind : slot.kind === "pointer" ? pointerKind : null
                onLoaded: { item.d = Qt.binding(() => slot.d); item.live = Qt.binding(() => slot.live); }
            }
        }
    }

    // One item's arrival and leaving, grown from its own origin (originX, originY: the place it is about).
    component Arrives: Item {
        property var d: ({})
        property bool live: false
        property real originX: 0
        property real originY: 0
        opacity: live ? 1 : 0
        Behavior on opacity { id: markFade; NumberAnimation { duration: markFade.targetValue > 0 ? drawing.enterFade : drawing.exitFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        transform: Scale {
            origin.x: originX; origin.y: originY
            xScale: live || Style.reduceMotion ? 1 : Style.popFrom
            yScale: xScale
            Behavior on xScale { id: markGrow; NumberAnimation { duration: markGrow.targetValue === 1 ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        }
    }
    // The quiet ground, with the Core's double hairline.
    component Ground: Rectangle {
        color: drawing.ground
        border.width: Style.hairline
        border.color: Theme.tint(Theme.highContrast ? Theme.keyEdge : Style.rimMid)
        Rectangle {
            anchors.fill: parent; anchors.margins: -Style.hairline
            radius: parent.radius + Style.hairline
            color: "transparent"
            border.width: Style.hairline; border.color: drawing.contour
        }
    }

    // words: a short reply. At x = y = 0 it sits by the Core (above it at the bottom, below it at the top);
    // elsewhere x, y is its top left. A teaching step pairs the explanation
    // with its target. Keep both visible without covering the next click.
    Component {
        id: wordsKind
        Arrives {
            id: w
            readonly property bool byCore: Number(d.x ?? 0) === 0 && Number(d.y ?? 0) === 0
            readonly property var target: byCore ? d.guide : null
            readonly property real reach: target ? Math.max(Style.space(10), Number(target.ry ?? target.r) || 28) + Style.stepItem : 0
            readonly property real above: target ? target.y - reach - drawing.topEdge : 0
            readonly property real below: target ? drawing.bottomEdge - target.y - reach : 0
            readonly property bool over: target ? above > below : byCore && !drawing.coreAtTop
            readonly property real room: target ? Math.max(above, below) : drawing.usableHeight
            readonly property int requestedSize: Style.space(drawing.clamp(Number(d.size ?? 18) || 18, 12, 48))
            // Preserve the user's scaled body size in short viewports
            // where three lines of display type would hide the instruction.
            readonly property int size: target && room < Style.space(96) ? Math.min(requestedSize, Style.body) : requestedSize
            readonly property real anchorX: target ? target.x : byCore ? drawing.width / 2 : Number(d.x ?? 0)
            readonly property real anchorY: target ? target.y + (over ? -reach : reach)
                : byCore ? (over ? drawing.bottomEdge : drawing.topEdge) : Number(d.y ?? 0)
            width: words.width + Style.space(28)
            height: Math.ceil(words.implicitHeight) + Style.space(16)
            x: Math.round(drawing.clamp(anchorX - (byCore ? width / 2 : 0), drawing.margin, drawing.width - width - drawing.margin))
            y: Math.round(drawing.clamp(anchorY - (over ? height : 0), drawing.topEdge, drawing.bottomEdge - height))
            originX: drawing.clamp(anchorX - x, 0, width)
            originY: over ? height : 0
            Ground { anchors.fill: parent; radius: Math.min(Style.fieldRadius, height / 2) }
            FontMetrics { id: wordMetrics; font: words.font }
            Label {
                id: words
                anchors.centerIn: parent
                width: Math.min(drawing.lineWidth(wordMetrics, text), Style.space(w.target ? 350 : 560), Math.max(1, drawing.usableWidth - Style.space(28)))
                text: String(w.d.text ?? "")
                color: drawing.colorFor(w.d.color)
                font.pixelSize: w.size
                font.weight: Font.Medium
                wrapMode: Text.Wrap
                lineHeight: 1.12
                maximumLineCount: drawing.clamp(Math.floor((w.room - Style.space(16)) / (wordMetrics.height * lineHeight)), 1, 8)
                horizontalAlignment: w.byCore && lineCount === 1 ? Text.AlignHCenter : Text.AlignLeft
            }
        }
    }

    // label: words above a place, joined to it by a short stem and a dot in the accent. Turned below the place when
    // there is no room above.
    Component {
        id: labelKind
        Arrives {
            id: l
            readonly property real px: drawing.clamp(Number(d.x ?? 0), drawing.margin, drawing.width - drawing.margin)
            readonly property real py: drawing.clamp(Number(d.y ?? 0), drawing.margin, drawing.height - drawing.margin)
            readonly property int stem: Style.space(10)
            readonly property bool below: py - stem - pill.height < drawing.topEdge && drawing.bottomEdge - py > py - drawing.topEdge
            Rectangle {   // the stem
                readonly property real dx: drawing.clamp(l.px, pill.x + pill.radius, pill.x + pill.width - pill.radius) - l.px
                readonly property real dy: (l.below ? pill.y : pill.y + pill.height) - l.py
                x: l.px - width / 2; y: l.py
                width: 2; height: Math.hypot(dx, dy)
                transformOrigin: Item.Top
                rotation: -Math.atan2(dx, dy) * 180 / Math.PI
                color: Theme.accent
            }
            Rectangle {   // the place
                x: l.px - width / 2; y: l.py - height / 2
                width: Style.space(7); height: width; radius: width / 2
                color: Theme.accent
                border.width: 1.5; border.color: drawing.halo
            }
            Ground {
                id: pill
                width: labelText.width + Style.space(24)
                height: labelText.implicitHeight + Style.space(10)
                radius: Math.min(Style.fieldRadius, height / 2)
                x: drawing.clamp(l.px - width / 2, drawing.margin, drawing.width - width - drawing.margin)
                y: drawing.clamp(l.below ? l.py + l.stem : l.py - l.stem - height, drawing.topEdge, drawing.bottomEdge - height)
                FontMetrics { id: labelMetrics; font: labelText.font }
                Label {
                    id: labelText
                    anchors.centerIn: parent
                    width: Math.min(drawing.lineWidth(labelMetrics, text), Style.space(360), Math.max(1, drawing.usableWidth - Style.space(24)))
                    text: String(l.d.text ?? "")
                    font.pixelSize: Style.body
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }
            }
            // Grows from the place it names.
            width: drawing.width; height: drawing.height
            originX: px; originY: py
        }
    }

    // ring: round what to press, centred on x, y, of radius r. An accent line with a faint wash, edged by the
    // background so it reads over a button of the accent's own colour.
    Component {
        id: ringKind
        Arrives {
            id: r
            readonly property real radius: Math.max(Style.space(10), Number(d.r ?? 28) || 28)
            width: (Number(d.rx) || radius) * 2
            height: (Number(d.ry) || radius) * 2
            x: Number(d.x ?? 0) - width / 2; y: Number(d.y ?? 0) - height / 2
            originX: width / 2; originY: height / 2
            Rectangle {
                anchors.fill: parent; anchors.margins: -2
                radius: width / 2
                color: "transparent"
                border.width: 1; border.color: drawing.halo
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.accentTint(0.08)
                border.width: 2; border.color: Theme.accent
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: 2
                radius: width / 2
                color: "transparent"
                border.width: 1; border.color: drawing.halo
            }
        }
    }

    // arrow: from x, y to x2, y2, its head at the end. The line in the accent over a wider line of the background.
    Component {
        id: arrowKind
        Arrives {
            id: a
            readonly property real x1: Number(d.x ?? 0)
            readonly property real y1: Number(d.y ?? 0)
            readonly property real x2: Number(d.x2 ?? x1)
            readonly property real y2: Number(d.y2 ?? y1)
            readonly property real angle: Math.atan2(y2 - y1, x2 - x1)
            readonly property real head: Style.space(12)
            readonly property real spread: 0.5
            width: drawing.width; height: drawing.height
            originX: x1; originY: y1
            Repeater {
                model: [{ color: drawing.halo, width: 5 }, { color: Theme.accent, width: 2.5 }]
                delegate: Shape {
                    required property var modelData
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: modelData.color
                        strokeWidth: modelData.width
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        startX: a.x1; startY: a.y1
                        PathLine { x: a.x2; y: a.y2 }
                        PathMove { x: a.x2 - a.head * Math.cos(a.angle - a.spread); y: a.y2 - a.head * Math.sin(a.angle - a.spread) }
                        PathLine { x: a.x2; y: a.y2 }
                        PathLine { x: a.x2 - a.head * Math.cos(a.angle + a.spread); y: a.y2 - a.head * Math.sin(a.angle + a.spread) }
                    }
                }
            }
        }
    }

    // list: a title and rows, each ticked in the accent when done; x, y its top left, kept on the screen.
    Component {
        id: listKind
        Arrives {
            id: li
            readonly property var rows: Array.isArray(d.rows) ? d.rows : []
            // This layer cannot scroll. On a short display fit fewer lines per
            // step, then follow the first unfinished step through a long list.
            readonly property int pending: rows.findIndex(row => row?.done !== true)
            readonly property int completed: rows.filter(row => row?.done === true).length
            readonly property int line: Math.max(Style.space(20), Math.ceil(rowMetrics.height))
            readonly property int budget: Math.floor(drawing.usableHeight - Style.space(28) - heading.height - col.spacing)
            readonly property int capacity: Math.max(1, Math.floor((budget + col.spacing) / (line + col.spacing)))
            readonly property int count: rows.length > capacity && pending >= 0 ? Math.max(1, capacity - 1) : capacity
            readonly property int first: drawing.clamp((pending < 0 ? rows.length : pending) - (count > 1 ? 1 : 0), 0, rows.length - count)
            readonly property int lines: drawing.clamp(Math.floor(((budget + col.spacing) / Math.max(1, rows.length) - col.spacing) / line), 1, 3)
            width: Math.min(Style.space(340), drawing.usableWidth)
            height: col.implicitHeight + Style.space(28)
            x: drawing.clamp(Number(d.x ?? 0), drawing.margin, drawing.width - width - drawing.margin)
            y: drawing.clamp(Number(d.y ?? 0), drawing.topEdge, drawing.bottomEdge - height)
            Ground { anchors.fill: parent; radius: Style.fieldRadius }
            FontMetrics { id: rowMetrics; font.family: Style.uiFamily; font.pixelSize: Style.body }
            Column {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.space(14) }
                spacing: Style.space(8)
                Item {
                    id: heading
                    width: parent.width
                    height: Math.max(titleText.implicitHeight, progress.implicitHeight)
                    Label {
                        id: titleText
                        anchors { left: parent.left; right: progress.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: String(li.d.title ?? "")
                        font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
                        wrapMode: Text.Wrap; maximumLineCount: 2
                    }
                    Label {
                        id: progress
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: li.rows.length ? li.completed + " / " + li.rows.length : ""
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                    }
                }
                Repeater {
                    model: li.rows.slice(li.first, li.first + li.count)
                    delegate: Row {
                        id: listRow
                        required property var modelData
                        required property int index
                        readonly property bool done: modelData?.done === true
                        readonly property bool current: index + li.first === li.pending
                        width: col.width
                        spacing: Style.space(10)
                        Item {
                            width: Style.space(18); height: rowText.lineCount > 1 ? Style.space(20) : rowText.height
                            Rectangle {
                                anchors.centerIn: parent
                                width: Style.space(16); height: width; radius: width / 2
                                color: listRow.done ? Theme.accent : listRow.current ? Theme.accentTint(0.14) : "transparent"
                                border.width: listRow.done ? 0 : 1.5
                                border.color: listRow.current ? Theme.accentText : Theme.tint(Theme.keyEdge)
                                Behavior on color { ColorAnimation { duration: Style.recolor } }
                                Icon {
                                    anchors.centerIn: parent
                                    name: "check"; size: Style.space(12)
                                    // No scroll clip here. A software layer can
                                    // lose this stroke on high-density outputs.
                                    layer.enabled: false
                                    color: Theme.accentInk
                                    opacity: listRow.done ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Style.recolor } }
                                }
                            }
                        }
                        Label {
                            id: rowText
                            width: parent.width - Style.space(28)
                            text: String(listRow.modelData?.text ?? "")
                            font.pixelSize: Style.body; font.weight: listRow.current ? Font.DemiBold : Font.Normal
                            dim: listRow.done ? Style.textDim : 1
                            wrapMode: Text.Wrap
                            maximumLineCount: listRow.current && li.count < li.capacity ? 2 : li.lines
                        }
                    }
                }
            }
        }
    }

    // sketch: lines and boxes to show an idea, simple strokes in the accent or the ink, 3 px with round ends, over a
    // wider line of the background. strokes: lists of [x, y] points; boxes: {x, y, w, h}.
    function sketchPath(d) {
        const pt = p => Array.isArray(p) ? [Number(p[0]), Number(p[1])] : [Number(p?.x), Number(p?.y)];
        const parts = [];
        for (const line of (Array.isArray(d.strokes) ? d.strokes : [])) {
            const ps = (Array.isArray(line) ? line : []).map(pt).filter(p => isFinite(p[0]) && isFinite(p[1]));
            if (ps.length === 0) continue;
            if (ps.length === 1) ps.push([ps[0][0] + 0.01, ps[0][1]]);   // a dot
            parts.push("M " + ps.map(p => p[0] + " " + p[1]).join(" L "));
        }
        for (const b of (Array.isArray(d.boxes) ? d.boxes : [])) {
            const x = Number(b?.x), y = Number(b?.y), w = Number(b?.w), h = Number(b?.h);
            if ([x, y, w, h].every(isFinite) && w > 0 && h > 0) parts.push("M " + x + " " + y + " h " + w + " v " + h + " h " + (-w) + " Z");
        }
        return parts.join(" ");
    }
    function sketchCentre(d) {
        const xs = [], ys = [];
        for (const line of (Array.isArray(d.strokes) ? d.strokes : [])) for (const p of (Array.isArray(line) ? line : [])) {
            const x = Number(Array.isArray(p) ? p[0] : p?.x), y = Number(Array.isArray(p) ? p[1] : p?.y);
            if (isFinite(x) && isFinite(y)) { xs.push(x); ys.push(y); }
        }
        for (const b of (Array.isArray(d.boxes) ? d.boxes : [])) {
            const x = Number(b?.x), y = Number(b?.y), w = Number(b?.w), h = Number(b?.h);
            if ([x, y, w, h].every(isFinite) && w > 0 && h > 0) { xs.push(x, x + w); ys.push(y, y + h); }
        }
        return xs.length ? [(Math.min(...xs) + Math.max(...xs)) / 2, (Math.min(...ys) + Math.max(...ys)) / 2] : [0, 0];
    }
    Component {
        id: sketchKind
        Arrives {
            id: sk
            readonly property string path: drawing.sketchPath(d)
            readonly property var centre: drawing.sketchCentre(d)
            width: drawing.width; height: drawing.height
            originX: centre[0]; originY: centre[1]
            Repeater {
                model: [{ color: drawing.halo, width: 6 }, { color: sk.d.color === "ink" ? Theme.foreground : Theme.accent, width: 3 }]
                delegate: Shape {
                    required property var modelData
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: modelData.color
                        strokeWidth: modelData.width
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: sk.path }
                    }
                }
            }
        }
    }

    // pointer: Hands' own, filled with the accent and edged by the background, its tip at x, y. Pressing: a ring
    // round the tip. It is where the engine last wrote it (the engine moves it at the speed you chose); with Reduce
    // Motion it waits until the engine has stopped moving it and then appears there.
    Component {
        id: pointerKind
        Arrives {
            id: p
            readonly property real tx: Number(d.x ?? 0)
            readonly property real ty: Number(d.y ?? 0)
            // Initial bindings to tx and ty would follow the very first move
            // even with Reduce Motion on, before the timer has ever settled.
            property real atX: 0
            property real atY: 0
            visible: !Style.reduceMotion || !settle.running
            onTxChanged: follow()
            onTyChanged: follow()
            function follow() { if (Style.reduceMotion) settle.restart(); else { atX = tx; atY = ty; } }
            Timer { id: settle; interval: 150; onTriggered: { p.atX = p.tx; p.atY = p.ty; } }
            x: atX; y: atY
            width: 1; height: 1
            // The tip's ring while it presses.
            Rectangle {
                readonly property bool pressing: p.d.pressing === true
                width: Style.space(26); height: width; radius: width / 2
                x: -width / 2; y: -height / 2
                color: Theme.accentTint(0.12)
                border.width: 2; border.color: Theme.accent
                opacity: pressing ? 1 : 0
                scale: pressing || Style.reduceMotion ? 1 : 0.8
                Behavior on opacity { NumberAnimation { duration: Style.gentle(120) } }
                Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
            }
            Shape {
                width: 14; height: 22
                scale: Style.fontScale * 1.1
                transformOrigin: Item.TopLeft
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Theme.accent
                    strokeColor: drawing.halo
                    strokeWidth: 1.4
                    joinStyle: ShapePath.RoundJoin
                    startX: 0; startY: 0
                    PathLine { x: 0; y: 17 }
                    PathLine { x: 4.4; y: 13 }
                    PathLine { x: 7.3; y: 19.6 }
                    PathLine { x: 10.1; y: 18.4 }
                    PathLine { x: 7.3; y: 12 }
                    PathLine { x: 12.6; y: 12 }
                    PathLine { x: 0; y: 0 }
                }
            }
        }
    }
}
