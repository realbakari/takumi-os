// One choice in a setup list: what it is, a quieter word beside it, and a check on the chosen one. The row
// the arrow keys rest on has the hover's fill. A word too long to sit beside the name goes under it, wrapped,
// and the row grows to hold it: it is never cut short.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property string title: ""
    property string detail: ""
    property string tag: ""
    property bool chosen: false
    property bool lit: false
    width: ListView.view ? ListView.view.width : implicitWidth
    // Under the name when it would not fit beside it.
    readonly property bool stacked: detail !== "" && name.implicitWidth + Style.space(10) + fits.advanceWidth > texts.width
    height: stacked ? Math.max(Style.rowHeight, texts.height + Style.space(20)) : Style.rowHeight
    selected: chosen
    color: pressed ? Theme.tint(Style.fillPressed) : chosen ? Theme.accentTint(Style.fillSelected) : (hovered || lit) ? Theme.tint(Style.fillHover * 1.6) : "transparent"
    accessibleName: detail ? title + ", " + detail : title
    TextMetrics { id: fits; font: about.font; text: row.detail }
    Item {
        id: texts
        anchors { left: parent.left; leftMargin: Style.space(16); right: marks.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
        height: row.stacked ? about.y + about.height : name.height
        Label { id: name; text: row.title; font.pixelSize: Style.subtitle; width: Math.min(implicitWidth, parent.width) }
        Label {
            id: about
            text: row.detail
            visible: text !== ""
            dim: Style.textDim; font.pixelSize: Style.body; font.weight: Font.Normal
            x: row.stacked ? 0 : name.width + Style.space(10)
            y: row.stacked ? name.height + Style.space(2) : name.baselineOffset - baselineOffset
            width: row.stacked ? parent.width : Math.max(0, Math.min(fits.advanceWidth + 1, parent.width - x))
            wrapMode: row.stacked ? Text.WordWrap : Text.NoWrap
            elide: row.stacked ? Text.ElideNone : Text.ElideRight
            verticalAlignment: Text.AlignTop
        }
    }
    Row {
        id: marks
        anchors { right: parent.right; rightMargin: Style.space(14); verticalCenter: parent.verticalCenter }
        spacing: Style.space(10)
        Label { anchors.verticalCenter: parent.verticalCenter; text: row.tag; micro: true; visible: text !== "" }
        // Its room is kept while unchosen, so choosing a row never moves its words or changes its height.
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "check"; size: Style.iconSmall; color: Theme.accent; opacity: row.chosen ? 1 : 0 }
    }
}
