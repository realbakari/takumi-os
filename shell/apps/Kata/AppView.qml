// An app written in Kata: its lines from top to bottom, each a text, a reading, a slider, a switch or a button. A button
// says under it what it does before it is pressed (Its steps), and one that undoes puts back what this app did last.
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
        model: app.kata && app.kata.ok ? app.kata.items : []
        delegate: Item {
            id: entry
            required property var modelData
            readonly property string kind: modelData.kind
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
                    text: entry.modelData.text ?? ""
                    font.pixelSize: Style.subtitle
                    font.weight: Font.Normal
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                Item {
                    width: parent.width
                    visible: entry.kind === "show" || entry.kind === "slider" || entry.kind === "switch"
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
                        text: entry.kind === "slider" && entry.now !== "" ? Words.tr("{n}%", { n: level.shown }) : app.store.reading(entry.modelData.of, entry.now)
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
                        enabled: entry.busy ? !verbs.back : app.store.busy < 0 && (!verbs.back || app.kata.last !== "")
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
                Said { width: parent.width; store: app.store; item: entry.modelData.line }
            }
        }
    }
}
