// A verb at work, in place of the area: what runs, each step it has said (a check beside each one done), a
// question when it asks one, and its last word with Done. Red only when it failed; a question answered no ends
// calmly. A password is asked by the Core, over every window, never here.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: run
    property var talk: null              // Talk
    signal closed()
    readonly property var shownSteps: {
        if (!talk) return [];
        const s = talk.steps;
        return talk.ended && s.length && s[s.length - 1] === talk.said ? s.slice(0, -1) : s;
    }

    ListView {
        id: scroller
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: foot.top; bottomMargin: Style.stepBlock }
        clip: true
        model: 1
        boundsBehavior: Flickable.StopAtBounds
        delegate: Column {
            width: scroller.width
            spacing: Style.stepGroup
            Label {
                text: run.talk && run.talk.live ? Words.tr("Working") : Words.tr("Finished")
                micro: true
            }
            Label {
                width: parent.width
                text: run.talk ? run.talk.heading : ""
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
            }
            Column {
                width: parent.width
                Repeater {
                    model: run.shownSteps
                    Item {
                        width: parent.width
                        implicitHeight: Math.max(Sizes.line, stepWords.implicitHeight + Style.stepItem)
                        readonly property bool doing: run.talk.live && index === run.shownSteps.length - 1 && run.talk.question === null
                        Icon {
                            id: stepMark
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            name: "check"
                            size: Style.iconSmall
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                            opacity: parent.doing ? 0 : 1
                        }
                        Label {
                            id: stepWords
                            anchors { left: stepMark.right; leftMargin: Style.stepGroup; right: parent.right; verticalCenter: parent.verticalCenter }
                            text: modelData
                            font.pixelSize: Style.body
                            dim: parent.doing ? 1 : Style.textDim
                            wrapMode: Text.WordWrap
                            elide: Text.ElideNone
                        }
                    }
                }
            }
            // A question: its words and the two answers. A careful one (going back, erasing) has no default.
            Column {
                width: Math.min(parent.width, Sizes.readable * 1.4)
                visible: run.talk && run.talk.question !== null
                spacing: Style.stepGroup
                Label {
                    width: parent.width
                    text: run.talk && run.talk.question ? run.talk.question.prompt : ""
                    font.pixelSize: Style.subtitle
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                Row {
                    visible: run.talk && run.talk.question && run.talk.question.kind === "confirm"
                    spacing: Style.stepItem
                    Verb { text: Words.tr("Yes, go ahead"); primary: true; onClicked: if (run.talk.ready()) run.talk.reply("yes") }
                    Verb { text: Words.tr("No"); onClicked: run.talk.reply("no") }
                }
                Rectangle {
                    visible: run.talk && run.talk.question && run.talk.question.kind !== "confirm"
                    width: parent.width; height: Sizes.verb
                    radius: Style.fieldRadius
                    color: Theme.tint(Style.fillField)
                    TextInput {
                        id: answer
                        anchors { fill: parent; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup }
                        verticalAlignment: TextInput.AlignVCenter
                        selectionColor: Theme.accentTint(Style.fillTileOn)
                        selectedTextColor: Theme.foreground
                        color: Theme.foreground
                        font.family: Style.uiFamily
                        font.pixelSize: Style.body
                        echoMode: run.talk && run.talk.question && run.talk.question.kind === "secret" ? TextInput.Password : TextInput.Normal
                        focus: parent.visible
                        onAccepted: { if (run.talk.ready()) { run.talk.reply(text); text = ""; } }
                    }
                }
            }
            Label {
                width: Math.min(parent.width, Sizes.readable * 1.4)
                visible: run.talk && run.talk.ended
                text: run.talk ? run.talk.said : ""
                font.pixelSize: Style.subtitle
                color: run.talk && run.talk.failed ? Theme.danger : Theme.foreground
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
        }
    }

    Row {
        id: foot
        anchors { left: parent.left; bottom: parent.bottom }
        spacing: Style.stepItem
        Verb {
            visible: run.talk && run.talk.ended
            text: Words.tr("Done")
            glyph: "check"
            onClicked: run.closed()
        }
        Verb {
            visible: run.talk && run.talk.live
            text: Words.tr("Stop")
            glyph: "cross"
            onClicked: run.talk.stop()
        }
    }
}
