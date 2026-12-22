// The preview and LockFace share their typography and the user's clock format.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"

Column {
    id: styles
    signal finished()
    property bool failed: false
    required property string previewTime
    readonly property var choices: ["light", "bold", "digital"]
    spacing: Style.stepItem

    function focusSelected() {
        failed = false;
        cards.itemAt(Math.max(0, choices.indexOf(Style.lockClock)))?.forceActiveFocus();
    }

    Process {
        id: save
        objectName: "saveClockFace"
        onExited: code => {
            styles.failed = code !== 0;
            if (!styles.failed) {
                Style.lockClock = command[3];
                styles.finished();
            }
        }
    }

    Label {
        width: parent.width
        text: styles.failed ? Words.tr("Could not save the lock screen clock") : Words.tr("Lock screen clock")
        color: styles.failed ? Theme.dangerText : Theme.foreground
        font.weight: Font.DemiBold
    }
    Row {
        width: parent.width
        spacing: Style.stepItem
        Repeater {
            id: cards
            model: styles.choices
            delegate: AppAction {
                id: card
                required property int index
                required property string modelData
                readonly property bool current: Style.lockClock === modelData
                width: (styles.width - 2 * Style.stepItem) / 3
                height: Style.space(92)
                accessibleName: title.text
                Accessible.role: Accessible.RadioButton
                Accessible.checked: current
                selected: current
                border.width: current ? Style.stepHair : Style.hairline
                border.color: current ? Theme.accent : Theme.tint(Style.lineHair)
                Keys.onLeftPressed: cards.itemAt((index + 2) % 3).forceActiveFocus()
                Keys.onRightPressed: cards.itemAt((index + 1) % 3).forceActiveFocus()
                onClicked: {
                    if (save.running) return;
                    if (current) { styles.finished(); return; }
                    save.command = ["takumi", "clock", "face", modelData];
                    save.running = true;
                }
                Label {
                    anchors { top: parent.top; topMargin: Style.stepItem; horizontalCenter: parent.horizontalCenter }
                    width: parent.width - Style.stepItem * 2
                    height: Style.space(42)
                    text: styles.previewTime
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    fontSizeMode: Text.Fit
                    minimumPixelSize: Style.caption
                    font.pixelSize: Style.space(34)
                    font.family: Style.lockFamily(card.modelData)
                    font.weight: Style.lockWeight(card.modelData)
                }
                Label {
                    id: title
                    anchors { bottom: parent.bottom; bottomMargin: Style.stepGroup; horizontalCenter: parent.horizontalCenter }
                    width: parent.width - Style.stepItem
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Style.caption
                    text: [Words.tr("Thin"), Words.tr("Bold"), Words.tr("Digital")][card.index]
                    color: card.current ? Theme.accent : Theme.foreground
                }
            }
        }
    }
}
