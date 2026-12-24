// One capture in the library: its small picture, cropped to the tile, and a video's length over its corner.
// Selected, an outline of the accent sits around it; the outline changes at once (the arrow keys move it many
// times in a row, and nothing moves for a key pressed often). A press gives, as every press in Takumi does.
import QtQuick
import "../Look/Local.js" as Local
import "../Look"
import "../Parts"

Item {
    id: tile
    required property string path
    required property string kind
    required property string thumb
    required property real seconds
    property var library
    readonly property bool selected: library && library.selected === path
    signal chosen()
    signal opened()
    signal revealed(Item item)

    function revealSelection() { if (selected) revealed(tile); }
    onSelectedChanged: if (selected) Qt.callLater(revealSelection)
    Component.onCompleted: if (selected) Qt.callLater(revealSelection)
    Accessible.role: Accessible.Button
    Accessible.name: (library ? library.kindWord(library.byPath[path]) : "") + ". " + path.split("/").pop()

    Rectangle {
        // Paint above the corner mask, which otherwise cuts through the ring on the software renderer.
        z: 1
        anchors.fill: parent
        anchors.margins: -(Sizes.ring + Style.stepHair)
        radius: Sizes.tileRadius + Sizes.ring + Style.stepHair
        color: "transparent"
        border.width: Sizes.ring
        border.color: tile.selected ? Theme.accent : hit.containsMouse ? Theme.tint(Style.lineHair * 2) : "transparent"
    }

    Item {
        id: body
        anchors.fill: parent
        scale: hit.pressed ? Style.press : 1
        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        clip: true

        Rectangle { anchors.fill: parent; color: Theme.tint(Style.fillField) }
        Mark {
            anchors.centerIn: parent
            visible: pic.status !== Image.Ready
            glyph: tile.kind === "shot" ? "picture" : "video"
            size: Style.icon
            color: Theme.tint(Style.textFaint)
        }
        Image {
            id: pic
            anchors.fill: parent
            source: tile.thumb ? Local.fileUrl(tile.thumb) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
        }
        // A video's length, in tabular figures, on a dark wash so it reads over any picture.
        Rectangle {
            visible: tile.kind !== "shot" && tile.seconds >= 0
            anchors { right: parent.right; bottom: parent.bottom; margins: Style.stepSnug }
            height: Sizes.chip
            width: length.implicitWidth + Style.stepGroup + (tile.kind === "camera" ? Style.iconSmall + Style.stepTight : 0)
            radius: height / 2
            color: Qt.rgba(0, 0, 0, Sizes.scrimChip)
            Row {
                anchors.centerIn: parent
                spacing: Style.stepTight
                Mark { visible: tile.kind === "camera"; anchors.verticalCenter: parent.verticalCenter; glyph: "person"; size: Style.iconSmall; color: "white" }
                Label {
                    id: length
                    anchors.verticalCenter: parent.verticalCenter
                    text: tile.library ? tile.library.clock(tile.seconds) : ""
                    color: "white"
                    font.pixelSize: Style.micro
                }
            }
        }
        // The corners: the window's ground drawn round the picture, so it is rounded without a GPU mask.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Sizes.tileRadius
            radius: Sizes.tileRadius * 2
            color: "transparent"
            border.width: Sizes.tileRadius
            border.color: Theme.background
        }
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.chosen()
        onDoubleClicked: tile.opened()
    }
}
