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
    function focusField(of) {
        for (let i = 0; i < entries.count; i++) {
            const e = entries.itemAt(i);
            if (e?.kind === "field" && e.modelData.of === of) { e.focusField(); return; }
        }
    }

    // A failed save must not replace the next line being typed. Keep retrying a deliberate action,
    // even when the original field went away and all we can do is let the user copy the draft.
    Column {
        id: recovery
        width: parent.width
        spacing: Style.stepItem
        readonly property var draft: app.store?.unsaved[0] ?? null
        visible: !!draft
        TypeBox {
            id: edit
            objectName: "draft"
            width: parent.width
            label: recovery.draft ? Words.n(app.store.unsaved.length, "{n} unsaved draft", "{n} unsaved drafts") + " · " + recovery.draft.text : ""
            readonly property string saved: recovery.draft?.value ?? ""
            onSavedChanged: if (text !== saved) text = saved
            most: Math.max(500, saved.length)
            onEdited: app.store.revise(text)
            onAccepted: if (retry.enabled) app.store.retry(text.trim())
        }
        Flow {
            width: parent.width
            spacing: Style.stepItem
            Verb {
                id: retry
                small: true
                most: app.width
                text: Words.tr("Try again")
                enabled: !!recovery.draft && app.store.busy < 0 && app.store.sameField(recovery.draft)
                    && (recovery.draft.holds === "text" || edit.text.trim() !== "")
                    && (recovery.draft.holds !== "number" || /^[0-9]{1,6}$/.test(edit.text.trim()))
                onClicked: edit.accepted()
            }
            Verb {
                small: true
                flat: true
                most: app.width
                text: Words.tr("Remove")
                enabled: !!recovery.draft && app.store.busy < 0
                onClicked: app.store.discard()
            }
        }
    }

    Repeater {
        id: entries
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
            readonly property var before: app.kata?.items[index - 1]
            readonly property bool captioned: kind === "progress" && before?.kind === "text"
                && before.text.includes("{" + modelData.of + "}") && before.text.includes(String(modelData.most))
            function focusField() { typed.take(); }
            width: app.width
            height: holds.height > 0 ? holds.y + holds.height : 0

            Column {
                id: holds
                width: parent.width
                spacing: Style.stepItem
                y: !entry.index && !recovery.visible ? 0 : entry.captioned || entry.kind === "list" && entry.before?.of === entry.modelData.of
                    ? Style.stepItem : entry.kind === entry.before?.kind ? Style.stepGroup : Style.stepRegion

                Label {
                    width: parent.width
                    visible: entry.kind === "text"
                    text: entry.kind === "text" ? app.store.filled(entry.modelData.text) : ""
                    readonly property bool summary: entry.index === 0 && entry.kind === "text" && entry.modelData.text.includes("{")
                    font.pixelSize: summary ? Style.heading : Style.subtitle
                    font.weight: summary ? Font.DemiBold : Font.Normal
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Item {
                    width: parent.width
                    visible: entry.kind === "show" || (entry.kind === "progress" && !entry.captioned) || entry.kind === "slider" || entry.kind === "switch"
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
                        width: Math.min(implicitWidth, parent.width * 0.65)
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignRight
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
                    objectName: "slider-" + entry.modelData.line
                    visible: entry.kind === "slider"
                    ready: app.store.busy < 0
                    minimum: entry.modelData.of === "brightness" ? 1 : 0
                    width: parent.width
                    name: entry.modelData.label ?? ""
                    value: entry.kind === "slider" && entry.now !== "" ? Number(entry.now) : -1
                    onChosen: to => app.store.press(entry.modelData.line, String(to), false)
                    Connections {
                        target: app.store
                        enabled: level.visible
                        function onRefused(line) { if (line === entry.modelData.line) level.reset(); }
                        function onNowChanged() { if (!entry.busy) level.refresh(); }
                    }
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
                        Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeExit } }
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
                    readonly property string identity: JSON.stringify([app.store.file, entry.modelData.line, takes, entry.modelData.of, entry.modelData.text])
                    onIdentityChanged: text = kept
                    onKeptChanged: if (!active || text === "") text = kept
                    onAccepted: {
                        const words = text.trim();
                        if (takes === "list" ? words === "" : words === kept || takes === "number" && words === "") return;
                        if (app.store.keep(entry.modelData.line, words) && takes === "list") clear();
                    }
                    Keys.onEscapePressed: event => { if (text === kept) event.accepted = false; else text = kept; }
                }
                Kept {
                    width: parent.width
                    visible: entry.kind === "list"
                    standalone: entry.before?.kind !== "field" || entry.before.of !== entry.modelData.of
                    name: entry.modelData.label ?? ""
                    lines: visible ? app.store.lines(entry.modelData.of) : []
                    pending: entry.busy || app.store.waiting.some(w => w.line === entry.modelData.line)
                    onChanged: how => app.store.keep(entry.modelData.line, how)
                    onEmptied: app.focusField(entry.modelData.of)
                }
                Flow {
                    id: verbs
                    width: parent.width
                    visible: entry.kind === "button" && (entry.busy || (back ? (app.kata?.last ?? "") !== "" : !clears || ticks.length > 0))
                    spacing: Style.stepItem
                    readonly property bool back: entry.modelData.undo === true
                    readonly property bool sure: app.store.sureOf === entry.modelData.line
                    readonly property var single: entry.modelData.steps?.length === 1 ? entry.modelData.steps[0] : null
                    readonly property bool clears: single?.group === "kata" && single.name === "keep" && single.args[2] === "clear-ticked"
                    readonly property var ticks: clears ? app.store.lines(single.args[1]) : []
                    Verb {
                        objectName: "button-" + entry.modelData.line
                        most: app.width
                        danger: verbs.sure
                        text: entry.busy && !verbs.back ? Words.tr("Stop") : verbs.sure ? Words.tr("Do it, it cannot be taken back") : entry.modelData.text ?? ""
                        enabled: entry.busy ? !verbs.back : app.store.busy < 0 && (!verbs.clears || verbs.ticks.some(row => row.done)) && (!verbs.back || (app.kata?.last ?? "") !== "")
                        onClicked: if (entry.busy) app.store.stop(); else app.store.press(entry.modelData.line, "", (entry.modelData.steps ?? []).some(s => s.runs && s.how === "never"))
                    }
                    Verb {
                        id: more
                        most: app.width
                        visible: !verbs.back
                        flat: true
                        text: app.told === entry.modelData.line ? Words.tr("Hide its steps") : Words.tr("Its steps")
                        onClicked: app.told = app.told === entry.modelData.line ? 0 : entry.modelData.line
                    }
                }
                Steps {
                    width: parent.width
                    visible: verbs.visible && (app.told === entry.modelData.line || entry.busy)
                    steps: visible ? entry.modelData.steps : []
                    at: entry.busy ? app.store.at : -1
                    done: entry.busy ? app.store.done : 0
                }
                Said { width: parent.width; store: app.store; item: entry.modelData.line ?? -2 }
            }
        }
    }
}
