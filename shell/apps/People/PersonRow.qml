// A person in the list: their face, small (their photo, or their initials), their name, under it the one thing most
// worth saying (a birthday this week, else their role, email, number or city), and at the right the time where they
// are when their city is known. A pin marks the people kept at the top. Chosen, it has the Palette's wash and the
// accent's rail.
import QtQuick
import "../Look"
import "../Parts"

Pressable {   // keys: Up and Down in the search field
    id: row
    property var person: ({})
    property var store: null                 // PeopleModel, for its words
    readonly property string birthday: store ? store.birthdaySoon(person) : ""
    implicitHeight: Sizes.row
    accessibleName: (person.name ?? "") + (under.text !== "" ? ", " + under.text : "") + (there.text !== "" ? ", " + there.text : "")

    Rectangle {
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: Sizes.rail
        height: parent.height * 0.5
        radius: width / 2
        color: Theme.accent
        opacity: row.selected ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.recolor } }
    }
    Portrait {
        id: face
        x: Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        who: row.person.name ?? ""
        photo: row.person.photo ?? ""
        photoAt: row.person.photoAt ?? ""
    }
    Column {
        anchors.left: face.right
        anchors.leftMargin: Style.stepItem
        anchors.right: side.left
        anchors.rightMargin: Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Label {
            width: parent.width
            text: row.person.name ?? ""
            font.pixelSize: Style.subtitle
        }
        Label {
            id: under
            width: parent.width
            visible: text !== ""
            text: row.birthday !== "" ? row.birthday
                : row.person.role || row.person.email || row.person.phone || row.person.city || ""
            font.pixelSize: Style.caption
            // Amber only on the day itself: then it waits on you.
            color: row.person.born && row.person.born.in === 0 ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
        }
    }
    Row {
        id: side
        anchors.right: parent.right
        anchors.rightMargin: Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepSnug
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.person.pinned === true
            name: "pin"
            size: Style.iconSmall
        }
        Label {
            id: there
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: row.store ? row.store.timeThere(row.person) : ""
            font.pixelSize: Style.caption
            dim: Style.textDim
            elide: Text.ElideNone
        }
    }
}
