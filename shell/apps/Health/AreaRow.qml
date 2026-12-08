// An area in the list: its mark, its name, and its state in a few words on the right ("91% health", "38 GB free").
// Grey says it is fine; a small amber dot before the words says it waits on you, a red one that something failed,
// and the words take the same colour. The selected area has the accent's rail and the current row's wash; choosing
// another with the keys moves them at once (no tint fades in), since nothing should glide for a key pressed often.
// The pointer's press still gives, as every press in Takumi does.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: row
    property var area: null
    property bool selected: false
    signal clicked()
    readonly property string status: area ? area.status : "none"
    readonly property color tone: status === "failed" ? Theme.danger : status === "waits" ? Theme.waiting : Theme.foreground
    height: Sizes.row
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
    Mark {
        id: glyphMark
        anchors { left: parent.left; leftMargin: Style.stepGroup + Style.stepTight; verticalCenter: parent.verticalCenter }
        glyph: row.area ? row.area.glyph : "pulse"
        size: Style.icon
        color: Theme.withAlpha(Theme.foreground, row.selected ? 1 : Style.textDim)
    }
    Label {
        anchors { left: glyphMark.right; leftMargin: Style.stepGroup; right: dotMark.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        text: row.area ? Words.tr(row.area.title) : ""
        font.pixelSize: Style.subtitle
        // A longer name in another language shrinks a little before it is cut short.
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: Style.body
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
        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, row.width * 0.45)
        horizontalAlignment: Text.AlignRight
        text: row.area ? row.area.word : ""
        font.pixelSize: Style.caption
        color: row.status === "waits" || row.status === "failed" ? row.tone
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
