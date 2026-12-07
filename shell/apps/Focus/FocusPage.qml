// The window's one page at a time: Start, the session, What did you get done?, or a kind being made. Changing
// page is a short fade (which Reduce Motion keeps): one thing changes, nothing slides.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null                 // FocusModel
    property bool editing: false
    readonly property string mode: store ? store.mode : "none"
    readonly property bool ready: store !== null && store.loaded

    onModeChanged: {
        if (mode === "none") { editing = false; start.reset(); }
        if (mode === "ended") ending.reset();
    }

    StartPage {
        id: start
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        opacity: page.ready && page.mode === "none" && !page.editing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        onEditKind: k => { editor.open(k); page.editing = true; }
    }
    KindEditor {
        id: editor
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        focus: page.editing
        opacity: page.ready && page.mode === "none" && page.editing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        onClosed: page.editing = false
    }
    SessionView {
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        opacity: page.ready && (page.mode === "running" || page.mode === "paused") ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
    }
    EndPage {
        id: ending
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        opacity: page.ready && page.mode === "ended" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
    }
}
