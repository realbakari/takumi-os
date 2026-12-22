// An event being written, in the day's own place, not over it: its title; whether it is all day; its day, and
// its last day when it runs over several; when it starts and ends; how it repeats and until when; when it
// alerts; its place; a note. The day and the times are typed as you would say them ("11 December", "11.12.", "9:30",
// "3pm"), a day in your own language, and it is the command that reads them, and says so when it cannot. A day already set shows short, in your
// language's own order; left as it was, it goes back as the date itself. Return keeps it. The words of the two
// choices come from the command; one it does not offer (a rule or an alert from a calendar file) is kept as it is,
// under its own words.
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

    property var set: ({})                   // the days as they were put in: { day: { text, date }, … }
    function put(key, field, date, typed) {
        field.text = date && store ? Words.date(store.at(date, 0), "d MMM yyyy") : typed ?? "";
        set[key] = { text: field.text, date: date ?? "" };
    }
    function dated(key, field) { const s = set[key]; return s && s.date && s.text === field.text ? s.date : Words.day(field.text); }
    // The command names what it could not read: that field is marked and has the keys, until it is typed in again.
    Connections {
        target: form.store
        function onFinished(what, ok) {
            if (what !== "save" || ok || !form.visible || form.store.runCode !== 5) return;
            const bad = [dayField, lastField, fromField, toField, untilField].find(f => f.visible && f.text.trim() !== "" && form.store.said.includes(f.text.trim()))
                ?? (titleField.text.trim() === "" ? titleField : null);
            if (bad) { bad.wrong = true; bad.take(); }
        }
    }

    // open: an event of yours as it is typed (an item's form), or nothing and the day a new one starts on ({ date, typed }).
    function open(fields, day) {
        was = fields ?? null;
        const dates = fields && fields.dates ? fields.dates : {};
        titleField.text = fields ? fields.title : "";
        allDay = fields ? fields.allday === true : false;
        put("day", dayField, fields ? dates.day : day.date, fields ? fields.day : day.typed);
        put("last", lastField, dates.last, fields ? fields.last : "");
        fromField.text = fields ? store.hour(fields.from) : "";
        toField.text = fields ? store.hour(fields.to) : "";
        repeat = fields ? fields.repeat : "never";
        put("until", untilField, dates.until, fields ? fields.until : "");
        alert = fields ? fields.alert : "none";
        placeField.text = fields ? fields.place : "";
        noteField.text = fields ? fields.note : "";
        titleField.take();
    }
    // A new event that starts at an hour already chosen (a double press on the week's hours).
    function startAt(hm) { fromField.text = store.hour(hm); }
    function keep() {
        const event = { title: titleField.text, allday: allDay, day: dated("day", dayField), last: dated("last", lastField),
                        repeat: repeat, until: repeat === "never" ? "" : dated("until", untilField), alert: alert,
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
    TypeBox {
        id: titleField
        compact: true; size: Style.body
        width: parent.width
        label: Words.tr("Title")
        hint: Words.tr("Lunch with Ana")
        most: 200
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
        spacing: Style.stepItem
        TypeBox {
            id: dayField
            compact: true; size: Style.body
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Date")
            hint: form.store && form.store.today ? Words.date(form.store.at(form.store.today, 0), "d MMM yyyy") : ""
            most: 200
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(dayField)
        }
        TypeBox {
            id: lastField
            compact: true; size: Style.body
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Last day")
            hint: Words.tr("The same day")
            most: 200
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(lastField)
        }
    }
    Row {
        visible: !form.allDay
        width: parent.width
        spacing: Style.stepItem
        TypeBox {
            id: fromField
            compact: true; size: Style.body
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Starts")
            hint: Style.twelveHour ? "9:00 AM" : "9:00"
            most: 200
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(fromField)
        }
        TypeBox {
            id: toField
            compact: true; size: Style.body
            width: (parent.width - parent.spacing) / 2
            label: Words.tr("Ends")
            hint: Words.tr("An hour later")
            most: 200
            onAccepted: form.keep()
            onActiveChanged: if (active) form.reached(toField)
        }
    }
    PickBox {
        width: parent.width
        compact: true; size: Style.body
        label: Words.tr("Repeat")
        options: form.store ? form.withOwn(form.store.repeats, form.was ? form.was.repeat : "", form.was ? form.was.repeat_label : "") : []
        value: form.repeat
        onPicked: value => form.repeat = value
    }
    TypeBox {
        id: untilField
        compact: true; size: Style.body
        visible: form.repeat !== "never"
        width: parent.width
        label: Words.tr("Until")
        hint: Words.tr("No last day")
        most: 200
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(untilField)
    }
    PickBox {
        width: parent.width
        compact: true; size: Style.body
        label: Words.tr("Alert")
        options: form.store ? form.withOwn(form.store.alerts, form.was ? form.was.alert : "", form.was ? form.was.alert_label : "") : []
        value: form.alert
        onPicked: value => form.alert = value
    }
    TypeBox {
        id: placeField
        compact: true; size: Style.body
        width: parent.width
        label: Words.tr("Where")
        most: 200
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(placeField)
    }
    TypeBox {
        id: noteField
        compact: true; size: Style.body
        width: parent.width
        label: Words.tr("Note")
        most: 4000
        onAccepted: form.keep()
        onActiveChanged: if (active) form.reached(noteField)
    }
    // What the command said of an event it did not keep
    Text {
        visible: form.store !== null && form.store.failed && form.store.saidBy === "save"
        width: parent.width
        text: form.store ? form.store.said : ""
        color: Theme.dangerText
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
