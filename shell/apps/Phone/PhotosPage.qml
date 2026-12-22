// Photos: the phone's camera, newest first, opened through KDE Connect. Pick photos and videos (a press, or Space
// on the one the arrows are on), then Copy to Pictures: they go into Pictures › <the phone>, and a name already there
// gets " (2)", so a copy never replaces anything. Sixty at a time, then Show more.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null
    readonly property string blocked: ps ? ps.why("photos") : ""
    readonly property bool ready: !!ps && blocked === "" && ps.photosState === "ok" && ps.photos.length > 0
    readonly property var visiblePhotos: ps ? ps.photos.slice(0, ps.shown) : []
    property int at: 0
    property bool keyed: false             // the arrows have been used: the photo they are on is outlined

    function key(event) {
        if (!ready) return false;
        const n = visiblePhotos.length, cols = grid.columns;
        let to = at;
        if (event.key === Qt.Key_Right) to = at + 1;
        else if (event.key === Qt.Key_Left) to = at - 1;
        else if (event.key === Qt.Key_Down) to = at + cols;
        else if (event.key === Qt.Key_Up) to = at - cols;
        else if (event.key === Qt.Key_Space) { if (!event.isAutoRepeat) ps.pick(visiblePhotos[at].path); return true; }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (!event.isAutoRepeat && ps.pickedCount) ps.copyPicked(); return true; }
        else return false;
        keyed = true;
        at = Math.max(0, Math.min(n - 1, to));
        photoFollow.row(at);
        return true;
    }

    PageHead {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Sizes.pad; rightMargin: Sizes.pad; topMargin: Style.stepBlock }
        ps: page.ps
        note: !page.ready ? "" : page.ps.pickedCount > 0 ? Words.tr("{n} picked of {total}", { n: page.ps.pickedCount, total: page.ps.photos.length })
            : Words.n(page.ps.photos.length, "{n} in the camera", "{n} in the camera")
        Button {
            visible: page.ready && page.ps.pickedCount > 0
            primary: true
            glyph: "down"
            text: Words.tr("Copy to Pictures")
            onClicked: page.ps.copyPicked()
        }
    }

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        visible: !page.ready
        glyph: "picture"
        title: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected ? Words.tr("Its photos are not shared here") : Words.tr("{name} is not connected", { name: page.ps.name }))
             : page.ps.photosState === "sshfs" ? Words.tr("Photos need one more tool")
             : page.ps.photosState === "failed" ? Words.tr("{name} did not open its camera", { name: page.ps.name })
             : page.ps.photosState === "ok" ? Words.tr("No photos in {name}'s camera yet", { name: page.ps.name })
             : Words.tr("Opening {name}'s camera…", { name: page.ps.name })
        detail: !page.ps ? "" : page.blocked !== "" ? page.blocked
              : page.ps.photosState === "sshfs" ? Words.tr("To browse photos on your phone, install sshfs. The Core will ask for your password.")
              : page.ps.photosState === "failed" ? page.ps.photosWhy
              : page.ps.photosState === "ok" ? Words.tr("Photos and videos the phone takes show here, newest first.")
              : Words.tr("The phone opens its folders to this computer over your Wi-Fi. It can take a few seconds.")
        verb: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected && page.ps.feature("photos") === "off" ? Words.tr("Turn on photos") : "")
            : page.ps.photosState === "sshfs" ? Words.tr("Install sshfs")
            : page.ps.photosState === "failed" || page.ps.photosState === "ok" ? Words.tr("Look again") : ""
        verbGlyph: page.blocked !== "" ? "toggle" : page.ps && page.ps.photosState === "sshfs" ? "down" : "restart"
        onAct: {
            if (page.blocked !== "") page.ps.turnOn("photos");
            else if (page.ps.photosState === "sshfs") page.setupWanted();
            else page.ps.loadPhotos();
        }
    }
    signal setupWanted()

    GridView {
        id: grid
        visible: page.ready
        // The pictures stand on the window's margin: half the gap between two is a cell's own.
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom }
        anchors { leftMargin: Sizes.pad - Style.stepTight; rightMargin: Sizes.pad - Style.stepTight; topMargin: Style.stepTight }
        bottomMargin: Style.stepRegion
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Follow { id: photoFollow; view: grid }
        Fades { view: grid }
        readonly property int columns: Math.max(1, Math.floor(width / (Sizes.tileMin + Style.stepItem)))
        cellWidth: Math.floor(width / columns)
        cellHeight: cellWidth
        cacheBuffer: cellHeight * 2
        model: page.visiblePhotos
        delegate: Item {
            required property var modelData
            required property int index
            width: grid.cellWidth
            height: grid.cellHeight
            PhotoTile {
                anchors.fill: parent
                anchors.margins: Style.stepTight
                photo: modelData
                picked: !!page.ps.picked[modelData.path]
                current: index === page.at && page.keyed
                onClicked: { page.at = index; page.ps.pick(modelData.path); }
            }
        }
        footer: Item {
            width: grid.width
            height: page.ps && page.ps.photos.length > page.ps.shown ? Sizes.buttonBig + Style.stepRegion : 0
            Button {
                anchors.centerIn: parent
                visible: parent.height > 0
                text: Words.tr("Show {n} more", { n: Math.min(Sizes.pageSize, page.ps ? page.ps.photos.length - page.ps.shown : 0) })
                onClicked: page.ps.shown += Sizes.pageSize
            }
        }
    }
}
