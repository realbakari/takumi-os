// Making or changing a kind of focus: its name, its length, the apps it opens on a workspace of their own, its
// look (a phase and a theme, or as they are), do not disturb, and who may still reach you. Saved as
// ~/.config/takumi/focus/<name>.toml by takumi focus kind save.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: editor
    property var store: null                 // FocusModel
    property string was: ""                  // the kind's name before; "" for a new one
    property int minutes: 50
    property bool own: false
    property var apps: []                    // [{id, name}]
    property string theme: ""
    property string phase: ""
    property bool dnd: true
    property var allow: []
    property bool adding: false              // the app finder is open
    signal closed()
    readonly property int length: own ? (Number(ownField.text) || 0) : minutes
    // Another kind with this name, in any case: saving would replace it, so Save waits and says why.
    readonly property string taken: {
        const n = nameField.text.trim().toLowerCase();
        if (!store || n === "" || n === was.toLowerCase()) return "";
        const k = store.kinds.find(k => String(k.name).toLowerCase() === n);
        return k ? k.name : "";
    }
    readonly property bool ready: nameField.text.trim() !== "" && taken === "" && length >= 1 && length <= Sizes.maxMinutes
                                  && store !== null && store.busy === ""

    function open(k) {
        was = k ? k.name : "";
        nameField.text = k ? k.name : "";
        const m = k ? k.minutes : 50;
        own = [25, 50, 90].indexOf(m) < 0;
        if (own) ownField.text = String(m); else minutes = m;
        apps = k ? k.apps.slice() : [];
        theme = k ? (k.theme ?? "") : "";
        phase = k ? (k.phase ?? "") : "";
        dnd = k ? k.dnd : true;
        allow = k ? k.allow.slice() : [];
        adding = false;
        themeFind.clear(); personField.clear();
        if (store) store.readChoices();
        nameField.take();
    }
    function save() {
        if (!ready) return;
        store.saveKind({ name: nameField.text.trim(), minutes: length, apps: apps, theme: theme, phase: phase, dnd: dnd, allow: allow }, was);
    }
    function addPerson() {
        const p = personField.text.trim();
        if (p !== "" && !allow.includes(p)) allow = allow.concat([p]);
        personField.clear();
    }
    Connections {
        target: editor.store
        function onFinished(what, ok) { if (ok && (what === "kind" || what === "remove")) editor.closed(); }
    }
    Keys.onEscapePressed: editor.closed()

    Scroller {
        anchors.fill: parent

        Column {
            id: form
            width: Math.min(editor.width - Sizes.pad * 2, Sizes.column)
            x: Math.round((editor.width - width) / 2)
            y: Sizes.pad
            spacing: Style.stepRegion

            Label {
                width: parent.width
                font.pixelSize: Style.heading
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                text: editor.was === "" ? Words.tr("A new kind of focus") : Words.tr("Change {kind}", { kind: editor.was })
            }

            Column {
                width: parent.width
                spacing: Style.stepItem
                Label { micro: true; text: Words.tr("Name") }
                TypeBox {
                    id: nameField
                    width: parent.width
                    hint: Words.tr("Writing, Studying, Admin…")
                    most: 60
                    onAccepted: editor.save()
                }
            }

            Column {
                width: parent.width
                spacing: Style.stepItem
                Label { micro: true; text: Words.tr("How long") }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    Repeater {
                        model: [25, 50, 90]
                        delegate: Chip {
                            required property var modelData
                            number: String(modelData)
                            unit: Words.tr("min")
                            selected: !editor.own && editor.minutes === modelData
                            onClicked: { editor.own = false; editor.minutes = modelData; }
                        }
                    }
                    Chip {
                        word: Words.tr("Your own")
                        visible: !editor.own
                        onClicked: { editor.own = true; ownField.text = String(editor.minutes); ownField.take(); }
                    }
                    TypeBox {
                        id: ownField
                        visible: editor.own
                        width: Style.space(112)
                        compact: true
                        size: Style.body
                        height: Sizes.chip                // as the chips beside it
                        upTo: Sizes.maxMinutes
                        unit: Words.tr("min")
                        hint: "45"
                    }
                }
            }

            // The apps it opens, on the empty workspace at the end of the screen you are on.
            Column {
                width: parent.width
                spacing: Style.stepTight
                Item {
                    width: parent.width
                    height: Sizes.verbSmall
                    Label {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: addApp.left
                        anchors.rightMargin: Style.stepItem
                        micro: true
                        text: Words.tr("Opens, on a workspace of its own")
                    }
                    Verb {
                        id: addApp
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        small: true
                        text: editor.adding ? Words.tr("Done adding") : Words.tr("Add an app")
                        onClicked: { editor.adding = !editor.adding; if (editor.adding) { editor.store.readChoices(); picker.take(); } }
                    }
                }
                Label {
                    width: parent.width
                    visible: editor.apps.length === 0 && !editor.adding
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    text: Words.tr("No apps: it opens nothing")
                }
                Repeater {
                    model: editor.apps
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: Sizes.appRow
                        AppIcon {
                            id: face
                            anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            size: Sizes.appIcon
                            name: modelData.name
                            source: Faces.iconOf(modelData.id, Faces.entryOf(modelData.id))
                        }
                        Label {
                            anchors.left: face.right
                            anchors.leftMargin: Style.stepGroup
                            anchors.right: removeApp.left
                            anchors.rightMargin: Style.stepGroup
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                        }
                        Verb {
                            id: removeApp
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            small: true
                            text: Words.tr("Take out")
                            onClicked: editor.apps = editor.apps.filter((a, i) => i !== index)
                        }
                    }
                }
                AppPicker {
                    id: picker
                    width: parent.width
                    visible: editor.adding
                    apps: editor.store ? editor.store.apps : []
                    taken: editor.apps.map(a => a.id)
                    onPicked: app => editor.apps = editor.apps.concat([{ id: app.id, name: app.name }])
                }
            }

            // Its look: the phase and the theme it changes to, and back after.
            Column {
                width: parent.width
                spacing: Style.stepItem
                Label { micro: true; text: Words.tr("Look, while it lasts") }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    Repeater {
                        model: [{ id: "", word: Words.tr("As it is") }, { id: "dawn", word: Words.tr("Dawn") }, { id: "day", word: Words.tr("Day") },
                                { id: "dusk", word: Words.tr("Dusk") }, { id: "night", word: Words.tr("Night") }]
                        delegate: Chip {
                            required property var modelData
                            word: modelData.word
                            selected: editor.phase === modelData.id
                            onClicked: editor.phase = modelData.id
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    Chip {
                        word: Words.tr("Theme as it is")
                        selected: editor.theme === ""
                        onClicked: editor.theme = ""
                    }
                    Chip {
                        visible: editor.theme !== ""
                        word: editor.theme
                        selected: true
                    }
                    FindBox {
                        id: themeFind
                        width: Style.space(180)
                        compact: true
                        size: Style.body
                        height: Sizes.chip
                        hint: Words.tr("Find a theme")
                        most: 40
                    }
                }
                Flow {
                    width: parent.width
                    spacing: Style.stepTight
                    visible: themeFind.text.trim() !== ""
                    Repeater {
                        model: editor.store ? editor.store.themes.filter(t => t.includes(themeFind.text.trim().toLowerCase())).slice(0, 8) : []
                        delegate: Chip {
                            required property var modelData
                            word: modelData
                            onClicked: { editor.theme = modelData; themeFind.clear(); }
                        }
                    }
                }
            }

            // Do not disturb, and who may still reach you.
            Column {
                width: parent.width
                spacing: Style.stepItem
                Pressable {
                    x: -Style.stepItem                       // its words on the column's edge, its light past it
                    width: parent.width + Style.stepItem * 2
                    height: Sizes.kindRow
                    accessibleName: editor.dnd ? Words.tr("Do not disturb, on") : Words.tr("Do not disturb, off")
                    Accessible.role: Accessible.CheckBox
                    Accessible.checkable: true
                    Accessible.checked: editor.dnd
                    Accessible.onToggleAction: editor.dnd = !editor.dnd
                    keyboard: true
                    onClicked: editor.dnd = !editor.dnd
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: Style.stepItem
                        anchors.right: knob.left
                        anchors.rightMargin: Style.space(12)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Style.space(2)
                        Label { width: parent.width; text: Words.tr("Do not disturb"); font.pixelSize: Style.subtitle }
                        Label {
                            width: parent.width
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            text: editor.dnd ? Words.tr("On while it lasts, then back as it was") : Words.tr("Messages come in as usual")
                        }
                    }
                    // The shell's one switch (Parts/Switch.qml), showing the state: the row takes the press and the keys.
                    Switch {
                        id: knob
                        anchors.right: parent.right
                        anchors.rightMargin: Style.stepItem
                        anchors.verticalCenter: parent.verticalCenter
                        interactive: false
                        checked: editor.dnd
                    }
                }
                Column {
                    width: parent.width
                    spacing: Style.stepItem
                    visible: editor.dnd
                    Label { micro: true; text: Words.tr("Who may still reach you") }
                    Flow {
                        width: parent.width
                        spacing: Style.stepTight
                        visible: editor.allow.length > 0
                        Repeater {
                            model: editor.allow
                            delegate: Chip {
                                required property var modelData
                                word: modelData + "  ×"
                                accessibleName: Words.tr("Take {name} out", { name: modelData })
                                onClicked: editor.allow = editor.allow.filter(p => p !== modelData)
                            }
                        }
                    }
                    Row {
                        width: parent.width
                        spacing: Style.stepItem
                        TypeBox {
                            id: personField
                            width: parent.width - addPersonVerb.width - Style.stepItem
                            hint: Words.tr("A name, or an app")
                            most: 60
                            onAccepted: editor.addPerson()
                        }
                        Verb {
                            id: addPersonVerb
                            anchors.verticalCenter: parent.verticalCenter
                            text: Words.tr("Let through")
                            enabled: personField.text.trim() !== ""
                            onClicked: editor.addPerson()
                        }
                    }
                    Label {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                        text: Words.tr("A message gets through when it comes from an app named here, or its title names the person. Alarms, timers and urgent messages always do.")
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Style.stepItem
                Row {
                    spacing: Style.stepItem
                    Verb {
                        primary: true
                        text: editor.store && editor.store.busy === "kind" ? Words.tr("Saving…") : Words.tr("Save kind")
                        enabled: editor.ready
                        onClicked: editor.save()
                    }
                    Verb {
                        text: Words.tr("Cancel")
                        onClicked: editor.closed()
                    }
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Style.caption
                    color: editor.store && editor.store.failed && editor.taken === "" ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                    visible: text !== ""
                    text: editor.taken !== "" ? Words.tr("There is already a kind called {kind}", { kind: editor.taken })
                        : editor.store && editor.store.failed ? editor.store.said
                        : nameField.text.trim() === "" ? Words.tr("Give it a name to save it")
                        : editor.length < 1 || editor.length > Sizes.maxMinutes ? Words.tr("A session is 1 to {n} minutes", { n: Sizes.maxMinutes }) : ""
                }
                Verb {
                    visible: editor.was !== ""
                    small: true
                    danger: true
                    text: Words.tr("Remove {kind}", { kind: editor.was })
                    enabled: editor.store && editor.store.busy === ""
                    onClicked: editor.store.removeKind(editor.was)
                }
            }
        }
    }
}
