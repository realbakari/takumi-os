// Preview a new position locally. Release sends one command and leaves pause alone.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: bar
    required property var store
    readonly property int duration: Math.max(0, store?.now?.length ?? 0)
    readonly property string path: store?.song?.p ?? ""
    readonly property bool available: path !== "" && duration > 0
    readonly property int position: Math.min(duration, Math.max(0, store?.now?.at ?? 0))
    readonly property int shown: area.pressed && area.grabbed === path ? area.preview : position
    implicitHeight: Sizes.track + Style.stepGroup + elapsed.implicitHeight
    activeFocusOnTab: available
    Accessible.role: Accessible.Slider
    Accessible.name: Words.tr("Song position")
    Accessible.description: elapsed.text + " / " + lengthText.text
    Accessible.onIncreaseAction: seek(position + 5)
    Accessible.onDecreaseAction: seek(position - 5)
    function seek(seconds) {
        if (available) store.act(["seek", String(Math.max(0, Math.min(duration - 1, seconds)))]);
    }
    Keys.onLeftPressed: seek(position - 5)
    Keys.onRightPressed: seek(position + 5)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) seek(0);
        else if (event.key === Qt.Key_End) seek(duration - 1);
        else return;
        event.accepted = true;
    }
    Rectangle {
        id: line
        y: Style.stepTight
        width: parent.width
        height: Sizes.track
        radius: height / 2
        color: Theme.tint(Style.lineHair)
        Rectangle {
            id: played
            width: bar.duration ? parent.width * bar.shown / bar.duration : 0
            height: parent.height
            radius: parent.radius
            color: bar.store?.now?.paused ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.accent
        }
        Rectangle {
            visible: bar.available && (bar.activeFocus || area.containsMouse || area.pressed)
            width: Style.stepGroup; height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(parent.width - width, played.width - radius))
            color: Theme.accent
            border.width: Style.hairline
            border.color: Theme.foreground
        }
    }
    Label {
        id: elapsed
        anchors { left: parent.left; top: line.bottom; topMargin: Style.stepItem }
        text: bar.store ? bar.store.clock(bar.shown) : ""
        font.pixelSize: Style.caption
        font.family: Style.monoFamily
        dim: Style.textDim
    }
    Label {
        id: lengthText
        anchors { right: parent.right; baseline: elapsed.baseline }
        text: bar.store ? bar.store.clock(bar.duration) : ""
        font.pixelSize: Style.caption
        font.family: Style.monoFamily
        dim: Style.textFaint
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: bar.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property string grabbed: ""
        property int preview: 0
        function at(px) {
            return Math.max(0, Math.min(bar.duration - 1, Math.round(px * bar.duration / Math.max(1, width))));
        }
        onPressed: mouse => { bar.forceActiveFocus(); grabbed = bar.path; preview = at(mouse.x); }
        onPositionChanged: mouse => { if (pressed) preview = at(mouse.x); }
        onReleased: mouse => { if (grabbed === bar.path) bar.seek(at(mouse.x)); }
        onCanceled: grabbed = ""
    }
}
