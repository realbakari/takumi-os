// Messages: the phone's text conversations, newest first, beside the one open, and a field to answer it in place.
// The phone sends what it texts through its own SIM. Where the phone does not share its texts, the page says why,
// and offers the one thing that helps. Up and Down move between conversations at once (nothing glides for a key
// pressed often); typing goes to the answer. Too narrow for both side by side, it shows the list or the one open,
// one at a time: a conversation pressed opens it, and "‹ Conversations" or Esc goes back to the list.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null
    readonly property string blocked: ps ? ps.why("texts") : ""
    readonly property bool ready: !!ps && blocked === "" && ps.threadsState === "ok" && ps.threads.length > 0
    readonly property bool stacked: width < Sizes.threads + Style.stepBlock + Style.stepRegion + Sizes.talkMin
    property bool reading: false           // stacked: the conversation shows, not the list
    readonly property bool listShown: !stacked || !reading
    readonly property bool talkShown: !stacked || reading
    function openThread(t) { ps.openConversation(t); reading = true; }
    function backToList() {
        reading = false;
        page.forceActiveFocus();
        const i = ps.threads.findIndex(t => String(t.thread) === ps.openThread);
        if (i >= 0) list.positionViewAtIndex(i, ListView.Contain);
    }

    function key(event) {
        if (!ready || answer.active && event.key !== Qt.Key_Escape) return false;
        const i = ps.threads.findIndex(t => String(t.thread) === ps.openThread);
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const j = Math.max(0, Math.min(ps.threads.length - 1, (i < 0 ? 0 : i) + (event.key === Qt.Key_Down ? 1 : -1)));
            ps.openConversation(ps.threads[j].thread);
            list.positionViewAtIndex(j, ListView.Contain);
            return true;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { reading = true; answer.take(); return true; }
        if (event.key === Qt.Key_Escape && answer.active) { page.forceActiveFocus(); return true; }
        if (event.key === Qt.Key_Escape && stacked && reading) { backToList(); return true; }
        return false;
    }

    // --- When there is nothing to show ---

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        visible: !page.ready
        glyph: "quote"
        title: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected ? Words.tr("Texts are not shared here") : Words.tr("{name} is not connected", { name: page.ps.name }))
             : page.ps.threadsState === "failed" ? Words.tr("{name} did not send its texts", { name: page.ps.name })
             : page.ps.threadsState === "ok" ? Words.tr("No texts on {name} yet", { name: page.ps.name })
             : Words.tr("Asking {name} for its texts…", { name: page.ps.name })
        detail: !page.ps ? "" : page.blocked !== "" ? page.blocked
              : page.ps.threadsState === "failed" ? (page.ps.threadsWhy || Words.tr("It may be locked, or busy. Unlock it, and look again."))
              : page.ps.threadsState === "ok" ? Words.tr("Conversations show here once the phone has some. A new text also comes into the Core as it arrives.")
              : Words.tr("The first time can take a few seconds while the phone gathers them.")
        verb: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected && page.ps.feature("texts") === "off" ? Words.tr("Turn on texts") : "")
            : page.ps.threadsState === "failed" ? Words.tr("Look again") : ""
        verbGlyph: page.blocked !== "" ? "toggle" : "restart"
        onAct: page.blocked !== "" ? page.ps.turnOn("texts") : page.ps.loadThreads(true)
    }

    // --- The conversations, and the one open ---

    ListView {
        id: list
        visible: page.ready && page.listShown
        // The names stand on the window's margin; a row's light reaches a step past them on both sides.
        x: Sizes.pad - Style.stepItem
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: (page.stacked ? page.width - Sizes.pad * 2 : Sizes.threads) + Style.stepItem * 2
        topMargin: Style.stepRegion
        bottomMargin: Style.stepRegion
        clip: true
        spacing: Style.rowGap
        boundsBehavior: Flickable.StopAtBounds
        model: page.ps ? page.ps.threads : []
        delegate: ThreadRow {
            required property var modelData
            width: list.width
            thread: modelData
            when: page.ps.ago(modelData.time)
            selected: String(modelData.thread) === page.ps.openThread
            onClicked: page.openThread(modelData.thread)
        }
    }
    Rectangle {
        id: divide
        visible: page.ready && !page.stacked
        anchors.left: list.right
        anchors.leftMargin: Style.stepGroup
        anchors.top: list.top
        anchors.bottom: parent.bottom
        width: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Item {
        id: talk
        visible: page.ready && page.talkShown
        anchors.left: page.stacked ? parent.left : divide.right
        anchors.leftMargin: page.stacked ? Sizes.pad : Style.stepRegion
        anchors.right: parent.right
        anchors.rightMargin: Sizes.pad
        anchors.top: parent.top
        anchors.topMargin: Style.stepRegion
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.stepRegion
        readonly property bool group: !!page.ps && !!page.ps.current && page.ps.current.addresses.length > 1

        // Stacked, the way back to the list.
        AppAction {
            id: toList
            visible: page.stacked
            flat: true
            x: -Style.stepItem
            width: toListWords.implicitWidth + Style.stepItem * 2
            height: visible ? toListWords.implicitHeight + Style.stepTight * 2 : 0
            accessibleName: toListWords.text
            onClicked: page.backToList()
            Label {
                id: toListWords
                anchors.centerIn: parent
                text: Words.tr("‹ Conversations")
                font.pixelSize: Style.caption
                color: Theme.withAlpha(toList.ink, Style.textDim)
            }
        }
        Label {
            id: who
            anchors.left: parent.left
            anchors.top: toList.bottom
            anchors.topMargin: page.stacked ? Style.stepTight : 0
            width: Math.min(implicitWidth, parent.width)
            text: page.ps && page.ps.current ? page.ps.current.who : ""
            font.pixelSize: Style.subtitle
            font.weight: Font.DemiBold
        }
        Label {
            id: addresses
            // Beside the name; where both do not fit, under it
            readonly property bool beside: who.width + Style.stepItem + implicitWidth <= parent.width
            x: beside ? who.width + Style.stepItem : 0
            y: beside ? who.y + who.baselineOffset - baselineOffset : who.y + who.height
            width: Math.min(implicitWidth, parent.width - x)
            text: page.ps && page.ps.current && page.ps.current.who !== page.ps.current.addresses.join(", ") ? page.ps.current.addresses.join(", ") : ""
            visible: text !== ""
            dim: Style.textDim
            font.pixelSize: Style.caption
        }
        Label {
            anchors.centerIn: lines
            visible: !!page.ps && page.ps.messagesLoading
            text: Words.tr("Asking {name} for this conversation…", { name: page.ps ? page.ps.name : "" })
            dim: Style.textFaint
            font.pixelSize: Style.body
        }
        // The conversation could not be read: say why, and offer to ask again, rather than a blank page.
        ReadFailed {
            anchors.centerIn: lines
            visible: !!page.ps && !page.ps.messagesLoading && page.ps.messagesWhy !== "" && page.ps.messages.length === 0
            title: Words.tr("Could not read this conversation")
            why: page.ps ? page.ps.messagesWhy : ""
            onRetry: page.ps.loadMessages()
        }
        ListView {
            id: lines
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: addresses.visible && !addresses.beside ? addresses.bottom : who.bottom
            anchors.topMargin: Style.stepItem
            anchors.bottom: told.top
            anchors.bottomMargin: Style.stepGroup
            clip: true
            spacing: Style.stepTight
            boundsBehavior: Flickable.StopAtBounds
            // The newest at the foot, where the answer is typed.
            verticalLayoutDirection: ListView.BottomToTop
            model: {
                if (!page.ps) return [];
                const list = page.ps.messages.slice();
                if (page.ps.sending) list.push({ uid: -1, body: page.ps.sending, mine: true, time: Date.now() / 1000, pending: true });
                return list.reverse();
            }
            delegate: Bubble {
                required property var modelData
                required property int index
                readonly property var older: index + 1 < lines.count ? lines.model[index + 1] : null
                readonly property var newer: index > 0 ? lines.model[index - 1] : null
                width: lines.width
                message: modelData
                pending: !!modelData.pending
                showFrom: talk.group && !modelData.mine && (!older || older.mine || older.from !== modelData.from)
                showTime: !newer || newer.mine !== modelData.mine || newer.time - modelData.time > 600
                when: page.ps.ago(modelData.time) === Style.formatTime(new Date(modelData.time * 1000)) ? Style.formatTime(new Date(modelData.time * 1000))
                    : page.ps.ago(modelData.time) + ", " + Style.formatTime(new Date(modelData.time * 1000))
            }
        }
        EdgeShade { anchors { left: lines.left; right: lines.right; top: lines.top } visible: lines.visible && !lines.atYBeginning }
        // What the last verb said (an answer the phone did not send, and why), over the line it was typed in.
        Label {
            id: told
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: answerRow.top
            anchors.bottomMargin: text !== "" ? Style.stepItem : 0
            height: text !== "" ? implicitHeight : 0
            text: page.ps ? page.ps.saying : ""
            color: page.ps && page.ps.saidBad && !page.ps.working ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
        Row {
            id: answerRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: Style.stepItem
            TypeBox {
                id: answer
                width: Math.max(0, answerRow.width - sendButton.width - answerRow.spacing)
                hint: page.ps && page.ps.current ? Words.tr("Answer {who} from {name}", { who: page.ps.current.who, name: page.ps.name }) : ""
                text: page.ps ? (page.ps.drafts[page.ps.openThread] ?? "") : ""
                onAccepted: page.ps.reply(text)
                onEdited: page.ps.saveDraft(page.ps.openThread, text)
            }
            Button {
                id: sendButton
                anchors.verticalCenter: parent.verticalCenter
                primary: answer.text.trim() !== ""
                glyph: "send"
                text: Words.tr("Send")
                onClicked: { if (answer.text.trim() === "") { answer.take(); return; } page.ps.reply(answer.text); }
            }
        }
    }
}
