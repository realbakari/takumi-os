// A name being changed where it stands: the name without its ending is chosen, so typing replaces the name and
// keeps the kind. Enter keeps it, Escape or pressing elsewhere leaves the name as it was.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: rename
    property var store: null
    property var item: null
    property bool centred: false
    readonly property bool on: store !== null && item !== null && store.renaming === item.name
    visible: on
    height: field.implicitHeight + Style.stepTight * 2
    radius: Style.stepTight
    color: Theme.background
    border.width: Style.hairline
    border.color: Theme.accent

    TextInput {
        id: field
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Style.stepTight; rightMargin: Style.stepTight }
        horizontalAlignment: rename.centred ? TextInput.AlignHCenter : TextInput.AlignLeft
        clip: true
        color: Theme.foreground
        selectionColor: Theme.accentTint(Style.fillSelection)
        selectedTextColor: Theme.foreground
        cursorDelegate: Caret {}
        selectByMouse: true
        font.family: Style.uiFamily
        font.pixelSize: Style.body
        font.weight: Font.Medium
        maximumLength: 255
        Accessible.ignored: !rename.on
        Accessible.role: Accessible.EditableText
        Accessible.name: Words.tr("New name")
        property bool done: false
        onTextChanged: if (rename.on && activeFocus) rename.store.renameDraft = text
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { done = true; rename.store.rename(rename.item.name, text.trim()); e.accepted = true; }
            else if (e.key === Qt.Key_Escape) { done = true; rename.store.renaming = ""; e.accepted = true; }
        }
        // Pressing elsewhere leaves the name as it was; a row made again while you type takes the keys back.
        onActiveFocusChanged: {
            if (activeFocus) rename.store.renameHeld = true;
            else if (rename.on && !done) { rename.store.renameHeld = false; rename.store.renameLost(); }
        }
    }
    // The folder may be read again while you type, and the row made again: what was typed is kept in the store.
    function begin() {
        if (!on) return;
        field.done = false;
        const draft = store.renameDraft;
        field.text = draft !== "" ? draft : item.name;
        field.forceActiveFocus();
        if (draft !== "") { field.cursorPosition = field.text.length; return; }
        const dot = item.kind === "folder" ? -1 : item.name.lastIndexOf(".");
        field.select(0, dot > 0 ? dot : item.name.length);
    }
    onOnChanged: begin()
    Component.onCompleted: begin()
}
