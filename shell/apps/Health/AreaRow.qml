// A part of the computer: its drawing (Vessel.qml), a line from the drawing to its name, and its state in a few
// words on the right ("91% health", "38 GB free"). Grey says it is fine; a small amber dot before the words says it
// waits on you, a red one that something failed, and the words and the drawing take the same colour. The selected
// part has the accent's rail and the current row's wash; choosing another with the keys moves them at once (no
// tint fades in), since nothing should glide for a key pressed often. The pointer's press still gives.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: row
    property var area: null
    property bool selected: false
    property int drawn: Sizes.vessel      // how wide the drawing is: the window says
    property int reach: Sizes.tie         // and how long the line from it to the name
    signal clicked()
    readonly property string status: area ? area.status : "none"
    readonly property color tone: status === "failed" ? Theme.danger : status === "waits" ? Theme.waiting : Theme.foreground
    height: Sizes.row     // the window makes it taller when it has the room
    radius: Style.rowRadius
    color: hit.pressed ? Theme.tint(Style.fillPressed) : selected ? Theme.tint(Style.fillCurrent) : hit.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
    scale: hit.pressed ? Style.press : 1
    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    Accessible.role: Accessible.Button
    Accessible.name: area ? Words.tr(area.title) + ", " + area.word + (status === "waits" ? ", " + Words.tr("needs you") : status === "failed" ? ", " + Words.tr("failed") : "") : ""
    Accessible.onPressAction: row.clicked()

    Rectangle {
        visible: row.selected
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: Sizes.rail; height: parent.height - Style.stepGroup * 2
        radius: width / 2
        color: Theme.accent
    }
    Vessel {
        id: drawing
        visible: row.drawn > 0
        anchors { left: parent.left; leftMargin: Sizes.inset; top: parent.top }
        width: row.drawn
        tall: row.height
        area: row.area
        chosen: row.selected
    }
    Rectangle {
        id: tie
        visible: row.drawn > 0
        x: Sizes.inset + row.drawn + Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        width: row.reach; height: Style.hairline
        color: row.status === "waits" || row.status === "failed" ? row.tone : Theme.tint(row.selected ? Sizes.caseInk : Style.lineHair)
    }
    Label {
        anchors { left: row.drawn > 0 ? tie.right : parent.left; leftMargin: Style.stepItem; right: dotMark.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        text: row.area ? Words.tr(row.area.title) : ""
        font.pixelSize: Style.body
        font.weight: row.selected ? Font.DemiBold : Font.Medium
        // A longer name in another language shrinks a little before it is cut short.
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: Style.caption
    }
    Rectangle {
        id: dotMark
        anchors { right: words.left; rightMargin: visible ? Style.stepSnug : 0; verticalCenter: parent.verticalCenter }
        visible: row.status === "waits" || row.status === "failed"
        width: visible ? Sizes.dot : 0
        height: Sizes.dot
        radius: height / 2
        color: row.tone
    }
    Label {
        id: words
        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, row.width * 0.3)
        horizontalAlignment: Text.AlignRight
        text: row.area ? row.area.word : ""
        font.pixelSize: Style.caption
        color: row.status === "failed" ? Theme.dangerText : row.status === "waits" ? Theme.waitingText
             : Theme.withAlpha(Theme.foreground, row.status === "none" ? Style.textFaint : Style.textDim)
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        scale: 1 / row.scale
        onClicked: row.clicked()
    }
}
