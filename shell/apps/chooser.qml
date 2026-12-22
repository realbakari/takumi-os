//@ pragma NativeTextRendering
// One process per request: from the portal (default/files/chooser.py) or a command (takumi files choose).
// Whoever starts it supplies a private response path.
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Files"

ShellRoot {
    FilesModel { id: browser }
    FileView {
        id: response
        path: Quickshell.env("TAKUMI_CHOOSER_RESULT")
        preload: false
        blockWrites: true
        printErrors: false
    }
    AppWindow {
        title: "Choose in Files"  // words: niri's rule for it and the Core know the window by this title
        preferredWidth: Style.space(770)
        preferredHeight: Style.space(530)
        minimumSize: Qt.size(Style.space(360), Style.space(330))
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        heading: chooser.heading || chooser.verb
        // Who asks, as a phrase beside the heading: "Save download  for Firefox".
        sentence: chooser.caller !== "" ? Words.tr("for {app}", { app: chooser.caller }) : ""
        Chooser {
            id: chooser
            anchors.fill: parent
            store: browser
            mode: Quickshell.env("TAKUMI_CHOOSER_MODE")
            heading: Quickshell.env("TAKUMI_CHOOSER_TITLE")
            caller: Quickshell.env("TAKUMI_CHOOSER_APP")
            filename: Quickshell.env("TAKUMI_CHOOSER_NAME")
            formats: JSON.parse(Quickshell.env("TAKUMI_CHOOSER_FILTERS") || "[]")
            formatIndex: Number(Quickshell.env("TAKUMI_CHOOSER_FILTER") || "0")
            multiple: Quickshell.env("TAKUMI_CHOOSER_MULTIPLE") === "1"
            onCancelled: Qt.quit()
            onAccepted: answer => { response.setText(JSON.stringify(answer)); Qt.quit(); }
        }
    }
}
