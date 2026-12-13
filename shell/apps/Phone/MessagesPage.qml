// Messages: the phone's text conversations, newest first, beside the one open, and a field to answer it in place.
// The phone sends what it texts through its own SIM. Where the phone does not share its texts, the page says why,
// and offers the one thing that helps. Up and Down move between conversations at once (nothing glides for a key
// pressed often); typing goes to the answer.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null
    readonly property string blocked: ps ? ps.why("texts") : ""
    readonly property bool ready: !!ps && blocked === "" && ps.threadsState === "ok" && ps.threads.length > 0

    function key(event) {
        if (!ready || answer.input.activeFocus && event.key !== Qt.Key_Escape) return false;
        const i = ps.threads.findIndex(t => String(t.thread) === ps.openThread);
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const j = Math.max(0, Math.min(ps.threads.length - 1, (i < 0 ? 0 : i) + (event.key === Qt.Key_Down ? 1 : -1)));
            ps.openConversation(ps.threads[j].thread);
            list.positionViewAtIndex(j, ListView.Contain);
            return true;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { answer.take(); return true; }
        if (event.key === Qt.Key_Escape && answer.input.activeFocus) { page.forceActiveFocus(); return true; }
        return false;
    }

    PageHead {
        id: head
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        title: Words.tr("Messages")
        note: page.ready ? Words.n(page.ps.threads.length, "{n} conversation", "{n} conversations") : ""
    }

    // --- When there is nothing to show ---

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        visible: !page.ready
        glyph: "quote"
        title: !page.ps ? "" : page.blocked !== "" ? (page.ps.connected ? Words.tr("Texts are not shared here") : Words.tr("{name} is not connected", { name: page.ps.name }))
             : page.ps.threadsState === "failed" ? Words.tr("{name} did not send its texts", { name: page.ps.name })
             : page.ps.threadsState === "ok" ? Words.tr("No texts on {name} yet", { name: page.ps.name })
             : Words.tr("Asking {name} for its texts…", { name: page.ps.name })
        detail: !page.ps ? "" : page.blocked !== "" ? page.blocked
              : page.ps.threadsState === "failed" ? Words.tr("It may be locked, or busy. Unlock it, and look again.")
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
        visible: page.ready
        anchors.left: parent.left
        anchors.top: head.bottom
        anchors.topMargin: Style.stepGroup
        anchors.bottom: parent.bottom
        width: Sizes.threads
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
            onClicked: page.ps.openConversation(modelData.thread)
        }
    }
    Rectangle {
        id: divide
        visible: page.ready
        anchors.left: list.right
        anchors.leftMargin: Style.stepBlock
        anchors.top: list.top
        anchors.bottom: parent.bottom
        width: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Item {
        id: talk
        visible: page.ready
        anchors.left: divide.right
        anchors.leftMargin: Style.stepRegion
        anchors.right: parent.right
        anchors.top: list.top
        anchors.bottom: parent.bottom

        Label {
            id: who
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            text: page.ps && page.ps.current ? page.ps.current.who : ""
            font.pixelSize: Style.subtitle
            font.weight: Font.DemiBold
        }
        Label {
            id: addresses
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: who.bottom
            text: page.ps && page.ps.current && page.ps.current.who !== page.ps.current.addresses.join(", ") ? page.ps.current.addresses.join(", ") : ""
            visible: text !== ""
            dim: Style.textFaint
            font.pixelSize: Style.caption
        }
        Label {
            anchors.centerIn: lines
            visible: !!page.ps && page.ps.messagesLoading
            text: Words.tr("Asking {name} for this conversation…", { name: page.ps ? page.ps.name : "" })
            dim: Style.textFaint
            font.pixelSize: Style.body
        }
        ListView {
            id: lines
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: addresses.visible ? addresses.bottom : who.bottom
            anchors.topMargin: Style.stepRegion
            anchors.bottom: answerRow.top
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
                width: Math.min(lines.width, Sizes.bubbleMax)
                x: modelData.mine ? lines.width - width : 0
                message: modelData
                pending: !!modelData.pending
                showFrom: !modelData.mine && (!older || older.mine || older.from !== modelData.from)
                showTime: !newer || newer.mine !== modelData.mine || newer.time - modelData.time > 600
                when: page.ps.ago(modelData.time) === Style.formatTime(new Date(modelData.time * 1000)) ? Style.formatTime(new Date(modelData.time * 1000))
                    : page.ps.ago(modelData.time) + ", " + Style.formatTime(new Date(modelData.time * 1000))
            }
        }
        Row {
            id: answerRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: Style.stepItem
            Field {
                id: answer
                width: answerRow.width - sendButton.width - answerRow.spacing
                hint: page.ps && page.ps.current ? Words.tr("Answer {who} from {name}", { who: page.ps.current.who, name: page.ps.name }) : ""
                value: page.ps ? (page.ps.drafts[page.ps.openThread] ?? "") : ""
                onSubmitted: words => page.ps.reply(words)
                Connections {
                    target: answer.input
                    function onTextEdited() { page.ps.saveDraft(page.ps.openThread, answer.value); }
                }
            }
            Button {
                id: sendButton
                anchors.verticalCenter: parent.verticalCenter
                primary: answer.value.trim() !== ""
                glyph: "send"
                text: Words.tr("Send")
                onClicked: { if (answer.value.trim() === "") { answer.take(); return; } page.ps.reply(answer.value); }
            }
        }
    }
}
