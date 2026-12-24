// The day chosen: its date written out, then everything on it in full (ItemLine), and one line to add an event
// to it. Writing an event, new or changed, takes this place until it is kept or stepped back from (EventForm).
// A day with nothing on it says so in a line. Taller than its room, it scrolls.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: pane
    property var store: null                 // CalendarModel
    property bool writing: false             // the form is in the day's place
    property string askId: ""                // the event "Take out?" is asking about
    property string askOn: ""                // and which day of it
    readonly property var day: store ? store.day : null
    readonly property bool writable: store !== null && store.problem === ""
    property bool folds: false               // it came beside the week when it was pressed, and can be put away
    signal settled()                         // nothing here wants the keys any more
    signal folded()

    function write(fields) {
        if (!writable || !day || writing || store.busy === "save") return;
        askId = "";
        store.hush();
        writing = true;
        scroller.toTop();
        form.open(fields, day);
    }
    function writeAt(hm) { if (!writing) { write(null); if (writing) form.startAt(hm); } }
    function stepBack() { writing = false; if (store) store.hush(); settled(); }
    function back() {      // Esc: out of the question, then out of the form
        if (askId !== "") { askId = ""; return true; }
        if (writing) { stepBack(); return true; }
        return false;
    }
    onDayChanged: askId = ""

    Connections {
        target: pane.store
        function onFinished(what, ok, id) { if (what === "save" && ok && pane.writing) { pane.writing = false; pane.settled(); } }
    }

    Scroller {
        id: scroller
        anchors.fill: parent

        Column {
            width: parent.width
            spacing: Style.stepBlock

            // ---- The day
            Item {
                visible: !pane.writing
                width: parent.width
                height: dayTitle.implicitHeight
                Label {
                    id: dayTitle
                    width: parent.width - (away.visible ? away.width : 0)
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.title
                    font.weight: Font.DemiBold
                    // The month on show names the year already.
                    text: pane.day ? Words.date(pane.store.at(pane.day.date, 0), "dddd d MMMM") : ""
                }
                Pressable {
                    id: away
                    visible: pane.folds
                    anchors.right: parent.right; anchors.rightMargin: -Style.stepItem
                    y: Math.round((dayTitle.implicitHeight / Math.max(1, dayTitle.lineCount) - height) / 2)
                    width: Sizes.buttonHeight; height: Sizes.buttonHeight
                    keyboard: true
                    accessibleName: Words.tr("The whole week")
                    onClicked: pane.folded()
                    Icon { anchors.centerIn: parent; name: "chevron" }
                }
            }
            Label {
                visible: !pane.writing && pane.day !== null && pane.day.items.length === 0
                width: parent.width
                dim: Style.textDim
                text: Words.tr("Nothing on this day")
            }
            Repeater {
                model: !pane.writing && pane.day ? pane.day.items : []
                delegate: ItemLine {
                    required property var modelData
                    width: parent.width
                    item: modelData
                    writable: pane.writable
                    asking: modelData.source === "event" && pane.askId === modelData.id && pane.askOn === modelData.on
                    onChange: pane.write(modelData.form)
                    onAsk: { pane.askId = modelData.id; pane.askOn = modelData.on; }
                    onKeep: { pane.askId = ""; pane.settled(); }
                    onTakeOut: onlyThisDay => {
                        pane.askId = "";
                        if (onlyThisDay) pane.store.removeDay(modelData.id, modelData.on); else pane.store.remove(modelData.id);
                        pane.settled();
                    }
                    onPerson: pane.store.person(modelData.id)
                    onCancel: pane.store.cancel(modelData.id)
                }
            }
            Act {
                visible: !pane.writing && pane.writable && pane.day !== null
                strong: true
                text: Words.tr("Add an event")
                onClicked: pane.write(null)
            }

            // ---- An event being written
            EventForm {
                id: form
                visible: pane.writing
                width: parent.width
                store: pane.store
                onKept: event => pane.store.save(event)
                onSteppedBack: pane.stepBack()
                onReached: field => scroller.bring(field)
            }
        }
    }
}
