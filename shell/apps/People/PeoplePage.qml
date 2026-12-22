// The window's page. Under the window's bar (the name, and how many people are kept) the list is at the left and
// the person chosen at the right in a wide window; in a narrow one there is one of them at a time. The list is found
// through as you type: the field at its top has the keys when the window opens, the arrows walk the list and
// Return opens the person. Where everyone is, and the vCard files in and out, are in the window's bar. Adding or
// changing someone takes the person's place. With nobody kept there is one calm page that says what People is for;
// with a file it cannot read, one that says so. Esc steps back: out of a question, the form, a person, then what
// was typed.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"
import "Find.js" as Find

Item {
    id: page
    property var store: null                 // PeopleModel
    property string chosen: ""               // the id of the person on show
    property bool opened: false              // narrow: a person's page is in front of the list
    property bool editing: false
    property bool mapped: false              // where everyone is, in place of one person's page
    property string wanted: ""               // a person asked for from outside (takumi people open <id>)
    readonly property bool ready: store !== null && store.loaded
    readonly property bool broken: ready && store.problem !== ""
    readonly property bool nobody: ready && !broken && store.people.length === 0
    readonly property bool wide: width >= Sizes.wideAbove
    // A window wide enough for both keeps the map of where everyone is beside the person, always.
    readonly property bool roomy: wide && width >= Sizes.roomyAbove
    readonly property var found: store ? store.people.filter(p => Find.matches(p, search.text)) : []
    readonly property var current: found.find(p => p.id === chosen) ?? (found.length > 0 ? found[0] : null)
    readonly property bool panes: ready && !broken && (!nobody || editing)
    readonly property bool listShown: panes && (wide ? !nobody : !editing && !opened)
    readonly property bool sideShown: panes && (wide || editing || opened)

    // Whoever is on show takes the keys, so nothing out of sight is typed into.
    function settle() {
        if (editing) return;
        if (listShown) search.take();
        else if (sideShown && !mapped) personView.take();
        else page.forceActiveFocus();
    }
    function later() { Qt.callLater(page.settle); }
    // Going to someone else puts away what was said about the last one.
    function hush() { if (store && store.busy === "") store.said = ""; }
    function open(id) {
        if (!current || current.id !== id) hush();
        chosen = id;
        editing = false;
        mapped = false;
        opened = true;
        const at = found.findIndex(p => p.id === id);
        if (at >= 0) list.positionViewAtIndex(at, ListView.Contain);
        later();
    }
    // A person asked for from outside: shown once the list that has them is read, whatever was being looked for.
    function reveal(id) {
        if (id === "") return;
        wanted = id;
        seek();
    }
    function seek() {
        if (editing || wanted === "" || !ready || !store.people.some(p => p.id === wanted)) return;
        const id = wanted;
        wanted = "";
        search.clear();
        open(id);
    }
    function move(by) {
        if (found.length === 0) return;
        const at = current ? found.findIndex(p => p.id === current.id) : -1;
        const to = Math.max(0, Math.min(found.length - 1, at + by));
        if (to !== at) hush();
        chosen = found[to].id;
        list.positionViewAtIndex(to, ListView.Contain);
    }
    function whereabouts() { hush(); mapped = !mapped; editing = false; opened = mapped; later(); }
    function add() { editing = true; editor.open(null); }
    function change() { if (current) { chosen = current.id; editing = true; editor.open(current); } }

    onEditingChanged: if (!editing && wanted !== "") Qt.callLater(page.seek)
    onListShownChanged: later()
    onSideShownChanged: later()
    onReadyChanged: { seek(); later(); }
    Component.onCompleted: later()
    Connections {
        target: page.store
        function onPeopleChanged() { page.seek(); }
        function onFinished(what, ok, id) {
            if (what === "remove" && ok) { page.chosen = ""; page.opened = false; page.later(); }
        }
    }
    Keys.onPressed: event => {
        if (!ready || broken || event.modifiers !== Qt.ControlModifier) return;
        if (![Qt.Key_F, Qt.Key_E, Qt.Key_N].includes(event.key)) return;
        event.accepted = true;
        if (event.isAutoRepeat || editing || store.busy !== "") return;
        personView.asking = false;
        if (event.key === Qt.Key_N) add();
        else if (event.key === Qt.Key_E) change();
        else if (!nobody) { mapped = false; opened = false; later(); }
    }
    Keys.onEscapePressed: event => {
        if (event.isAutoRepeat) { event.accepted = true; return; }
        if (editing) { editing = false; later(); }
        else if (mapped) { mapped = false; opened = false; later(); }
        else if (personView.asking) personView.asking = false;
        else if (!wide && opened) { opened = false; later(); }
        else if (search.text !== "") search.clear();
        else event.accepted = false;
    }

    // --- Nobody yet, or a file that cannot be read: one page, in the middle. ---
    Column {
        anchors.centerIn: parent
        width: Math.min(page.width - Sizes.pad * 2, Style.space(360))
        spacing: Style.stepRegion
        visible: page.nobody && !page.editing

        Column {
            width: parent.width
            spacing: Style.stepItem
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Style.heading
                text: Words.tr("No one here yet")
            }
            Centred {
                width: parent.width
                dim: Style.textDim
                text: Words.tr("Keep the people you write to and call. With their city you see the time where they are; with their birthday, how far it is.")
            }
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.stepItem
            Verb {
                anchors.horizontalCenter: parent.horizontalCenter
                primary: true
                text: Words.tr("Add a person")
                onClicked: page.add()
            }
            Verb {
                anchors.horizontalCenter: parent.horizontalCenter
                text: page.store && page.store.busy === "import" ? Words.tr("Bringing them in…") : Words.tr("Bring people in from a vCard file")
                enabled: page.store !== null && page.store.busy === ""
                onClicked: page.store.importFile()
            }
        }
        Centred {
            width: parent.width
            visible: text !== ""
            font.pixelSize: Style.caption
            color: page.store && page.store.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            text: page.store && page.store.saidBy === "import" ? page.store.said : ""
        }
    }
    Column {
        anchors.centerIn: parent
        width: Math.min(page.width - Sizes.pad * 2, Style.space(420))
        spacing: Style.stepItem
        visible: page.broken
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Style.heading
            text: Words.tr("People cannot open its list")
        }
        Centred {
            width: parent.width
            color: Theme.dangerText
            text: page.store ? page.store.problem : ""
        }
    }

    // What the window's bar says beside the name (people.qml): how many people are kept, and how many of them the
    // field finds.
    function said() {
        if (!store) return "";
        const all = store.people.length;
        if (search.text.trim() !== "") return Words.tr("{found} of {all}", { found: found.length, all: Words.n(all, "{n} person", "{n} people") });
        return Words.n(all, "{n} person", "{n} people");
    }

    // --- The window's bar (people.qml): where everyone is, and what is done now and then ---
    readonly property bool resting: store !== null && store.busy === ""
    readonly property Component barActions: Component {
        Row {
            visible: page.panes && !page.nobody
            spacing: Style.stepTight
            Verb {
                visible: page.wide && !page.roomy     // roomy: the map is already on show; narrow: it is in the menu
                small: true
                flat: true
                text: page.mapped ? Words.tr("Back to one person") : Words.tr("Where everyone is")
                onClicked: page.whereabouts()
            }
            AppAction {
                id: more
                flat: true
                width: Sizes.verbSmall; height: width
                radius: Style.slotRadius
                accessibleName: Words.tr("More")
                onClicked: { menu.anchor = more; if (menu.open) menu.shut(); else menu.show(more.activeFocus); }
                Icon { anchors.centerIn: parent; name: "more"; color: Theme.foreground }
            }
        }
    }
    BarMenu {
        id: menu
        onClosed: page.later()
        acts: [
            { words: page.mapped ? Words.tr("Back to one person") : Words.tr("Where everyone is"), act: () => page.whereabouts(), show: !page.wide },
            { words: Words.tr("Bring in a vCard file"), act: () => page.store.importFile(), on: page.resting, show: true },
            { words: Words.tr("Save all as a vCard"), act: () => page.store.exportAll(), on: page.resting, show: true }
        ].filter(a => a.show)
    }

    // --- The list ---
    Item {
        id: listPane
        visible: page.listShown
        enabled: !page.editing
        anchors.top: parent.top
        anchors.topMargin: Sizes.pad
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: Sizes.pad
        width: page.wide ? Sizes.listWidth : parent.width - Sizes.pad * 2

        Verb {
            id: addVerb
            anchors.right: parent.right
            anchors.verticalCenter: search.verticalCenter
            text: Words.tr("Add")
            accessibleName: Words.tr("Add a person")
            onClicked: page.add()
        }
        FindBox {
            id: search
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: addVerb.left
            anchors.rightMargin: Style.stepItem
            hint: Words.tr("Find a person")
            most: 80
            Keys.onUpPressed: page.move(-1)
            Keys.onDownPressed: page.move(1)
            onAccepted: if (page.current) page.open(page.current.id)
        }
        ListView {
            id: list
            anchors.top: search.bottom
            anchors.topMargin: Style.stepGroup
            anchors.bottom: foot.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: -Style.stepItem    // the faces stand on the field's edge; a row's light reaches past it
            anchors.rightMargin: -Style.stepItem
            bottomMargin: Sizes.pad   // it runs to the window's edge, and its last row rests a margin above it
            clip: true
            spacing: Style.rowGap
            boundsBehavior: Flickable.StopAtBounds
            model: page.found
            delegate: PersonRow {
                required property var modelData
                width: ListView.view.width
                person: modelData
                store: page.store
                selected: page.current !== null && page.current.id === modelData.id
                onClicked: page.open(modelData.id)
            }
        }
        Label {
            anchors.top: list.top
            anchors.topMargin: Style.stepRegion
            anchors.left: parent.left
            anchors.right: parent.right
            visible: page.found.length === 0 && search.text.trim() !== ""
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            dim: Style.textDim
            text: Words.tr("No one matches “{words}”", { words: search.text.trim() })
        }
        EdgeShade { anchors { left: list.left; right: list.right; top: list.top } visible: list.contentY > 0 }
        // What bringing people in or saving everyone said, under the list until the next thing is done.
        Label {
            id: foot
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: visible ? implicitHeight + Sizes.pad : 0
            topPadding: Style.stepItem
            visible: text !== ""
            verticalAlignment: Text.AlignTop
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Style.caption
            color: page.store && page.store.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            text: page.store && ["import", "exportAll"].indexOf(page.store.saidBy) >= 0 ? page.store.said : ""
        }
    }

    // One line between the list and the person.
    Rectangle {
        id: divide
        visible: page.wide && page.listShown
        anchors.top: listPane.top
        anchors.bottom: listPane.bottom        // as far as the list runs
        x: Sizes.pad + Sizes.listWidth + Style.stepRegion
        width: Style.hairline
        color: Theme.tint(Style.lineHair)
    }

    // --- The person, or the form: under the window's bar, the window's margin above ---
    Item {
        id: sidePane
        visible: page.sideShown
        anchors.top: parent.top
        anchors.topMargin: Sizes.pad
        anchors.bottom: parent.bottom
        x: page.wide && page.listShown ? divide.x + divide.width : 0
        width: parent.width - x

        PersonView {
            id: personView
            lead: 0
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
            width: page.roomy ? Sizes.personPane : parent.width
            visible: !page.editing && (!page.mapped || page.roomy)
            store: page.store
            person: page.current
            back: !page.wide
            onEdit: page.change()
            onLeave: { page.opened = false; page.later(); }
        }
        Whereabouts {
            lead: 0
            anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
            width: page.roomy ? parent.width - Sizes.personPane : parent.width
            visible: (page.mapped || page.roomy) && !page.editing
            store: page.store
            people: page.found
            onPicked: id => page.open(id)
        }
        PersonEditor {
            id: editor
            lead: 0
            anchors.fill: parent
            visible: page.editing
            store: page.store
            onClosed: id => {
                page.editing = false;
                if (id !== "") { search.clear(); page.chosen = id; page.opened = true; }
                page.later();
            }
        }
    }

    // The first reading failed: say so in place of a blank page, with the reason and Try again.
    ReadFailed {
        anchors.centerIn: parent
        z: 3
        visible: !!page.store && !page.store.loaded && page.store.readFailed
        title: Words.tr("Could not read your people")
        why: page.store ? page.store.readWhy : ""
        onRetry: page.store.read()
    }
}
