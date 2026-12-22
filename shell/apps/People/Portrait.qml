// A person's face: their photo in a circle, filling it, or, with no photo and until one has loaded, the first
// letters of their name on a quiet ground: grey, since whoever they are, a face is not what to look at first. Small
// in the list, large on their page. The picture is the file takumi people list names (photo), read at twice the
// circle's size and no larger, and read again when photoAt changes: that is when the file was replaced.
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
        visible: !face.shown
        color: Theme.tint(Style.fillTileOn)
        Label {
            anchors.centerIn: parent
            text: Find.initials(face.who)
            font.pixelSize: face.large ? Style.heading : Style.micro
            font.weight: Font.DemiBold
            dim: Style.textDim
            elide: Text.ElideNone
        }
    }
    // The photo fills the circle (Parts/Picture.qml cuts it with a shader). Without a GPU that cut is square, so
    // there the picture is hidden and a canvas draws it: the largest square from its middle, inside a round cut.
    Picture {
        id: picture
        anchors.fill: parent
        visible: shaded
        radius: width / 2
        source: Find.fileUrl(face.photo, face.photoAt)
        sharp: 2
        onStatusChanged: round.requestPaint()
    }
    Canvas {
        id: round
        anchors.fill: parent
        visible: face.shown && !picture.shaded
        onVisibleChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (!visible) return;
            const from = picture.image, w = from.implicitWidth, h = from.implicitHeight, side = Math.min(w, h);
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, Math.PI * 2);
            ctx.closePath();
            ctx.clip();
            ctx.drawImage(from, (w - side) / 2, (h - side) / 2, side, side, 0, 0, width, height);
        }
    }
}
