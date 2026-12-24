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
    readonly property string folder: model.folder
    readonly property string visibleNames: dialog.visibleItems.map(i => i.name).join("|")
    readonly property string markedNames: dialog.marked.map(i => i.name).join("|")
    readonly property string acceptText: dialog.children.length ? acceptLabel() : ""
    function acceptLabel() {
        const find = item => { if (item.text !== undefined && item.primary) return item.text;
                               for (const c of item.children) { const t = find(c); if (t) return t; } return ""; };
        return find(dialog);
    }
    function several() {
        response = "";
        model.clearSelection();
        dialog.heading = "Offer files";
        dialog.mode = "open";
        dialog.multiple = true;
        dialog.formats = [];
        model.heard({folder: "/Pictures", name: "Pictures", parent: "/", writable: true, disk: null,
            items: ["Trips", "a.png", "b.pdf", "c.mp4"].map((n, i) => ({name: n, kind: ["folder","picture","doc","video"][i], size: 1000 * i}))});
    }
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
