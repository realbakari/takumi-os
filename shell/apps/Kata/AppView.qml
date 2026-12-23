// An app written in Kata: its lines from top to bottom, each a text, a reading, a slider, a switch, a button, or what it
// remembers: a progress, a field to type in, a list. A button says under it what it does before it is pressed (Its steps), and one that undoes puts back what this app did last.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: app
    property var store: null
    readonly property var kata: store ? store.shown : null
    property int told: 0                     // the button whose steps are open, by its line
    spacing: Style.stepRegion

    Repeater {
        // Nothing is drawn of an app with a mistake: a button that may not run would only look like one that does.
        // By number, so a line stays the same line while what it says changes: a field keeps its keys and its words.
        model: app.kata && app.kata.ok ? app.kata.items.length : 0
        delegate: Item {
            id: entry
            required property int index
            readonly property var modelData: app.kata?.items[index] ?? ({})
            readonly property bool remembers: modelData.memory === true
            readonly property string kind: modelData.kind ?? ""
            readonly property string now: String(app.store.now[modelData.of ?? ""] ?? "")
            readonly property bool busy: app.store.busy === modelData.line
            width: app.width
            height: holds.height

            Column {
                id: holds
                width: parent.width
                spacing: Style.stepItem

                Label {
                    width: parent.width
                    visible: entry.kind === "text"
                    text: entry.kind === "text" ? app.store.filled(entry.modelData.text) : ""
                    font.pixelSize: Style.subtitle
                    font.weight: Font.Normal
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                Item {
                    width: parent.width
                    visible: entry.kind === "show" || entry.kind === "progress" || entry.kind === "slider" || entry.kind === "switch"
                    height: Math.max(name.height, reading.height, flip.visible ? flip.height : 0)
                    Label {
                        id: name
                        anchors { left: parent.left; right: flip.visible ? flip.left : reading.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        text: entry.modelData.label ?? ""
                    }
                    Label {
                        id: reading
                        visible: entry.kind !== "switch"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: entry.kind === "slider" && entry.now !== "" ? Words.tr("{n}%", { n: level.shown }) : entry.kind === "progress" ? Words.tr("{n} of {total}", { n: app.store.held(entry.modelData.of), total: entry.modelData.most })
                            : entry.remembers ? app.store.held(entry.modelData.of) : app.store.reading(entry.modelData.of ?? "", entry.now)
                        dim: Style.textDim
                    }
                    Switch {
                        id: flip
                        visible: entry.kind === "switch"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        name: entry.modelData.label ?? ""
                        // While it is being set it shows what you chose; after that, what is so.
                        checked: entry.busy ? app.store.asked === "on" : entry.now === "on"
                        enabled: entry.now !== "" && app.store.busy < 0
                        onToggled: on => app.store.press(entry.modelData.line, on ? "on" : "off", false)
                    }
                }
                Slide {
                    id: level
                    visible: entry.kind === "slider"
                    width: parent.width
                    name: entry.modelData.label ?? ""
                    value: entry.kind === "slider" && entry.now !== "" ? Number(entry.now) : -1
                    onChosen: to => app.store.press(entry.modelData.line, String(to), false)
                }
                Rectangle {
                    visible: entry.kind === "progress"
                    width: parent.width; height: Sizes.track; radius: height / 2
                    color: Theme.tint(Style.fillRest * 2)
                    readonly property real part: visible ? Math.min(1, (app.store.memory[entry.modelData.of]?.value ?? 0) / entry.modelData.most) : 0
                    Accessible.role: Accessible.ProgressBar
                    Accessible.name: (entry.modelData.label ?? "") + " " + reading.text
                    Rectangle {
                        visible: parent.part > 0
                        width: Math.max(height, parent.width * parent.part); height: parent.height; radius: parent.radius
                        color: Theme.accent
                        Behavior on width { NumberAnimation { duration: Style.fade } }
                    }
                }
                TypeBox {
                    id: typed
                    objectName: "field-" + entry.modelData.line
                    visible: entry.kind === "field"
                    width: parent.width
                    readonly property string takes: entry.modelData.holds ?? ""
                    // A line for a list is typed into an empty field; a number or words show what is kept, to change.
                    readonly property string kept: visible && (takes === "text" || takes === "number") ? app.store.held(entry.modelData.of) : ""
                    label: takes !== "list" ? entry.modelData.text ?? "" : ""
                    hint: takes === "list" ? entry.modelData.text ?? "" : ""
                    most: 500
                    upTo: takes === "number" ? 999999 : 0
                    onKeptChanged: if (!active || text === "") text = kept
                    onAccepted: {
                        const words = text.trim();
                        if (takes === "list" ? words === "" : words === kept || takes === "number" && words === "") return;
                        app.store.keep(entry.modelData.line, words);
                        if (takes === "list") clear();
                    }
                    Keys.onEscapePressed: event => { if (text === kept) event.accepted = false; else text = kept; }
                    Connections {
                        target: app.store
                        enabled: typed.visible
                        function onRefused(line, value) { if (line === entry.modelData.line && typed.text === "") typed.text = value; }
                    }
                }
                Kept {
                    width: parent.width
                    visible: entry.kind === "list"
                    name: entry.modelData.label ?? ""
                    lines: visible ? app.store.memory[entry.modelData.of]?.value ?? [] : []
                    onChanged: how => app.store.keep(entry.modelData.line, how)
                }
                Row {
                    id: verbs
                    visible: entry.kind === "button"
                    spacing: Style.stepItem
                    readonly property bool back: entry.modelData.undo === true
                    readonly property bool sure: app.store.sureOf === entry.modelData.line
                    Verb {
                        most: app.width - (more.visible ? more.width + Style.stepItem : 0)
                        danger: verbs.sure
                        text: entry.busy && !verbs.back ? Words.tr("Stop") : verbs.sure ? Words.tr("Do it, it cannot be taken back") : entry.modelData.text ?? ""
                        enabled: entry.busy ? !verbs.back : app.store.busy < 0 && (!verbs.back || (app.kata?.last ?? "") !== "")
                        onClicked: if (entry.busy) app.store.stop(); else app.store.press(entry.modelData.line, "", (entry.modelData.steps ?? []).some(s => s.runs && s.how === "never"))
                    }
                    Verb {
                        id: more
                        visible: !verbs.back
                        flat: true
                        text: app.told === entry.modelData.line ? Words.tr("Hide its steps") : Words.tr("Its steps")
                        onClicked: app.told = app.told === entry.modelData.line ? 0 : entry.modelData.line
                    }
                }
                Steps {
                    width: parent.width
                    visible: entry.kind === "button" && (app.told === entry.modelData.line || entry.busy)
                    steps: visible ? entry.modelData.steps : []
                    at: entry.busy ? app.store.at : -1
                    done: entry.busy ? app.store.done : 0
                }
                Said { width: parent.width; store: app.store; item: entry.modelData.line ?? -2 }
            }
        }
    }
}
