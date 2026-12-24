// Keep one control per declaration even when its position or the column count changes.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: app
    property var store: null
    readonly property var kata: store ? store.shown : null
    readonly property var items: kata?.ok && kata.kind === "app" ? kata.items : []
    property string told: ""
    ListModel { id: controls }

    // Source lines address commands, but are not stable identities when the author
    // inserts or moves controls. Keep the original delegate, including its draft.
    function sync() {
        const seen = new Map();
        for (const [i, item] of items.entries()) {
            const key = JSON.stringify([store.file, item.kind, item.of, item.holds, item.text]);
            const occurrence = seen.get(key) ?? 0;
            seen.set(key, occurrence + 1);
            const uid = key + occurrence;
            const payload = JSON.stringify(item);
            let at = i;
            while (at < controls.count && controls.get(at).uid !== uid) ++at;
            if (at === controls.count) controls.insert(i, { uid, payload });
            else {
                if (at !== i) controls.move(at, i, 1);
                if (controls.get(i).payload !== payload) controls.setProperty(i, "payload", payload);
            }
        }
        if (controls.count > items.length) controls.remove(items.length, controls.count - items.length);
        Qt.callLater(arrange);
    }
    onItemsChanged: sync()
    Component.onCompleted: sync()

    // Reflow in source order. A row's tallest child sets the next baseline,
    // including when a field grows, steps open, or an Undo button disappears.
    readonly property int capacity: Math.max(1, Math.floor((width + Style.stepBlock) / (Sizes.cell + Style.stepBlock)))
    function arrange() {
        let bottom = recovery.visible ? recovery.height : 0;
        let top = 0, column = 0, group = null;
        for (let i = 0; i < entries.count; ++i) {
            const cell = entries.itemAt(i);
            if (!cell || cell.height <= 0) continue;
            const line = cell.modelData.layout?.line;
            if (!line || line !== group || column >= cell.columns) {
                column = 0;
                top = bottom + (bottom ? cell.gap : 0);
                group = line;
            }
            cell.x = Math.round(column * (cell.width + Style.stepBlock));
            cell.y = top;
            bottom = Math.max(bottom, top + cell.height);
            ++column;
        }
        implicitHeight = bottom;
    }
    onWidthChanged: Qt.callLater(arrange)
    function focusField(of) {
        for (let i = 0; i < entries.count; i++) {
            const e = entries.itemAt(i);
            if (e?.kind === "field" && e.modelData.of === of) { e.focusField(); return; }
        }
    }

    // A shortcut per checklist would collide when an app has more than one.
    Shortcut {
        sequence: "Ctrl+F"
        enabled: app.visible && app.items.some(i => i.kind === "list")
        onActivated: {
            let first = null;
            for (let i = 0; i < entries.count; ++i) {
                const list = entries.itemAt(i)?.checklist;
                if (!list?.lines.length) continue;
                if (list.hasFocus()) { list.find(); return; }
                if (!first) first = list;
            }
            first?.find();
        }
    }

    // A failed save must not replace the next line being typed. Keep retrying a deliberate action,
    // even when the original field went away and all we can do is let the user copy the draft.
    Column {
        id: recovery
        onVisibleChanged: Qt.callLater(app.arrange)
        onHeightChanged: Qt.callLater(app.arrange)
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
        model: controls
        onItemAdded: Qt.callLater(app.arrange)
        onItemRemoved: Qt.callLater(app.arrange)
        delegate: Item {
            id: entry
            required property int index
            required property string uid
            required property string payload
            readonly property var modelData: JSON.parse(payload)
            objectName: "entry-" + modelData.line
            readonly property bool remembers: modelData.memory === true
            readonly property string kind: modelData.kind ?? ""
            readonly property var checklist: keptList.item
            readonly property string now: String(app.store.now[modelData.of ?? ""] ?? "")
            readonly property bool busy: app.store.busy === modelData.line
            readonly property var layout: modelData.layout
            readonly property int columns: Math.min(layout?.columns ?? 1, app.capacity)
            readonly property var previous: app.items[index - 1]
            readonly property bool starts: !!layout && layout.line !== previous?.layout?.line
            readonly property var before: !starts && columns === 1 && layout?.line === previous?.layout?.line ? previous : null
            readonly property bool captioned: kind === "progress" && before?.kind === "text"
                && before.text.includes("{" + modelData.of + "}") && before.text.includes(String(modelData.most))
            function focusField() { typed.take(); }
            readonly property int gap: starts ? Style.stepRegionWide
                : captioned || kind === "list" && before?.of === modelData.of ? Style.stepItem
                : layout || kind === before?.kind ? Style.stepGroup : Style.stepRegion
            width: Math.floor((app.width + Style.stepBlock) / columns) - Style.stepBlock
            height: holds.height
            onHeightChanged: Qt.callLater(app.arrange)
            onGapChanged: Qt.callLater(app.arrange)
            onColumnsChanged: Qt.callLater(app.arrange)

            Column {
                id: holds
                width: parent.width
                spacing: Style.stepItem

                Label {
                    visible: entry.starts && entry.layout?.kind === "section"
                    objectName: visible ? "section-" + entry.layout.line : ""
                    width: parent.width
                    text: entry.layout?.title ?? ""
                    font.pixelSize: Style.title
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    Accessible.role: Accessible.Heading
                    Accessible.name: text
                }
                Label {
                    visible: entry.kind === "metric" && text !== ""
                    text: entry.modelData.caption ?? ""
                    width: parent.width
                    micro: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    Accessible.ignored: true
                }
                Label {
                    visible: entry.kind === "metric"
                    objectName: visible ? "metric-" + entry.modelData.line : ""
                    width: parent.width
                    text: entry.kind === "metric" ? app.store.filled(entry.modelData.text) : ""
                    font.pixelSize: Style.display
                    font.weight: Font.DemiBold
                    color: Theme.accentText
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    Accessible.role: Accessible.StaticText
                    Accessible.name: entry.modelData.caption ? entry.modelData.caption + " " + text : text
                }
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
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        anchors { left: parent.left; right: flip.visible ? flip.left : reading.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        text: entry.modelData.label ?? ""
                        font.capitalization: entry.remembers ? Font.Capitalize : Font.MixedCase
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
                    onKeptChanged: if (!active || text === "") text = kept
                    onAccepted: {
                        const words = text.trim();
                        if (takes === "list" ? words === "" : words === kept || takes === "number" && words === "") return;
                        if (app.store.keep(entry.modelData.line, words) && takes === "list") clear();
                    }
                    Keys.onEscapePressed: event => { if (text === kept) event.accepted = false; else text = kept; }
                }
                Loader {
                    active: entry.kind === "choice"
                    visible: active
                    width: parent.width
                    sourceComponent: PickBox {
                        id: picker
                        objectName: "choice-" + entry.modelData.line
                        label: entry.modelData.text
                        options: entry.modelData.options.map(option => ({ label: option, value: option }))
                        property string requested: ""
                        value: requested || app.store.held(entry.modelData.of)
                        onPicked: value => { if (app.store.keep(entry.modelData.line, value)) requested = value; }
                        onOptionsChanged: if (open) shut()
                        // Show the last press until the write is read back, including a
                        // second choice queued behind the first. A refusal drops the queue.
                        Connections {
                            target: app.store
                            function onRefused() { picker.requested = ""; }
                            function onShownChanged() {
                                if (!entry.busy && !app.store.waiting.some(w => w.line === entry.modelData.line)) picker.requested = "";
                            }
                        }
                        // A shared text field or an older version can hold a value outside the menu.
                        Label {
                            visible: picker.chosen < 0
                            x: picker.inset
                            width: parent.width - 2 * x - Style.iconSlot
                            anchors.bottom: parent.bottom
                            height: Style.fieldHeight
                            verticalAlignment: Text.AlignVCenter
                            dim: Style.textDim
                            text: Words.tr("Choose one")
                        }
                    }
                }
                Loader {
                    id: keptList
                    active: entry.kind === "list"
                    visible: active
                    width: parent.width
                    sourceComponent: Kept {
                        line: entry.modelData.line
                        standalone: entry.before?.kind !== "field" || entry.before.of !== entry.modelData.of
                        name: entry.modelData.label ?? ""
                        lines: app.store.lines(entry.modelData.of)
                        pending: entry.busy || app.store.waiting.some(w => w.line === entry.modelData.line)
                        onChanged: how => app.store.keep(entry.modelData.line, how)
                        onEmptied: app.focusField(entry.modelData.of)
                    }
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
                        primary: entry.layout?.kind === "row" && entry.starts && !verbs.back && !verbs.sure && !verbs.clears && verbs.single?.group === "kata"
                        most: entry.width
                        danger: verbs.sure
                        text: entry.busy && !verbs.back ? Words.tr("Stop") : verbs.sure ? Words.tr("Do it, it cannot be taken back") : entry.modelData.text ?? ""
                        enabled: entry.busy ? !verbs.back : app.store.busy < 0 && (!verbs.clears || verbs.ticks.some(row => row.done)) && (!verbs.back || (app.kata?.last ?? "") !== "")
                        onClicked: if (entry.busy) app.store.stop(); else app.store.press(entry.modelData.line, "", (entry.modelData.steps ?? []).some(s => s.runs && s.how === "never"))
                    }
                    Verb {
                        id: more
                        most: entry.width
                        visible: !verbs.back
                        flat: true
                        text: app.told === entry.uid ? Words.tr("Hide its steps") : Words.tr("Its steps")
                        onClicked: app.told = app.told === entry.uid ? "" : entry.uid
                    }
                }
                Steps {
                    width: parent.width
                    visible: verbs.visible && (app.told === entry.uid || entry.busy)
                    steps: visible ? entry.modelData.steps : []
                    at: entry.busy ? app.store.at : -1
                    done: entry.busy ? app.store.done : 0
                }
                Said { width: parent.width; store: app.store; item: entry.modelData.line ?? -2 }
            }
        }
    }
}
