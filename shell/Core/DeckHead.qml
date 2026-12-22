// A panel's first line, the same in every one that grew out of another (Sound, Connections, Displays, Everything
// today, Ask and agents): the way back, what it is, and at its end one or two things to do, or a count.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: head
    property string title: ""
    property string back: ""               // what the way back is called, for a screen reader
    default property alias tail: end.data
    signal returned()
    width: parent ? parent.width : 0
    height: Style.deckHead
    Pressable {
        id: way
        anchors.verticalCenter: parent.verticalCenter
        width: Style.deckButton; height: width; radius: width / 2
        accessibleName: head.back; raised: true; rim: false
        color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
        onClicked: head.returned()
        Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; rotation: 180 }
    }
    Label {
        anchors { left: way.right; leftMargin: Style.space(10); right: end.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        text: head.title; font.pixelSize: Style.heading; font.weight: Font.DemiBold
        Accessible.role: Accessible.Heading
    }
    Row {
        id: end
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: Style.stepSnug
    }
}
