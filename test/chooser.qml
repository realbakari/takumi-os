import QtQuick
import "Look"
import "Files"

Rectangle {
    id: fixture
    width: 770
    height: 480
    color: Theme.background
    property string response: ""
    readonly property bool confirming: dialog.confirming
    readonly property int selectedFormat: dialog.formatIndex
    readonly property bool valid: dialog.valid
    readonly property string visibleNames: dialog.visibleItems.map(i => i.name).join("|")
    function upload(snapshot) {
        response = "";
        dialog.heading = "Choose a file";
        dialog.mode = "open";
        dialog.formats = ["Images", "Documents", "All files"];
        dialog.formatIndex = 1;
        model.heard(JSON.parse(snapshot));
    }
    function narrow() {
        width = 480;
        height = 440;
        Style.fontBase = 17;
        Theme.background = "#faf9f7";
        Theme.surface = "#fffdfb";
        Theme.foreground = "#252322";
        Theme.accent = "#1f65ba";
    }
    FilesModel { id: model }
    Chooser {
        id: dialog
        anchors.fill: parent
        store: model
        heading: "Save download"
        caller: "Browser"
        filename: "Winter · profile.jpg"
        formats: ["Image (JPEG)", "All files"]
        onAccepted: answer => fixture.response = JSON.stringify(answer)
        onCancelled: fixture.response = "cancel"
    }
    Component.onCompleted: {
        model.places = { places: ["Home", "Desktop", "Documents", "Downloads", "Music", "Pictures"].map(n =>
                            ({name: n, path: "/" + n, kind: n.toLowerCase()})) };
        model.heard({folder: "/Downloads", name: "Downloads", parent: "/", writable: true, disk: null,
            items: ["Recordings", "Summer.png", "Winter · profile.jpg", "Letters.pdf", "The harbour.mp4"].map((n, i) =>
                   ({name: n, kind: ["folder","picture","picture","doc","video"][i], size: 123456 * i}))});
    }
}
