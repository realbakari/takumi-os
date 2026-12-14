// The same civil day on the Sky and in the Core. Opening a time is explicit.
import QtQuick
import Quickshell
import "../Look"
import "../Look/Atlas.js" as Atlas

Item {
    id: rail
    property var counts: []
    property bool keyboard: false
    property int cursorMinute: -1
    signal chosen(string stamp)
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property int now: clock.date.getHours() * 60 + clock.date.getMinutes()
    readonly property int minute: keyboard && cursorMinute >= 0 ? Math.min(now, cursorMinute)
        : hit.containsMouse || hit.pressed ? Atlas.minute(hit.mouseX / Math.max(1, width), now) : now
    readonly property string reading: Style.formatTime(new Date(2000, 0, 1, 0, minute))
    readonly property bool preview: keyboard || hit.containsMouse || hit.pressed
    function walk(delta) { cursorMinute = Math.max(0, Math.min(now, (cursorMinute < 0 ? now : cursorMinute) + delta)); }
    function choose() { chosen(Atlas.stamp(minute)); }
    implicitHeight: Style.menuRow
    Accessible.role: Accessible.Button
    Accessible.name: Words.tr("Earlier") + " · " + reading
    Accessible.onPressAction: choose()
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Style.hairline
        color: Theme.tint(Style.rimTop)
        Rectangle { width: rail.now / 1440 * parent.width; height: parent.height; color: Theme.tint(Style.textFaint) }   // the day so far, in ink: only now is the accent
    }
    Repeater {
        model: 49
        Rectangle {
            required property int index
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round((rail.width - width) * index / 48)
            width: Style.hairline
            height: index % 12 === 0 ? Style.stepBlock : index % 2 === 0 ? Style.stepItem : Style.stepTight
            color: Theme.tint(index * 30 <= rail.now ? Style.textDim : Style.signalOff)
        }
    }
    Repeater {
        model: rail.counts
        Rectangle {
            required property int index
            required property int modelData
            x: rail.width * index / 48 + Style.hairline
            width: Math.max(1, rail.width / 48 - Style.stepHair)
            anchors.verticalCenter: parent.verticalCenter
            height: modelData ? Style.stepItem + Style.stepRegion * Math.min(1, modelData / 30) : 0
            radius: Style.stepHair
            color: Theme.tint(Style.signalOff)
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.round(rail.width * rail.minute / 1440 - width / 2)
        width: rail.preview ? Style.stepGroup : Style.stepItem
        height: width; radius: width / 2
        color: Theme.accent
        Behavior on width { NumberAnimation { duration: Style.quick } }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 2; height: width; radius: width / 2
            color: Theme.accentTint(Style.rimTop)
        }
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: rail.keyboard = false
        onReleased: mouse => { if (containsMouse) rail.chosen(Atlas.stamp(Atlas.minute(mouse.x / Math.max(1, width), rail.now))); }
    }
}
