// A photo or video in the phone's camera: its picture, read small from the phone as it scrolls into view (a name
// while it comes, or for a kind Qt cannot draw, such as HEIC); a press picks it to copy, and a picked one has the
// accent's outline and a check.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: tile
    property var photo: ({})
    property bool picked: false
    property bool current: false
    radius: Sizes.tileRadius
    color: Theme.tint(Style.fillField)
    accessibleName: photo.video ? (picked ? Words.tr("Video {name}, picked", { name: photo.name || "" }) : Words.tr("Video {name}", { name: photo.name || "" })) : (picked ? Words.tr("Photo {name}, picked", { name: photo.name || "" }) : Words.tr("Photo {name}", { name: photo.name || "" }))

    Image {
        id: picture
        anchors.fill: parent
        anchors.margins: tile.picked ? Sizes.ring + Style.stepHair : 0
        source: tile.photo.video || !tile.photo.path ? "" : "file://" + encodeURI(tile.photo.path)
        sourceSize.width: Sizes.tileMin * 2
        sourceSize.height: Sizes.tileMin * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.fade } }
    }
    Column {
        anchors.centerIn: parent
        width: parent.width - Style.stepBlock
        spacing: Style.stepTight
        visible: picture.status !== Image.Ready
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: tile.photo.video ? "video" : "picture"
            size: Style.icon
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: tile.photo.name || ""
            dim: Style.textFaint
            font.pixelSize: Style.caption
            elide: Text.ElideMiddle
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: tile.radius
        color: "transparent"
        border.width: tile.picked || tile.current ? Sizes.ring : 0
        border.color: tile.picked ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textFaint)
    }
    Rectangle {
        visible: tile.picked
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.stepItem
        width: Style.space(22); height: width; radius: width / 2
        color: Theme.accent
        Icon { anchors.centerIn: parent; name: "check"; size: Style.iconSmall; color: Theme.background }
    }
    Rectangle {
        visible: !!tile.photo.video && picture.status === Image.Ready
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: Style.stepItem
        width: Style.space(22); height: width; radius: width / 2
        color: Theme.withAlpha(Theme.background, 0.6)
        Icon { anchors.centerIn: parent; name: "play"; size: Style.iconSmall }
    }
}
