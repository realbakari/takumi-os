// When a routine runs, as takumi routine schedule takes it: on demand, every day or every week at a time, at
// login, when plugged in, when a drive is connected. `value` is the schedule in the file's words
// ("daily 07:30"); a change is told through `picked`, and the caller decides when to save it.
import QtQuick
import "../Look"
import "../Parts"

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
    readonly property var days: [["mon", Words.tr("Mon")], ["tue", Words.tr("Tue")], ["wed", Words.tr("Wed")], ["thu", Words.tr("Thu")],
        ["fri", Words.tr("Fri")], ["sat", Words.tr("Sat")], ["sun", Words.tr("Sun")]]
    function compose(kind, day, at) {
        if (kind === "daily") return "daily " + at;
        if (kind === "weekly") return "weekly " + day + " " + at;
        return kind;
    }
    // "7:5", "0730" and "7.30" are read as times; anything else keeps the last good one.
    function readTime(text) {
        const m = String(text).trim().match(/^(\d{1,2})[:.]?(\d{2})$/);
        if (!m) return "";
        const h = Number(m[1]), mi = Number(m[2]);
        if (h > 23 || mi > 59) return "";
        return (h < 10 ? "0" : "") + h + ":" + (mi < 10 ? "0" : "") + mi;
    }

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
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            id: timeBox
            width: AskStyle.timeField; height: AskStyle.chip
            radius: height / 2
            color: Theme.tint(Style.fillField)
            border.width: Style.hairline
            border.color: timeInput.activeFocus ? Theme.accentTint(Style.rimLit) : bad ? Theme.danger : Theme.tint(Style.lineHair)
            property bool bad: false
            TextInput {
                id: timeInput
                anchors.centerIn: parent
                width: parent.width - Style.stepBlock
                horizontalAlignment: TextInput.AlignHCenter
                text: picker.time
                color: Theme.foreground
                font.family: Style.monoFamily
                font.pixelSize: Style.body
                font.features: { "tnum": 1 }
                selectionColor: Theme.accentTint(Style.fillTileOn)
                selectedTextColor: Theme.foreground
                maximumLength: 5
                Accessible.role: Accessible.EditableText
                Accessible.name: Words.tr("Time, hours and minutes")
                function commit() {
                    const t = picker.readTime(text);
                    timeBox.bad = t === "";
                    if (t) { text = t; picker.picked(picker.compose(picker.kind, picker.weekday, t)); }
                }
                onEditingFinished: commit()
                Keys.onReturnPressed: commit()
                Keys.onEnterPressed: commit()
            }
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: timeBox.bad
            text: Words.tr("A time like {time}", { time: "07:30" })
            color: Theme.danger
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
