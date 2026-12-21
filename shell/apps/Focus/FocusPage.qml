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
        if (store) store.forget();
        if (mode === "none") { editing = false; start.reset(); }
        if (mode === "ended") ending.reset();
        Qt.callLater(page.takeKeys);
    }

    // The outgoing page can still be visible as it fades. Only the current
    // page handles input, including while the transition is in progress.
    function takeKeys() {
        if (!ready) return;
        if (mode === "none" && !editing) start.take();
        else if (mode === "ended") ending.take();
        else if (sessionView.enabled) sessionView.forceActiveFocus();
    }
    onReadyChanged: Qt.callLater(page.takeKeys)
    // A failure belongs to the page it happened on: a new page starts without it.
    onEditingChanged: { if (store) store.forget(); Qt.callLater(page.takeKeys); }
    Component.onCompleted: Qt.callLater(page.takeKeys)
    Keys.onPressed: event => {
        if (!sessionView.enabled || event.modifiers !== Qt.ControlModifier || event.key !== Qt.Key_P) return;
        event.accepted = true;
        if (event.isAutoRepeat || store.busy !== "" || store.session.quiet) return;
        if (mode === "paused") store.resume(); else store.pause();
    }

    StartPage {
        id: start
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        enabled: page.ready && page.mode === "none" && !page.editing
        opacity: enabled ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        onEditKind: k => { page.editing = true; editor.open(k); }
    }
    KindEditor {
        id: editor
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        focus: page.editing
        enabled: page.ready && page.mode === "none" && page.editing
        opacity: enabled ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        onClosed: page.editing = false
    }
    SessionView {
        id: sessionView
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        enabled: page.ready && (page.mode === "running" || page.mode === "paused")
        opacity: enabled ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
    }
    EndPage {
        id: ending
        anchors.fill: parent
        store: page.store
        visible: opacity > 0
        enabled: page.ready && page.mode === "ended"
        opacity: enabled ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
    }

    // The first reading failed: say so in place of a blank page, with the reason and Try again.
    ReadFailed {
        anchors.centerIn: parent
        z: 3
        visible: !!page.store && !page.store.loaded && page.store.readFailed
        title: Words.tr("Could not read your focus")
        why: page.store ? page.store.readWhy : ""
        onRetry: page.store.readState()
    }
}
