// Adding a person, or changing one: their name, then what you know of them. The city gives the time where they
// are; the birthday is a date, with or without its year. Save hands it all to takumi people save, which says
// what it could not take (a birthday that is not a date) under the buttons. Return in a line saves; Esc leaves.
// Someone already kept shows their face, with the two things that can be done with a photo; a photo is the
// person's own file, so someone new gets one once they are saved. Notes are one paragraph here: their line breaks show as a pilcrow and are line breaks again when saved.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: editor
    property int lead: Sizes.pad             // the room over the form: none under the window's header
    property var store: null                 // PeopleModel
    property string was: ""                  // the person's id; "" for someone new
    property string wasName: ""
    property string bornWords: ""            // their birthday as it was put in the field
    property var shownFields: ({})
    // The person as the list has them now, for their photo: it changes while the form is open.
    readonly property var kept: store && was !== "" ? (store.people.find(p => p.id === was) ?? null) : null
    readonly property bool ready: nameField.text.trim() !== "" && store !== null && store.busy === ""
    signal closed(string id)                 // the person saved, or "" when it was left

    function open(p) {
        was = p ? p.id : "";
        wasName = p ? p.name : "";
        nameField.text = p ? p.name : "";
        roleField.text = p ? p.role : "";
        emailField.text = p ? p.email : "";
        phoneField.text = p ? p.phone : "";
        handleField.text = p ? p.handle : "";
        groupField.text = p ? p.group : "";
        cityField.text = p ? p.city : "";
        // In words, in your language's order; what is kept but is not a date shows as it is. Left alone, it is not sent.
        bornWords = !p ? "" : p.born && store ? store.dateWords(p.born) : p.birthday ?? "";
        birthdayField.text = bornWords;
        notesField.text = (p?.notes ?? "").split("\n").join(" ¶ ");
        // Compare with the displayed values, even for clipped imports. An
        // untouched field must not overwrite an edit made elsewhere.
        shownFields = fields();
        scroller.offset = 0;
        nameField.take();
    }
    function fields() {
        return { name: nameField.text, role: roleField.text, email: emailField.text, phone: phoneField.text,
                 handle: handleField.text, city: cityField.text, group: groupField.text, notes: notesField.text };
    }
    function save() {
        if (!ready) return;
        const person = fields();
        if (was !== "") {
            for (const key of Object.keys(person)) if (person[key] === shownFields[key]) delete person[key];
            person.id = was;
        }
        if (person.notes !== undefined) person.notes = person.notes.split(/\s*¶\s*/).join("\n");
        if (was === "" || birthdayField.text !== bornWords) person.birthday = Words.day(birthdayField.text);
        store.save(person);
    }
    Connections {
        target: editor.store
        function onFinished(what, ok, id) {
            if (what !== "save" || !editor.visible) return;
            if (ok) editor.closed(id);
            else if (editor.store.runCode === 5) { birthdayField.wrong = true; birthdayField.take(); }   // the name is there: it was the birthday
        }
    }

    Scroller {
        id: scroller
        anchors.fill: parent

        Column {
            id: form
            width: Math.min(editor.width - Sizes.pad * 2, Sizes.column)
            x: Sizes.pad
            y: editor.lead
            spacing: Style.stepBlock
            readonly property int half: Math.floor((width - Style.stepGroup) / 2)

            Label {
                width: parent.width
                font.pixelSize: Style.heading
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: editor.was === "" ? Words.tr("A new person") : Words.tr("Change {name}", { name: editor.wasName })
            }
            Row {
                visible: editor.was !== ""
                spacing: Style.stepGroup
                Portrait {
                    id: face
                    large: true
                    who: nameField.text
                    photo: editor.kept ? (editor.kept.photo ?? "") : ""
                    photoAt: editor.kept ? (editor.kept.photoAt ?? "") : ""
                }
                Verb {
                    anchors.verticalCenter: parent.verticalCenter
                    small: true
                    text: Words.tr("Choose a photo")
                    enabled: editor.store !== null && editor.store.busy === ""
                    onClicked: editor.store.photo(editor.was)
                }
                Verb {
                    anchors.verticalCenter: parent.verticalCenter
                    small: true
                    visible: face.photo !== ""
                    text: Words.tr("Take the photo off")
                    enabled: editor.store !== null && editor.store.busy === ""
                    onClicked: editor.store.photoOff(editor.was)
                }
            }
            TypeBox {
                id: nameField
                width: parent.width
                label: Words.tr("Name")
                hint: Words.tr("Ana Silva")
                most: 200
                onAccepted: editor.save()
                onActiveChanged: if (active) scroller.bring(nameField)
            }
            TypeBox {
                id: roleField
                width: parent.width
                label: Words.tr("Role or company")
                hint: Words.tr("Editor at the paper")
                most: 200
                onAccepted: editor.save()
                onActiveChanged: if (active) scroller.bring(roleField)
            }
            Row {
                spacing: Style.stepGroup
                TypeBox {
                    id: emailField
                    width: form.half
                    label: Words.tr("Email")
                    hint: "ana@example.com"
                    most: 200
                    onAccepted: editor.save()
                    onActiveChanged: if (active) scroller.bring(emailField)
                }
                TypeBox {
                    id: phoneField
                    width: form.half
                    label: Words.tr("Phone")
                    hint: "+351 912 345 678"
                    most: 60
                    onAccepted: editor.save()
                    onActiveChanged: if (active) scroller.bring(phoneField)
                }
            }
            Row {
                spacing: Style.stepGroup
                TypeBox {
                    id: cityField
                    width: form.half
                    label: Words.tr("City, for the time there")
                    hint: Words.tr("Tokyo")
                    most: 80
                    onAccepted: editor.save()
                    onActiveChanged: if (active) scroller.bring(cityField)
                }
                TypeBox {
                    id: birthdayField
                    width: form.half
                    label: Words.tr("Birthday")
                    hint: Words.date(new Date(1990, 2, 14), "d MMMM yyyy")
                    most: 40
                    onAccepted: editor.save()
                    onActiveChanged: if (active) scroller.bring(birthdayField)
                }
            }
            Row {
                spacing: Style.stepGroup
                TypeBox {
                    id: handleField
                    width: form.half
                    label: Words.tr("Handle")
                    hint: "@ana"
                    most: 80
                    onAccepted: editor.save()
                    onActiveChanged: if (active) scroller.bring(handleField)
                }
                TypeBox {
                    id: groupField
                    width: form.half
                    label: Words.tr("Group")
                    hint: Words.tr("Family, Work")
                    most: 80
                    onAccepted: editor.save()
                    onActiveChanged: if (active) scroller.bring(groupField)
                }
            }
            NoteField {
                id: notesField
                width: parent.width
                label: Words.tr("Notes")
                hint: Words.tr("How you met, what to remember")
                onAccepted: editor.save()
                onActiveChanged: if (active) scroller.bring(notesField)
            }

            Column {
                width: parent.width
                spacing: Style.stepItem
                Row {
                    spacing: Style.stepItem
                    Verb {
                        primary: true
                        text: editor.store && editor.store.busy === "save" ? Words.tr("Saving…") : Words.tr("Save")
                        enabled: editor.ready
                        onClicked: editor.save()
                    }
                    Verb {
                        text: Words.tr("Cancel")
                        onClicked: editor.closed("")
                    }
                }
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.caption
                    readonly property bool refused: editor.store !== null && editor.store.failed && (editor.store.saidBy === "save" || editor.store.saidBy === "photo")
                    readonly property bool photoSaid: editor.store !== null && editor.store.saidBy === "photo" && editor.store.said !== ""
                    color: refused ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                    visible: text !== ""
                    text: refused || photoSaid ? editor.store.said
                        : nameField.text.trim() === "" ? Words.tr("Give them a name to save them")
                        : editor.was === "" ? Words.tr("A photo can be chosen once they are saved") : ""
                }
            }
        }
    }
}
