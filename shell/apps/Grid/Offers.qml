// What the formula being typed could say next: a column of this table by its heading, or a function with what it is
// given. Under the cell, or over it when there is no room. The arrows choose, Tab puts it in; the line keeps the keys.
import QtQuick
import "../Look"
import "../Parts"

Popover {
    id: card
    property var offers: []
    property int at: 0
    property var shown: w => w               // an argument's word in the person's language
    signal chosen(var offer)
    instant: true
    open: offers.length > 0
    onOffersChanged: at = 0
    function walk(by) { at = (at + by + offers.length) % offers.length; }
    width: Style.space(320)
    height: rows.implicitHeight + Style.menuPad * 2
    Column {
        id: rows
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.menuPad }
        Repeater {
            model: card.offers
            Pressable {   // keys: the arrows, then Tab
                id: row
                required property var modelData
                required property int index
                width: rows.width
                height: Style.space(32)
                radius: Style.slotRadius
                selected: card.at === index
                accessibleName: modelData.say
                onClicked: card.chosen(modelData)
                Label {
                    id: name
                    anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    width: Math.min(implicitWidth, parent.width * 0.6)
                    text: row.modelData.say
                    font.weight: Font.DemiBold
                }
                Label {
                    anchors { left: name.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepGroup; baseline: name.baseline }
                    horizontalAlignment: Text.AlignRight
                    text: row.modelData.column ? Words.tr("Column {letter}", { letter: row.modelData.column })
                                                  : row.modelData.how.split(", ").map(w => card.shown(w)).join(", ")
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                }
            }
        }
    }
}
