// Notifications: what the phone shows now, newest first, each with Dismiss; Dismiss all for the ones it lets go.
// New ones still come into the Core as they arrive, like any app's, window open or not. Up and Down choose one,
// Delete dismisses it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null
    readonly property string blocked: ps ? ps.why("notifications") : ""
    readonly property bool ready: !!ps && blocked === "" && ps.notesState === "ok" && ps.notes.length > 0
    property int chosen: 0

    function key(event) {
        if (!ready) return false;
        const n = ps.notes.length;
        if (event.key === Qt.Key_Down) { chosen = Math.min(n - 1, chosen + 1); list.positionViewAtIndex(chosen, ListView.Contain); return true; }
        if (event.key === Qt.Key_Up) { chosen = Math.max(0, chosen - 1); list.positionViewAtIndex(chosen, ListView.Contain); return true; }
        if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
            const note = ps.notes[Math.min(chosen, n - 1)];
            if (note && note.dismissable) ps.dismiss(note.id);
            return true;
        }
        return false;
    }

    PageHead {
        id: head
        anchors.left: parent.left
        anchors.right: dismissAll.visible ? dismissAll.left : parent.right
        anchors.rightMargin: dismissAll.visible ? Style.stepBlock : 0
        anchors.top: parent.top
        title: Words.tr("Notifications")
        note: page.ready ? Words.n(page.ps.notes.length, "{n} on the phone", "{n} on the phone") : ""
    }
    Button {
        id: dismissAll
        anchors.right: parent.right
        anchors.verticalCenter: head.verticalCenter
        visible: page.ready && page.ps.notes.filter(n => n.dismissable).length > 1
        glyph: "cross"
        text: Words.tr("Dismiss all")
        onClicked: page.ps.dismissAll()
    }

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        visible: !page.ready
        glyph: "bell"
        title: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected ? Words.tr("Notifications are not shared here") : Words.tr("{name} is not connected", { name: page.ps.name }))
             : page.ps.notesState === "failed" ? Words.tr("{name} did not answer", { name: page.ps.name })
             : page.ps.notesState === "ok" ? Words.tr("Nothing on {name} right now", { name: page.ps.name })
             : Words.tr("Asking {name}…", { name: page.ps.name })
        detail: !page.ps ? "" : page.blocked !== "" ? page.blocked
              : page.ps.notesState === "ok" ? Words.tr("New ones come into the Core as they arrive, like any app’s, and wait here until you or the phone dismiss them.")
              : ""
        verb: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected && page.ps.feature("notifications") === "off" ? Words.tr("Turn on notifications") : "")
            : page.ps.notesState === "failed" ? Words.tr("Look again") : ""
        verbGlyph: page.blocked !== "" ? "toggle" : "restart"
        onAct: page.blocked !== "" ? page.ps.turnOn("notifications") : page.ps.loadNotes()
    }

    ListView {
        id: list
        visible: page.ready
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.topMargin: Style.stepGroup
        anchors.bottom: parent.bottom
        clip: true
        spacing: Style.rowGap
        boundsBehavior: Flickable.StopAtBounds
        model: page.ps ? page.ps.notes : []
        delegate: NoteRow {
            required property var modelData
            required property int index
            width: list.width
            note: modelData
            selected: index === page.chosen
            onClicked: page.chosen = index
            onDismissed: page.ps.dismiss(modelData.id)
        }
    }
}
