// How full a disk is: a hairline the width of the disk, and on it the part that is taken. Past nine tenths the
// taken part is amber: a disk that full waits on you. Nothing is drawn for a disk not read.
import QtQuick
import "../Look"

Item {
    id: gauge
    property real size: 0
    property real free: 0
    property bool lit: false             // the disk the folder in view is on
    readonly property real taken: size > 0 ? Math.max(0, Math.min(1, (size - free) / size)) : 0
    implicitHeight: Sizes.gauge
    visible: size > 0
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(Sizes.gauge, Math.round(parent.width * gauge.taken))
        height: Sizes.gauge
        radius: height / 2
        color: gauge.taken > 0.9 ? Theme.waiting : Theme.withAlpha(Theme.foreground, gauge.lit ? Style.textDim : Style.textFaint)
        Behavior on width { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    }
}
