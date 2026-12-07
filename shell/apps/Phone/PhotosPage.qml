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
        else if (event.key === Qt.Key_Space) { ps.pick(visiblePhotos[at].path); return true; }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (ps.pickedCount) ps.copyPicked(); return true; }
        else return false;
        keyed = true;
        at = Math.max(0, Math.min(n - 1, to));
        grid.positionViewAtIndex(at, GridView.Contain);
        return true;
    }

    PageHead {
        id: head
        anchors.left: parent.left
        anchors.right: copyButton.visible ? copyButton.left : parent.right
        anchors.rightMargin: Style.stepBlock
        anchors.top: parent.top
        title: "Photos"
        note: !page.ready ? "" : page.ps.pickedCount > 0 ? page.ps.pickedCount + " picked of " + page.ps.photos.length
            : page.ps.photos.length + " in the camera"
    }
    Button {
        id: copyButton
        anchors.right: parent.right
        anchors.verticalCenter: head.verticalCenter
        visible: page.ready && page.ps.pickedCount > 0
        primary: true
        glyph: "down"
        text: "Copy to Pictures"
        onClicked: page.ps.copyPicked()
    }

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        visible: !page.ready
        glyph: "picture"
        title: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected ? "Its photos are not shared here" : page.ps.name + " is not connected")
             : page.ps.photosState === "sshfs" ? "Photos need one more tool"
             : page.ps.photosState === "failed" ? page.ps.name + " did not open its camera"
             : page.ps.photosState === "ok" ? "No photos in " + page.ps.name + "'s camera yet"
             : "Opening " + page.ps.name + "'s camera…"
        detail: !page.ps ? "" : page.blocked !== "" ? page.blocked
              : page.ps.photosState === "sshfs" ? "KDE Connect opens a phone's folders with sshfs, from Arch's packages. Installing it asks for your password in the Core."
              : page.ps.photosState === "failed" ? page.ps.photosWhy
              : page.ps.photosState === "ok" ? "Photos and videos the phone takes show here, newest first."
              : "The phone opens its folders to this computer over your Wi-Fi. It can take a few seconds."
        verb: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected && page.ps.feature("photos") === "off" ? "Turn on photos" : "")
            : page.ps.photosState === "sshfs" ? "Install sshfs"
            : page.ps.photosState === "failed" || page.ps.photosState === "ok" ? "Look again" : ""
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
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.topMargin: Style.stepGroup
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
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
                text: "Show " + Math.min(Sizes.pageSize, page.ps ? page.ps.photos.length - page.ps.shown : 0) + " more"
                onClicked: page.ps.shown += Sizes.pageSize
            }
        }
    }
}
