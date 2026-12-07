// One day of captures: its name ("Today", "Yesterday", "Monday", "7 December"), then its captures in rows.
import QtQuick
import "../../Look"
import "../../Parts"

Column {
    id: day
    required property string label
    required property var items
    property var library
    property real tileWidth: Sizes.tileMin
    signal revealed(Item item)
    spacing: 0

    Label {
        width: day.width
        height: Sizes.dayHeight
        text: day.label
        micro: true
    }
    Flow {
        width: day.width
        spacing: Style.stepGroup
        Repeater {
            model: day.items
            delegate: Thumb {
                width: day.tileWidth
                height: Math.round(day.tileWidth * Sizes.tileRatio10 / 1000)
                library: day.library
                onChosen: day.library.select(path)
                onOpened: { day.library.select(path); day.library.act("open"); }
                onRevealed: item => day.revealed(item)
            }
        }
    }
    Item { width: 1; height: Style.stepBlock }
}
