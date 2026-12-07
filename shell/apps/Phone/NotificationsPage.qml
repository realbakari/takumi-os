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
        anchors.top: parent.top
        title: "Notifications"
        note: page.ready ? (page.ps.notes.length === 1 ? "1 on the phone" : page.ps.notes.length + " on the phone") : ""
    }
    Button {
        id: dismissAll
        anchors.right: parent.right
        anchors.verticalCenter: head.verticalCenter
        anchors.leftMargin: Style.stepBlock
        visible: page.ready && page.ps.notes.filter(n => n.dismissable).length > 1
        glyph: "cross"
        text: "Dismiss all"
        onClicked: page.ps.dismissAll()
    }

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        visible: !page.ready
        glyph: "bell"
        title: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected ? "Notifications are not shared here" : page.ps.name + " is not connected")
             : page.ps.notesState === "failed" ? page.ps.name + " did not answer"
             : page.ps.notesState === "ok" ? "Nothing on " + page.ps.name + " right now"
             : "Asking " + page.ps.name + "…"
        detail: !page.ps ? "" : page.blocked !== "" ? page.blocked
              : page.ps.notesState === "ok" ? "New ones come into the Core as they arrive, like any app's, and wait here until you or the phone dismiss them."
              : ""
        verb: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected && page.ps.feature("notifications") === "off" ? "Turn on notifications" : "")
            : page.ps.notesState === "failed" ? "Look again" : ""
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
