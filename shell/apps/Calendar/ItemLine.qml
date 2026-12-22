// One thing on a day, said in full: its mark and title, its time ("09:00 – 10:00", "All day"), the calendar it
// is from, its place and note, how it repeats and when it alerts, all in the words the command gave. Beside the
// time of an event of yours: Change, and Take out, which asks first, here, and for an event that repeats asks whether every
// time or only this day. A birthday leads to the person; a reminder can be cancelled.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: line
    property var item: null
    property bool writable: true             // your events can be read, so they can be changed
    property bool asking: false              // "Take out?" is being asked of this one
    signal change()
    signal ask()
    signal keep()
    signal takeOut(bool onlyThisDay)
    signal person()
    signal cancel()
    readonly property bool own: item !== null && item.source === "event"
    readonly property var facts: !item ? [] : [item.calendar, item.place, item.note, item.repeat,
                                               item.alert ? Words.tr("Alert: {when}", { when: item.alert }) : ""].filter(f => f)
    spacing: Style.stepHair

    Item {
        width: parent.width
        height: Math.max(title.implicitHeight, Style.iconSmall)
        Mark {
            id: mark
            y: Math.round((title.implicitHeight / Math.max(1, title.lineCount) - height) / 2)   // beside the first line
            kind: line.item ? line.item.mark : "dot"
            tone: Sizes.tone(line.item ? line.item.colour : "")
        }
        Text {
            id: title
            anchors.left: mark.right; anchors.leftMargin: Style.stepSnug
            anchors.right: parent.right
            text: line.item ? line.item.title : ""
            color: Theme.foreground
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignLeft
            textFormat: Text.PlainText
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            font.weight: Font.Medium
        }
    }
    // Its time and, at the right of the same line, what can be done with an event of yours: two quiet marks rather
    // than two words under every event, so a full day reads as its events. They come to full ink with the pointer
    // on the event or the keys on them.
    Item {
        x: mark.width + Style.stepSnug
        width: parent.width - x
        height: when.implicitHeight        // the marks reach a little past it, so every event keeps the same rhythm
        Text {
            id: when
            anchors { left: parent.left; right: does.visible ? does.left : parent.right; verticalCenter: parent.verticalCenter }
            text: line.item ? line.item.time : ""
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            font.features: { "tnum": 1 }
        }
        Row {
            id: does
            visible: !line.asking && line.own && line.writable
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            Do { glyph: "edit"; accessibleName: Words.tr("Change"); onClicked: line.change() }
            Do { glyph: "bin"; accessibleName: Words.tr("Take out"); onClicked: line.ask() }
        }
    }
    Repeater {
        model: line.facts
        delegate: Text {
            required property string modelData
            x: mark.width + Style.stepSnug
            width: line.width - x
            text: modelData
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            font.family: Style.uiFamily
            font.pixelSize: Style.caption
        }
    }

    HoverHandler { id: over }
    component Do: AppAction {
        id: does_
        property string glyph: ""
        flat: true
        implicitWidth: Style.space(28); implicitHeight: Style.space(28)
        Accessible.description: line.item ? line.item.title : ""
        Icon {
            anchors.centerIn: parent
            name: does_.glyph; size: Style.iconSmall
            color: Theme.withAlpha(Theme.foreground, over.hovered || does_.hovered || does_.activeFocus ? 1 : Style.textFaint)
        }
    }
    // A birthday, a reminder or a timer: where it leads
    Row {
        visible: !line.asking && line.item !== null && !line.own && line.item.source !== "calendar"
        x: mark.width + Style.stepSnug - Style.stepGroup
        Act { visible: line.item !== null && line.item.source === "birthday"; text: Words.tr("Open in People"); onClicked: line.person() }
        Act {
            visible: line.item !== null && (line.item.source === "reminder" || line.item.source === "timer")
            text: line.item !== null && line.item.source === "timer" ? Words.tr("Stop") : Words.tr("Cancel")
            onClicked: line.cancel()
        }
    }
    // Taking out asks first, here
    Column {
        visible: line.asking && line.own
        x: mark.width + Style.stepSnug
        width: parent.width - x
        spacing: Style.stepHair
        Text {
            width: parent.width
            topPadding: Style.stepTight
            text: line.item && line.item.repeats ? Words.tr("It repeats. Take out every time it comes, or only this day?")
                                                 : Words.tr("Take it out of Calendar?")
            color: Theme.foreground
            wrapMode: Text.Wrap
            font.family: Style.uiFamily
            font.pixelSize: Style.body
        }
        Flow {
            x: -Style.stepGroup
            width: parent.width + Style.stepGroup
            Act { danger: true; text: line.item && line.item.repeats ? Words.tr("Every time") : Words.tr("Take it out"); onClicked: line.takeOut(false) }
            Act { visible: line.item !== null && line.item.repeats === true; text: Words.tr("Only this day"); onClicked: line.takeOut(true) }
            Act { text: Words.tr("Keep it"); onClicked: line.keep() }
        }
    }
}
