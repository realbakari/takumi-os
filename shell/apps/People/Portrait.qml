// A person's face: their photo in a circle, filling it, or, with no photo and until one has loaded, the first
// letters of their name on a wash of the accent. Small in the list, large on their page. The picture is the file
// takumi people list names (photo), read at twice the circle's size and no larger, and read again when photoAt
// changes: that is when the file was replaced.
import QtQuick
import "../Look"
import "../Parts"
import "Find.js" as Find

Item {
    id: face
    property string who: ""                  // their name, for the letters
    property string photo: ""                // the picture's whole path, or ""
    property string photoAt: ""              // changes when the picture does
    property bool large: false
    readonly property int size: large ? Sizes.faceLarge : Sizes.face
    readonly property bool shown: picture.status === Image.Ready
    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.accentTint(Style.fillTileOn)
        Label {
            anchors.centerIn: parent
            visible: !face.shown
            text: Find.initials(face.who)
            font.pixelSize: face.large ? Style.heading : Style.caption
            font.weight: Font.DemiBold
            color: Theme.accent
            elide: Text.ElideNone
        }
    }
    // The picture itself is read here and never shown: the canvas below draws it, cut round.
    Image {
        id: picture
        visible: false
        source: Find.fileUrl(face.photo, face.photoAt)
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(face.size * 2, face.size * 2)
        asynchronous: true
        onStatusChanged: round.requestPaint()
    }
    // The photo fills the circle: the largest square from its middle, drawn inside a round cut. A canvas does
    // this the same with a GPU and without one.
    Canvas {
        id: round
        anchors.fill: parent
        visible: face.shown
        antialiasing: true
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (picture.status !== Image.Ready) return;
            const w = picture.implicitWidth, h = picture.implicitHeight, side = Math.min(w, h);
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, Math.PI * 2);
            ctx.closePath();
            ctx.clip();
            ctx.drawImage(picture, (w - side) / 2, (h - side) / 2, side, side, 0, 0, width, height);
        }
    }
}
