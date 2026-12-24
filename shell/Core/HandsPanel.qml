// A session has its own input. Drafts stay out of Palette history and are
// discarded when the session changes. The drawing layer stays click-through.
import QtQuick
import Quickshell.Io
import "../Hands"
import "../Look"
import "../Parts"

FocusScope {
    id: panel
    required property var core
    property bool active: false
    implicitWidth: Style.space(500)
    implicitHeight: column.implicitHeight + 2 * Style.space(10)
    readonly property string session: HandsState.session
    readonly property bool advance: HandsState.paused || HandsState.teaching
    readonly property bool compact: width < Style.space(392)
    readonly property bool ready: HandsState.shown && !!session && !sender.running && !HandsState.asking
    readonly property string request: prompt.text.trim()
    readonly property string hint: compact ? Words.tr("Type…") : HandsState.working ? Words.tr("Change direction…") : Words.tr("What should I do?")
    property string failure: ""

    onSessionChanged: { prompt.text = ""; failure = ""; }
    onActiveChanged: if (active) Qt.callLater(() => {
        if (!active) return;
        if (!HandsState.shown) core.close();
        else prompt.take();
    })
    Connections {
        target: HandsState
        function onShownChanged() { if (panel.active && !HandsState.shown) panel.core.close(); }
    }
    Keys.onEscapePressed: core.close()
    function submit() {
        if (!ready || (!request && !advance)) return;
        failure = "";
        sender.session = session;
        sender.command = HandsState.action(request || "go on", "typed").run;
        sender.running = true;
    }
    Process {
        id: sender
        property string session: ""
        onExited: code => {
            if (session !== panel.session) return;
            if (code === 0) {
                prompt.text = "";
                if (panel.active) panel.core.close();
            } else {
                panel.failure = Words.tr("Could not send. Try again.");
                if (panel.active) prompt.take();
            }
        }
    }

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width - 2 * Style.space(10)
        spacing: Style.space(7)
        Item {
            width: parent.width
            height: Style.space(32)
            Rectangle {
                id: dot
                anchors.verticalCenter: parent.verticalCenter
                x: Style.space(9)
                width: Style.space(8); height: width; radius: width / 2
                color: HandsState.paused ? Theme.foreground : Theme.accent
            }
            Label {
                id: title
                anchors { left: dot.right; leftMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                text: Words.tr("Hands")
                font.weight: Font.DemiBold
            }
            Label {
                anchors { left: title.right; right: stop.left; margins: Style.space(8); verticalCenter: parent.verticalCenter }
                text: [HandsState.provider, panel.compact ? "" : HandsState.paused ? Words.tr("Paused")
                       : HandsState.teaching ? Words.tr("Your turn") : HandsState.working ? HandsState.step : ""].filter(Boolean).join(" · ")
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
            Pressable {
                id: stop
                anchors.right: parent.right
                width: stopLabel.implicitWidth + Style.space(34); height: parent.height
                radius: height / 2
                keyboard: true
                accessibleName: Words.tr("Stop Hands")
                onClicked: HandsState.stop()
                Rectangle {
                    x: Style.space(10); anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(10); height: width; radius: Style.space(2)
                    color: Theme.dangerText
                }
                Label {
                    id: stopLabel
                    x: Style.space(25); anchors.verticalCenter: parent.verticalCenter
                    text: Words.tr("Stop")
                    font.pixelSize: Style.caption
                }
            }
        }
        TypeBox {
            id: prompt
            width: parent.width
            size: Style.subtitle
            hint: panel.hint
            spared: mic.width + send.width
            input.readOnly: sender.running
            onAccepted: panel.submit()
            onEdited: panel.failure = ""
            Pressable {
                id: mic
                anchors { right: send.left; rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
                width: Style.space(34); height: width; radius: height / 2
                keyboard: true
                accessibleName: Words.tr("Talk to Hands")
                enabled: panel.ready && !!panel.core.companion
                onClicked: panel.core.companion.listen(false)
                Icon { anchors.centerIn: parent; name: "mic"; size: Style.icon; color: Theme.foreground }
            }
            Pressable {
                id: send
                anchors { right: parent.right; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter }
                readonly property bool next: !panel.request && panel.advance
                FontMetrics { id: measure; font: nextLabel.font }
                width: next ? Math.min(panel.width * 0.38, Math.ceil(measure.advanceWidth(nextLabel.text)) + Style.space(22)) : height
                height: Style.space(34); radius: height / 2
                keyboard: true
                enabled: panel.ready && (!!panel.request || next)
                accessibleName: next ? nextLabel.text : Words.tr("Send")
                color: enabled ? Theme.accent : Theme.tint(Style.fillRest)
                onClicked: panel.submit()
                Icon {
                    visible: !send.next
                    anchors.centerIn: parent; name: "send"; size: Style.iconSmall
                    color: send.enabled ? Theme.accentInk : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Label {
                    id: nextLabel
                    visible: send.next
                    anchors.centerIn: parent
                    width: parent.width - Style.space(14)
                    horizontalAlignment: Text.AlignHCenter
                    text: HandsState.teaching ? Words.tr("Next step") : Words.tr("Resume")
                    color: Theme.accentInk; font.pixelSize: Style.caption
                }
            }
        }
        Label {
            visible: !!panel.failure
            width: parent.width; text: panel.failure; color: Theme.dangerText
            font.pixelSize: Style.caption
        }
    }
}
