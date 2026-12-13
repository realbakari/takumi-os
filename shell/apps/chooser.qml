// One process per portal request. The broker supplies a private response path.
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
        title: "Choose in Files"
        preferredWidth: Style.space(770)
        preferredHeight: Style.space(530)
        minimumSize: Qt.size(Style.space(360), Style.space(330))
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        AppSurface {}
        Chooser {
            anchors.fill: parent
            store: browser
            mode: Quickshell.env("TAKUMI_CHOOSER_MODE")
            heading: Quickshell.env("TAKUMI_CHOOSER_TITLE")
            caller: Quickshell.env("TAKUMI_CHOOSER_APP")
            filename: Quickshell.env("TAKUMI_CHOOSER_NAME")
            formats: JSON.parse(Quickshell.env("TAKUMI_CHOOSER_FILTERS") || "[]")
            formatIndex: Number(Quickshell.env("TAKUMI_CHOOSER_FILTER") || "0")
            onCancelled: Qt.quit()
            onAccepted: answer => { response.setText(JSON.stringify(answer)); Qt.quit(); }
        }
    }
}
