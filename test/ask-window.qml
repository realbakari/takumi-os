// Use the production transcript parser, approval protocol and controls without a backend.
import QtQuick
import "Look"
import "Ask"
import "Shared"

AppWindow {
    id: frame
    preferredWidth: 1366
    preferredHeight: 768
    color: Theme.background
    toolbar: Header {
        subject: askPage.subject
        waitingForReply: !!session.question
        page: preferences.visible ? "preferences" : "ask"
        onPick: p => { preferences.visible = p === "preferences"; if (!preferences.visible) askPage.focusField(); }
    }
    readonly property bool inPreferences: preferences.visible
    readonly property int measure: askPage.measure
    readonly property bool reduced: Style.reduceMotion
    function systemMotion(reduce) { Style.apply("reduce_motion = " + reduce); }
    AskPreferences {
        id: preferences
        talk: session
        location: Qt.resolvedUrl("test-ask.ini")
        anchors.fill: parent
        visible: false
        onDismiss: { visible = false; askPage.focusField(); }
    }
    readonly property bool historyOpen: askPage.historyOpen
    readonly property string selectedId: askPage.selectedId
    function searchHistory() { askPage.searchHistory(); }
    function deleted(rid: string) { book.deleted(rid); }
    property string destination: ""
    readonly property bool waiting: session.question !== null
    readonly property bool declined: session.declined
    function load(records, manifest, pixels) {
        Style.fontBase = pixels;
        book.manifest = JSON.parse(manifest);
        book.lastText = records;
        book.parse();
        if (askPage.visible) askPage.focusField();
    }
    function approval() {
        session.start(["mock"], {kind: "ask", request: "Remove KDE Connect", at: new Date().toISOString()});
        session.heard("step " + JSON.stringify({n: 1, state: "waiting", risk: 2,
            line: "takumi app remove kdeconnect", summary: "Remove an app"}), session.generation);
        session.heard("decide Remove this app?", session.generation);
    }

    AskState { id: book; engine: "claude"; watching: true }
    Talk { id: session }
    Ear { id: mic }
    readonly property string recording: mic.mode
    readonly property string queued: mic.pending
    function missingSpeechModel() {
        mic.problem = "Talking needs dictation’s speech model on this computer first.";
        mic.needsSetup = true;
    }
    AskPage {
        id: askPage
        maximumMeasure: preferences.measure
        visible: !preferences.visible
        anchors.fill: parent
        talk: session
        ear: mic
        store: book
        onAct: (argv, words) => frame.destination = argv.join(" ")
        onOpenRoutines: frame.destination = "routines"
        onOpenModels: frame.destination = "models"
    }
}
