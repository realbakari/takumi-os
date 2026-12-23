// A list an app remembers: a line each, ticked or not, with a cross that takes it out. A press shows at once and is kept a
// moment later; Undo in the app brings back what was taken out.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: list
    property string name: ""
    property var lines: []                   // [{id, text, done}]
    property var meant: ({})                 // a line's id → what was pressed, until the list says so too
    signal changed(string how)               // tick:3, untick:3, drop:3
    onLinesChanged: meant = {}
    Accessible.role: Accessible.List
    Accessible.name: name
    function press(how, id) {
        if (meant[id] === "drop") return;
        meant = Object.assign({}, meant, { [id]: how });
        changed(how + ":" + id);
    }

    Repeater {
        model: list.lines.length             // by number, so the line that has the keys keeps them
        delegate: Item {
            id: row
            required property int index
            readonly property var line: list.lines[index] ?? ({ id: 0, text: "", done: false })
            readonly property string meant: list.meant[line.id] ?? ""
            readonly property bool done: meant === "tick" || meant !== "untick" && line.done
            width: list.width
            height: Math.max(Sizes.verb, words.implicitHeight + Style.stepItem * 2)
            opacity: meant === "drop" ? Style.textFaint : 1

            Pressable {
                id: tick
                keyboard: true
                anchors { left: parent.left; right: out.left; top: parent.top; bottom: parent.bottom }
                radius: Style.slotRadius
                accessibleName: row.line.text
                Accessible.role: Accessible.CheckBox
                Accessible.checkable: true
                Accessible.checked: row.done
                onClicked: list.press(row.done ? "untick" : "tick", row.line.id)
                CheckBox { id: box; anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter } checked: row.done; hot: tick.hovered }
                Label {
                    id: words
                    anchors { left: box.right; leftMargin: Style.stepGroup; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    text: row.line.text
                    textFormat: Text.PlainText
                    dim: row.done ? Style.textDim : 1
                    font.strikeout: row.done
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            Pressable {
                id: out
                keyboard: true
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Sizes.verb; height: width
                radius: Style.slotRadius
                accessibleName: Words.tr("Take “{text}” out of {name}", { text: row.line.text, name: list.name })
                onClicked: list.press("drop", row.line.id)
                Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall }
            }
        }
    }
}
