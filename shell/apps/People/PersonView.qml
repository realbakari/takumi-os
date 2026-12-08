// A person's page. Their face, large (their photo, or their initials), beside their name, with the two things
// that can be done with a photo; when their city is known, the time there, the one large number on the page, with
// how far ahead it is; then what is kept of them, each with what can be done with it; then the verbs for the
// person as a whole. Removing asks first, in place. Nothing here is typed into: while it is the only page on
// show it holds the keys itself, so the search field behind it takes none.
import QtQuick
import "../Look"
import "../Parts"
import "Find.js" as Find

Item {
    id: view
    property int lead: Sizes.pad             // the room over the page: none under the window's header
    property var store: null                 // PeopleModel
    property var person: null
    property bool back: false                // the list is not beside it: a way back is shown
    property bool asking: false              // "Remove Ana?" is on show
    readonly property bool idle: store !== null && store.busy === ""
    readonly property string time: store && person ? store.timeThere(person) : ""
    signal edit()
    signal leave()
    function take() { forceActiveFocus(); }
    onPersonChanged: asking = false

    Scroller {
        anchors.fill: parent
        visible: view.person !== null

        Column {
            width: Math.min(view.width - Sizes.pad * 2, Sizes.column)
            x: Sizes.pad
            y: view.lead
            spacing: Style.stepRegion

            Verb {
                visible: view.back
                small: true
                text: Words.tr("All people")
                onClicked: view.leave()
            }

            // Who.
            Row {
                width: parent.width
                spacing: Style.stepGroup
                Portrait {
                    id: face
                    large: true
                    who: view.person ? view.person.name : ""
                    photo: view.person ? (view.person.photo ?? "") : ""
                    photoAt: view.person ? (view.person.photoAt ?? "") : ""
                }
                Column {
                    width: parent.width - face.width - parent.spacing
                    spacing: Style.stepTight
                    Label {
                        width: parent.width
                        text: view.person ? view.person.name : ""
                        font.pixelSize: Style.heading
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                    Label {
                        width: parent.width
                        visible: text !== ""
                        text: view.person ? view.person.role : ""
                        dim: Style.textDim
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                    Flow {
                        width: parent.width
                        spacing: Style.stepSnug
                        Verb {
                            small: true
                            text: Words.tr("Choose a photo")
                            enabled: view.idle
                            onClicked: view.store.photo(view.person.id)
                        }
                        Verb {
                            small: true
                            visible: face.photo !== ""
                            text: Words.tr("Take the photo off")
                            enabled: view.idle
                            onClicked: view.store.photoOff(view.person.id)
                        }
                    }
                }
            }

            // The time where they are.
            Column {
                width: parent.width
                visible: view.time !== ""
                spacing: Style.stepHair
                Label {
                    text: view.time
                    font.pixelSize: Style.display
                    font.weight: Font.Normal
                    elide: Text.ElideNone
                    Accessible.name: Words.tr("The time there: {time}", { time: view.time })
                }
                Label {
                    width: parent.width
                    text: view.store && view.person ? view.store.placeWords(view.person) : ""
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                }
            }

            // What is kept of them.
            Column {
                width: parent.width
                spacing: Style.stepBlock
                visible: view.person !== null && (view.person.email !== "" || view.person.phone !== "" || view.person.handle !== ""
                         || (view.person.city !== "" && view.time === "") || view.person.birthday !== "" || view.person.group !== "" || view.person.notes !== "")

                Fact {
                    visible: value !== ""
                    label: Words.tr("Email")
                    value: view.person ? view.person.email : ""
                    Verb {
                        small: true
                        text: Words.tr("Copy")
                        enabled: view.idle
                        onClicked: view.store.copy(view.person.id, "email")
                    }
                    Verb {
                        small: true
                        visible: view.person !== null && Find.address(view.person.email)
                        text: Words.tr("Write")
                        enabled: view.idle
                        onClicked: view.store.email(view.person.id)
                    }
                }
                Fact {
                    visible: value !== ""
                    label: Words.tr("Phone")
                    value: view.person ? view.person.phone : ""
                    Verb {
                        small: true
                        text: Words.tr("Copy")
                        enabled: view.idle
                        onClicked: view.store.copy(view.person.id, "phone")
                    }
                }
                Fact {
                    visible: value !== ""
                    label: Words.tr("Handle")
                    value: view.person ? view.person.handle : ""
                    Verb {
                        small: true
                        text: Words.tr("Copy")
                        enabled: view.idle
                        onClicked: view.store.copy(view.person.id, "handle")
                    }
                }
                // A city the zone table does not know: said here, since no time stands above.
                Fact {
                    visible: view.person !== null && view.person.city !== "" && view.time === ""
                    label: Words.tr("Where")
                    value: view.person ? Words.tr("{city} · no time for it: the zone table does not know this place", { city: view.person.city }) : ""
                }
                Fact {
                    visible: value !== ""
                    label: Words.tr("Birthday")
                    value: view.store ? view.store.birthdayWords(view.person) : ""
                }
                Fact {
                    visible: value !== ""
                    label: Words.tr("Group")
                    value: view.person ? view.person.group : ""
                }
                Fact {
                    visible: value !== ""
                    label: Words.tr("Notes")
                    value: view.person ? view.person.notes : ""
                }
            }

            // The person as a whole.
            Column {
                width: parent.width
                spacing: Style.stepGroup

                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    visible: !view.asking
                    Verb {
                        text: Words.tr("Edit")
                        enabled: view.idle
                        onClicked: view.edit()
                    }
                    Verb {
                        text: view.person && view.person.pinned ? Words.tr("Unpin") : Words.tr("Keep at the top")
                        enabled: view.idle
                        onClicked: view.store.pin(view.person.id, !view.person.pinned)
                    }
                    Verb {
                        text: Words.tr("Save vCard")
                        enabled: view.idle
                        onClicked: view.store.exportOne(view.person.id)
                    }
                    Verb {
                        danger: true
                        text: Words.tr("Remove")
                        enabled: view.idle
                        onClicked: view.asking = true
                    }
                }
                Label {
                    width: parent.width
                    visible: view.asking
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: view.person ? Words.tr("Remove {name} from People? What is kept of them goes too.", { name: view.person.name }) : ""
                }
                Row {
                    spacing: Style.stepItem
                    visible: view.asking
                    Verb {
                        danger: true
                        text: Words.tr("Remove")
                        enabled: view.idle
                        onClicked: { view.asking = false; view.store.remove(view.person.id); }
                    }
                    Verb {
                        text: Words.tr("Keep")
                        onClicked: view.asking = false
                    }
                }
                Label {
                    width: parent.width
                    visible: text !== ""
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.caption
                    color: view.store && view.store.failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                    text: view.store && ["save", "pin", "export", "email", "copy", "remove", "photo"].indexOf(view.store.saidBy) >= 0 ? view.store.said : ""
                }
            }
        }
    }
}
