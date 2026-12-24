// Hover and press feedback: fill from the state alphas, a slight press. The hit area counter-scales so a
// press near an edge still lands.
import QtQuick
import "../Look"

Rectangle {
    id: root
    property bool selected: false
    property bool raised: false            // a button on a surface, not a row: it gets a control's outline
    // rim: false is the open Core's rule, one mark per control: a raised control there is its fill alone at rest
    // (Style.fillRest), and its outline comes only while it is on or chosen (selected). Apps keep the rim.
    property bool rim: true
    property alias hovered: area.containsMouse
    property alias pressed: area.pressed
    signal clicked()
    signal rightClicked()   // the right button: a menu, or a second action
    property bool asks: false              // it has such a menu, so a finger held on it asks for it too (PressArea.qml)
    // haul: what a drag from here moves, for a control that can also be carried off (Core/Carry.qml). A finger presses.
    property Item haul: null
    readonly property alias hauling: area.drag.active
    signal pointerMoved(real x, real y)   // the pointer moved over it, with or without a button down
    // keyboard: it is a Tab stop of its own, rings when focused (FocusRing.qml) and Enter or Space press it.
    // Off for rows a list moves through with the arrows, where the list holds the focus.
    property bool keyboard: false
    activeFocusOnTab: keyboard
    Keys.onPressed: event => {
        if (!keyboard || event.isAutoRepeat) return;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { event.accepted = true; root.clicked(); }
    }
    FocusRing { shown: root.keyboard && root.activeFocus && root.enabled }
    // What a screen reader says for it; callers give the words (a segment's hint, a row's title).
    property string accessibleName: ""
    Accessible.role: Accessible.Button
    Accessible.name: accessibleName
    Accessible.onPressAction: if (root.visible && root.enabled) root.clicked()
    radius: Style.rowRadius
    // A raised control keeps a faint fill at rest, so on a light theme it still reads as a control and not
    // as text with a ghost outline; hover and press add to it.
    readonly property real restFill: raised ? (rim ? Style.fillTile : Style.fillRest) : 0
    color: pressed ? Theme.tint(restFill + Style.fillPressed) : selected ? Theme.accentTint(Style.fillSelected) : hovered ? Theme.tint(restFill + Style.fillHover) : restFill > 0 ? Theme.tint(restFill) : "transparent"
    property bool animateFill: true
    Behavior on color { enabled: root.animateFill; ColorAnimation { duration: Style.recolor } }
    scale: pressed ? Style.press : 1
    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    Bevel {
        visible: root.raised
        rim: root.rim
        radius: root.radius
        down: root.pressed
        lit: root.selected
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        scale: 1 / root.scale
        property bool finger: false
        drag.target: finger ? null : root.haul
        drag.threshold: Style.stepSnug
        onPressed: mouse => finger = mouse.source !== Qt.MouseEventNotSynthesized
        onPressAndHold: mouse => { if (root.asks && finger) root.rightClicked(); else mouse.accepted = false; }
        onClicked: mouse => mouse.button === Qt.RightButton ? root.rightClicked() : root.clicked()
        onPositionChanged: mouse => root.pointerMoved(mouse.x, mouse.y)
    }
}
