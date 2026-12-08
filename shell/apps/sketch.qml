// Sketch: a small canvas for quick notes, diagrams and signatures. The paper fills the window; a pen, a finger and the
// mouse all draw on it. A thin row of tools floats at the top (pen, highlighter, eraser, shapes, words, four inks,
// undo and redo), with Recent on the left and Use it on the right: copy, save, send, put into a PDF, make it your
// signature. Each sketch keeps itself in Pictures › Sketches as you draw, its parts beside its picture, so it opens
// again editable. A window of its own, started by takumi sketch open (its app entry:
// default/applications/takumi-sketch.desktop); the commands under commands/sketch do the work. See docs/sketch.md.
//
//   TAKUMI_SKETCH_OPEN                        a sketch's .json to open at the start
//   qs -p <this file> ipc call sketch load <json>   the open window opens that sketch and comes forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Sketch"

ShellRoot {
    id: root

    SketchModel { id: store }
    // A question about the signature is asked in Use it, which opens to ask it.
    Connections { target: store; function onAskingChanged() { if (store.asking !== "") useMenu.open = true; } }

    // Not "show": qs keeps that word for itself.
    IpcHandler {
        target: "sketch"
        function load(path: string): void {
            win.visible = true;
            if (path !== "") store.open(path);
        }
    }

    property bool leaving: false
    function quit() { if (leaving) return; leaving = true; wordsField.keep(); store.finish(); Qt.quit(); }
    function closeAll() { useMenu.open = false; recent.open = false; store.asking = ""; }
    function choose(t) { wordsField.keep(); store.tool = t; }

    FloatingWindow {
        id: win
        title: "Sketch"  // words: the window's title is the app entry's name, which the Core matches to its face
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.codePaper
        // Closing the window ends Sketch, kept first; nothing of it stays running.
        onVisibleChanged: if (!visible) root.quit()

        FocusScope {
            id: desk
            anchors.fill: parent
            focus: true
            // Nothing here moves for a key: tools, inks, undo and zoom are pressed many times a minute.
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                if (event.key === Qt.Key_Space) { if (!event.isAutoRepeat) board.spaceHeld = true; event.accepted = true; return; }
                if (ctrl) {
                    switch (event.key) {
                    case Qt.Key_W: case Qt.Key_Q: root.quit(); break;
                    case Qt.Key_Z: if (shift) store.redo(); else store.undo(); break;
                    case Qt.Key_Y: store.redo(); break;
                    case Qt.Key_C: store.act("copy"); break;
                    case Qt.Key_S: store.act(shift ? "pdf" : "png"); break;
                    case Qt.Key_N: root.closeAll(); store.fresh(); break;
                    case Qt.Key_0: board.fit(); break;
                    case Qt.Key_Equal: case Qt.Key_Plus: board.zoomBy(1.25); break;
                    case Qt.Key_Minus: board.zoomBy(0.8); break;
                    default: return;
                    }
                    event.accepted = true;
                    return;
                }
                switch (event.key) {
                case Qt.Key_Escape:
                    if (useMenu.open || recent.open) root.closeAll();
                    else board.cancel();
                    break;
                case Qt.Key_P: root.choose("pen"); break;
                case Qt.Key_H: root.choose("highlighter"); break;
                case Qt.Key_E: root.choose("eraser"); break;
                case Qt.Key_S: root.choose("shapes"); break;
                case Qt.Key_T: root.choose("text"); break;
                case Qt.Key_1: store.ink = 0; break;
                case Qt.Key_2: store.ink = 1; break;
                case Qt.Key_3: store.ink = 2; break;
                case Qt.Key_4: store.ink = 3; break;
                default: return;
                }
                event.accepted = true;
            }
            Keys.onReleased: event => {
                if (event.key === Qt.Key_Space && !event.isAutoRepeat) { board.spaceHeld = false; event.accepted = true; }
            }

            Board {
                id: board
                anchors.fill: parent
                model: store
                onWordsAt: (x, y, i) => wordsField.begin(x, y, i)
                onModeChanged: {
                    if (mode !== "") root.closeAll();
                    if (mode !== "" && mode !== "text" && wordsField.visible) wordsField.keep();
                }
            }

            // The empty paper says what it is for, in its middle; gone with the first line.
            Column {
                visible: store.empty && board.mode === "" && !wordsField.visible
                width: Math.min(parent.width - Style.stepRegionWide * 2, Sizes.hintWidth)
                anchors.centerIn: parent
                spacing: Style.stepItem
                Mark { anchors.horizontalCenter: parent.horizontalCenter; glyph: "pen"; size: Style.space(28); color: Theme.withAlpha(Theme.codeInk, 0.3) }
                Label {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: Words.tr("Draw anywhere")
                    color: Theme.withAlpha(Theme.codeInk, 0.72)
                    font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
                }
                Label {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; elide: Text.ElideNone
                    text: Words.tr("With a pen, a finger or the mouse. Hold still at the end of a line, a box or a circle to straighten it. Each sketch keeps itself in Pictures › Sketches.")
                    color: Theme.withAlpha(Theme.codeInk, 0.5)
                    font.pixelSize: Style.caption
                }
            }

            Writing {
                id: wordsField
                paper: board
                model: store
                onDone: desk.forceActiveFocus()
            }

            // With a menu open, a press anywhere else puts it away and draws nothing.
            MouseArea {
                anchors.fill: parent
                visible: useMenu.open || recent.open
                acceptedButtons: Qt.AllButtons
                onPressed: root.closeAll()
            }

            // --- The chrome: three small capsules along the top ---

            Capsule {
                id: leftBar
                anchors { left: parent.left; top: parent.top; margins: Sizes.edge }
                Tool { glyph: "plus"; words: Words.tr("New sketch"); keys: "Super N"; tips: tip; onClicked: { root.closeAll(); wordsField.keep(); store.fresh(); } }  // words: key names stay as printed on the keys
                Tool {
                    glyph: "history"; words: Words.tr("Recent sketches"); tips: tip
                    selected: recent.open
                    onClicked: { const o = !recent.open; root.closeAll(); recent.open = o; if (o) store.refresh(); }
                }
            }

            Capsule {
                id: tools
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Sizes.edge }
                Tool { glyph: "pen"; words: Words.tr("Pen"); keys: "P"; tips: tip; selected: store.tool === "pen"; onClicked: root.choose("pen") }
                Tool { glyph: "marker"; words: Words.tr("Highlighter"); keys: "H"; tips: tip; selected: store.tool === "highlighter"; onClicked: root.choose("highlighter") }
                Tool { glyph: "eraser"; words: Words.tr("Eraser: takes away what it touches"); keys: "E"; tips: tip; selected: store.tool === "eraser"; onClicked: root.choose("eraser") }
                Tool { glyph: "shapes"; words: Words.tr("Shapes: lines, arrows, boxes, circles"); keys: "S"; tips: tip; selected: store.tool === "shapes"; onClicked: root.choose("shapes") }
                Tool { glyph: "type"; words: Words.tr("Words"); keys: "T"; tips: tip; selected: store.tool === "text"; onClicked: root.choose("text") }
                Item {
                    width: Style.stepGroup; height: Sizes.tool
                    Rectangle { anchors.centerIn: parent; width: Style.hairline; height: Sizes.tool / 2; color: Theme.tint(Style.lineHair) }
                }
                Repeater {
                    model: store.inks
                    Swatch {
                        required property var modelData
                        required property int index
                        ink: modelData.color
                        words: modelData.name
                        keys: String(index + 1)
                        tips: tip
                        selected: store.ink === index
                        onClicked: { store.ink = index; if (store.tool === "eraser") store.tool = "pen"; }
                    }
                }
                Item {
                    width: Style.stepGroup; height: Sizes.tool
                    Rectangle { anchors.centerIn: parent; width: Style.hairline; height: Sizes.tool / 2; color: Theme.tint(Style.lineHair) }
                }
                Tool { glyph: "undo"; words: Words.tr("Undo"); keys: "Super Z"; tips: tip; why: store.canUndo ? "" : Words.tr("Nothing to undo"); onClicked: store.undo() }  // words: key names stay as printed on the keys
                Tool { glyph: "redo"; words: Words.tr("Redo"); keys: "Super Shift Z"; tips: tip; why: store.canRedo ? "" : Words.tr("Nothing to redo"); onClicked: store.redo() }  // words: key names stay as printed on the keys
            }

            Capsule {
                id: rightBar
                anchors { right: parent.right; top: parent.top; margins: Sizes.edge }
                Pressable {
                    id: useButton
                    width: useRow.implicitWidth + Style.stepBlock * 2 - Style.stepTight
                    height: Sizes.tool
                    radius: height / 2
                    selected: useMenu.open
                    accessibleName: Words.tr("Use it: copy, save, send, put into a PDF, make it your signature")
                    onClicked: { const o = !useMenu.open; root.closeAll(); wordsField.keep(); useMenu.open = o; }
                    Row {
                        id: useRow
                        anchors.centerIn: parent
                        spacing: Style.stepTight
                        Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Use it"); font.pixelSize: Style.body }
                        Mark { anchors.verticalCenter: parent.verticalCenter; glyph: "chevronDown"; size: Style.iconSmall }
                    }
                }
            }

            // What the last verb said, under Use it: grey when it went well, red only when it failed.
            Rectangle {
                id: saidChip
                anchors { right: parent.right; top: rightBar.bottom; rightMargin: Sizes.edge; topMargin: Style.stepItem }
                width: Math.min(saidWords.implicitWidth + Style.stepBlock * 2, parent.width - Sizes.edge * 2)
                height: Style.space(30)
                radius: height / 2
                color: Theme.surface
                border.width: Style.hairline
                border.color: Theme.tint(Style.lineHair)
                visible: opacity > 0
                opacity: store.said !== "" && !useMenu.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
                Label {
                    id: saidWords
                    anchors { fill: parent; leftMargin: Style.stepBlock; rightMargin: Style.stepBlock }
                    text: store.said
                    color: store.saidBad ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.caption
                }
            }

            // How close the paper is, when it is not at 100%; pressing it goes back.
            Capsule {
                visible: board.zoomPercent !== 100
                anchors { left: parent.left; bottom: parent.bottom; margins: Sizes.edge }
                Pressable {
                    width: zoomWords.implicitWidth + Style.stepBlock * 2
                    height: Sizes.tool
                    radius: height / 2
                    accessibleName: Words.tr("Show the whole sketch, at 100% when it fits")
                    onClicked: board.fit()
                    Label { id: zoomWords; anchors.centerIn: parent; text: Words.tr("{percent}%  ·  Show all", { percent: board.zoomPercent }); font.pixelSize: Style.caption; dim: Style.textDim }
                }
            }

            Recent {
                id: recent
                model: store
                most: parent.width - Sizes.edge * 2
                anchors { left: parent.left; top: leftBar.bottom; leftMargin: Sizes.edge; topMargin: Style.stepItem }
                onChosen: root.closeAll()
            }
            UseMenu {
                id: useMenu
                model: store
                anchors { right: parent.right; top: rightBar.bottom; rightMargin: Sizes.edge; topMargin: Style.stepItem }
                onChosen: useMenu.open = false
            }

            Tip { id: tip }
        }
    }

    Component.onCompleted: {
        const start = Quickshell.env("TAKUMI_SKETCH_OPEN") || "";
        if (start !== "") store.open(start);
        desk.forceActiveFocus();
    }
}
