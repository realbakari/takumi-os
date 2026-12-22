// What a thing on a day is, before its words: a dot in its calendar's colour for an event, a bell for a
// reminder, a clock for a timer, a person for a birthday. The kind comes with the item (takumi calendar list).
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: mark
    property string kind: "dot"          // dot | bell | clock | person
    property color tone: Theme.accent    // a dot's colour
    width: Style.iconSmall
    height: Style.iconSmall

    Rectangle {
        visible: mark.kind === "dot"
        anchors.verticalCenter: parent.verticalCenter   // from the edge the words over it start on
        width: Sizes.dot; height: Sizes.dot; radius: width / 2
        color: mark.tone
    }
    Icon {
        visible: mark.kind !== "dot"
        anchors.centerIn: parent
        size: Style.iconSmall
        name: mark.kind === "dot" ? "calendar" : mark.kind
    }
}
