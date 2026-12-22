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
    color: Theme.surface
    clip: true

    function search() { query.forceActiveFocus(); query.selectAll(); }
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
        if (query.text) { query.clear(); search(); }
        else dismiss();
    }

    FindBox {
        id: query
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
        anchors { top: query.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepItem }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Follow { view: results }
        Fades { view: results; ground: rail.color }
        model: rail.matches
        delegate: Column {
            id: row
            required property int index
            required property var modelData
            width: results.width
            Label {
                x: Style.stepItem
                height: Style.space(32)
                width: parent.width - x * 2
                text: rail.day(row.modelData.at)
                visible: row.index <= 0 || rail.day(rail.matches[row.index - 1]?.at) !== text
                micro: true
            }
            AppAction {
                id: entry
                width: parent.width
                height: Math.max(Style.space(34), lines.implicitHeight + Style.stepGroup * 2)
                radius: Style.rowRadius
                flat: true
                selected: row.modelData.id === rail.selectedId
                // The chosen conversation takes the grey of the Palette's current row; the accent stays the focus ring's.
                color: down ? Theme.tint(Style.fillPressed) : selected ? Theme.tint(Style.fillCurrent)
                    : hovered ? Theme.tint(Style.fillHover) : "transparent"
                accessibleName: summary.text + (preview.text ? ". " + preview.text : "")
                onClicked: rail.jump(row.modelData.id)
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
    Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
}
