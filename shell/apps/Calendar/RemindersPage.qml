// Reminders: one line to type a new one, as you would to the Palette ("call Ana at 3", "in 10 min stretch"),
// then what takumi remind holds, soonest first: each with when it rings and a word to cancel it. A timer is
// here too, and an event's own alert, which says that it is one. With nothing waiting, a line says so.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null                 // CalendarModel
    readonly property var waiting: store ? store.reminders : []
    function take() { line.take(); }
    function clear() { line.text = ""; }
    readonly property bool typed: line.text !== ""

    Connections {
        target: page.store
        function onFinished(what, ok, id) {
            if (what !== "remind" || !line.submitted) return;
            line.submitted = false;
            if (ok) line.text = "";
        }
    }

    Scroller {
        anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, Sizes.columnMax)

        Column {
            width: parent.width
            spacing: Style.stepRegion

            TypeBox {
                id: line
                width: parent.width
                mark: "bell"
                hint: Words.tr("Remind me: call Ana at 3")
                most: 200
                property bool submitted: false
                onTextChanged: submitted = false
                onAccepted: if (text.trim() && page.store && page.store.remind(text)) submitted = true
            }
            Label {
                visible: page.waiting.length === 0
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                dim: Style.textDim
                text: Words.tr("Nothing is waiting. Say what and when on the line above, and it rings at its time.")
            }
            Column {
                visible: page.waiting.length > 0
                width: parent.width
                Repeater {
                    model: page.waiting
                    delegate: Item {
                        id: reminder
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: Math.max(Sizes.rowHeight, lines.implicitHeight + Style.stepItem * 2)

                        Rectangle { visible: reminder.index > 0; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
                        Mark {
                            id: mark
                            anchors.verticalCenter: parent.verticalCenter
                            kind: reminder.modelData.kind === "timer" ? "clock" : "bell"
                        }
                        Column {
                            id: lines
                            anchors.left: mark.right; anchors.leftMargin: Style.stepSnug
                            anchors.right: stop.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width
                                text: reminder.modelData.title
                                horizontalAlignment: Text.AlignLeft
                                color: Theme.foreground
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                            }
                            Text {
                                width: parent.width
                                text: reminder.modelData.alert ? Words.tr("{when} · an event’s alert", { when: reminder.modelData.when })
                                                               : reminder.modelData.when
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                                font.features: { "tnum": 1 }
                            }
                        }
                        Act {
                            id: stop
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: reminder.modelData.kind === "timer" ? Words.tr("Stop") : Words.tr("Cancel")
                            onClicked: page.store.cancel(reminder.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
