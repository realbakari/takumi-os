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
        return Qt.formatDate(date, "ddd d MMM");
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

    Rectangle {
        id: field
        anchors { top: parent.top; left: parent.left; right: hide.left; margins: Style.stepGroup; rightMargin: Style.stepTight }
        height: Style.space(34)
        radius: Style.stepItem
        color: Theme.tint(Style.fillTile)
        border.width: Style.hairline
        border.color: query.activeFocus ? Theme.accent : Theme.tint(Style.lineHair)
        Icon {
            id: glass
            anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            name: "search"; size: Style.iconSmall; color: Theme.foreground
            opacity: Style.textDim
        }
        MouseArea { anchors.fill: parent; onClicked: rail.search() }
        TextInput {
            id: query
            anchors { left: glass.right; right: parent.right; margins: Style.stepItem; verticalCenter: parent.verticalCenter }
            clip: true
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            color: Theme.foreground
            selectionColor: Theme.accent
            selectedTextColor: Theme.background
            Accessible.name: Words.tr("Search")
            onTextChanged: results.positionViewAtBeginning()
            onAccepted: if (rail.matches.length) rail.jump(rail.matches[0].id)
            Label {
                width: parent.width
                visible: !query.text && !query.preeditText
                text: Words.tr("Search")
                dim: Style.textDim
            }
        }
    }
    AppAction {
        id: hide
        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: field.verticalCenter }
        width: field.height; height: width
        flat: true
        accessibleName: Words.tr("Hide") + " · " + Words.tr("Earlier")
        onClicked: rail.dismiss()
        Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.foreground }
    }
    ListView {
        id: results
        anchors { top: field.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepItem }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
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
                height: Math.max(Style.space(34), summary.implicitHeight + Style.stepBlock)
                radius: Style.stepItem
                flat: true
                selected: row.modelData.id === rail.selectedId
                color: down ? Theme.tint(Style.fillPressed) : selected ? Theme.accentTint(Style.fillTileOn)
                    : hovered ? Theme.tint(Style.fillHover) : "transparent"
                accessibleName: summary.text
                onClicked: rail.jump(row.modelData.id)
                Label {
                    id: summary
                    anchors.centerIn: parent
                    width: parent.width - Style.stepItem * 2
                    text: row.modelData.request || row.modelData.routine || Words.tr("Ask")
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 2
                    font.weight: entry.selected ? Font.DemiBold : Font.Normal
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
