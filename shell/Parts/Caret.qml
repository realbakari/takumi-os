// Where what is typed goes: a line two units wide in the accent, the same in every field. Given to a TextInput or a
// TextEdit as its cursorDelegate. It does not blink: a blink draws the whole screen again twice a second for as long
// as a field has the keys, and a colour that nothing else around it has is found without one.
import QtQuick
import "../Look"

Rectangle {
    id: caret
    readonly property var field: parent      // the field puts it in itself
    // On the boundary between two letters, for a field that leaves it room at its start; else beside it.
    property bool astride: false
    width: Style.stepHair
    color: Theme.accent
    visible: !!field && field.cursorVisible && !field.readOnly
    transform: Translate { x: caret.astride ? -Math.floor(caret.width / 2) : 0 }
}
