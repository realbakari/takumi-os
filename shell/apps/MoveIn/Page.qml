// One page of Move in: a question or a state as its title, a line under it, what to choose, and at the foot the
// ways on: Back on the left, and on the right one prominent action with, beside it, why it cannot be pressed
// yet. Enter is the prominent action and Esc is Back, from anywhere on the page.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: page
    required property var move
    property string key: ""
    property string title: ""
    property string detail: ""
    property string next: Words.tr("Continue")      // "" hides it
    property bool canGo: true
    property string reason: ""            // said beside the action: why it waits, or what it will do
    property bool reasonWaits: false      // amber: it waits on you (not enough space, the old computer went away)
    property bool reasonFails: false      // red: what was tried failed (a wrong password)
    property string back: Words.tr("Back")          // "" hides it
    property string other: ""             // a quiet second way, beside the action
    readonly property bool current: move.page === key
    default property alias content: body.data
    readonly property alias room: body.height
    signal go()
    signal goBack()
    signal goOther()
    signal shown()
    anchors.fill: parent
    visible: opacity > 0
    opacity: current ? 1 : 0
    enabled: current
    // The page arriving rises a few points as it fades in; the one leaving only fades, and quicker. Reduce Motion
    // keeps the fade (Style.gentle) and drops the rise (Style.enter is 0 then).
    Behavior on opacity { id: pageFade; NumberAnimation { duration: pageFade.targetValue > 0 ? Style.gentle(167) : Style.gentle(133); easing.type: Easing.OutCubic } }
    transform: Translate { id: lift }
    NumberAnimation { id: rise; target: lift; property: "y"; from: Style.space(8); to: 0; duration: Style.enter; easing.type: Easing.OutCubic }
    onCurrentChanged: if (current) { rise.restart(); forceActiveFocus(); shown(); }
    Component.onCompleted: if (current) Qt.callLater(() => { if (current) { forceActiveFocus(); shown(); } })
    Keys.onPressed: event => {
        // One physical key press advances at most one step, including across fades.
        if (event.isAutoRepeat && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Escape].includes(event.key)) {
            event.accepted = true;
            return;
        }
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && page.canGo && page.next !== "") page.go();
        else if (event.key === Qt.Key_Escape && page.back !== "") page.goBack();
        else return;
        event.accepted = true;
    }

    Column {
        id: head
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        Label {
            width: parent.width
            text: page.title
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.heading
            font.weight: Font.DemiBold
        }
        Item { width: 1; height: Style.stepItem; visible: page.detail !== "" }
        Label {
            width: parent.width
            text: page.detail
            visible: text !== ""
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            dim: Style.textDim
            font.pixelSize: Style.body
            font.weight: Font.Normal
            lineHeight: 1.25
        }
    }
    Item {
        id: body
        anchors.top: head.bottom
        anchors.topMargin: Style.stepRegion
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: foot.top
        anchors.bottomMargin: Style.stepRegion
    }
    Item {
        id: foot
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Style.setupButton
        // A word that stands on the page's edge, like the rest; its light reaches past it.
        Button { id: backWord; visible: page.back !== ""; text: page.back; x: -Math.round((width - implicitText) / 2); onClicked: page.goBack() }
        Row {
            anchors.right: parent.right
            spacing: Style.stepItem
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, foot.width * 0.45)
                visible: text !== ""
                text: page.reason
                // A longer language takes two lines rather than cut the reason short.
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                color: page.reasonFails ? Theme.dangerText : page.reasonWaits ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                font.pixelSize: Style.caption
                font.weight: Font.Normal
                horizontalAlignment: Text.AlignRight
            }
            Button { visible: page.other !== ""; text: page.other; onClicked: page.goOther() }
            Button { visible: page.next !== ""; text: page.next; primary: true; enabled: page.canGo; onClicked: page.go() }
        }
    }
}
