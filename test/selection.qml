// Loaded with the real controls and an inert Quickshell service boundary by selection.py.
import QtQuick
import "Look/Local.js" as Local
import "Look"
import "Core"
import "Sky"
import "Files"

Rectangle {
    id: root
    width: 600; height: 360
    color: "#ff00ff"   // exposed only when the Sky drops a frame
    property string preview: ""
    property int previews: 0
    property int mode: 0
    property bool panelOpen: false
    property int reads: 0
    function expireReading() { refresh.lastRead = Date.now() - 16000; }
    PanelRefresh { id: refresh; active: root.panelOpen; onRequested: root.reads++ }
    property int appIndex: apps.currentIndex
    property int icons: Theme.iconRevision
    property bool rendering: Theme.peek.running
    property string wallpaper: Theme.previewWallpaper
    property string phase: Theme.phase
    property string iconFile: ""
    function large() { Style.fontBase = 17; Style.reduceMotion = true; }
    function selectPhoto(path) {
        Theme.previewing = "test";
        Theme.previewWallpaper = path;
        Theme.revision++;
    }
    function request(name) { Theme.preview(name); return Theme.peekSerial; }
    function finish(serial, path) {
        Theme.peek.stdout.text = serial + "\n__TAKUMI_WP__=" + path + "\n[palette]\naccent = \"#336699\"";
        Theme.peek.stdout.streamFinished();
    }
    function fitted(serial, path) {
        Theme.peek.running = false;
        Theme.peek.stdout.text = serial + "\n__TAKUMI_WP__=" + path
            + "\n[look]\nname = \"fitted\"\nphase = \"day\"\naccent = \"#4488aa\"\ntext_faint = \"0.7\"";
        Theme.peek.stdout.streamFinished();
    }
    function phasePreview() { Theme.previewPhase("night"); return Theme.peekSerial; }
    function leavePhase() { Theme.endPhasePreview(); return Theme.peekSerial; }
    function filter() { gallery.themes = [{id:"theme:filtered",title:"Filtered"}]; }
    function appearance() {
        gallery.width = 370;
        gallery.themes = ["other", Theme.name, "test"].map(t => ({
            id: "theme:" + t, title: "Theme " + t, swatch: ["#101010", "#222222", "#ee33aa", "#cccccc"]
        }));
    }
    property int themeIndex: gallery.currentIndex
    property int themeColumns: gallery.columns
    function highlighted() {
        const card = gallery.currentItem;
        return card && card.y >= gallery.contentY - 1
            && card.y + card.height <= gallery.contentY + gallery.height + 1;
    }
    // Drive the startup probe through its real output and exit handlers.
    // Theme previews take a separate path and can work with a broken probe.
    function probeWallpaper(path) {
        for (const process of canvas.data) {
            if (!process.command || process.command[4] !== canvas.wallpaperPath) continue;
            process.started();
            if (path) process.stdout.read(path);
            process.running = false;
            process.exited(0);
            return true;
        }
        return false;
    }
    SkyCanvas {
        id: canvas
        anchors.fill: parent
        visible: root.mode === 0
    }
    ThemeGrid {
        id: gallery
        visible: root.mode === 1
        width: parent.width; height: cellHeight * 2
        themes: Array.from({length: 24}, (_, i) => ({ id: "theme:t" + i, title: "Theme " + i }))
        onPreviewRequested: slug => { root.preview = slug; root.previews++; }
    }
    AppGrid {
        id: apps
        visible: root.mode === 2
        onPointed: i => currentIndex = i
        width: parent.width; height: cellHeight * 3
        currentIndex: 0
        apps: Array.from({length: 53}, (_, i) => ({
            title: i === 3 ? "Conference room presentation tools" : "App " + i, icon: root.iconFile
        }))
    }
    property string saved: ""
    function usePhoto() { bar.save(false); }
    function removePhoto() { bar.save(true); }
    PhotoBar {
        id: bar
        width: Style.space(340)
        visible: root.mode === 3
        model: QtObject {
            property bool inTrash: false
            property int chosenCount: 1
            property var chosenItems: [{kind:"picture", name:"sky.png"}]
            function pathOf(item) { return root.iconFile; }
            function url(path) { return Local.fileUrl(path); }
            function words(text) {}
            function run(argv, done) { root.saved = argv[3]; done([], 0, ""); }
        }
    }
    Keys.onPressed: event => {
        const grid = mode === 1 ? gallery : apps;
        switch (event.key) {
        case Qt.Key_Left: grid.moveCurrentIndexLeft(); break;
        case Qt.Key_Right: grid.moveCurrentIndexRight(); break;
        case Qt.Key_Down: grid.moveCurrentIndexDown(); break;
        case Qt.Key_PageDown: grid.page(1); break;
        case Qt.Key_PageUp: grid.page(-1); break;
        }
    }
}
