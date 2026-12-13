// A button in Ask: a capsule with a verb. The one way on in a place is primary, the accent's capsule; the rest
// are quiet words that take a wash under the pointer. A button that cannot be pressed has words beside it that
// say why (its caller puts them there), never only a fainter capsule.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: button
    property string text: ""
    // The composer owns guarded confirmations, including Shift+Enter.
    property bool guarded: false
    activeFocusOnTab: !guarded
    function activationKey(key) {
        return !guarded && (key === Qt.Key_Space || key === Qt.Key_Enter || key === Qt.Key_Return);
    }
    property string icon: ""
    width: row.implicitWidth + Style.space(primary ? 32 : 24)
    height: AskStyle.button
    accessibleName: text
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Icon {
            opacity: GraphicsInfo.api !== GraphicsInfo.Software || AskStyle.insideViewport(this) ? 1 : 0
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
