// What the Core at rest was showing, kept at the end of a notice so a message hides none of it: a recording, what is
// left of a focus session or a timer, the song, the time, and the privacy mark, last as at rest. Each does what it
// does at rest when pressed. It reads the resting Core (Rest.qml), and on a narrow screen it gives its room to the
// words, the privacy mark aside. See docs/notifications.md.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: beside
    property var owner: null               // Core/Rest.qml
    property real room: 0                  // the whole line a notice may take on this screen
    signal todayRequested()
    readonly property var poll: owner ? owner.poll : null
    readonly property bool roomy: !!owner && room >= Style.besideLeast
    readonly property var player: owner ? owner.player : null
    readonly property string song: player ? String(player.trackTitle ?? "") : ""
    readonly property var privacy: owner ? owner.privacy : null
    readonly property bool capturing: !!privacy && privacy.capturing
    readonly property bool any: roomy || capturing
    // The time's own margin reaches past the end, so it stands as far from the edge as words do.
    implicitWidth: any ? row.implicitWidth - (capturing ? 0 : Style.stepItem) : 0
    implicitHeight: Style.coreHeight
    width: implicitWidth
    height: implicitHeight
    visible: any

    // One count at a time, the one that matters most: a recording, then the focus session, then the timer.
    property double now: Date.now()
    readonly property int recorded: poll && poll.recording ? Math.max(0, Math.floor(now / 1000 - poll.recordingSince)) : -1
    readonly property int focused: !poll ? 0 : poll.focusState === "paused" ? poll.focusLeft : poll.focusState === "running" ? Math.max(0, Math.ceil(poll.focusEnds - now / 1000)) : 0
    readonly property int timed: poll && poll.timerAt > 0 ? Math.max(0, Math.ceil(poll.timerAt - now / 1000)) : 0
    readonly property string counts: recorded >= 0 ? "recording" : focused > 0 ? "focus" : timed > 0 ? "timer" : ""
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: beside.visible && beside.roomy; onTriggered: beside.now = Date.now() }

    Row {
        id: row
        height: parent.height
        spacing: Style.stepTight
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Style.hairline; height: Style.space(16); color: Theme.tint(Style.lineHair) }
        Segment {
            visible: beside.roomy && beside.counts !== ""
            pad: Style.stepItem
            hint: beside.counts === "recording" ? Words.tr("Recording the screen · press to stop") : beside.counts === "focus" ? Words.tr("Focus") : Words.tr("Timer")
            onClicked: {
                if (beside.counts === "recording") Quickshell.execDetached(["takumi", "screen", "record", "stop"]);
                else if (beside.counts === "focus") Quickshell.execDetached(["takumi", "focus", "open"]);
                else beside.todayRequested();
            }
            Rectangle { visible: beside.counts === "recording"; anchors.verticalCenter: parent.verticalCenter; width: Style.space(10); height: width; radius: width / 2; color: Theme.waiting }
            Icon { visible: beside.counts !== "recording"; anchors.verticalCenter: parent.verticalCenter; name: beside.counts === "focus" ? "leaf" : "clock"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Style.restText
                color: beside.counts === "recording" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                text: beside.counts === "recording" ? Math.floor(beside.recorded / 60) + ":" + String(beside.recorded % 60).padStart(2, "0")
                    : beside.owner ? beside.owner.clockWords(beside.counts === "focus" ? beside.focused : beside.timed) : ""
            }
        }
        // The song: still here, since the message is what moves now. Its name where the screen has room for it.
        Segment {
            visible: beside.roomy && beside.player !== null
            pad: Style.stepItem
            hint: (beside.song || Words.tr("Music")) + " · " + (beside.player?.isPlaying ? Words.tr("press to pause") : Words.tr("press to play"))
            onClicked: if (beside.player?.canTogglePlaying) beside.player.togglePlaying()
            Icon { visible: !beside.player?.isPlaying; anchors.verticalCenter: parent.verticalCenter; name: "play"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Row {
                visible: !!beside.player?.isPlaying
                anchors.verticalCenter: parent.verticalCenter
                height: Style.space(14); spacing: Style.space(2.5)
                Repeater {
                    model: [0.55, 1, 0.7]
                    Rectangle { required property real modelData; anchors.bottom: parent.bottom; width: Style.space(3); radius: width / 2; height: Math.round(parent.height * modelData); color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                }
            }
            Label {
                visible: beside.song !== "" && beside.room >= Style.besideWide
                anchors.verticalCenter: parent.verticalCenter
                text: beside.song; dim: Style.textDim
                font.pixelSize: Style.restText
                width: Math.min(Math.ceil(implicitWidth), Style.besideSong)
            }
        }
        Segment {
            visible: beside.roomy
            pad: Style.stepItem
            hint: time.text
            onClicked: beside.todayRequested()
            Label { id: time; anchors.verticalCenter: parent.verticalCenter; text: Style.formatTime(new Date(beside.now)); font.weight: Font.DemiBold; font.pixelSize: Style.restTime }
        }
        Row {
            visible: beside.capturing
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepSnug
            leftPadding: Style.stepSnug
            Icon { visible: !!beside.privacy?.screen; anchors.verticalCenter: parent.verticalCenter; name: "display"; size: Style.restIcon; color: Theme.foreground }
            Icon { visible: !!beside.privacy?.video; anchors.verticalCenter: parent.verticalCenter; name: "video"; size: Style.restIcon; color: Theme.foreground }
            Icon { visible: !!beside.privacy?.microphone; anchors.verticalCenter: parent.verticalCenter; name: "mic"; size: Style.restIcon; color: Theme.foreground }
            // Who, which may be cut or left out; then what and for how long, which never is.
            Label {
                id: who
                visible: text !== "" && beside.room >= Style.besideWide
                anchors.verticalCenter: parent.verticalCenter
                text: beside.poll?.captureApp ?? ""
                width: Math.min(Math.ceil(implicitWidth), Style.restName)
                font.pixelSize: Style.restSmall; font.weight: Font.Medium
            }
            Label { visible: who.visible; anchors.verticalCenter: parent.verticalCenter; text: "·"; font.pixelSize: Style.restSmall }
            Label {
                visible: beside.roomy
                anchors.verticalCenter: parent.verticalCenter
                text: beside.privacy ? beside.privacy.what + " · " + beside.privacy.ran : ""
                font.pixelSize: Style.restSmall
            }
        }
    }
}
