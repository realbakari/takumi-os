// Keep the location above its explanation. The full replacement stays readable even if the error is
// in a long unbroken name, or the line and column would have crowded out the explanation.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: list
    property var errors: []
    property var store: null
    spacing: Style.stepBlock

    Repeater {
        model: list.errors
        delegate: Column {
            id: row
            required property var modelData
            required property int index
            width: list.width
            spacing: Style.stepTight
            Rectangle {
                visible: row.index > 0
                width: parent.width; height: Style.hairline
                color: Theme.tint(Style.lineHair)
            }
            Item {
                width: parent.width
                height: Math.max(place.height, change.visible ? change.height : 0)
                Label {
                    id: place
                    anchors.verticalCenter: parent.verticalCenter
                    width: change.visible ? change.x - Style.stepItem : parent.width
                    text: [Words.tr("Line {n}", { n: row.modelData.line }),
                           row.modelData.column > 0 ? Words.tr("column {n}", { n: row.modelData.column }) : ""].filter(s => s).join(" · ")
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Verb {
                    id: change
                    visible: row.index === 0 && !!list.store?.shown
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    enabled: !!list.store && !list.store.making && list.store.busy < 0
                    small: true
                    most: parent.width / 2
                    text: list.store?.shown?.yours ? Words.tr("Edit") : Words.tr("Make it yours")
                    onClicked: if (list.store.shown.yours) list.store.edit(); else list.store.copy()
                }
            }
            Label {
                width: parent.width
                text: row.modelData.message
                color: Theme.dangerText
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label {
                visible: text !== ""
                width: parent.width
                text: row.modelData.fix
                font.weight: Font.Normal
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Rectangle {
                visible: put.text !== ""
                width: parent.width
                height: put.height + Style.stepItem * 2
                radius: Style.slotRadius
                color: Theme.tint(Style.fillField)
                Label {
                    id: put
                    x: Style.stepGroup; y: Style.stepItem
                    width: parent.width - x * 2
                    text: row.modelData.put ?? ""
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }
}
