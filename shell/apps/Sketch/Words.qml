// Words written on the paper with the text tool, in the ink in hand, at the paper's zoom. Enter or a press elsewhere
// keeps them; Esc lets them go (words being written again stay as they were). Emptied, words written before are
// taken away.
import QtQuick
import "../Look"

TextInput {
    id: words
    property var paper            // the Board it is written on
    property var model
    property real atX: 0             // where, in the sketch's units
    property real atY: 0
    property int index: -1           // the part written again, or -1 for new words
    property string ink: "#000000"
    property real size: Sizes.textSize
    readonly property bool writing: visible

    visible: false
    x: paper ? paper.panX + atX * paper.zoom : 0
    y: paper ? paper.panY + atY * paper.zoom : 0
    color: ink
    selectionColor: Theme.withAlpha(Theme.codeInk, 0.18)
    selectedTextColor: ink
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

    function begin(x, y, i) {
        if (visible) keep();
        index = i;
        atX = x; atY = y;
        if (i >= 0) { const it = model.items[i]; text = it.text; ink = it.color; size = it.size; }
        else { text = ""; ink = model.inkColor; size = Sizes.textSize; }
        paper.editing = i;
        visible = true;
        forceActiveFocus();
        if (i >= 0) selectAll();
    }
    function keep() {
        if (!visible) return;
        const t = text.trim();
        visible = false;
        paper.editing = -1;
        if (index >= 0) {
            const old = model.items[index];
            if (t === "") model.replaceAt(index, null);
            else if (old && old.text !== t) model.replaceAt(index, Object.assign({}, old, { text: t }));
        } else if (t !== "") {
            model.add({ kind: "text", color: ink, size: size, at: [Math.round(atX * 10) / 10, Math.round(atY * 10) / 10], text: t });
        }
        index = -1;
        focus = false;   // else the window's keys, given back, come straight back here
        done();
    }
    function drop() { visible = false; paper.editing = -1; index = -1; focus = false; done(); }
    signal done()

    onAccepted: keep()
    Keys.onEscapePressed: drop()
    onActiveFocusChanged: if (!activeFocus && visible) keep()
}
