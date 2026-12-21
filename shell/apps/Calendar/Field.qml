// A line to type on, under its small label when it has one, with what belongs there said faintly until you do.
// Return says accepted. large: the one line a page is for. boxed: a line that stands alone on a page, drawn as
// every app's own line to type on is (a faint rounded field, its mark at the left), so it reads as a place to type. The
// accent marks the line only while it has the keys in the window you are in.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: field
    property alias text: input.text
    property string label: ""
    property string hint: ""
    property bool large: false
    property bool boxed: false
    property string mark: "calendar"         // boxed: the icon at the left
    property int maxLength: 200
    readonly property bool active: input.activeFocus
    readonly property bool typing: input.activeFocus && Window.active
    readonly property int inset: boxed ? Style.stepGroup + Style.icon + Style.stepItem : 0
    signal accepted()
    function take() { input.forceActiveFocus(); }
    implicitHeight: (label !== "" ? cap.implicitHeight : 0) + Sizes.fieldHeight

    Label {
        id: cap
        visible: field.label !== ""
        width: parent.width
        micro: true
        text: field.label
    }
    Item {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Sizes.fieldHeight

        Rectangle {
            visible: field.boxed
            anchors.fill: parent
            radius: Math.min(height / 2, Style.fieldRadius)
            color: Theme.tint(field.typing ? Style.fillSelected : Style.fillHover)
            border.width: Style.hairline
            border.color: field.typing ? Theme.accent : Theme.tint(Style.lineHair)
            Behavior on border.color { ColorAnimation { duration: Style.recolor } }
            Icon {
                anchors.left: parent.left; anchors.leftMargin: Style.stepGroup
                anchors.verticalCenter: parent.verticalCenter
                name: field.mark
                size: Style.icon
            }
        }
        Text {
            anchors.left: parent.left; anchors.leftMargin: field.inset
            anchors.right: parent.right; anchors.rightMargin: field.boxed ? Style.stepGroup : 0
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: field.hint
            color: Theme.withAlpha(Theme.foreground, Style.textFaint)
            elide: Text.ElideRight
            font.family: Style.uiFamily
            font.pixelSize: field.large ? Style.title : Style.body
        }
        // The line is clipped a little outside where its words start, so a figure that reaches left of its own
        // box (a 1 in tabular figures) is drawn whole, in line with the label and the hint.
        TextInput {
            id: input
            anchors.left: parent.left; anchors.leftMargin: field.inset - Style.stepTight
            anchors.right: parent.right; anchors.rightMargin: field.boxed ? Style.stepGroup : 0
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Style.stepTight
            enabled: field.visible
            clip: true
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            activeFocusOnTab: true
            maximumLength: field.maxLength
            font.family: Style.uiFamily
            font.pixelSize: field.large ? Style.title : Style.body
            font.features: { "tnum": 1 }
            Accessible.role: Accessible.EditableText
            Accessible.name: field.label !== "" ? field.label : field.hint
            onAccepted: field.accepted()
            // A line without the keys shows the start of what it holds: one wider than the field (a day written
            // out in a half-width field) would otherwise show its end and cut its first letters.
            onTextChanged: if (!activeFocus) cursorPosition = 0
            onActiveFocusChanged: if (!activeFocus) cursorPosition = 0
        }
        Rectangle {
            visible: !field.boxed
            anchors.bottom: parent.bottom
            width: parent.width; height: Style.hairline
            color: field.typing ? Theme.accent : Theme.tint(Style.lineHair)
            Behavior on color { ColorAnimation { duration: Style.recolor } }
        }
    }
}
