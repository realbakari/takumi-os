// A level from 0 to 100, set when you let go of it: while the finger moves only the picture does, so a kata runs one
// command for a drag and not a hundred. The arrows move it by 5 and set it once they rest.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: slide
    property string name: ""
    property int value: -1                   // what it is now; -1: nobody can say
    property int asked: -1                   // what it was let go at, until the reading says so too
    readonly property bool available: enabled && value >= 0
    readonly property int shown: area.pressed ? area.preview : asked >= 0 ? asked : Math.max(0, value)
    signal chosen(int level)
    implicitHeight: Sizes.slide
    activeFocusOnTab: available
    opacity: available ? 1 : Style.textFaint
    onValueChanged: asked = -1
    Accessible.role: Accessible.Slider
    Accessible.name: name
    Accessible.description: Words.tr("{n}%", { n: shown })
    Accessible.onIncreaseAction: nudge(5)
    Accessible.onDecreaseAction: nudge(-5)

    function nudge(by) {
        if (!available) return;
        asked = Math.max(0, Math.min(100, shown + by));
        rest.restart();
    }
    Timer { id: rest; interval: 400; onTriggered: if (slide.asked >= 0) slide.chosen(slide.asked) }
    Keys.onPressed: event => {
        const by = { [Qt.Key_Left]: -5, [Qt.Key_Down]: -5, [Qt.Key_Right]: 5, [Qt.Key_Up]: 5, [Qt.Key_Home]: -100, [Qt.Key_End]: 100 }[event.key];
        if (by === undefined || event.modifiers !== Qt.NoModifier && event.modifiers !== Qt.KeypadModifier) return;
        event.accepted = true;
        nudge(by);
    }

    Rectangle {
        id: line
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Sizes.track; radius: height / 2
        color: Theme.tint(Style.fillRest * 2)
        Rectangle {
            width: Math.max(parent.height, parent.width * slide.shown / 100)
            height: parent.height; radius: parent.radius
            visible: slide.value >= 0
            color: Theme.accent
        }
    }
    Rectangle {
        visible: slide.value >= 0
        width: Sizes.knob; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: (parent.width - width) * slide.shown / 100
        color: Theme.foreground
        border { width: Style.hairline; color: Theme.background }
        scale: area.pressed ? Style.press : 1
        FocusRing { shown: slide.activeFocus && slide.available }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: slide.available
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property int preview: 0
        function at(x) { return Math.max(0, Math.min(100, Math.round((x - Sizes.knob / 2) * 100 / Math.max(1, width - Sizes.knob)))); }
        onPressed: mouse => { rest.stop(); preview = at(mouse.x); }
        onPositionChanged: mouse => { if (pressed) preview = at(mouse.x); }
        onReleased: mouse => { slide.asked = at(mouse.x); slide.chosen(slide.asked); }
    }
}
