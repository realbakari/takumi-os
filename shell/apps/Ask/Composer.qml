// Where you ask: drafts and navigation on the left, voice and send on the right. Hold the microphone and
// speak, let go, and what it heard is written above the field and asked; a short press listens until you stop.
// While Intent asks something that is not a step (a password, "Keep this?"), the question stands over the field
// in amber and the field answers it. While a step waits, Enter approves it and Esc skips it (Shift+Enter for a
// big change); while it works, the button stops it. While you type, the one Takumi command your words already name
// shows under the field (Instant.js): Tab runs it here, without the assistant; Enter still asks.
import QtQuick
import "../Look"
import "../Parts"
import "Instant.js" as Instant

Column {
    id: composer
    property Talk talk: null
    property Ear ear: null
    property bool ready: true            // the assistant is set up
    property string about: ""            // a picture the next question is about: over the field until it is asked or put away
    signal aboutDropped()
    signal send(string text)
    signal approve()
    signal skip()
    signal openRoutines()
    signal openModels()
    signal act(var argv, string words)    // an instant command, run: here, as a conversation of its own
    property var commands: []             // takumi --manifest, as it is
    property string pick: ""              // the choice pressed under the field, over the one typed
    readonly property bool canInstant: !question && !waitingCard && !working && !masking && !recording && !talk?.live
    readonly property bool instantShown: instant !== null
    readonly property var instant: canInstant && input.text.length > 1 && !input.inputMethodComposing ? Instant.match(commands, input.text) : null
    readonly property string instantChoice: instant ? (pick && instant.choices.indexOf(pick) >= 0 ? pick : instant.chosen) : ""
    function runInstant() {
        if (!instant) return false;
        // Through takumi intent run, which checks it is still a command that runs at once and keeps it in the
        // transcript with the way back, so it is in the history and Undo puts it back.
        const said = input.text.trim();
        const argv = ["takumi", "intent", "run", "--said", said].concat(instant.argv.slice(1), instantChoice ? [instantChoice] : []);
        input.text = "";
        pick = "";
        composer.act(argv, said);
        return true;
    }
    spacing: Style.stepItem

    readonly property var question: talk && talk.question && !talk.waitingCard ? talk.question : null
    readonly property var waitingCard: talk && talk.question && talk.waitingCard ? talk.waitingCard : null
    readonly property bool working: talk !== null && talk.live && !question && !waitingCard
    readonly property bool recording: ear !== null && ear.mode !== ""
    Shortcut { sequence: "Escape"; enabled: composer.visible && composer.recording; onActivated: composer.ear.cancel() }
    onVisibleChanged: if (!visible && recording) ear.cancel()
    readonly property bool confirming: question?.kind === "confirm"
    readonly property bool locked: working || waitingCard !== null || confirming || recording || !ready
    // A command can exit or replace a password prompt without an answer.
    // Keep the mask until the old input and its undo history are gone.
    property bool masking: false
    onQuestionChanged: {
        const secret = question?.kind === "secret";
        // A routine can ask for input while an unsent request is parked here.
        // Never promote a partial answer to a request on failure or Stop.
        if (question && !masking && input.heldDraft === undefined) input.heldDraft = input.text;
        if (masking || question || input.heldDraft !== undefined) input.text = "";
        masking = secret;
        if (!question && input.heldDraft !== undefined) {
            input.text = input.heldDraft;
            input.heldDraft = undefined;
        }
    }
    function focusField() { input.forceActiveFocus(); }
    readonly property bool canRecall: !locked && !masking && !talk?.live && !input.inputMethodComposing && !input.text
    readonly property bool canBrowse: visible && ready && !talk?.live && !question && !waitingCard && !masking && !recording && !input.inputMethodComposing
    onCanBrowseChanged: if (!canBrowse && actions?.visible) actions.dismiss()
    Connections {
        target: input
        function onTextChanged() {
            if (!composer.instant) composer.pick = "";
            if (input.text && composer.ear?.problem) composer.ear.dismiss();
        }
    }
    function recall(request) {
        // Restore the question only. Answers, commands and past approvals
        // never enter the draft or leave the computer through this action.
        if (!canRecall || !request || request.length > input.maximumLength) return;
        input.text = request;
        input.cursorPosition = input.length;
        focusField();
    }
    function submit(deliberate) {
        if (!ready || recording || input.inputMethodComposing) return;
        if (waitingCard) {
            if ((talk.question.careful || (waitingCard.risk ?? 0) >= 2) && !deliberate) { nudge(); return; }
            if (talk.ready()) composer.approve();
            return;
        }
        if (question) {
            if (question.careful && !deliberate) { nudge(); return; }
            if (!talk.ready()) return;
            const value = question.kind === "confirm" ? "yes" : input.text;
            input.text = "";
            talk.reply(value);
            return;
        }
        if (working || !input.text.trim()) return;
        composer.send(input.text.trim());
        input.text = "";
    }
    function backOut() {
        if (waitingCard) { composer.skip(); return; }
        if (question && question.kind === "confirm") { talk.reply("no"); return; }
        if (ear && ear.mode !== "") { ear.cancel(); return; }
        if (input.text) { input.text = ""; return; }
        if (about) { composer.aboutDropped(); return; }
        if (talk && talk.live) talk.stop();
    }
    // Enter that does nothing (a big change wants Shift+Enter) shakes the field, when motion is allowed.
    function nudge() { if (!Style.reduceMotion) shake.restart(); }

    // The picture, small, and what of it is sent.
    Item {
        id: subject
        visible: composer.about !== "" && !composer.question && !composer.waitingCard
        width: composer.width
        height: Style.space(40)
        Rectangle {
            id: shown
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(56); height: Style.space(36)
            radius: Style.space(4)
            color: Theme.tint(Style.fillTile)
            Image {
                anchors { fill: parent; margins: Style.hairline }
                source: composer.about ? "file://" + composer.about.split("/").map(encodeURIComponent).join("/") : ""
                sourceSize.width: Style.space(160)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                clip: true
            }
            Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: Style.hairline; border.color: Theme.tint(Style.rimMid) }
        }
        Column {
            anchors { left: shown.right; leftMargin: Style.stepGroup; right: away.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            Label { width: parent.width; text: Words.tr("About this picture") }
            Label { width: parent.width; text: Words.tr("Its words are read here and sent with your question; the picture is not"); font.pixelSize: Style.caption; font.weight: Font.Normal; dim: Style.textDim }
        }
        AppAction {
            id: away
            flat: true
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: Style.space(30); height: width
            accessibleName: Words.tr("Ask without the picture")
            onClicked: { composer.aboutDropped(); composer.focusField(); }
            Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall }
        }
    }

    // What it heard, or why it heard nothing; what a question asks.
    Item {
        width: composer.width
        height: line.implicitHeight
        visible: line.text !== ""
        Rectangle {
            id: dot
            visible: composer.question !== null
            anchors { left: parent.left; verticalCenter: line.verticalCenter }
            width: Style.threadNode; height: width; radius: width / 2
            color: Theme.waiting
        }
        Label {
            id: line
            anchors { left: dot.visible ? dot.right : parent.left; leftMargin: dot.visible ? Style.stepItem : 0; right: parent.right }
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            verticalAlignment: Text.AlignTop
            readonly property int secondsLeft: composer.question && composer.question.deadline > 0 ? Math.max(0, Math.ceil((composer.question.deadline - clock.now) / 1000)) : 0
            text: composer.question ? composer.question.prompt + (secondsLeft > 0 ? "  " + Words.tr("Goes back in {n} s", { n: secondsLeft }) : "")
                : composer.ear && composer.ear.mode === "listening" ? (mic.pressed ? Words.tr("Listening… let go to send") : Words.tr("Listening…"))
                : composer.ear && composer.ear.mode === "writing" ? Words.tr("Writing it down on this computer…")
                : composer.ear && composer.ear.problem ? composer.ear.problem
                : composer.talk && composer.talk.wrong ? composer.talk.note : ""
            color: composer.talk && composer.talk.wrong && !composer.question ? Theme.dangerText : Theme.foreground
            font.pixelSize: composer.question ? Style.subtitle : Style.body
            opacity: composer.question || composer.talk?.wrong ? 1 : Style.textDim
        }
        Timer { id: clock; property real now: Date.now(); interval: 250; repeat: true; running: composer.question !== null && composer.question.deadline > 0; onTriggered: now = Date.now() }
    }

    // Setup is a local command. Its download and installation questions use
    // the ordinary confirmation flow, without sending anything to Intent.
    AskButton {
        visible: !!composer.ear?.needsSetup && composer.canRecall
        text: Words.tr("Set up dictation")
        onClicked: {
            composer.ear.dismiss();
            composer.focusField();
            composer.act(["takumi", "voice", "setup"], text);
        }
    }

    Rectangle {
        id: bar
        width: composer.width
        readonly property int control: AskStyle.tab
        readonly property int inset: Style.stepSnug
        height: Math.max(control + inset * 2, (hint.visible ? hint.implicitHeight : input.height) + Style.stepBlock)
        radius: Style.fieldRadius
        color: Theme.surface
        border.width: Style.hairline
        // A wait is said once, amber, on its card's rail and words (StepCard.qml) or the dot beside a question:
        // the field's rim stays neutral.
        border.color: composer.talk?.wrong ? Theme.danger
            : composer.recording ? Theme.accent : input.activeFocus && composer.ready ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
        transform: Translate { id: shakeAt; x: 0 }
        SequentialAnimation {
            id: shake
            NumberAnimation { target: shakeAt; property: "x"; to: Style.stepSnug; duration: AskStyle.shakeStep }
            NumberAnimation { target: shakeAt; property: "x"; to: -Style.stepSnug; duration: AskStyle.shakeStep }
            NumberAnimation { target: shakeAt; property: "x"; to: 0; duration: AskStyle.shakeStep }
        }

        AppAction {
            id: more
            x: bar.inset
            anchors.verticalCenter: parent.verticalCenter
            width: bar.control; height: width
            radius: Style.slotRadius
            visible: composer.ready && !composer.talk?.live && !composer.question && !composer.waitingCard && !composer.recording
            enabled: composer.canBrowse
            flat: true
            color: down ? Theme.tint(Style.fillPressed) : actions.visible || hovered ? Theme.tint(Style.fillHover) : "transparent"
            accessibleName: Words.tr("More actions")
            Accessible.description: "Ctrl+Space"
            onClicked: actions.show()
            Icon {
                anchors.centerIn: parent
                // These controls never scroll. A clipped software layer can
                // leave the glyph blank on a scaled display.
                layer.enabled: false
                name: "cross"
                rotation: 45
                color: Theme.foreground
            }
        }

        // The microphone: held, it listens until let go; its five bars follow your voice in the accent, the one
        // thing that moves while it listens.
        Rectangle {
            id: mic
            anchors.right: go.left
            anchors.rightMargin: Style.stepHair
            anchors.verticalCenter: parent.verticalCenter
            visible: !composer.question && !composer.waitingCard && !composer.working
            width: bar.control; height: width
            radius: Style.slotRadius
            color: pressed ? Theme.tint(Style.fillPressed) : pointer.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            readonly property bool pressed: pointer.pressed
            enabled: composer.ready && !!composer.ear && !input.text && !input.preeditText && !composer.talk?.live
            opacity: enabled ? 1 : Style.textFaint
            readonly property string accessibleName: Words.tr("Hold to talk")
            Accessible.role: Accessible.Button
            Accessible.name: accessibleName
            // From the keyboard it listens until you stop speaking, and the line has the keys again: Esc there ends it.
            function listen() {
                if (!visible || !enabled) return;
                if (composer.recording) composer.ear.release(false);
                else composer.ear.begin(false);
                input.forceActiveFocus();
            }
            activeFocusOnTab: true
            FocusRing {}
            Keys.onPressed: event => {
                if (event.isAutoRepeat || ![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) return;
                event.accepted = true;
                listen();
            }
            Accessible.onPressAction: listen()
            // A lost grab and a right click must never send a recording.
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                property real downAt: 0
                onPressed: mouse => {
                    if (composer.ear.mode === "writing") { mouse.accepted = false; return; }
                    // A second tap ends the phrase immediately.
                    if (composer.recording) { downAt = 0; return; }
                    downAt = Date.now();
                    input.forceActiveFocus();
                    composer.ear.begin(true);
                }
                onCanceled: composer.ear?.cancel()
                onReleased: composer.ear?.release(Date.now() - downAt < AskStyle.holdTap)
            }
            Icon {
                anchors.centerIn: parent
                visible: !composer.ear || composer.ear.mode !== "listening"
                layer.enabled: false
                name: "mic"
                size: Style.icon
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Row {
                anchors.centerIn: parent
                visible: composer.ear !== null && composer.ear.mode === "listening"
                spacing: AskStyle.bar
                Repeater {
                    model: 5
                    delegate: Rectangle {
                        required property int index
                        readonly property real shape: [0.55, 0.8, 1, 0.8, 0.55][index]
                        anchors.verticalCenter: parent.verticalCenter
                        width: AskStyle.bar; radius: width / 2
                        height: Math.max(AskStyle.bar, AskStyle.ring * shape * (0.25 + 0.75 * (composer.ear ? composer.ear.level : 0)))
                        color: Theme.accent
                    }
                }
            }
        }

        Item {
            id: field
            anchors {
                left: parent.left; right: parent.right
                leftMargin: more.visible ? more.x + more.width + Style.stepSnug : Style.stepBlock
                rightMargin: go.visible ? bar.inset + go.width + (mic.visible ? mic.width + Style.stepHair : 0) + Style.stepSnug : Style.stepBlock
            }
            height: parent.height
            TextInput {
                id: input
                property var heldDraft
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                // Keep a draft behind a live approval without covering the
                // approval shortcuts or losing keyboard focus.
                opacity: composer.locked ? 0 : 1
                wrapMode: composer.masking ? TextInput.NoWrap : TextInput.Wrap
                height: Math.min(implicitHeight, Style.field * 2)
                readOnly: composer.locked
                echoMode: composer.masking ? TextInput.Password : TextInput.Normal
                passwordCharacter: "•"
                color: Theme.foreground
                font.family: Style.uiFamily
                font.pixelSize: Style.subtitle
                selectionColor: Theme.accentTint(Style.fillSelection)
                selectedTextColor: Theme.foreground
                cursorDelegate: Caret {}
                clip: true
                focus: true
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: composer.question?.prompt || hint.text
                Accessible.description: composer.question ? hint.text : ""
                Accessible.passwordEdit: echoMode === TextInput.Password
                Keys.onPressed: event => {
                    if (input.inputMethodComposing) return;
                    if (Style.repeatedAction(event)) { event.accepted = true; return; }
                    if (event.key === Qt.Key_Space && event.modifiers === Qt.ControlModifier && composer.canBrowse) {
                        event.accepted = true;
                        if (!event.isAutoRepeat) actions.show();
                        return;
                    }
                    switch (event.key) {
                    case Qt.Key_Return: case Qt.Key_Enter: composer.submit((event.modifiers & Qt.ShiftModifier) !== 0); break;
                    case Qt.Key_Escape: composer.backOut(); break;
                    case Qt.Key_Tab: if (!composer.runInstant()) return; break;
                    default: return;
                    }
                    event.accepted = true;
                }
            }
            Label {
                id: hint
                anchors { left: parent.left; leftMargin: composer.locked ? 0 : Style.hintPast; right: parent.right; verticalCenter: parent.verticalCenter }
                visible: composer.locked || (!input.text && !input.preeditText)
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                Accessible.ignored: true
                text: composer.recording ? Words.tr("Esc to cancel")
                    : !composer.ready ? Words.tr("Choose a provider above")
                    : composer.waitingCard && !input.activeFocus ? Words.tr("Approve or skip it on the card")
                    : composer.waitingCard ? ((composer.waitingCard.risk ?? 0) >= 2 ? Words.tr("Shift+Enter approves the big change · Esc skips it") : Words.tr("Enter approves · Esc skips"))
                    : composer.question && composer.question.kind === "confirm" ? (composer.question.careful ? Words.tr("Shift+Enter for yes · Esc for no") : Words.tr("Enter for yes · Esc for no"))
                    : composer.question ? (composer.question.kind === "secret" ? Words.tr("Type it; it is never shown or sent to the assistant") : Words.tr("Type the answer, then Enter"))
                    // The conversation above says what it is doing ("Thinking…"); the field says only how to stop it.
                    : composer.working ? (composer.talk.stopped ? Words.tr("Stopping…") : Words.tr("Esc stops it"))
                    : field.width < Style.space(142) ? Words.tr("Ask") : Words.tr("Ask for something")
                dim: Style.textDim
                font.pixelSize: Style.subtitle
                font.weight: Font.Normal
            }
            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onPressed: input.forceActiveFocus() }
        }

        // The command your words name, said as the Palette says it, its exact line beside it, its choices to press;
        // Tab (or a press) runs it. It hangs under the field in the room of the line under it (AskPage hides
        // Earlier and the engine while it shows), so nothing moves as it comes and goes.
        Pressable {
            id: instantRow
            visible: composer.instant !== null
            x: -Style.stepTight
            y: bar.height + Style.stepSnug
            width: Math.min(bar.width + Style.stepTight * 2, instantLine.implicitWidth + Style.stepTight * 2)
            height: AskStyle.button
            clip: true
            radius: Style.slotRadius
            keyboard: true
            accessibleName: Words.tr("Run {what} now", { what: instantTitle.text }) + (composer.instantChoice ? ", " + composer.instantChoice : "")
            onClicked: composer.runInstant()
            Row {
                id: instantLine
                x: Style.stepTight
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepItem
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: tabWord.implicitWidth + Style.stepSnug * 2
                    height: tabWord.implicitHeight + Style.stepHair * 2
                    radius: Style.stepTight
                    color: Theme.tint(Style.fillTile)
                    border.width: Style.hairline
                    border.color: Theme.tint(Style.lineHair)
                    Label { id: tabWord; anchors.centerIn: parent; text: Words.tr("Tab"); font.pixelSize: Style.micro; font.weight: Font.Medium; dim: Style.textDim }
                }
                Label {
                    id: instantTitle
                    anchors.verticalCenter: parent.verticalCenter
                    text: composer.instant ? Words.tr(composer.instant.title) : ""
                    font.weight: Font.Medium
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.stepSnug
                    visible: composer.instant !== null && composer.instant.choices.length > 0 && composer.instant.choices.length <= 4
                    Repeater {
                        model: composer.instant ? composer.instant.choices : []
                        delegate: Pressable {   // keys: the choice typed after the request
                            required property string modelData
                            anchors.verticalCenter: parent.verticalCenter
                            width: choiceWord.implicitWidth + Style.stepItem * 2
                            height: choiceWord.implicitHeight + Style.stepSnug * 2
                            radius: Style.stepTight
                            raised: true
                            selected: composer.instantChoice === modelData
                            accessibleName: modelData
                            onClicked: composer.pick = composer.instantChoice === modelData ? "" : modelData
                            Label { id: choiceWord; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Style.caption; dim: parent.selected ? 1 : Style.textDim }
                        }
                    }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    // Ends in an ellipsis where the field ends, never a letter cut in half.
                    width: Math.max(0, Math.min(implicitWidth, bar.width - Style.stepTight - x))
                    elide: Text.ElideRight
                    text: composer.instant ? composer.instant.line + (composer.instantChoice ? " " + composer.instantChoice : "") : ""
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                }
            }
        }

        // Send, or stop while it works.
        Pressable {   // keys: Enter sends, Esc stops
            id: go
            readonly property bool stopping: composer.working || composer.recording
            anchors.right: parent.right
            anchors.rightMargin: bar.inset
            visible: !composer.confirming && !composer.waitingCard
            // A translated Stop label must not push the microphone out from
            // under a held pointer. Reserve one button for each while recording.
            width: stopWord.visible ? stopWord.implicitWidth + Style.stepBlock : bar.control
            height: bar.control
            anchors.verticalCenter: parent.verticalCenter
            radius: Style.slotRadius
            raised: false
            readonly property bool sendable: !composer.locked && !input.inputMethodComposing && (composer.question ? input.text.length > 0 : input.text.trim() !== "")
            enabled: stopping || sendable
            color: sendable ? Theme.accent : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
            opacity: enabled ? 1 : Style.textFaint
            accessibleName: stopping ? Words.tr("Stop") : Words.tr("Send")
            onClicked: {
                if (composer.recording) composer.ear.cancel();
                else if (composer.working) composer.talk.stop();
                else composer.submit(false);
            }
            Icon {
                anchors.centerIn: parent
                visible: !stopWord.visible
                layer.enabled: false
                name: composer.recording ? "stop" : "send"
                size: Style.icon
                color: go.sendable ? Theme.accentInk : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Label {
                id: stopWord
                anchors.centerIn: parent
                visible: go.stopping && !composer.recording
                text: Words.tr("Stop")
                font.weight: Font.DemiBold
            }
        }
    }

    // Keep the menu outside the Column's layout. Opening it must never move
    // the transcript or resize the field. A short window scrolls the choices.
    Item {
        id: actions
        parent: composer.Window.window?.contentItem ?? null
        anchors.fill: parent
        z: 1
        visible: false
        property point origin
        readonly property var entries: (composer.canRecall ? [
            { icon: "pulse", label: Words.tr("Which apps are running?") },
            { icon: "drive", label: Words.tr("How much space is free?") }
        ] : []).concat([
            { icon: "history", label: Words.tr("Routines"), page: "routines" },
            { icon: "chip", label: Words.tr("Models"), page: "models" }
        ])
        function show() {
            if (!composer.canBrowse || !parent) return;
            origin = bar.mapToItem(actions, bar.inset, 0);
            visible = true;
            choices.currentIndex = 0;
            choices.positionViewAtBeginning();
            choices.forceActiveFocus();
        }
        function dismiss() {
            if (!visible) return;
            visible = false;
            if (composer.visible) composer.focusField();
        }
        function choose(entry) {
            if (!visible || !composer.canBrowse || !entry) return;
            dismiss();
            if (entry.page === "routines") composer.openRoutines();
            else if (entry.page === "models") composer.openModels();
            else composer.recall(entry.label);
        }
        onWidthChanged: dismiss()
        onHeightChanged: dismiss()
        Window.onActiveChanged: if (!Window.active) dismiss()
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: actions.dismiss()
            onWheel: wheel => wheel.accepted = true
        }
        Elevation { anchors.fill: palette; radius: palette.radius; level: 16 }
        Rectangle {
            id: palette
            x: Math.min(actions.origin.x, actions.width - width - Style.stepItem)
            y: actions.origin.y - height - Style.stepTight
            width: Math.min(Style.space(256), actions.width - Style.stepItem * 2)
            readonly property int room: Math.max(0, actions.origin.y - Style.stepItem)
            readonly property int viewport: room >= Style.coreHeight + AskStyle.button * 2 ? room - Style.coreHeight : room
            height: Math.min(choices.count * AskStyle.button + Style.stepTight * 2, viewport)
            radius: Style.rowRadius
            color: Theme.surface
            border.width: Style.hairline
            border.color: Theme.tint(Style.lineHair)
            ListView {
                id: choices
                anchors { fill: parent; margins: Style.stepTight }
                clip: true
                model: actions.entries
                keyNavigationWraps: true
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false
                property bool pointed: false        // the pointer chose it: the list stays where it is, under the pointer
                onCurrentIndexChanged: if (!pointed) choiceFollow.row(currentIndex)
                Follow { id: choiceFollow; view: choices }
                Fades { view: choices; ground: Theme.surface }
                Accessible.role: Accessible.PopupMenu
                Accessible.name: more.accessibleName
                onActiveFocusChanged: if (!activeFocus) actions.visible = false
                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space:
                        if (event.isAutoRepeat) break;
                        if (event.modifiers & Qt.ControlModifier) actions.dismiss();
                        else actions.choose(actions.entries[currentIndex]);
                        break;
                    case Qt.Key_Escape: case Qt.Key_Tab: case Qt.Key_Backtab: actions.dismiss(); break;
                    case Qt.Key_Up: case Qt.Key_Down: case Qt.Key_Control: case Qt.Key_Shift: return;
                    default: actions.dismiss(); return;
                    }
                    event.accepted = true;
                }
                delegate: Pressable {   // keys: the arrows, then Enter
                    id: choice
                    required property int index
                    required property var modelData
                    width: choices.width
                    height: AskStyle.button
                    radius: Style.slotRadius
                    selected: ListView.isCurrentItem
                    Accessible.role: Accessible.MenuItem
                    accessibleName: modelData.label
                    onHoveredChanged: if (hovered) { choices.pointed = true; choices.currentIndex = index; choices.pointed = false; }
                    onClicked: actions.choose(modelData)
                    Icon {
                        id: mark
                        anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        name: choice.modelData.icon
                        color: Theme.foreground
                    }
                    Label {
                        anchors { left: mark.right; right: parent.right; margins: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: choice.modelData.label
                        font.weight: Font.Normal
                    }
                }
            }
        }
    }

    // A confirm's two answers, as buttons too.
    Row {
        anchors.right: parent.right
        spacing: Style.stepSnug
        visible: composer.question !== null && composer.question.kind === "confirm"
        AskButton { text: Words.tr("Not now"); onClicked: composer.talk.reply("no") }
        AskButton { text: Words.tr("Go ahead"); primary: true; guarded: true; careful: !!composer.question?.careful; onClicked: composer.submit(true) }
    }
}
