// After a session: how long you focused and on what, then "What did you get done?", a line you may leave empty.
// With an assistant set up, Summarise my session asks it for a line from the session's apps and windows (it says
// what it sends before you press); the line lands in the field and is kept only when you keep it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null                 // FocusModel
    readonly property var session: store ? store.session : ({})
    readonly property int mins: Math.round((session.focused ?? 0) / 60)
    readonly property bool asking: store !== null && store.busy === "draft"
    function keep() { if (store && store.busy === "") store.note(answer.text); }
    function reset() { answer.clear(); answer.take(); }
    Component.onCompleted: answer.take()

    Connections {
        target: page.store
        function onDraftChanged() { if (page.store.draft !== "") { answer.text = page.store.draft; answer.take(); } }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(page.width - Sizes.pad * 2, Sizes.column)
        spacing: Style.stepRegion

        Column {
            width: parent.width
            spacing: Style.stepSnug
            Amount {
                anchors.horizontalCenter: parent.horizontalCenter
                parts: page.store ? page.store.parts(Math.max(60, page.mins * 60)) : []
                size: Style.display
                unitSize: Style.heading
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.pixelSize: Style.subtitle
                text: (page.session.intention ?? "") !== "" ? Words.tr("on {intention}", { intention: page.session.intention }) : Words.tr("of focus")
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                text: page.session.dnd ? Words.tr("Do not disturb is on, as it was before") : Words.tr("Do not disturb is off; what came in is in Today")
            }
        }

        Column {
            width: parent.width
            spacing: Style.stepItem
            Label {
                width: parent.width
                font.pixelSize: Style.title
                text: Words.tr("What did you get done?")
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            FocusField {
                id: answer
                width: parent.width
                hint: Words.tr("One line, if you like")
                onAccepted: page.keep()
            }
            // Only with an engine set up; it says what leaves the computer before the press.
            Item {
                width: parent.width
                height: draftColumn.implicitHeight
                visible: (page.session.assistant ?? "") !== ""
                Column {
                    id: draftColumn
                    width: parent.width
                    spacing: Style.stepTight
                    Verb {
                        small: true
                        text: page.asking ? Words.tr("Summarising…") : Words.tr("Summarise my session")
                        enabled: page.store && page.store.busy === ""
                        onClicked: page.store.summarise()
                    }
                    Label {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: Style.caption
                        color: page.store && page.store.draftWhy !== "" ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                        text: page.store && page.store.draftWhy !== "" ? page.store.draftWhy
                            : page.asking ? Words.tr("Asking {name}…", { name: page.session.assistant })
                            : Words.n(Math.max(1, page.mins), "Sends what you meant to do and the windows in front during this minute to {assistant}. Nothing is kept until you keep it.", "Sends what you meant to do and the windows in front during these {n} minutes to {assistant}. Nothing is kept until you keep it.", { assistant: page.session.assistant })
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.stepItem
            Verb {
                primary: true
                text: answer.text.trim() !== "" ? Words.tr("Keep it") : Words.tr("Done")
                enabled: page.store && page.store.busy === ""
                onClicked: page.keep()
            }
        }
        Label {
            width: parent.width
            visible: page.store && page.store.failed
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Style.caption
            color: Theme.danger
            text: page.store ? page.store.said : ""
        }
    }
}
