// A recent sketch: its picture on its paper, and when it was last changed. The one open now has the accent's ring.
import QtQuick
import "../Look"
import "../Parts"
import "Ink.js" as Ink

Pressable {
    id: thumb
    property string png: ""
    property string words: ""
    property bool current: false
    width: Sizes.thumbWidth
    height: Sizes.thumbHeight + Style.space(22)
    radius: Sizes.thumbRadius
    accessibleName: Words.tr("Open the sketch from {when}", { when: words })
    keyboard: true
    color: "transparent"

    Rectangle {
        id: paper
        width: parent.width; height: Sizes.thumbHeight
        radius: Sizes.thumbRadius
        color: Theme.codePaper
        border.width: thumb.current ? Sizes.ring : Style.hairline
        border.color: thumb.current ? Theme.accent : thumb.hovered ? Theme.tint(Style.lineHair * 3) : Theme.tint(Style.lineHair)
        Image {
            anchors.fill: parent
            anchors.margins: Style.stepSnug
            source: thumb.png ? Ink.fileUrl(thumb.png) : ""
            sourceSize.width: Sizes.thumbWidth * 2
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
            smooth: true
            mipmap: true
        }
    }
    Label {
        anchors { left: parent.left; right: parent.right; top: paper.bottom; topMargin: Style.stepTight }
        horizontalAlignment: Text.AlignHCenter
        text: thumb.words
        dim: Style.textDim
        font.pixelSize: Style.caption
    }
}
