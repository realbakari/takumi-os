// A button in a notice (Notice.qml): an app's own action, Copy for a one-time code (CodeChip.qml), or "3 more". The accent
// for the notice's one main action (Notice.qml makes only one strong), a quiet tint for the rest. It gives a
// little when pressed.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: chip
    property string text: ""
    property bool strong: true
    signal activated()
    required property int limit
    required property int serial
    property real lead: 0              // room before the words, for what stands there (CodeChip.qml)
    property real least: 0             // and how tall that needs it to be
    property string widest: ""         // the longest it will say, so it keeps its width when its words change
    property real base: -1             // where in the button its words stand, when they stand beside larger ones; -1 is the middle
    property string spoken: text
    TextMetrics { id: widestWords; font: chipLabel.font; text: chip.widest }
    width: Math.min(limit, Math.ceil(Math.max(chipLabel.implicitWidth, widest ? widestWords.advanceWidth + 1 : 0)) + Style.space(18) + lead)
    height: Math.max(Style.space(28), chipLabel.implicitHeight + Style.stepItem, least)
    radius: Math.min(height / 2, Style.coreRadius)
    color: strong ? Theme.accentTint(chipArea.containsMouse ? 0.26 : 0.15) : Theme.tint(chipArea.containsMouse ? 0.12 : 0.07)
    Behavior on color { ColorAnimation { duration: Style.recolor } }
    Accessible.role: Accessible.Button
    Accessible.name: chip.spoken
    Accessible.onPressAction: chip.activated()

    Label {
        id: chipLabel
        scale: chipArea.pressed ? Style.press : 1
        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: chip.lead / 2
        y: Math.round(chip.base < 0 ? (chip.height - height) / 2 : chip.base - Math.round(baselineOffset))
        width: Math.max(1, chip.width - Style.space(18) - chip.lead)
        wrapMode: Text.Wrap
        maximumLineCount: 2
        text: chip.text
        color: chip.strong ? Theme.accentText : Theme.withAlpha(Theme.foreground, Style.textDim)
        font.weight: Font.DemiBold
        font.pixelSize: Style.caption
        horizontalAlignment: Text.AlignHCenter
    }
    MouseArea {
        id: chipArea
        property int pressedSerial
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: pressedSerial = chip.serial
        onClicked: if (pressedSerial === chip.serial) chip.activated()
    }
}
