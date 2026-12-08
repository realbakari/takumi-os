// The recent sketches, a strip under the Recent button and grown from it: the last changed first, each opening
// where you left it, still editable. With none yet, it says where sketches keep themselves.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: strip
    property var model
    property bool open: false
    property real most: 600          // the room the window gives it
    signal chosen()
    readonly property int count: model.recent.length
    width: count ? Math.min(most, count * (Sizes.thumbWidth + Style.stepItem) - Style.stepItem + Style.stepGroup * 2) : Style.space(320)
    height: count ? Sizes.thumbHeight + Style.space(22) + Style.stepGroup * 2 + whereKept.height : noneYet.implicitHeight + Style.stepBlock * 2
    visible: opacity > 0
    opacity: open ? 1 : 0
    scale: open ? 1 : Style.popFrom
    transformOrigin: Item.TopLeft
    Behavior on opacity { NumberAnimation { duration: strip.open ? Style.calmFade : Style.fade } }
    Behavior on scale { NumberAnimation { duration: strip.open ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

    Elevation { anchors.fill: parent; level: 16; radius: Sizes.menuRadius }
    Rectangle {
        anchors.fill: parent
        radius: Sizes.menuRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Label {
        id: noneYet
        visible: strip.count === 0
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Style.stepBlock }
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: Words.tr("No sketches yet. Each one keeps itself in Pictures › Sketches as you draw, and comes back here.")
        dim: Style.textDim; font.pixelSize: Style.caption
    }

    ListView {
        id: list
        visible: strip.count > 0
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepGroup }
        height: Sizes.thumbHeight + Style.space(22)
        orientation: ListView.Horizontal
        spacing: Style.stepItem
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: strip.model.recent
        delegate: Thumb {
            required property var modelData
            png: modelData.png
            words: strip.model.when(modelData.at)
            current: modelData.json === strip.model.path
            onClicked: { strip.model.open(modelData.json); strip.chosen(); }
        }
    }
    Label {
        id: whereKept
        visible: strip.count > 0
        anchors { left: parent.left; top: list.bottom; leftMargin: Style.stepGroup + Style.stepTight }
        height: visible ? Style.space(24) : 0
        text: Words.tr("In Pictures › Sketches")
        micro: true
        dim: Style.textFaint
    }
}
