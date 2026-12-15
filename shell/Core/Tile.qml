// A switch in Quick settings, in the Core's own shapes: a disc with its icon, its name under it, and a
// line saying what it is doing. Off, the disc is its fill alone; on, it takes a faint wash and a hairline of the accent, and a ring
// leaves it each time it changes. A press on the disc switches it. When it has a topic in the Palette (networks, devices, the
// night light's schedule) its words carry a small arrow while the pointer or the keyboard is on it: a press on the words opens that, and so does the
// right button anywhere. Space or Enter switches it from the keyboard, Down opens its topic.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: tile
    property string icon: "cmd"
    property string label: ""
    property string detail: ""
    property bool on: false
    property bool available: true
    property bool more: false
    signal toggled()
    signal moreRequested()

    readonly property bool overWords: more && area.containsMouse && area.mouseY > disc.y + disc.height + Style.space(2)
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.description: detail
    Accessible.checkable: true
    Accessible.checked: on
    Accessible.onToggleAction: tile.toggled()
    Accessible.onPressAction: tile.toggled()
    implicitHeight: Style.switchCell
    activeFocusOnTab: available

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { tile.toggled(); event.accepted = true; }
        else if (event.key === Qt.Key_Down && tile.more) { tile.moreRequested(); event.accepted = true; }
    }

    // It changed: a ring of the accent leaves the disc and fades, so the eye sees which one answered.
    onOnChanged: if (available && visible && opacity === 1 && !Style.reduceMotion) ripple.restart()
    Rectangle {
        id: ring
        anchors.centerIn: disc
        width: disc.width; height: width; radius: width / 2
        color: "transparent"; border.width: Style.space(1.5); border.color: Theme.accent
        opacity: 0
        ParallelAnimation {
            id: ripple
            NumberAnimation { target: ring; property: "scale"; from: 1; to: 1.42; duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
            NumberAnimation { target: ring; property: "opacity"; from: 0.7; to: 0; duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
        }
    }

    Rectangle {
        id: disc
        anchors.horizontalCenter: parent.horizontalCenter
        y: Style.space(2)
        width: Style.switchDisc; height: width; radius: width / 2
        // Off, the disc is its fill alone (Style.fillRest, more of it on a light ground): one mark per control.
        color: !tile.available ? Theme.tint(Style.fillRest * 0.5)
             : tile.on ? Theme.accentTint(area.pressed && !tile.overWords ? Style.fillTileOn + Style.fillPressed : area.containsMouse && !tile.overWords ? Style.fillTileOn + Style.fillHover : Style.fillTileOn)
             : Theme.tint(area.pressed && !tile.overWords ? Style.fillRest + Style.fillPressed : area.containsMouse && !tile.overWords ? Style.fillRest + Style.fillHover : Style.fillRest)
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        // A press gives a little, quickly and without bounce; the ripple on a change of state is the flourish.
        scale: area.pressed && !tile.overWords ? Style.press : 1
        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        // On: a faint wash of the accent and a hairline of it, the icon in the accent. Light, not loud, so several
        // switches on are not a row of solid colour.
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: "transparent"; visible: tile.on && tile.available
            border.width: Style.hairline; border.color: Theme.accentTint(Style.rimLit)
        }
        Icon {
            anchors.centerIn: parent
            name: tile.icon; size: Style.icon
            color: !tile.available ? Theme.withAlpha(Theme.foreground, Style.textFaint * 0.7) : tile.on ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
            Behavior on color { ColorAnimation { duration: Style.recolor } }
        }
        FocusRing { shown: tile.activeFocus }
    }

    Column {
        id: words
        anchors { top: disc.bottom; topMargin: Style.stepTight; left: parent.left; right: parent.right }
        spacing: Style.space(1)
        Item {
            width: parent.width
            height: name.implicitHeight
            Label {
                id: name
                // Centre the text under the disc. Let only long names move
                // left to make room for their disclosure arrow.
                x: Math.min((tile.width - width) / 2, tile.width - width - arrowSpace)
                readonly property int arrowSpace: tile.more ? Style.space(11) : 0
                text: tile.label; font.pixelSize: Style.caption
                dim: !tile.available ? Style.textFaint : tile.overWords ? 1 : Style.textDim + 0.2
                width: Math.min(implicitWidth, tile.width - arrowSpace)
                // Never under the 12 px floor (Style.caption): a longer word in another language ("Nicht stören") is cut short with an ellipsis.
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.caption
            }
            Icon {
                anchors.left: name.right; anchors.leftMargin: Style.space(1)
                // Only while the pointer or the keyboard is on the tile (docs/shell.md): eight arrows at rest are noise.
                // Its room stays kept, so the name never moves when it shows.
                visible: tile.more && (area.containsMouse || tile.activeFocus)
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron"; size: Style.space(10)
                color: Theme.withAlpha(Theme.foreground, tile.overWords ? 0.95 : Style.textFaint)
                Behavior on color { ColorAnimation { duration: Style.recolor } }
            }
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: tile.detail; font.pixelSize: Style.caption
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.caption
            // The lit disc already says on; the words under it stay grey, so several switches on is not a row of accent.
            color: Theme.withAlpha(Theme.foreground, tile.available ? Style.textDim : Style.textFaint * 0.7)
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: tile.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton || tile.overWords) { if (tile.more) tile.moreRequested(); }
            else tile.toggled();
        }
    }
}
