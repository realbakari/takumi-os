// A figure that changes one digit at a time. Each digit is a strip of 0 to 9 behind a window one digit
// tall, moved to the digit it shows; a comma, a point or a unit stands still. Every digit is as wide as a 0,
// so nothing beside the figure moves when it changes. It is for a figure that changes now and then: a clock or a
// countdown changes every second, and is a plain Label. Where drawing is on the CPU (a VM) or motion is
// reduced, the digit changes at once. A screen reader hears the figure, not the strips.
import QtQuick
import "../Look"

Row {
    id: roll
    property string text: ""
    property color color: Theme.foreground
    property int pixelSize: Style.body
    property int weight: Font.Medium
    property string family: Style.uiFamily
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    TextMetrics {
        id: cell
        font.family: roll.family
        font.pixelSize: roll.pixelSize
        font.weight: roll.weight
        font.features: { "tnum": 1 }
        text: "0"
    }
    FontMetrics { id: set; font: cell.font }
    Repeater {
        model: roll.text.length
        Item {
            id: place
            required property int index
            readonly property string mark: roll.text.charAt(index)
            readonly property bool digit: mark >= "0" && mark <= "9"
            readonly property int tall: Math.ceil(cell.height)
            width: digit ? Math.round(cell.advanceWidth) : Math.max(still.implicitWidth, set.advanceWidth(mark))   // a space by itself has no width of its own
            height: tall
            clip: true
            Text {
                id: still
                visible: !place.digit
                height: place.tall
                verticalAlignment: Text.AlignVCenter
                text: place.digit ? "" : place.mark
                color: roll.color
                font.family: roll.family
                font.pixelSize: roll.pixelSize
                font.weight: roll.weight
            }
            Column {
                visible: place.digit
                y: place.digit ? -Number(place.mark) * place.tall : 0
                Behavior on y {
                    enabled: Style.continuousMotion
                    NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
                }
                Repeater {
                    model: 10
                    Text {
                        required property int index
                        width: place.width; height: place.tall
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: index
                        color: roll.color
                        font.family: roll.family
                        font.pixelSize: roll.pixelSize
                        font.weight: roll.weight
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }
    }
}
