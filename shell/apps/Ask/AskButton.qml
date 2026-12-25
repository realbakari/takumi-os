// A button in Ask names an action. The one way on in a place is primary, the accent's capsule; the rest
// are quiet words that take a wash under the pointer. A button that cannot be pressed has words beside it that
// say why (its caller puts them there), never only a fainter capsule.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: button
    property string text: ""
    // A yes: a Tab stop like any other, but a big change (careful) takes Shift+Enter here too, never a bare Enter or Space.
    property bool guarded: false
    property bool careful: false
    function activationKey(key) {
        return !guarded && (key === Qt.Key_Space || key === Qt.Key_Enter || key === Qt.Key_Return);
    }
    Keys.onPressed: event => {
        if (!guarded || event.isAutoRepeat || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) return;
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
        if (!enter && event.key !== Qt.Key_Space) return;
        event.accepted = true;
        if (careful ? enter && (event.modifiers & Qt.ShiftModifier) : true) clicked();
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
            opacity: GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
            visible: button.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: button.icon || "cmd"
            size: Style.iconSmall
            color: button.primary && button.enabled ? Theme.accentInk : Theme.withAlpha(Theme.foreground, button.enabled ? Style.textDim : Style.textFaint)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: button.text
            color: button.primary && button.enabled ? Theme.accentInk : Theme.withAlpha(Theme.foreground, button.enabled ? 1 : Style.textFaint)
            font.pixelSize: Style.body
            font.weight: button.labelWeight
        }
    }
}
