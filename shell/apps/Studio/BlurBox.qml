// A part of the picture to hide. On, it shows the picture as it will be saved there (the hidden look, from
// takumi studio blur preview) inside an outline of the accent; off, a quiet outline and the picture as it is.
// A press turns it on or off.
import QtQuick
import "../Look/Local.js" as Local
import "../Look"

Item {
    id: box
    required property int index
    required property real rx
    required property real ry
    required property real rw
    required property real rh
    required property bool hiding
    property real k: 1                 // screen pixels per picture pixel
    property real ox: 0                // where the picture starts on screen
    property real oy: 0
    property real pw: 0                // the picture's size on screen
    property real ph: 0
    property string hidden: ""         // the hidden look, the picture's size
    property bool hot: false           // its row in the list is under the pointer
    signal toggled()
    signal hovered(bool inside)

    x: ox + rx * k
    y: oy + ry * k
    width: Math.max(1, rw * k)
    height: Math.max(1, rh * k)

    Item {
        anchors.fill: parent
        clip: true
        visible: box.hiding
        Image {
            visible: box.hidden !== ""
            x: -box.rx * box.k
            y: -box.ry * box.k
            width: box.pw
            height: box.ph
            source: box.hidden ? Local.fileUrl(box.hidden) : ""
            fillMode: Image.Stretch
            asynchronous: true
            cache: true
            smooth: true
        }
        // Without the hidden look (no ImageMagick), the part is still shown as covered.
        Rectangle { anchors.fill: parent; visible: box.hidden === ""; color: Theme.withAlpha(Theme.surface, 0.92) }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Sizes.boxLine
        radius: Style.stepTight
        color: box.hot || area.containsMouse ? Theme.accentTint(Style.fillSelected) : "transparent"
        border.width: box.hiding ? Sizes.boxLine : Style.hairline
        border.color: box.hiding ? Theme.accent : Theme.withAlpha(Theme.foreground, Sizes.offLine)
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -Sizes.boxLine
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: box.toggled()
        onContainsMouseChanged: box.hovered(containsMouse)
    }
}
