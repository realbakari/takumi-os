// The paper: white whatever the theme, as the page a sketch goes on, with faint dots that move as it moves. A pen, a
// finger and the mouse all draw; a pen's pressure thins and thickens its line, and its other end erases. Two fingers
// (or the touchpad's two fingers, or Space or the middle button with the mouse) move the paper; a pinch or Ctrl and
// the wheel brings it closer. A still pen at the end of a stroke straightens it into the shape it meant.
//
// Three canvases: the dots; the ink (every part, drawn again only when the sketch changes, or every few frames while
// the paper moves, and slid and scaled in between); and the wet ink (the stroke being drawn, alone).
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

    // What the pointer is doing: "", draw, erase, pan or text.
    property string mode: ""
    property string source: ""       // which handler began it: a tablet's pen can also arrive as a mouse, and is heard once
    property var wet: null           // the stroke being drawn
    property var snapped: null       // what it straightened into, after a still moment
    property var erasing: []         // parts under the eraser this stroke, gone when it lifts
    property int editing: -1         // the words being written again, kept off the ink meanwhile
    property bool pinching: false
    property point grabbed
    property real grabPanX: 0
    property real grabPanY: 0
    property point stillAt
    property point hoverAt: Qt.point(-100, -100)
    property bool hovering: false

    signal wordsAt(real x, real y, int index)   // the text tool, pressed: write here (index: words to write again, or -1)

    // Words are drawn in the interface's face (Inter); where a computer lacks it, in its own sans-serif.
    Component.onCompleted: Ink.family = Qt.fontFamilies().indexOf(Style.uiFamily) >= 0 ? Style.uiFamily : "sans-serif"

    function toContent(p) { return [(p.x - panX) / zoom, (p.y - panY) / zoom]; }
    function viewChanged() { dots.requestPaint(); wetInk.requestPaint(); if (!inkLater.running) inkLater.start(); }
    onZoomChanged: viewChanged()
    onPanXChanged: viewChanged()
    onPanYChanged: viewChanged()
    Connections {
        target: board.model
        function onItemsChanged() { ink.requestPaint(); }
        function onOpened() { board.wet = null; board.snapped = null; board.fit(); }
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

    function begin(from, pos, pressure, otherEnd) {
        if (pinching || mode !== "") return;
        source = from;
        if (spaceHeld) { startPan(pos); return; }
        const c = toContent(pos);
        if (otherEnd || model.tool === "eraser") {
            mode = "erase"; erasing = []; eraseAt(c);
        } else if (model.tool === "text") {
            mode = "text";
        } else {
            mode = "draw";
            const t = model.tool;
            const pt = pressure >= 0 ? [Math.round(c[0] * 10) / 10, Math.round(c[1] * 10) / 10, Math.round(pressure * 100) / 100]
                                     : [Math.round(c[0] * 10) / 10, Math.round(c[1] * 10) / 10];
            // A highlighter in black would only grey the page: with black in hand it is the theme's yellow.
            const color = t === "highlighter" && model.ink === 0 ? Theme.hex(Theme.yellow) : model.inkColor;
            wet = { kind: t === "highlighter" ? "highlighter" : "pen", color: color,
                    width: t === "highlighter" ? Sizes.highlightWidth : t === "shapes" ? Sizes.shapeWidth : Sizes.penWidth, points: [pt] };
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
        if (mode === "erase") { model.removeAll(erasing); erasing = []; }
        else if (mode === "text") {
            const c = toContent(pos);
            const i = Ink.textAt(model.items, c);
            wordsAt(i >= 0 ? model.items[i].at[0] : c[0], i >= 0 ? model.items[i].at[1] : c[1] - Sizes.textSize * 0.6, i);
        } else if (mode === "draw" && wet) {
            let part = snapped;
            if (!part && model.tool === "shapes") {
                const s = Ink.recognise(wet.points, true);
                if (s) part = { kind: s.kind, color: wet.color, width: Sizes.shapeWidth, from: s.from, to: s.to };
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
        wetInk.requestPaint();
    }
    function startPan(pos) { mode = "pan"; grabbed = pos; grabPanX = panX; grabPanY = panY; }
    function eraseAt(c) {
        const r = Sizes.eraserReach / zoom, items = model.items;
        let more = false;
        for (let i = 0; i < items.length; i++) {
            if (erasing.indexOf(i) >= 0 || !Ink.touches(items[i], c, r)) continue;
            erasing.push(i); more = true;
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

    Canvas {
        id: dots
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            let step = Sizes.gridStep * board.zoom;
            while (step < 14) step *= 2;
            const s = Math.max(1, Style.spaceReal(1.6));
            ctx.fillStyle = Theme.withAlpha(Theme.codeInk, 0.09);
            const x0 = ((board.panX % step) + step) % step, y0 = ((board.panY % step) + step) % step;
            for (let x = x0; x < width; x += step)
                for (let y = y0; y < height; y += step) ctx.fillRect(x - s / 2, y - s / 2, s, s);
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
            const items = board.model.items;
            const shown = board.erasing.length || board.editing >= 0 ? items.filter((_, i) => board.erasing.indexOf(i) < 0 && i !== board.editing) : items;
            Ink.paint(ctx, shown);
        }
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
                   : board.model.tool === "eraser" ? Qt.BlankCursor : board.model.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
        onPointChanged: board.hoverAt = point.position
        onHoveredChanged: board.hovering = hovered
    }
    // A pen: its pressure.
    PointHandler {
        id: pen
        acceptedPointerTypes: PointerDevice.Pen
        onActiveChanged: active && point.pressure > 0 ? board.begin("pen", point.position, point.pressure, false) : board.end("pen", point.position)
        onPointChanged: {
            board.hoverAt = point.position;
            if (!active) return;
            if (board.mode === "" && point.pressure > 0) board.begin("pen", point.position, point.pressure, false);
            else board.move("pen", point.position, point.pressure);
        }
    }
    // A pen's other end erases, whatever the tool.
    PointHandler {
        id: penEraser
        acceptedPointerTypes: PointerDevice.Eraser
        onActiveChanged: active ? board.begin("eraser", point.position, -1, true) : board.end("eraser", point.position)
        onPointChanged: if (active) board.move("eraser", point.position, -1)
    }
    // The mouse, the touchpad's click and a finger: no pressure.
    PointHandler {
        id: hand
        acceptedPointerTypes: PointerDevice.Generic | PointerDevice.Finger
        acceptedButtons: Qt.LeftButton
        onActiveChanged: active ? board.begin("hand", point.position, -1, false) : board.end("hand", point.position)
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
