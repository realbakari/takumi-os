// When a routine runs, as takumi routine schedule takes it: on demand, every day or every week at a time, at
// login, when plugged in, when a drive is connected. `value` is the schedule in the file's words
// ("daily 07:30"); a change is told through `picked`, and the caller decides when to save it.
import QtQuick
import "../Look"
import "../Parts"
import "History.js" as History

Column {
    id: picker
    property string value: "on demand"
    signal picked(string value)
    spacing: Style.stepGroup

    readonly property string kind: value.startsWith("daily") ? "daily" : value.startsWith("weekly") ? "weekly" : value
    readonly property string time: { const m = value.match(/(\d{2}:\d{2})$/); return m ? m[1] : "08:00"; }
    readonly property string weekday: { const m = value.match(/^weekly (\w{3}) /); return m ? m[1] : "mon"; }
    readonly property var kinds: [
        { id: "on demand", text: Words.tr("On demand") }, { id: "daily", text: Words.tr("Every day") }, { id: "weekly", text: Words.tr("Every week") },
        { id: "login", text: Words.tr("At login") }, { id: "plugged in", text: Words.tr("When plugged in") }, { id: "drive", text: Words.tr("When a drive is connected") }]
    // The days' short names are your language's own (5 January 2026 is a Monday).
    readonly property var days: ["mon", "tue", "wed", "thu", "fri", "sat", "sun"].map((id, i) => [id, Words.date(new Date(2026, 0, 5 + i), "ddd")])
    function compose(kind, day, at) {
        if (kind === "daily") return "daily " + at;
        if (kind === "weekly") return "weekly " + day + " " + at;
        return kind;
    }
    // The time as your clock says it: "07:30", or "7:30 AM". What you type is read by History.time.
    function shown(hhmm) { return Style.formatTime(new Date(2026, 0, 1, Number(hhmm.slice(0, 2)), Number(hhmm.slice(3)))); }

    Flow {
        width: picker.width
        spacing: Style.stepSnug
        Repeater {
            model: picker.kinds
            delegate: Chip {
                required property var modelData
                text: modelData.text
                chosen: picker.kind === modelData.id
                onClicked: picker.picked(picker.compose(modelData.id, picker.weekday, picker.time))
            }
        }
    }
    Row {
        visible: picker.kind === "daily" || picker.kind === "weekly"
        spacing: Style.stepItem
        Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("At"); dim: Style.textDim }
        TypeBox {
            id: timeBox
            anchors.verticalCenter: parent.verticalCenter
            width: Style.twelveHour ? AskStyle.timeFieldWide : AskStyle.timeField
            compact: true
            size: Style.body
            mono: true
            centred: true
            most: 8
            named: Words.tr("Time, hours and minutes")
            // Every text that is a whole time counts as it is typed, so Save and Keep never hold the one before it; the
            // field itself is written over only while nobody is typing in it.
            Component.onCompleted: text = picker.shown(picker.time)
            Connections { target: picker; function onTimeChanged() { if (!timeBox.active) timeBox.text = picker.shown(picker.time); } }
            onEdited: { const t = History.time(text); if (t) picker.picked(picker.compose(picker.kind, picker.weekday, t)); }
            function commit() {
                const t = History.time(text);
                wrong = t === "";
                if (t) { text = picker.shown(t); picker.picked(picker.compose(picker.kind, picker.weekday, t)); }
            }
            onAccepted: commit()
            onActiveChanged: if (!active) commit()
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: timeBox.wrong
            text: Words.tr("A time like {time}", { time: picker.shown("07:30") })
            color: Theme.dangerText
            font.pixelSize: Style.caption
        }
    }
    Flow {
        visible: picker.kind === "weekly"
        width: picker.width
        spacing: Style.stepSnug
        Repeater {
            model: picker.days
            delegate: Chip {
                required property var modelData
                text: modelData[1]
                chosen: picker.weekday === modelData[0]
                onClicked: picker.picked(picker.compose("weekly", modelData[0], picker.time))
            }
        }
    }
}
