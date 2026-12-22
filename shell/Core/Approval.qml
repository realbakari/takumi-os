// The Core asking for your password on behalf of the system: what for, in words, and one field. Enter
// sends it, Esc says no. It waits on you, so its mark is amber. A wrong password rings the field in red,
// shakes it (unless motion is reduced) and empties it. An AI agent's request asks no password: the exact takumi line
// in mono, then No, For this task and Until tonight (when they may be offered) and Allow once; Enter allows once,
// Esc says no. In a language whose answers do not fit one line, the first ones wrap to a second, still at the right.
// A yes or no (the keyring's, or an app asking for the camera or your location) is the same pair of answers with
// the asker's words and mark. An app asking to share
// the screen gets the screens and windows to choose from (SharePick), then Cancel and Share; one asking which app
// opens a file gets the apps it offers (AppPick), then Cancel and Open. Hands' question before what cannot be taken
// back ("Send the email?") is the same pair, in Hands' own words, each with its key (Esc, Enter) and a Tab stop, and
// when Hands will go on by itself, the seconds left in the mark with a ring running down round it. See
// docs/approvals.md and docs/hands.md.
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "../Look"
import "../Parts"

Item {
    id: face
    required property var approvals
    property var niri: null
    property string screenName: ""
    property bool reveal: false
    implicitWidth: Style.approvalWidth
    implicitHeight: body.implicitHeight + Style.space(28)
    width: implicitWidth
    height: implicitHeight

    readonly property bool deciding: approvals.kind === "agent" || approvals.kind === "confirm" || sharing || choosing || handing
    readonly property bool confirming: approvals.kind === "confirm"
    readonly property bool sharing: approvals.kind === "share"
    readonly property bool choosing: approvals.kind === "choose"
    readonly property bool handing: approvals.kind === "hands"
    readonly property bool plainPair: confirming || sharing || choosing || handing   // two answers and no takumi line
    // An answer from the pair of buttons: the agent's once, always or no, or the keyring's yes or no.
    // Hands' question and an agent's come while you may be typing: an Enter in its first moment (Style.answerGuard) is
    // not a yes.
    property double askedAt: 0
    readonly property string agentAsks: approvals.agentFifo
    onAgentAsksChanged: if (agentAsks !== "") askedAt = Date.now()
    Component.onCompleted: askedAt = Date.now()
    function answer(how) {
        if ((handing || approvals.kind === "agent") && how === "once" && Date.now() - askedAt < Style.answerGuard) return;
        if (handing) approvals.handsAnswer(how === "once");
        else if (sharing) approvals.shared(how === "once" ? sharePick.picked : []);
        else if (choosing) approvals.chosen(how === "once" ? appPick.picked : "");
        else if (confirming) approvals.confirmed(how === "once");
        else approvals.decide(how);
    }
    function focusField() { secret.text = ""; reveal = false; if (deciding) keys.forceActiveFocus(); else secret.forceActiveFocus(); }
    Connections {
        target: face.approvals
        function onKindChanged() { if (face.approvals.active) Qt.callLater(face.focusField); }
        function onFailedChanged() { if (face.approvals.failed) { if (!Style.reduceMotion) shake.restart(); secret.text = ""; } }
    }

    Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.space(14) }
        spacing: Style.space(12)

        Row {
            spacing: Style.space(12)
            Rectangle {
                id: slot
                width: Style.iconSlot; height: width; radius: face.handing ? width / 2 : Style.slotRadius
                color: Theme.withAlpha(Theme.waiting, Style.fillSlotCurrent)
                anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; visible: !countdown.running
                    name: face.handing ? "pointer" : face.approvals.kind === "agent" ? "cmd" : face.sharing ? "display" : face.choosing ? "apps" : face.confirming && face.approvals.confirmGlyph ? face.approvals.confirmGlyph : "lock"; color: Theme.waiting }
                // Hands goes on by itself: the seconds left, and a ring round the mark running down to it.
                Label { anchors.centerIn: parent; visible: countdown.running; text: countdown.remaining; color: Theme.waitingText
                    font.pixelSize: Style.subtitle; font.weight: Font.DemiBold; elide: Text.ElideNone }
                Shape {
                    visible: countdown.running
                    anchors.centerIn: parent
                    width: parent.width + Style.space(8); height: width
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Theme.tint(0.12); strokeWidth: 2; fillColor: "transparent"
                        PathAngleArc { centerX: slot.width / 2 + Style.space(4); centerY: centerX; radiusX: centerX - 1; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeColor: Theme.waiting; strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: slot.width / 2 + Style.space(4); centerY: centerX; radiusX: centerX - 1; radiusY: radiusX; startAngle: -90; sweepAngle: -360 * countdown.share }
                    }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: body.width - Style.iconSlot - Style.space(12)
                Label { width: parent.width; text: face.approvals.title; font.weight: Font.DemiBold; font.pixelSize: Style.subtitle
                    wrapMode: Text.WordWrap; maximumLineCount: 2 }   // an act said whole ("… wants to forget a saved Wi-Fi network and its password")
                Label { width: parent.width; text: face.approvals.detail; dim: Style.textDim; font.pixelSize: Style.caption; visible: text !== ""
                    wrapMode: Text.WordWrap; maximumLineCount: 3 }
            }
        }

        // The picture an app wants on the sky, as it will be seen.
        ClippingRectangle {
            visible: face.confirming && face.approvals.confirmPicture !== ""
            width: parent.width; height: visible ? Math.round(width * 9 / 16) : 0
            radius: Style.tileRadius
            color: Theme.tint(Style.fillField)
            Image {
                anchors.fill: parent
                source: parent.visible ? "file://" + face.approvals.confirmPicture : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: Math.round(parent.width * 2)
            }
        }

        SharePick {
            id: sharePick
            visible: face.sharing
            width: parent.width
            approvals: face.approvals
            niri: face.niri
            screenName: face.screenName
        }

        AppPick {
            id: appPick
            visible: face.choosing
            width: parent.width
            approvals: face.approvals
            onOpened: face.answer("once")
        }

        // The agent's request: the line it would run, then up to four answers, Allow once the one that speaks.
        Item {
            id: keys
            visible: face.deciding
            width: parent.width; height: visible ? (line.visible ? line.height + Style.space(12) : 0) + choices.height : 0
            focus: face.deciding
            Keys.onPressed: event => {
                if (Style.repeatedAction(event)) { event.accepted = true; return; }
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) face.answer("once");
                else if (event.key === Qt.Key_Escape) face.answer("no");
                else if (face.sharing && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) { sharePick.keysShown = true; sharePick.move(event.key); }
                else if (face.sharing && event.key === Qt.Key_Space && face.approvals.shareMultiple) sharePick.add();
                else if (face.choosing && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) appPick.move(event.key);
                else return;
                event.accepted = true;
            }
            Rectangle {
                id: line
                visible: !face.plainPair
                width: parent.width; height: visible ? lineText.implicitHeight + Style.space(16) : 0
                radius: Style.fieldRadius; color: Theme.tint(Style.fillField)
                Label { id: lineText; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Style.space(12) }
                    text: face.approvals.agentLine; font.family: Style.monoFamily; font.pixelSize: Style.caption; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone }
            }
            // Laid out from the right, the answers in reverse, so they read No … Allow once and wrap, if they must,
            // with Allow once staying where it is.
            Flow {
                id: choices
                width: parent.width
                layoutDirection: Qt.RightToLeft
                anchors { right: parent.right; top: line.bottom; topMargin: face.plainPair ? 0 : Style.space(12) }
                spacing: Style.space(8)
                Repeater {
                    model: [
                        { how: "no", words: face.handing ? face.approvals.handsNo : face.confirming ? Words.tr(face.approvals.confirmNo || "Cancel") : face.sharing || face.choosing ? Words.tr("Cancel") : Words.tr("No"), shown: true,
                          key: face.handing ? Words.tr("Esc") : "" },
                        // What you allow an agent ends: with its turn, or tonight (by morning, once night has come).
                        { how: "task", words: Words.tr("For this task"), shown: !face.plainPair && face.approvals.agentGrantable, key: "" },
                        { how: "tonight", words: Theme.phase === "night" ? Words.tr("Until morning") : Words.tr("Until tonight"), shown: !face.plainPair && face.approvals.agentGrantable, key: "" },
                        { how: "once", words: face.handing ? face.approvals.handsYes : face.choosing ? Words.tr("Open") : face.sharing ? Words.tr("Share") : face.confirming ? Words.tr(face.approvals.confirmYes || "Continue") : Words.tr("Allow once"), shown: !face.choosing || appPick.apps.length > 0,
                          key: face.handing ? Words.tr("Enter") : "" }
                    ].reverse()
                    delegate: Pressable {
                        id: choice
                        required property var modelData
                        visible: modelData.shown
                        raised: true
                        selected: modelData.how === "once"
                        accessibleName: modelData.words
                        // Hands' answers are Tab stops of their own, ringed when focused; Enter and Esc still answer.
                        keyboard: face.handing
                        width: choiceRow.implicitWidth + Style.space(24); height: Style.space(32)
                        radius: height / 2   // inside the Core, buttons are capsules (D10)
                        Row {
                            id: choiceRow
                            anchors.centerIn: parent
                            spacing: Style.space(8)
                            Label { anchors.verticalCenter: parent.verticalCenter; text: choice.modelData.words; font.weight: Font.Medium; elide: Text.ElideNone }
                            // Its key, as the password's Cancel names Esc.
                            Rectangle {
                                visible: choice.modelData.key !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                width: keyLabel.implicitWidth + Style.space(10); height: Style.space(18); radius: height / 2
                                color: "transparent"; border.width: Style.hairline; border.color: Theme.tint(0.18)
                                Label { id: keyLabel; anchors.centerIn: parent; micro: true; text: choice.modelData.key }
                            }
                        }
                        onClicked: face.answer(modelData.how)
                    }
                }
            }
        }

        Rectangle {
            visible: !face.deciding
            width: parent.width; height: Style.field
            radius: Style.fieldRadius
            color: Theme.tint(Style.fillField)
            border.width: face.approvals.failed ? 1 : 0
            border.color: Theme.danger
            transform: Translate { id: shakeX }

            TextInput {
                id: secret
                anchors { left: parent.left; leftMargin: Style.space(16); right: chip.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                echoMode: face.reveal || face.approvals.echo ? TextInput.Normal : TextInput.Password
                passwordCharacter: "•"
                readOnly: face.approvals.busy
                color: Theme.foreground
                font.family: face.reveal ? Style.monoFamily : Style.uiFamily
                font.pixelSize: Style.title; font.weight: Font.Medium
                selectionColor: Theme.accentTint(0.35)
                cursorDelegate: Rectangle { width: 2; color: Theme.accent; visible: secret.cursorVisible && !face.approvals.busy }
                clip: true
                // Wrong: the reason in the danger ink, the field's red hairline beside it (red text plus a hairline).
                Label {
                    anchors.fill: parent; visible: !secret.text; font.pixelSize: Style.title
                    readonly property bool wrong: face.approvals.failed && !face.approvals.busy
                    color: wrong ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textFaint)
                    text: face.approvals.busy ? Words.tr("Checking…") : wrong ? face.approvals.wrongWords : face.approvals.hint
                }
                Keys.onPressed: event => {
                    if (Style.repeatedAction(event)) { event.accepted = true; return; }
                    switch (event.key) {
                    case Qt.Key_Return: case Qt.Key_Enter:
                        if (secret.text && !face.approvals.busy) { face.approvals.submit(secret.text); secret.text = ""; }
                        break;
                    case Qt.Key_Escape: secret.text = ""; face.approvals.cancel(); break;
                    default: return;
                    }
                    event.accepted = true;
                }
            }
            Rectangle {
                id: chip
                anchors { right: parent.right; rightMargin: Style.space(14); verticalCenter: parent.verticalCenter }
                width: chipLabel.implicitWidth + Style.space(16); height: Style.space(22)
                radius: height / 2; color: "transparent"
                border.width: 1; border.color: Theme.tint(0.16)
                Label { id: chipLabel; anchors.centerIn: parent; micro: true
                    text: face.reveal ? Words.tr("Hide") : Words.tr("Show") }
                MouseArea { anchors.fill: parent; anchors.margins: -Style.space(6); cursorShape: Qt.PointingHandCursor
                    onClicked: { face.reveal = !face.reveal; secret.forceActiveFocus(); } }
            }
        }

        // A quiet way out beside the field: Esc says the same, and the key is named on the button.
        Item {
            visible: !face.deciding
            width: parent.width; height: Style.space(28)
            Pressable {
                id: cancelButton
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: cancelRow.implicitWidth + Style.space(20); height: Style.space(28); radius: height / 2
                accessibleName: Words.tr("Cancel")
                onClicked: face.approvals.cancel()
                Row {
                    id: cancelRow
                    anchors.centerIn: parent
                    spacing: Style.space(8)
                    Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Cancel"); font.pixelSize: Style.caption; dim: Style.textDim }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: escLabel.implicitWidth + Style.space(10); height: Style.space(18); radius: height / 2
                        color: "transparent"; border.width: Style.hairline; border.color: Theme.tint(0.18)
                        Label { id: escLabel; anchors.centerIn: parent; micro: true; text: Words.tr("Esc") }
                    }
                }
            }
        }
    }

    // Hands' countdown: from the question's seconds to none, started when a new question comes. The ring runs down
    // smoothly; with Reduce Motion it steps once a second with the number. Hands itself goes on when its time is up
    // (the engine keeps the time); this only shows it.
    QtObject {
        id: countdown
        readonly property int seconds: face.handing ? face.approvals.handsCountdown : 0
        readonly property string question: face.handing ? String(face.approvals.handsAsk?.id ?? "") : ""
        property int remaining: 0
        property real share: 1
        readonly property bool running: face.handing && seconds > 0 && remaining > 0
        function begin() {
            tick.stop(); run.stop();
            remaining = seconds; share = 1;
            if (seconds <= 0) return;
            tick.restart();
            if (!Style.reduceMotion) { run.duration = seconds * 1000; run.restart(); }
        }
        onQuestionChanged: { if (question !== "") face.askedAt = Date.now(); begin(); }
        onSecondsChanged: begin()
    }
    Timer {
        id: tick
        interval: 1000; repeat: true
        onTriggered: {
            countdown.remaining = Math.max(0, countdown.remaining - 1);
            if (Style.reduceMotion) countdown.share = countdown.seconds > 0 ? countdown.remaining / countdown.seconds : 0;
            if (countdown.remaining <= 0) stop();
        }
    }
    NumberAnimation { id: run; target: countdown; property: "share"; from: 1; to: 0; easing.type: Easing.Linear }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 50 }
        NumberAnimation { target: shakeX; property: "x"; to: 8; duration: 70 }
        NumberAnimation { target: shakeX; property: "x"; to: -5; duration: 60 }
        NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 50 }
    }
}
