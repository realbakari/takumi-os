// One line inside an area: what it is, a few words under it when there are any, and on the right its figure
// (value, then the unit dimmer) or its state. Amber or red only when the line itself waits on you or failed; an
// action, when the line has one, sits at its end.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: line
    property string what: ""
    property string words: ""
    property string value: ""
    property string unit: ""
    property string tone: ""             // "", waits or failed
    property var verb: null              // {text, glyph, run, talk}
    signal act(var verb)
    width: parent ? parent.width : implicitWidth
    implicitHeight: Math.max(Sizes.line, texts.implicitHeight + Style.stepItem * 2, button.visible ? button.height + Style.stepItem : 0)
    readonly property color ink: tone === "failed" ? Theme.dangerText : tone === "waits" ? Theme.waitingText : Theme.foreground

    Column {
        id: texts
        anchors { left: parent.left; right: figure.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        spacing: Style.stepHair
        Label {
            width: parent.width
            text: line.what
            font.pixelSize: Style.body
        }
        Label {
            width: parent.width
            visible: line.words !== ""
            text: line.words
            font.pixelSize: Style.caption
            color: line.tone !== "" ? line.ink : Theme.withAlpha(Theme.foreground, Style.textDim)
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }
    }
    Row {
        id: figure
        anchors { right: button.visible ? button.left : parent.right; rightMargin: button.visible ? Style.stepGroup : 0; verticalCenter: parent.verticalCenter }
        spacing: Style.stepTight
        Label {
            id: amount
            visible: line.value !== ""
            text: line.value
            font.pixelSize: Style.body
            font.weight: Font.DemiBold
            color: line.ink
            elide: Text.ElideNone
        }
        Label {
            visible: line.unit !== "" && line.value !== ""
            anchors.baseline: amount.baseline
            text: line.unit
            font.pixelSize: Style.micro
            dim: Style.textMicro
            elide: Text.ElideNone
        }
    }
    Verb {
        id: button
        visible: line.verb !== null
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: line.verb ? Words.tr(line.verb.text) : ""
        glyph: line.verb ? line.verb.glyph : ""
        onClicked: line.act(line.verb)
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
}
