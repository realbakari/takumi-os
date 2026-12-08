// One of a few, each said in words ("Never", "Every week"): the one chosen is washed in the accent. The words
// and what each stands for come from takumi calendar list; nothing is listed here. The Tab key reaches each
// word, and Space chooses it.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: choice
    property string label: ""
    property var options: []             // [{ value, label }]
    property string value: ""
    signal picked(string value)
    spacing: Style.stepSnug

    Label {
        visible: choice.label !== ""
        width: parent.width
        micro: true
        text: choice.label
    }
    Flow {
        width: parent.width
        spacing: Style.stepTight
        Repeater {
            model: choice.options
            delegate: Pressable {
                id: option
                required property var modelData
                width: word.implicitWidth + Style.stepGroup * 2
                height: Sizes.chipHeight
                radius: height / 2
                selected: choice.value === modelData.value
                accessibleName: modelData.label
                activeFocusOnTab: true
                border.width: activeFocus ? Style.hairline : 0
                border.color: Theme.accent
                onClicked: choice.picked(modelData.value)   // whoever asked sets value: it stays theirs to bind
                Keys.onSpacePressed: option.clicked()

                Text {
                    id: word
                    anchors.centerIn: parent
                    text: option.modelData.label
                    color: option.selected ? Theme.accent : Theme.foreground
                    font.family: Style.uiFamily
                    font.pixelSize: Style.body
                }
            }
        }
    }
}
