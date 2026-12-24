// A local index of the same requests as the transcript. Search never sends a prompt.
import QtQuick
import "../Look"
import "../Parts"
import "History.js" as History

Rectangle {
    id: rail
    property var runs: []
    property string selectedId: ""
    signal jump(string rid)
    signal dismiss()
    signal remove(string rid)
    property bool locked: false
    property string targetId: ""
    property string targetName: ""
    property string errorText: ""
    readonly property bool confirming: targetId !== ""
    function reset() {
        targetId = "";
        targetName = "";
        errorText = "";
    }
    function confirm(rid, title) {
        if (locked || !rid || confirming) return;
        targetId = rid;
        targetName = title;
        cancel.forceActiveFocus();
    }
    function failed(code) {
        errorText = code === 3 ? Words.tr("Wait for the current action to finish.")
                              : Words.tr("Couldn’t delete history. Try again.");
    }
    function back() { reset(); query.forceActiveFocus(); }
    onVisibleChanged: if (!visible) reset()
    color: Theme.surface
    clip: true

    function search() { reset(); query.forceActiveFocus(); query.selectAll(); }
    function day(at) {
        const date = new Date(at);
        if (!at || isNaN(date)) return Words.tr("Earlier");
        const name = History.day(date, new Date());
        if (name === "Today") return Words.tr("Today");
        if (name === "Yesterday") return Words.tr("Yesterday");
        return Words.date(date, "ddd d MMM");
    }
    readonly property var matches: {
        const term = query.text.trim().toLocaleLowerCase();
        return runs.slice().reverse().filter(r => !term || [r.request, r.routine, r.said, r.stopped]
            .some(value => value && String(value).toLocaleLowerCase().includes(term)));
    }
    // Do not pass clicks in the gaps through to the drawer scrim.
    MouseArea { anchors.fill: parent }
    Keys.onEscapePressed: {
        if (confirming) back();
        else if (query.text) { query.clear(); search(); }
        else dismiss();
    }

    FindBox {
        id: query
        enabled: !rail.confirming
        compact: true
        anchors { top: parent.top; left: parent.left; right: hide.left; margins: Style.stepGroup; rightMargin: Style.stepTight }
        hint: Words.tr("Search")
        onTextChanged: results.positionViewAtBeginning()
        onAccepted: if (rail.matches.length) rail.jump(rail.matches[0].id)
    }
    AppAction {
        id: hide
        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: query.verticalCenter }
        width: query.height; height: width
        flat: true
        accessibleName: Words.tr("Hide") + " · " + Words.tr("Earlier")
        onClicked: rail.dismiss()
        Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.foreground }
    }
    ListView {
        id: results
        visible: !rail.confirming
        anchors { top: query.bottom; left: parent.left; right: parent.right; bottom: clearHistory.top; margins: Style.stepItem }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Follow { view: results }
        Fades { view: results; ground: rail.color }
        model: rail.matches
        delegate: Column {
            id: row
            required property int index
            required property var modelData
            function confirmDelete() {
                if (modelData.id !== "--all") rail.confirm(modelData.id, summary.text);
            }
            width: results.width
            Label {
                x: Style.stepItem
                height: Style.space(32)
                width: parent.width - x * 2
                text: rail.day(row.modelData.at)
                visible: row.index <= 0 || rail.day(rail.matches[row.index - 1]?.at) !== text
                micro: true
            }
            Item {
                width: parent.width
                height: entry.height
                AppAction {
                    id: entry
                    width: parent.width - deleteRow.width
                    height: Math.max(Style.space(34), lines.implicitHeight + Style.stepGroup * 2)
                    radius: Style.rowRadius
                    flat: true
                    selected: row.modelData.id === rail.selectedId
                    // The chosen conversation takes the grey of the Palette's current row; the accent stays the focus ring's.
                    color: down ? Theme.tint(Style.fillPressed) : selected ? Theme.tint(Style.fillCurrent)
                        : hovered ? Theme.tint(Style.fillHover) : "transparent"
                    accessibleName: summary.text + (preview.text ? ". " + preview.text : "")
                    onClicked: rail.jump(row.modelData.id)
                    Keys.onDeletePressed: row.confirmDelete()
                    // Its title, and under it how it ended in a fainter ink: what it said, or why it stopped.
                    Column {
                        id: lines
                        anchors.centerIn: parent
                        width: parent.width - Style.stepGroup * 2
                        spacing: Style.stepHair
                        Label {
                            id: summary
                            width: parent.width
                            text: row.modelData.routine || row.modelData.title || row.modelData.request || Words.tr("Ask")
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Label {
                            id: preview
                            width: parent.width
                            visible: text !== ""
                            text: String(row.modelData.said || row.modelData.stopped || "").replace(/\s*(\[\d+\])+/g, "").replace(/\s+/g, " ").trim()
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }
                }
                AppAction {
                    id: deleteRow
                    anchors { right: parent.right; verticalCenter: entry.verticalCenter }
                    width: Style.space(32); height: width
                    enabled: !rail.locked
                    flat: true
                    accessibleName: Words.tr("Delete") + " · " + summary.text
                    onClicked: row.confirmDelete()
                    Icon {
                        anchors.centerIn: parent
                        name: "bin"; size: Style.iconSmall
                        color: deleteRow.hovered || deleteRow.activeFocus ? Theme.dangerText : Theme.foreground
                        opacity: deleteRow.hovered || deleteRow.activeFocus ? 1 : Style.textDim
                    }
                }
            }
        }
        Label {
            x: Style.stepItem
            width: parent.width - x * 2
            visible: !results.count
            wrapMode: Text.Wrap
            text: Words.tr("No matches for “{query}”", { query: query.text })
            dim: Style.textDim
        }
    }
    AskButton {
        id: clearHistory
        anchors { bottom: parent.bottom; bottomMargin: Style.stepGroup; horizontalCenter: parent.horizontalCenter }
        visible: !rail.confirming
        enabled: !rail.locked
        flat: true
        text: Words.tr("Clear history")
        onClicked: rail.confirm("--all", Words.tr("Delete all conversations?"))
    }
    Flickable {
        id: warning
        Follow { view: warning }
        Fades { view: warning; ground: rail.color }
        anchors { top: query.bottom; left: parent.left; right: parent.right; margins: Style.stepGroup }
        height: Math.max(0, Math.min(contentHeight, rail.height - y - actions.height - Style.stepGroup * 2))
        visible: rail.confirming
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: message.height
        onVisibleChanged: if (visible) contentY = 0
        Column {
            id: message
            width: parent.width
            spacing: Style.stepItem
            Label {
                width: parent.width
                text: rail.targetName
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
            Label {
                width: parent.width
                text: Words.tr("Deleted chats and their Undo records disappear from Earlier permanently. Changes you made will stay.")
                wrapMode: Text.Wrap
                font.pixelSize: Style.caption
            }
            Label {
                width: parent.width
                visible: text !== ""
                text: rail.errorText
                color: Theme.dangerText
                wrapMode: Text.Wrap
                font.pixelSize: Style.caption
            }
        }
    }
    Flow {
        id: actions
        visible: rail.confirming
        anchors { top: warning.bottom; left: parent.left; right: parent.right; margins: Style.stepGroup }
        spacing: Style.stepItem
        AskButton { id: cancel; text: Words.tr("Cancel"); enabled: !rail.locked; onClicked: rail.back() }
        AskButton {
            text: rail.targetId === "--all" ? Words.tr("Delete all") : Words.tr("Delete")
            danger: true
            enabled: !rail.locked
            onClicked: rail.remove(rail.targetId)
        }
    }
    Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
}
