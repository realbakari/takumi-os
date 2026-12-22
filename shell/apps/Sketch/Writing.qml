// Words written on the paper with the text tool, in the ink in hand, at the paper's zoom. Enter or a press elsewhere
// keeps them; Esc lets them go (words being written again stay as they were). Emptied, words written before are
// taken away. Words written again are held as the part itself, not by where it was, and the field is kept before
// another sketch opens and before undo or redo: what is typed lands in the sketch, and on the part, it was typed on.
import QtQuick
import "../Look"
import "../Parts"
import "Ink.js" as Ink

TextEdit {
    id: words
    textFormat: TextEdit.PlainText
    selectByMouse: true
    property var paper            // the Board it is written on
    property var model
    property real atX: 0             // where, in the sketch's units
    property real atY: 0
    property var part: null          // the words written again, or null for new words
    property string ink: "#000000"
    property real size: 20
    readonly property bool writing: visible

    visible: false
    x: paper ? paper.panX + atX * paper.zoom : 0
    y: paper ? paper.panY + atY * paper.zoom : 0
    color: ink
    selectionColor: Theme.withAlpha(Theme.codeInk, 0.18)
    selectedTextColor: ink
    cursorDelegate: Caret { color: words.ink }      // on paper, in the ink in hand
    font.family: Style.uiFamily
    font.weight: Font.Medium
    font.pixelSize: Math.max(1, Math.round(size * (paper ? paper.zoom : 1)))
    cursorVisible: visible
    // A faint line under the words while they are written, so an empty field is seen.
    Rectangle {
        anchors { left: parent.left; top: parent.bottom }
        width: Math.max(parent.contentWidth, Style.space(40)); height: Style.hairline
        color: Theme.withAlpha(Theme.codeInk, 0.3)
    }

    // begin(x, y, p): write at x, y; p, the words already there to write again, or null.
    function begin(x, y, p) {
        if (visible) keep();
        part = p && model.items.indexOf(p) >= 0 ? p : null;
        atX = x; atY = y;
        if (part) { text = part.text; ink = part.color; size = part.size; }
        else { text = ""; ink = model.inkColor; size = model.textSize; }
        paper.editing = part;
        visible = true;
        forceActiveFocus();
        if (part) selectAll();
    }
    function keep() {
        if (!visible) return;
        const t = text.replace(/\r\n?|\u2028|\u2029/g, "\n").trim();
        visible = false;
        paper.editing = null;
        if (part) {
            const n = Ink.rewritten(model.items, part, t);
            if (n !== model.items) model.change(n);
        } else if (t !== "") {
            model.add({ kind: "text", color: ink, size: size, at: [Math.round(atX * 10) / 10, Math.round(atY * 10) / 10], text: t });
        }
        part = null;
        focus = false;   // else the window's keys, given back, come straight back here
        done();
    }
    function drop() { visible = false; paper.editing = null; part = null; focus = false; done(); }
    signal done()

    // Before another sketch opens, and before undo or redo, what is written is kept in the sketch it was written on.
    Connections {
        target: words.model
        function onLeaving() { words.keep(); }
    }

    // Let the editor handle Shift+Enter, including selection replacement and undo.
    Keys.onPressed: event => {
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                && !(event.modifiers & Qt.ShiftModifier) && !inputMethodComposing) {
            event.accepted = true;
            keep();
        }
    }
    Keys.onEscapePressed: drop()
    onActiveFocusChanged: if (!activeFocus && visible) keep()
}
