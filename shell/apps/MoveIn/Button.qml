// A button in Move in: the accent's capsule for the page's one prominent action, a quiet word for the rest.
// Every one is a verb ("Connect", "Bring 41 GB", "Open Files").
import QtQuick
import "../../Look"
import "../../Parts"

Pressable {
    id: button
    property string text: ""
    property bool primary: false
    property bool small: false            // inside a row: a little lower
    width: label.implicitWidth + Style.space(primary ? 40 : 24)
    height: small ? Style.rowHeightCompact - Style.stepItem : Style.setupButton
    radius: height / 2
    color: primary ? Theme.accent : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    opacity: enabled ? 1 : 0.4
    Behavior on opacity { NumberAnimation { duration: Style.fade } }
    accessibleName: text
    Keys.onSpacePressed: button.clicked()
    activeFocusOnTab: true
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Style.stepHair
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.accentTint(Style.rimLit)
        visible: button.activeFocus
    }
    Label {
        id: label
        anchors.centerIn: parent
        text: button.text
        color: button.primary ? Theme.background : Theme.withAlpha(Theme.foreground, Style.textDim)
        font.pixelSize: button.small ? Style.body : Style.subtitle
        font.weight: Font.DemiBold
    }
}
