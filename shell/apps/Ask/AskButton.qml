// A button in Ask: a capsule with a verb. The one way on in a place is primary, the accent's capsule; the rest
// are quiet words that take a wash under the pointer. A button that cannot be pressed has words beside it that
// say why (its caller puts them there), never only a fainter capsule.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: button
    property string text: ""
    property bool primary: false
    property string icon: ""
    width: row.implicitWidth + Style.space(primary ? 32 : 24)
    height: AskStyle.button
    radius: height / 2
    raised: !primary
    color: !enabled ? Theme.tint(Style.fillField)
        : primary ? Theme.accent
        : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    accessibleName: text
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Icon {
            visible: button.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: button.icon || "cmd"
            size: Style.iconSmall
            color: button.primary && button.enabled ? Theme.background : Theme.withAlpha(Theme.foreground, button.enabled ? Style.textDim : Style.textFaint)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: button.text
            color: button.primary && button.enabled ? Theme.background : Theme.withAlpha(Theme.foreground, button.enabled ? 1 : Style.textFaint)
            font.pixelSize: Style.body
            font.weight: Font.DemiBold
        }
    }
}
