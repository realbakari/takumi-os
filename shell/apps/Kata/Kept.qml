// A remembered checklist. The command identifies a line by its id, even when two lines say the same thing.
// Keep the same delegate and keyboard focus for that id through a save, a removal above it or Undo.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: list
    property int line: -1
    property string name: ""
    property var lines: []                   // [{id, text, done}]
    property bool pending: false
    property bool standalone: true           // a preceding field already explains how to start an empty list
    property var meant: ({})                 // the latest press on each line while commands are queued
    signal changed(string how)               // tick:3, untick:3, drop:3
    signal emptied()
    spacing: Style.stepItem
    Accessible.role: Accessible.List
    Accessible.name: name

    function press(how, id) {
        if (meant[id] === "drop") return;
        meant = Object.assign({}, meant, { [id]: how });
        changed(how + ":" + id);
    }
    function checked(id, done) {
        return meant[id] === "tick" || (meant[id] !== "untick" && done);
    }
    readonly property int ticked: lines.filter(line => checked(line.id, line.done)).length

    // Search affects only visibility. Retain every keyed delegate, the full
    // progress total and any outstanding presses through edits and Undo.
    readonly property string needle: filter.text.trim().toLocaleLowerCase()
    function matches(text) { return !needle || text.toLocaleLowerCase().includes(needle); }
    readonly property int firstMatch: lines.findIndex(item => matches(item.text))
    function hasFocus() {
        if (filter.active) return true;
        for (let i = 0; i < rows.count; ++i) if (rows.itemAt(i)?.focused) return true;
        return false;
    }
    function find() {
        filter.revealed = true;
        filter.take();
        filter.selectAll();
    }
    function reach(index, step) {
        for (let i = index; i >= 0 && i < rows.count; i += step) {
            const item = rows.itemAt(i);
            if (item?.visible) { item.focusTick(); return true; }
        }
        return false;
    }

    ListModel { id: tasks }
    onLinesChanged: sync()
    function sync() {
        if (!pending) meant = {};
        if (!lines.length && filter.text !== "") filter.clear();
        const ids = new Set(lines.map(line => line.id));
        let lost = -1;
        for (let i = tasks.count - 1; i >= 0; --i) {
            if (ids.has(tasks.get(i).key)) continue;
            if (rows.itemAt(i)?.focused) lost = i;
            else if (lost > i) --lost;
            tasks.remove(i);
        }
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i];
            const data = { key: line.id, title: line.text, saved: line.done };
            if (i === tasks.count || tasks.get(i).key !== line.id) {
                let j = i + 1;
                while (j < tasks.count && tasks.get(j).key !== line.id) ++j;
                if (j >= tasks.count) { tasks.insert(i, data); continue; }
                tasks.move(j, i, 1);
            }
            const old = tasks.get(i);
            if (old.title !== line.text || old.saved !== line.done) tasks.set(i, data);
        }
        // Return to a checkbox, never arm the next removal. When none remain, go back to the field.
        if (lost < 0 || !visible) return;
        if (reach(lost, 1) || reach(lost - 1, -1)) return;
        if (lines.length) find();
        else emptied();
    }

    Column {
        visible: list.standalone || list.lines.length > 0
        width: parent.width
        spacing: Style.stepSnug
        Item {
            width: parent.width
            height: Math.max(title.height, count.height)
            Label {
                id: title
                width: Math.max(0, count.x - Style.stepItem)
                anchors.verticalCenter: parent.verticalCenter
                text: list.name
                font.capitalization: Font.Capitalize
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label {
                id: count
                objectName: "count-" + list.line
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Math.min(implicitWidth, parent.width * 0.6)
                text: list.lines.length ? Words.tr("{n} of {total} ticked", { n: list.ticked, total: list.lines.length }) : Words.tr("Empty")
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                horizontalAlignment: Text.AlignRight
            }
        }
        Rectangle {
            visible: list.lines.length > 0
            width: parent.width; height: Sizes.track; radius: height / 2
            color: Theme.tint(Style.fillRest * 2)
            Accessible.role: Accessible.ProgressBar
            Accessible.name: list.name + " · " + count.text
            Rectangle {
                height: parent.height; radius: parent.radius
                width: list.lines.length && list.ticked ? Math.max(height, parent.width * list.ticked / list.lines.length) : 0
                color: Theme.accent
                Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
            }
        }
    }
    FindBox {
        id: filter
        objectName: "filter-" + list.line
        property bool revealed: false
        visible: list.lines.length >= 8 || revealed || text !== ""
        width: parent.width
        compact: true
        hint: Words.tr("Search")
        named: hint + " · " + list.name
        onActiveChanged: revealed = active
        onAccepted: list.reach(0, 1)
        Keys.onDownPressed: list.reach(0, 1)
        Keys.onEscapePressed: event => {
            if (text !== "") clear();
            else if (!list.reach(0, 1)) event.accepted = false;
        }
    }
    Label {
        objectName: "no-match-" + list.line
        visible: list.needle !== "" && list.firstMatch < 0
        width: parent.width
        text: Words.tr("No matches for “{query}”", { query: filter.text })
        dim: Style.textDim
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Rectangle {
        width: parent.width
        visible: list.firstMatch >= 0
        height: contents.height + Style.stepTight * 2
        radius: Style.tileRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        Column {
            id: contents
            x: Style.stepTight; y: x
            width: parent.width - x * 2
            Repeater {
                id: rows
                model: tasks
                delegate: Item {
                    id: row
                    required property int index
                    required property double key
                    required property string title
                    required property bool saved
                    readonly property bool done: list.checked(key, saved)
                    readonly property bool focused: tick.activeFocus || out.activeFocus
                    visible: list.matches(title)
                    width: contents.width
                    height: Math.max(Sizes.verb, words.implicitHeight + Style.stepItem * 2)
                    opacity: list.meant[key] === "drop" ? Style.textFaint : 1
                    function focusTick() { tick.forceActiveFocus(); }
                    Keys.onUpPressed: if (!list.reach(index - 1, -1) && filter.visible) filter.take()
                    Keys.onDownPressed: list.reach(index + 1, 1)
                    Keys.onEscapePressed: event => {
                        if (filter.text === "") event.accepted = false;
                        else { filter.clear(); list.find(); }
                    }

                    Rectangle {
                        visible: row.index !== list.firstMatch
                        x: Style.stepItem + box.width + Style.stepGroup
                        width: parent.width - x - Style.stepItem
                        height: Style.hairline
                        color: Theme.tint(Style.lineHair)
                    }
                    Pressable {
                        id: tick
                        objectName: "tick-" + row.key
                        keyboard: true
                        anchors { left: parent.left; right: out.left; top: parent.top; bottom: parent.bottom }
                        radius: Style.slotRadius
                        accessibleName: row.title
                        Accessible.role: Accessible.CheckBox
                        Accessible.checkable: true
                        Accessible.checked: row.done
                        onClicked: list.press(row.done ? "untick" : "tick", row.key)
                        CheckBox { id: box; anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter } checked: row.done; hot: tick.hovered }
                        Label {
                            id: words
                            anchors { left: box.right; leftMargin: Style.stepGroup; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            text: row.title
                            font.weight: Font.Normal
                            dim: row.done ? Style.textDim : 1
                            font.strikeout: row.done
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                    Pressable {
                        id: out
                        objectName: "drop-" + row.key
                        keyboard: true
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: Sizes.verb; height: width
                        radius: Style.slotRadius
                        accessibleName: Words.tr("Take “{text}” out of {name}", { text: row.title, name: list.name })
                        onClicked: list.press("drop", row.key)
                        Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: out.hovered ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim) }
                    }
                }
            }
        }
    }
}
