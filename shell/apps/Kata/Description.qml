// A build request can span paragraphs. Return writes a newline, only Ctrl+Return submits.
// Grow for the first few lines, then keep the caret clear of both fading edges.
import QtQuick
import QtQuick.Window
import "../Look"
import "../Parts"

Rectangle {
    id: field
    property alias text: input.text
    property alias input: input
    property string hint: ""
    property bool invalid: false
    signal accepted()
    function take() { input.forceActiveFocus(); }
    readonly property int inset: Style.stepGroup + Style.stepHair
    readonly property int footInset: inset + shortcut.implicitHeight + Style.stepItem
    implicitHeight: Math.max(Style.space(112), hintLabel.implicitHeight + inset + footInset,
                             Math.min(Style.space(180), input.contentHeight + inset + footInset))
    radius: Style.fieldRadius
    color: Theme.surface
    border.width: Style.hairline
    border.color: invalid ? Theme.danger : input.activeFocus && Window.active ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
    Behavior on border.color { ColorAnimation { duration: Style.recolor } }

    Scroller {
        id: scroll
        anchors { fill: parent; margins: field.inset; bottomMargin: field.footInset }
        ground: field.color
        foot: 0
        TextEdit {
            id: input
            width: scroll.width
            height: Math.max(scroll.height, contentHeight)
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            color: Theme.foreground
            font.family: Style.uiFamily
            font.pixelSize: Style.subtitle
            selectionColor: Theme.accentTint(Style.fillSelection)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            activeFocusOnTab: true
            cursorDelegate: Caret {}
            Accessible.role: Accessible.EditableText
            Accessible.name: field.hint
            Accessible.description: shortcut.text
            onCursorRectangleChanged: Qt.callLater(showCursor)
            onActiveFocusChanged: if (activeFocus) Qt.callLater(showCursor)
            function showCursor() {
                if (!activeFocus) return;
                const top = cursorRectangle.y - Style.fadeEdge;
                const bottom = cursorRectangle.y + cursorRectangle.height + Style.fadeEdge;
                if (top < scroll.offset) scroll.offset = Math.max(0, top);
                else if (bottom > scroll.offset + scroll.height) scroll.offset = Math.min(scroll.room, bottom - scroll.height);
            }
            Keys.onPressed: event => {
                if (inputMethodComposing) return;
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    event.accepted = true;
                    const back = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier);
                    nextItemInFocusChain(!back).forceActiveFocus(back ? Qt.BacktabFocusReason : Qt.TabFocusReason);
                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                           && (event.modifiers & ~Qt.KeypadModifier) === Qt.ControlModifier) {
                    event.accepted = true;
                    if (!event.isAutoRepeat) field.accepted();
                }
            }
        }
        Label {
            id: hintLabel
            width: scroll.width
            visible: !input.text && !input.preeditText
            text: field.hint
            dim: Style.textDim
            font.pixelSize: Style.subtitle
            font.weight: Font.Normal
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            Accessible.ignored: true
        }
    }
    Label {
        id: shortcut
        anchors { bottom: parent.bottom; bottomMargin: field.inset; right: parent.right; rightMargin: field.inset }
        visible: input.activeFocus && !field.invalid
        width: parent.width - field.inset * 2
        horizontalAlignment: Text.AlignRight
        text: Words.tr("Ctrl+Enter to build")
        font.pixelSize: Style.caption
        dim: Style.textDim
        Accessible.ignored: true
    }
}
