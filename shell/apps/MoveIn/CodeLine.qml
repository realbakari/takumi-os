// A line to type on the old computer, in the code face, with Copy at its end (it is long; nobody should
// retype it). Copied, it says so in place of the word.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Rectangle {
    id: box
    property string line: ""
    property bool copied: false
    width: parent ? parent.width : implicitWidth
    height: code.implicitHeight + Style.stepBlock * 2
    radius: Style.rowRadius
    color: Theme.tint(Style.fillField)
    border.width: 1
    border.color: Theme.tint(Style.lineHair)
    onLineChanged: copied = false
    Text {
        id: code
        anchors.left: parent.left
        anchors.leftMargin: Style.stepBlock
        anchors.right: copy.left
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        text: box.line
        textFormat: Text.PlainText
        wrapMode: Text.WrapAnywhere
        color: Theme.foreground
        font.family: Style.monoFamily
        font.pixelSize: Style.caption
        lineHeight: 1.2
    }
    Button {
        id: copy
        anchors.right: parent.right
        anchors.rightMargin: Style.stepTight
        anchors.verticalCenter: parent.verticalCenter
        small: true
        text: box.copied ? Words.tr("Copied") : Words.tr("Copy")
        onClicked: { Quickshell.execDetached(["wl-copy", box.line]); box.copied = true; }
    }
}
