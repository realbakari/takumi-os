// An event being written, in the day's own place, not over it: its title; whether it is all day; its day, and
// its last day when it runs over several; when it starts and ends; how it repeats and until when; when it
// alerts; its place; a note. The day and the times are typed as you would say them ("11 December", "9:30",
// "3pm") and it is the command that reads them, and says so when it cannot. Return keeps it. The words of the
// two choices come from the command; one it does not offer (a rule or an alert from a calendar file) is kept as
// it is, under its own words.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: form
    property var store: null                 // CalendarModel
    property var was: null                   // the event as it is kept, when one is being changed
    property bool allDay: false
    property string repeat: "never"
    property string alert: "none"
    readonly property bool changing: was !== null
    signal kept(var event)
    signal steppedBack()
    signal reached(var field)                // a field took the keys: the page brings it into view
    spacing: Style.stepGroup

    // open: an event of yours as it is typed (an item's form), or nothing and the day a new one starts on.
    function open(fields, day) {
        was = fields ?? null;
        titleField.text = fields ? fields.title : "";
        allDay = fields ? fields.allday === true : false;
        dayField.text = fields ? fields.day : day;
        lastField.text = fields ? fields.last : "";
        fromField.text = fields ? fields.from : "";
        toField.text = fields ? fields.to : "";
        repeat = fields ? fields.repeat : "never";
        untilField.text = fields ? fields.until : "";
        alert = fields ? fields.alert : "none";
        placeField.text = fields ? fields.place : "";
        noteField.text = fields ? fields.note : "";
        titleField.take();
    }
    // A new event that starts at an hour already chosen (a double press on the week's hours).
    function startAt(hm) { fromField.text = hm; }
    function keep() {
        const event = { title: titleField.text, allday: allDay, day: dayField.text, last: lastField.text,
                        repeat: repeat, until: repeat === "never" ? "" : untilField.text, alert: alert,
                        place: placeField.text, note: noteField.text };
        if (!allDay) { event.from = fromField.text; event.to = toField.text; }
        if (was) event.id = was.id;
        form.kept(event);
    }
    // The command's choices, and before them the one this event has that is not among them.
    function withOwn(options, value, label) {
        return !was || options.some(o => o.value === value) || !label ? options : [{ value: value, label: label }].concat(options);
    }

    Label {
        width: parent.width
        font.pixelSize: Style.title
        font.weight: Font.DemiBold
        text: form.changing ? Words.tr("Change the event") : Words.tr("A new event")
    }
    Field {
        id: titleField
        width: parent.width
        label: Words.tr("Title")
        hint: Words.tr("Lunch with Ana")
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(titleField)
    }
    Choice {
        width: parent.width
        options: [{ value: "timed", label: Words.tr("At a time") }, { value: "allday", label: Words.tr("All day") }]
        value: form.allDay ? "allday" : "timed"
        onPicked: value => form.allDay = value === "allday"
    }
    Row {
        width: parent.width
        spacing: Style.stepBlock
        Field {
            id: dayField
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Day")
            hint: Words.tr("11 December 2026")
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(dayField)
        }
        Field {
            id: lastField
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Last day")
            hint: Words.tr("The same day")
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(lastField)
        }
    }
    Row {
        visible: !form.allDay
        width: parent.width
        spacing: Style.stepBlock
        Field {
            id: fromField
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Starts")
            hint: Words.tr("9:00")
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(fromField)
        }
        Field {
            id: toField
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Ends")
            hint: Words.tr("An hour later")
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(toField)
        }
    }
    Choice {
        width: parent.width
        label: Words.tr("Repeat")
        options: form.store ? form.withOwn(form.store.repeats, form.was ? form.was.repeat : "", form.was ? form.was.repeat_label : "") : []
        value: form.repeat
        onPicked: value => form.repeat = value
    }
    Field {
        id: untilField
        visible: form.repeat !== "never"
        width: parent.width
        label: Words.tr("Until")
        hint: Words.tr("No last day")
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(untilField)
    }
    Choice {
        width: parent.width
        label: Words.tr("Alert")
        options: form.store ? form.withOwn(form.store.alerts, form.was ? form.was.alert : "", form.was ? form.was.alert_label : "") : []
        value: form.alert
        onPicked: value => form.alert = value
    }
    Field {
        id: placeField
        width: parent.width
        label: Words.tr("Place")
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(placeField)
    }
    Field {
        id: noteField
        width: parent.width
        label: Words.tr("Note")
        maxLength: 4000
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(noteField)
    }
    // What the command said of an event it did not keep
    Text {
        visible: form.store !== null && form.store.failed && form.store.saidBy === "save"
        width: parent.width
        text: form.store ? form.store.said : ""
        color: Theme.danger
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        font.family: Style.uiFamily
        font.pixelSize: Style.body
    }
    Row {
        spacing: Style.stepTight
        Act {
            strong: true
            enabled: form.store !== null && form.store.busy === ""
            text: form.changing ? Words.tr("Keep the change") : Words.tr("Keep")
            onClicked: form.keep()
        }
        Act { text: Words.tr("Step back"); onClicked: form.steppedBack() }
    }
}
