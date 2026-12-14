// The paper: white whatever the theme, as the page a sketch goes on, plain or with faint dots, squares or lines that
// move as it moves. A pen, a finger and the mouse all draw; a pen's pressure thins and thickens its line, and its
// other end erases. Two fingers (or the touchpad's two fingers, or Space or the middle button with the mouse) move
// the paper; a pinch or Ctrl and the wheel brings it closer. A still pen at the end of a stroke straightens it into
// the shape it meant. With Choose in hand, a press takes hold of a part and a drag on empty paper draws a box round
// the parts to choose; the chosen ones move with a drag and grow or shrink by their box's corners.
//
// Three canvases: the paper's guides; the ink (every part, pictures first, drawn again only when the sketch changes,
// or every few frames while the paper moves, and slid and scaled in between); and the wet ink (the stroke being
// drawn, alone). The chosen parts' box is drawn over them, not into them.
import QtQuick
import "../Look"
import "Ink.js" as Ink

Item {
    id: board
    property var model
    property bool spaceHeld: false
    property real zoom: 1
    property real panX: 0
    property real panY: 0
    readonly property int zoomPercent: Math.round(zoom * 100)

    property bool shiftHeld: false   // a press with Choose adds a part to the chosen, or takes it away
    // What the pointer is doing: "", draw, erase, pan, text; with Choose, move, grow (by a corner) or band (a box drawn
    // round parts to choose them).
    property string mode: ""
    property string source: ""       // which handler began it: a tablet's pen can also arrive as a mouse, and is heard once
    property var wet: null           // the stroke being drawn
    property var snapped: null       // what it straightened into, after a still moment
    property var erasing: []         // parts under the eraser this stroke (the parts themselves), gone when it lifts
    property var editing: null       // the words being written again (the part itself), kept off the ink meanwhile
    property bool pinching: false
    property point grabbed
    property real grabPanX: 0
    property real grabPanY: 0
    property point stillAt
    property point hoverAt: Qt.point(-100, -100)
    property bool hovering: false
    // Choosing: the sketch as it would be while chosen parts are dragged (null otherwise), the box being drawn round
    // parts, and where the drag began.
    property var preview: null
    property var pull: null          // how far the drag moved them ({ dx, dy }) or grew them ({ o, k })
    property bool held: false        // a drag holds the chosen parts
    property var heldChosen: []      // the parts it holds, as they were chosen when it began
    property var band: null          // [x0, y0, x1, y1], in the sketch's units
    property var bandKept: []        // the parts chosen before a box drawn with Shift
    property var grip: [0, 0]
    property point gripAt
    property bool pulled: false      // moved far enough from the press to be a drag, not a press
    property int corner: -1
    property var gripBox: null
    readonly property var chosenBox: model.chosen.length ? Ink.boxOf(preview || model.items, model.chosen) : null
    // The chosen box on screen, a little outside the ink: [x, y, w, h].
    readonly property var chosenRect: chosenBox ? [panX + chosenBox[0] * zoom - Style.stepTight, panY + chosenBox[1] * zoom - Style.stepTight,
                                                   (chosenBox[2] - chosenBox[0]) * zoom + Style.stepTight * 2, (chosenBox[3] - chosenBox[1]) * zoom + Style.stepTight * 2] : null
    // The accent, deepened until it reads on white paper.
    readonly property color mark: model.deepen(Theme.accent)

    // The text tool, pressed: write here; part, the words to write again (the part itself), or null. Words being
    // written are kept when the press begins (the window does it as the mode changes), so the part is looked for
    // in the sketch as it is after them.
    signal wordsAt(real x, real y, var part)

    // Words are drawn in the interface's face (Inter); where a computer lacks it, in its own sans-serif.
    Component.onCompleted: Ink.family = Qt.fontFamilies().indexOf(Style.uiFamily) >= 0 ? Style.uiFamily : "sans-serif"

    function toContent(p) { return [(p.x - panX) / zoom, (p.y - panY) / zoom]; }
    // The paper in sight, in the sketch's units: [x0, y0, x1, y1].
    function viewBox() { return [-panX / zoom, -panY / zoom, (width - panX) / zoom, (height - panY) / zoom]; }
    function viewChanged() { dots.requestPaint(); wetInk.requestPaint(); if (!inkLater.running) inkLater.start(); }
    onZoomChanged: viewChanged()
    onPanXChanged: viewChanged()
    onPanYChanged: viewChanged()
    Connections {
        target: board.model
        function onItemsChanged() { if (board.held) board.showPull(); ink.requestPaint(); }
        function onChosenChanged() { board.chosenMoved(); }
        function onPaperChanged() { dots.requestPaint(); }
        function onOpened() { board.cancel(); board.wet = null; board.snapped = null; board.fit(); }
    }

    function zoomAt(px, py, z) {
        z = Math.max(Sizes.zoomLeast, Math.min(Sizes.zoomMost, z));
        const cx = (px - panX) / zoom, cy = (py - panY) / zoom;
        zoom = z;
        panX = px - cx * z;
        panY = py - cy * z;
    }
    function zoomBy(f) { zoomAt(width / 2, height / 2, zoom * f); }
    // Back to 100%, the ink in the middle; ink larger than the window is shown whole.
    property bool fitLater: false
    onWidthChanged: if (fitLater && width > 0 && height > 0) { fitLater = false; fit(); }
    onHeightChanged: if (fitLater && width > 0 && height > 0) { fitLater = false; fit(); }
    function fit() {
        if (width <= 0 || height <= 0) { fitLater = true; return; }   // opened before the window has its size
        const b = Ink.bounds(model.items);
        if (!b) { zoom = 1; panX = 0; panY = 0; return; }
        const room = Math.min((width - Style.space(96)) / Math.max(1, b[2] - b[0]), (height - Style.space(160)) / Math.max(1, b[3] - b[1]));
        zoom = Math.max(Sizes.zoomLeast, Math.min(1, room));
        panX = width / 2 - (b[0] + b[2]) / 2 * zoom;
        panY = height / 2 + Style.space(20) - (b[1] + b[3]) / 2 * zoom;
    }

    // --- The pointer, whichever it is ---

    // mods: the keys held with the press, from the pointer itself; Shift is read from them, so a Shift let go in
    // another window does not stay down here.
    function begin(from, pos, pressure, otherEnd, mods) {
        if (pinching || mode !== "") return;
        if (mods !== undefined) shiftHeld = (mods & Qt.ShiftModifier) !== 0;
        source = from;
        if (spaceHeld) { startPan(pos); return; }
        const c = toContent(pos);
        if (otherEnd || model.tool === "eraser") {
            mode = "erase"; erasing = []; eraseAt(c);
        } else if (model.tool === "select") {
            beginChoose(pos, c);
        } else if (model.tool === "text") {
            mode = "text";
        } else {
            mode = "draw";
            const t = model.tool;
            const pt = pressure >= 0 ? [Math.round(c[0] * 10) / 10, Math.round(c[1] * 10) / 10, Math.round(pressure * 100) / 100]
                                     : [Math.round(c[0] * 10) / 10, Math.round(c[1] * 10) / 10];
            wet = { kind: t === "highlighter" ? "highlighter" : "pen", color: t === "highlighter" ? model.markerColor : model.inkColor,
                    width: model.widthFor(t), points: [pt] };
            snapped = null;
            stillAt = pos;
            still.restart();
            wetInk.requestPaint();
        }
    }
    function move(from, pos, pressure) {
        if (pinching || from !== source) return;
        if (mode === "pan") { panX = grabPanX + pos.x - grabbed.x; panY = grabPanY + pos.y - grabbed.y; return; }
        const c = toContent(pos);
        if (mode === "erase") { eraseAt(c); return; }
        if (mode === "move" || mode === "grow" || mode === "band") { moveChoose(pos, c); return; }
        if (mode !== "draw" || !wet) return;
        if (Math.hypot(pos.x - stillAt.x, pos.y - stillAt.y) > Sizes.holdSlop) { stillAt = pos; if (!snapped) still.restart(); }
        if (snapped) {
            // Straightened: a line or an arrow keeps following to its end.
            if (snapped.kind === "line" || snapped.kind === "arrow") { snapped = Object.assign({}, snapped, { to: c }); wetInk.requestPaint(); }
            return;
        }
        const pts = wet.points;
        const raw = pressure >= 0 ? [c[0], c[1], pressure] : c;
        const p = Ink.settle(pts[pts.length - 1], raw, Sizes.minStep / zoom);
        if (!p) return;
        pts.push(p);
        wetInk.requestPaint();
    }
    function end(from, pos) {
        if (from !== source || mode === "") return;
        still.stop();
        if (mode === "erase") { model.removeParts(erasing); erasing = []; }
        else if (mode === "move" || mode === "grow" || mode === "band") endChoose();
        else if (mode === "text") {
            const c = toContent(pos);
            const i = Ink.textAt(model.items, c);
            const part = i >= 0 ? model.items[i] : null;
            wordsAt(part ? part.at[0] : c[0], part ? part.at[1] : c[1] - model.textSize * 0.6, part);
        } else if (mode === "draw" && wet) {
            let part = snapped;
            if (!part && model.tool === "shapes") {
                const s = Ink.recognise(wet.points, true);
                if (s) part = { kind: s.kind, color: wet.color, width: wet.width, from: s.from, to: s.to };
            } else if (!part) part = wet;
            if (part) model.add(part);   // the wet ink stays until the ink has drawn it, so nothing blinks
            else wet = null;
            if (!part) wetInk.requestPaint();
        }
        mode = ""; source = "";
    }
    function cancel() {
        still.stop();
        if (mode === "erase") { erasing = []; ink.requestPaint(); }
        wet = null; snapped = null; mode = ""; source = "";
        preview = null; pull = null; held = false; band = null; corner = -1;
        wetInk.requestPaint();
    }
    // --- Choosing ---

    // The corner of the chosen box under a point on screen (0 top left, 1 top right, 2 bottom right, 3 bottom left),
    // or -1.
    function cornerAt(pos) {
        const r = chosenRect;
        if (!r) return -1;
        const cs = [[r[0], r[1]], [r[0] + r[2], r[1]], [r[0] + r[2], r[1] + r[3]], [r[0], r[1] + r[3]]];
        for (let i = 0; i < 4; i++) if (Math.hypot(pos.x - cs[i][0], pos.y - cs[i][1]) <= Sizes.handleReach) return i;
        return -1;
    }
    function inChosen(pos) {
        const r = chosenRect;
        return !!r && pos.x >= r[0] && pos.x <= r[0] + r[2] && pos.y >= r[1] && pos.y <= r[1] + r[3];
    }
    function beginChoose(pos, c) {
        grip = c; gripAt = pos; pulled = false; pull = null; held = false;
        beginChooseAt(pos, c);
        held = mode === "move" || mode === "grow";
        heldChosen = model.chosen.slice().sort((a, b) => a - b);
    }
    function beginChooseAt(pos, c) {
        const k = cornerAt(pos);
        if (k >= 0 && !shiftHeld) { mode = "grow"; corner = k; gripBox = chosenBox; return; }
        const i = Ink.partAt(model.items, c, Sizes.chooseReach / zoom);
        const has = i >= 0 && model.chosen.indexOf(i) >= 0;
        if (i >= 0 && shiftHeld) {
            model.chosen = has ? model.chosen.filter(j => j !== i) : model.chosen.concat([i]);
            mode = "move";
        } else if (i >= 0) {
            if (!has) model.chosen = [i];
            mode = "move";
        } else if (inChosen(pos) && !shiftHeld) {
            mode = "move";
        } else {
            bandKept = shiftHeld ? model.chosen : [];
            if (!shiftHeld) model.chosen = [];
            band = [c[0], c[1], c[0], c[1]];
            mode = "band";
        }
    }
    function moveChoose(pos, c) {
        if (!pulled && Math.hypot(pos.x - gripAt.x, pos.y - gripAt.y) <= Sizes.holdSlop) return;
        pulled = true;
        if (mode === "band") { band = [grip[0], grip[1], c[0], c[1]]; return; }
        if (!model.chosen.length || !held) return;
        if (mode === "move") pull = { dx: c[0] - grip[0], dy: c[1] - grip[1] };
        else pull = Ink.scaleFor(gripBox, corner, c);
        showPull();
    }
    // The drag is kept as how far it moved or grew the parts (pull), not as a copy of the sketch, and shown on the
    // sketch as it is now: a part deleted, recoloured or pasted while it goes on is not undone when it ends.
    function showPull() { preview = pull && held ? Ink.pulled(model.items, model.chosen, pull) : null; }
    function endChoose() {
        if (mode === "band") {
            const got = pulled ? Ink.within(model.items, band) : [];
            model.chosen = bandKept.concat(got.filter(j => bandKept.indexOf(j) < 0));
            band = null; bandKept = [];
        } else if (pull && pulled && held && model.chosen.length) {
            // One step to undo, the parts still chosen.
            model.change(Ink.pulled(model.items, model.chosen, pull), model.chosen);
        }
        preview = null; pull = null; held = false; corner = -1; pulled = false;
    }
    // Other parts chosen while a drag goes on (undo, Delete, a paste or a copy landing): the drag lets them go. The
    // same parts, recoloured or nudged, it keeps moving.
    function chosenMoved() {
        if (!held || (mode !== "move" && mode !== "grow")) return;
        const now = model.chosen.slice().sort((a, b) => a - b);
        if (JSON.stringify(now) !== JSON.stringify(heldChosen)) { held = false; pull = null; }
        showPull();
    }
    onPreviewChanged: ink.requestPaint()

    // What a picture is drawn from once the ink canvas has it loaded; asked for the first time it is needed.
    property var asked: ({})
    function picture(it) {
        const u = model.pictureUrl(it.src);
        if (ink.isImageLoaded(u)) return u;
        if (!asked[u]) { asked[u] = true; ink.loadImage(u); }
        return "";
    }

    function startPan(pos) { mode = "pan"; grabbed = pos; grabPanX = panX; grabPanY = panY; }
    function eraseAt(c) {
        const r = Sizes.eraserReach / zoom, items = model.items;
        let more = false;
        for (let i = 0; i < items.length; i++) {
            if (erasing.indexOf(items[i]) >= 0 || !Ink.touches(items[i], c, r)) continue;
            erasing.push(items[i]); more = true;
        }
        if (more) { erasing = erasing.slice(); ink.requestPaint(); }
    }

    // A still pen straightens what it drew: a line, an arrow, a rectangle or an ellipse. A highlighter, a line.
    Timer {
        id: still
        interval: Sizes.hold
        onTriggered: {
            if (board.mode !== "draw" || !board.wet || board.wet.points.length < 4 || board.model.tool === "shapes") return;
            const s = Ink.recognise(board.wet.points, false);
            if (!s) return;
            if (board.wet.kind === "highlighter") {
                if (s.kind !== "line") return;
                board.wet = Object.assign({}, board.wet, { points: [s.from, s.to] });
                wetInk.requestPaint();
                return;
            }
            board.snapped = { kind: s.kind, color: board.wet.color, width: board.wet.width, from: s.from, to: s.to };
            wetInk.requestPaint();
        }
    }

    // --- The paper ---

    Rectangle { anchors.fill: parent; color: Theme.codePaper }

    // The paper's guides: none, dots, squares or lines. Never in the sketch's picture.
    Canvas {
        id: dots
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            const kind = board.model.paper;
            if (kind === "plain") return;
            let step = (kind === "lines" ? Sizes.ruleStep : Sizes.gridStep) * board.zoom;
            while (step < 14) step *= 2;
            const x0 = ((board.panX % step) + step) % step, y0 = ((board.panY % step) + step) % step;
            if (kind === "dots") {
                const s = Math.max(1, Style.spaceReal(1.6));
                ctx.fillStyle = Theme.withAlpha(Theme.codeInk, 0.09);
                for (let x = x0; x < width; x += step)
                    for (let y = y0; y < height; y += step) ctx.fillRect(x - s / 2, y - s / 2, s, s);
                return;
            }
            // Lines a pixel wide, on the pixel, so they stay sharp.
            ctx.fillStyle = Theme.withAlpha(Theme.codeInk, kind === "lines" ? 0.08 : 0.06);
            for (let y = y0; y < height; y += step) ctx.fillRect(0, Math.floor(y), width, 1);
            if (kind === "squares") for (let x = x0; x < width; x += step) ctx.fillRect(Math.floor(x), 0, 1, height);
        }
    }

    // The ink: drawn at one view, then slid and scaled to the view now until it is drawn again.
    Canvas {
        id: ink
        width: board.width; height: board.height
        property real drawnZoom: 1
        property real drawnPanX: 0
        property real drawnPanY: 0
        transformOrigin: Item.TopLeft
        scale: board.zoom / drawnZoom
        x: board.panX - scale * drawnPanX
        y: board.panY - scale * drawnPanY
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            drawnZoom = board.zoom; drawnPanX = board.panX; drawnPanY = board.panY;
            ctx.setTransform(board.zoom, 0, 0, board.zoom, board.panX, board.panY);
            const items = board.preview || board.model.items;
            const shown = board.erasing.length || board.editing ? items.filter(it => board.erasing.indexOf(it) < 0 && it !== board.editing) : items;
            Ink.paint(ctx, shown, it => board.picture(it));
        }
        onImageLoaded: requestPaint()
        onPainted: if (board.mode === "" && board.wet) { board.wet = null; board.snapped = null; wetInk.requestPaint(); }
    }
    Timer { id: inkLater; interval: Sizes.paintEvery; onTriggered: ink.requestPaint() }
    onEditingChanged: ink.requestPaint()

    Canvas {
        id: wetInk
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            const part = board.snapped || board.wet;
            if (!part) return;
            ctx.setTransform(board.zoom, 0, 0, board.zoom, board.panX, board.panY);
            Ink.paintItem(ctx, part);
        }
    }

    // The chosen parts: a quiet box round them in the accent, and a handle at each corner to grow them by.
    Item {
        id: chosenFrame
        visible: board.chosenRect !== null && board.mode !== "band"
        x: board.chosenRect ? board.chosenRect[0] : 0
        y: board.chosenRect ? board.chosenRect[1] : 0
        width: board.chosenRect ? board.chosenRect[2] : 0
        height: board.chosenRect ? board.chosenRect[3] : 0
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: Style.hairline
            border.color: board.mark
        }
        Repeater {
            model: 4
            Rectangle {
                required property int index
                width: Sizes.handle; height: width; radius: width / 2
                x: (index === 1 || index === 2 ? chosenFrame.width : 0) - width / 2
                y: (index >= 2 ? chosenFrame.height : 0) - height / 2
                color: Theme.codePaper
                border.width: Style.hairline
                border.color: board.mark
            }
        }
    }
    // The box being drawn round parts to choose them.
    Rectangle {
        id: bandFrame
        visible: board.band !== null
        x: board.band ? board.panX + Math.min(board.band[0], board.band[2]) * board.zoom : 0
        y: board.band ? board.panY + Math.min(board.band[1], board.band[3]) * board.zoom : 0
        width: board.band ? Math.abs(board.band[2] - board.band[0]) * board.zoom : 0
        height: board.band ? Math.abs(board.band[3] - board.band[1]) * board.zoom : 0
        color: Theme.withAlpha(board.mark, 0.06)
        border.width: Style.hairline
        border.color: Theme.withAlpha(board.mark, 0.7)
    }

    // The eraser's reach, under the pointer.
    Rectangle {
        visible: board.hovering && (board.model.tool === "eraser" || board.mode === "erase") && !board.spaceHeld
        width: Sizes.eraserReach * 2; height: width; radius: width / 2
        x: board.hoverAt.x - width / 2; y: board.hoverAt.y - height / 2
        color: Theme.withAlpha(Theme.codeInk, 0.05)
        border.width: Style.hairline
        border.color: Theme.withAlpha(Theme.codeInk, 0.45)
    }

    // --- What reaches the paper ---

    HoverHandler {
        id: hover
        cursorShape: board.mode === "pan" ? Qt.ClosedHandCursor : board.spaceHeld ? Qt.OpenHandCursor
                   : board.model.tool === "eraser" ? Qt.BlankCursor : board.model.tool === "text" ? Qt.IBeamCursor
                   : board.model.tool === "select" ? board.chooseCursor() : Qt.CrossCursor
        onPointChanged: board.hoverAt = point.position
        onHoveredChanged: board.hovering = hovered
    }
    // Over a corner of the chosen box, it grows them; over the box, it moves them.
    function chooseCursor() {
        if (mode === "grow") return corner % 2 === 0 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor;
        if (mode === "move") return Qt.SizeAllCursor;
        const k = cornerAt(hoverAt);
        if (k >= 0) return k % 2 === 0 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor;
        return inChosen(hoverAt) ? Qt.SizeAllCursor : Qt.ArrowCursor;
    }
    // A pen: its pressure.
    PointHandler {
        id: pen
        acceptedPointerTypes: PointerDevice.Pen
        onActiveChanged: active && point.pressure > 0 ? board.begin("pen", point.position, point.pressure, false, point.modifiers) : board.end("pen", point.position)
        onPointChanged: {
            board.hoverAt = point.position;
            if (!active) return;
            if (board.mode === "" && point.pressure > 0) board.begin("pen", point.position, point.pressure, false, point.modifiers);
            else board.move("pen", point.position, point.pressure);
        }
    }
    // A pen's other end erases, whatever the tool.
    PointHandler {
        id: penEraser
        acceptedPointerTypes: PointerDevice.Eraser
        onActiveChanged: active ? board.begin("eraser", point.position, -1, true, point.modifiers) : board.end("eraser", point.position)
        onPointChanged: if (active) board.move("eraser", point.position, -1)
    }
    // The mouse, the touchpad's click and a finger: no pressure.
    PointHandler {
        id: hand
        acceptedPointerTypes: PointerDevice.Generic | PointerDevice.Finger
        acceptedButtons: Qt.LeftButton
        onActiveChanged: active ? board.begin("hand", point.position, -1, false, point.modifiers) : board.end("hand", point.position)
        onPointChanged: if (active) board.move("hand", point.position, -1)
    }
    // The middle button moves the paper.
    PointHandler {
        id: middle
        acceptedDevices: PointerDevice.Mouse
        acceptedButtons: Qt.MiddleButton
        onActiveChanged: {
            if (active) { if (board.mode === "") { board.source = "middle"; board.startPan(point.position); } }
            else if (board.source === "middle") { board.mode = ""; board.source = ""; }
        }
        onPointChanged: if (active) board.move("middle", point.position, -1)
    }
    // Two fingers, or a pinch on the touchpad: the paper moves and comes closer; a stroke the first finger began is
    // let go, not kept.
    PinchHandler {
        id: pinch
        target: null
        property real fromZoom: 1
        property var fromContent: [0, 0]
        onActiveChanged: {
            board.pinching = active;
            if (!active) return;
            board.cancel();
            fromZoom = board.zoom;
            fromContent = board.toContent(centroid.position);
        }
        function follow() {
            if (!active) return;
            const z = Math.max(Sizes.zoomLeast, Math.min(Sizes.zoomMost, fromZoom * activeScale));
            board.zoom = z;
            board.panX = centroid.position.x - fromContent[0] * z;
            board.panY = centroid.position.y - fromContent[1] * z;
        }
        onActiveScaleChanged: follow()
        onCentroidChanged: follow()
    }
    // The wheel and the touchpad's two-finger scroll move the paper; with Ctrl they bring it closer.
    WheelHandler {
        id: wheel
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        target: null
        onWheel: event => {
            if (event.modifiers & Qt.ControlModifier) {
                board.zoomAt(event.x, event.y, board.zoom * Math.pow(1.0016, event.angleDelta.y || event.pixelDelta.y * 2));
                return;
            }
            let dx = event.pixelDelta.x, dy = event.pixelDelta.y;
            if (!dx && !dy) { dx = event.angleDelta.x / 3; dy = event.angleDelta.y / 3; }
            if (event.modifiers & Qt.ShiftModifier) { const t = dx; dx = dy; dy = t; }
            board.panX += dx;
            board.panY += dy;
        }
    }
}
