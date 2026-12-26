// The Ask page: the conversations Intent kept, oldest at the top and the one going on now at the bottom, over the
// field. A conversation started in the Core (typed, or Super+Space held and spoken) appears here as Intent writes
// it down, its words as they were heard. With no assistant set up, the page offers to set one up instead.
import QtQuick
import "../Look"
import "../Parts"
import "History.js" as History

Item {
    id: page
    clip: true
    property AskState store: null
    property Talk talk: null
    property Ear ear: null
    property string why: ""                    // why Intent could not be asked, when it was not set up
    signal ask(string text)
    signal setUp(string engine)
    signal goOn(string routine, int step)
    signal openRoutines()
    signal act(var argv, string words)
    readonly property bool needsSetup: !store.ready || why !== ""
    readonly property bool talkShown: talk.meta.kind === "ask" || talk.meta.kind === "routine" || talk.meta.kind === "act"
    property string about: ""             // a picture the next question is about
    signal aboutDropped()
    function turn(by) { list.turn(by); }
    function focusField() { composer.focusField(); }

    signal openModels()
    readonly property bool wide: width >= Style.space(880)
    property bool pinned: true
    property bool overlay: false
    property string selectedId: ""
    readonly property string subject: {
        if (needsSetup) return "";              // the page says what to do first
        const active = selectedId ? store.run(selectedId) : null;
        const latest = store.runs[store.runs.length - 1];
        const entry = active || (talkShown && talk.live ? talk.meta : latest);
        // Its title, not the whole sentence: the sentence is right there under the bar.
        return entry?.routine || History.title(entry?.request || "");
    }
    readonly property bool historyOpen: list.count > 0 && (wide ? pinned : overlay)
    readonly property int inset: wide && historyOpen ? history.width : 0
    property int maximumMeasure: Style.space(740)
    readonly property int measure: Math.max(1, Math.min(maximumMeasure, width - inset - AskStyle.pad * 2))
    onWideChanged: {
        if (overlay) focusField();
        overlay = false;
    }
    onVisibleChanged: if (!visible) overlay = false

    function toggleHistory() {
        if (!list.count) return;
        if (wide) pinned = !pinned;
        else overlay = !overlay;
        if (historyOpen && !wide) history.search();
        else focusField();
    }
    function searchHistory() {
        if (!list.count) return;
        if (wide) pinned = true;
        else overlay = true;
        history.search();
    }
    function jumpTo(id) {
        const index = store.runs.findIndex(r => r.id === id);
        if (index < 0) return;
        overlay = false;
        focusField();
        list.cancelFlick();
        list.following = false;
        selectedId = id;
        if (talkShown && id === talk.runId) list.positionViewAtEnd();
        else list.positionViewAtIndex(index, ListView.Beginning);
    }

    // Overlay the transcript on small screens so opening history never
    // reflows the conversation or moves the draft's cursor.
    Rectangle {
        anchors.fill: parent
        visible: page.historyOpen && !page.wide
        z: 2
        color: Theme.withAlpha(Theme.background, Style.textFaint)
        MouseArea { anchors.fill: parent; onClicked: page.toggleHistory(); onWheel: wheel => wheel.accepted = true }
    }
    HistoryRail {
        id: history
        z: 3
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        visible: page.historyOpen
        width: Math.min(Style.space(264), page.width - Style.stepRegionWide)
        runs: page.store.runs
        selectedId: page.selectedId || (runs.length ? runs[runs.length - 1].id : "")
        locked: page.talk.live || page.store.deleting
        onRemove: rid => page.store.deleteHistory(rid)
        onJump: rid => page.jumpTo(rid)
        onDismiss: page.toggleHistory()
    }

    Connections {
        target: page.store
        function onDeleteFailed(code) { history.failed(code); }
        function onDeleted(rid) {
            history.reset();
            // The drawer disables the composer. Close it before restoring
            // keyboard focus even when a different conversation was deleted.
            page.overlay = false;
            if (rid === "--all" || rid === page.selectedId) list.resume();
            // The last response also lives in the footer until another request starts.
            if (!page.talk.live && (rid === "--all" || page.talk.runId === rid)) {
                page.talk.meta = {};
                page.talk.runId = "";
                page.talk.cards = [];
                page.talk.cardModel.clear();
                page.talk.said = "";
                page.talk.lastLine = "";
            }
            if (page.visible) page.focusField();
        }
    }

    // Requests can also start through IPC or Routines, without Composer.send.
    Connections {
        target: page.talk
        function onLiveChanged() { if (page.talk.live) { history.reset(); list.resume(); } }
        // An answer taller than the page is read from its first line, not its last.
        function onEndedChanged() { if (page.talk.ended) Qt.callLater(() => { const answer = list.footerItem?.answer; if (answer && list.following && answer.height > list.height - Style.stepRegionWide) list.bring(answer); }); }
        function onQuestionChanged() {
            if (page.talk.question) {
                list.resume();
                if (page.visible) page.focusField();
            }
        }
    }

    ListView {
        id: list
        anchors { top: parent.top; bottom: composerBox.top; left: parent.left; leftMargin: page.inset; right: parent.right }
        visible: !page.needsSetup
        enabled: !(page.overlay && page.historyOpen)
        clip: true
        model: page.store.runModel
        spacing: Style.stepRegionWide
        boundsBehavior: Flickable.StopAtBounds
        Fades { view: list }
        header: Item { width: list.width; height: AskStyle.pad }
        // Follow the newest while you are at the bottom; reading further up, the view stays where you are.
        property bool following: true
        // A page up or down, or to the first or the last (Page Up, Page Down, Ctrl+Home, Ctrl+End).
        function turn(by) {
            const least = originY, most = Math.max(least, originY + contentHeight - height);
            cancelFlick();
            contentY = Math.max(least, Math.min(most, by === -Infinity ? least : by === Infinity ? most : contentY + by * Math.max(1, height - Style.stepRegionWide)));
            following = contentY >= most - 1;
        }
        function followEnd() { if (following && !moving) positionViewAtEnd(); }
        function resume() {
            page.overlay = false;
            page.selectedId = "";
            cancelFlick();
            following = true;
            Qt.callLater(followEnd);
        }
        // Opened in place: brought into sight, its end where it fits, its beginning where it does not.
        function bring(item) {
            following = false;
            forceLayout();   // what just opened has its height now, not a frame later
            const top = item.mapToItem(contentItem, 0, 0).y - Style.stepBlock, low = top + item.height + Style.stepBlock * 2 - height;
            const least = originY, most = Math.max(least, originY + contentHeight - height);
            if (contentY < low || contentY > top) contentY = Math.max(least, Math.min(most, Math.min(top, Math.max(low, contentY))));
        }
        onHeightChanged: if (following) Qt.callLater(followEnd)
        onMovementStarted: following = false
        onMovementEnded: {
            following = atYEnd;
            const at = indexAt(width / 2, contentY + Style.stepRegionWide);
            if (following) page.selectedId = "";
            else if (at >= 0) page.selectedId = page.store.runModel.get(at).rid;
        }
        onContentHeightChanged: if (following) Qt.callLater(followEnd)
        delegate: Item {
            id: row
            required property string rid
            required property string json
            readonly property var run: JSON.parse(json)
            readonly property bool hidden: page.talkShown && rid === page.talk.runId
            width: list.width
            height: hidden ? 0 : view.implicitHeight
            visible: !hidden
            RunView {
                id: view
                x: (list.width - width) / 2
                width: page.measure
                run: row.run
                store: page.store
                fromHere: page.store.mine[row.rid] === true
                onInspecting: list.following = false
                onOpened: item => list.bring(item)
                canRecall: composer.canRecall
                onRecall: request => composer.recall(request)
                onGoOn: (routine, step) => page.goOn(routine, step)
                onOpenRoutines: page.openRoutines()
                onAct: (argv, words) => page.act(argv, words)
            }
        }
        footer: Item {
            readonly property Item answer: live.answer
            width: list.width
            height: (live.visible ? live.implicitHeight + Style.stepRegionWide : 0) + AskStyle.pad
            RunView {
                id: live
                x: (list.width - width) / 2
                y: Style.stepRegionWide
                width: page.measure
                visible: page.talkShown
                talk: page.talk
                store: page.store
                run: page.store.run(page.talk.runId) ?? { request: page.talk.meta.request ?? "", kind: page.talk.meta.kind, routine: page.talk.meta.routine ?? "", at: page.talk.meta.at ?? "" }
                onApprove: if (page.talk.ready()) page.talk.reply("yes")
                onSkip: page.talk.reply("no")
                onInspecting: list.following = false
                onOpened: item => list.bring(item)
                canRecall: composer.canRecall
                onRecall: request => composer.recall(request)
                onGoOn: (routine, step) => page.goOn(routine, step)
                onOpenRoutines: page.openRoutines()
                onAct: (argv, words) => page.act(argv, words)
            }
        }
    }

    // Nothing asked yet.
    Flickable {
        id: ideas
        Follow { view: ideas }
        Fades { view: ideas }
        anchors.fill: list
        visible: !page.needsSetup && list.count === 0 && !page.talkShown
        clip: true
        contentHeight: Math.max(height, empty.implicitHeight + 2 * AskStyle.pad)
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: empty
            x: (parent.width - width) / 2
            y: (parent.height - height) / 2
            width: page.measure
            spacing: Style.stepGroup
            Centred {
                width: parent.width
                text: Words.tr("Ask your computer to do something")
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
            }
            Centred {
                width: parent.width
                text: Words.tr("Review each step before it runs. Changes need your approval. Save what worked as a routine to run every morning, at login or when you plug in.")
                dim: Style.textDim
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Style.stepTight
                Repeater {
                    model: [Words.tr("Turn on the night light and dim the screen to 40"), Words.tr("Make everything a little bigger"), Words.tr("Install Docker")]
                    delegate: Pressable {
                        keyboard: true
                        required property string modelData
                        // A long example in a longer language wraps inside the page's width rather than run past it.
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(example.implicitWidth + Style.stepRegion, page.measure)
                        height: Math.max(AskStyle.button, example.height + Style.stepTight * 2)
                        radius: Style.buttonRadius
                        accessibleName: Words.tr("Ask: {request}", { request: modelData })
                        onClicked: page.ask(modelData)
                        Centred {
                            id: example
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, page.measure - Style.stepRegion)
                            text: Words.tr("“{request}”", { request: parent.modelData })
                            dim: Style.textDim
                        }
                    }
                }
            }
        }
    }

    Flickable {
        id: setupView
        anchors.fill: list
        visible: page.needsSetup
        enabled: list.enabled
        clip: true
        contentHeight: Math.max(height, setup.implicitHeight + AskStyle.pad * 2)
        boundsBehavior: Flickable.StopAtBounds
        Follow { view: setupView }
        Fades { view: setupView }
        SetupPanel {
            id: setup
            width: Math.min(page.measure, Style.space(416))
            x: Math.round((setupView.width - width) / 2)
            y: Math.round((setupView.contentHeight - height) / 2)
            talk: page.talk
            why: page.why
            onSetUp: engine => page.setUp(engine)
        }
    }

    AppAction {
        anchors { horizontalCenter: list.horizontalCenter; bottom: list.bottom; bottomMargin: Style.stepItem }
        visible: list.visible && !list.atYEnd && !list.following && list.height > height * 2
        width: Style.space(34); height: width
        color: down || hovered ? Theme.surface : Theme.background
        accessibleName: Words.tr("Now")
        onClicked: { list.resume(); page.focusField(); }
        Icon { anchors.centerIn: parent; name: "chevron"; rotation: 90; size: Style.iconSmall; color: Theme.foreground }
    }

    // The field, at the bottom, on the window's ground.
    Rectangle {
        id: composerBox
        enabled: !(page.overlay && page.historyOpen)
        color: Theme.background
        anchors { left: parent.left; leftMargin: page.inset; right: parent.right; bottom: parent.bottom }
        height: composer.implicitHeight + Style.stepGroup * 2 + (context.visible ? context.height : 0)
        Item {
            id: context
            visible: (!page.needsSetup || list.count > 0) && page.height >= Style.space(340)
            // The instant command takes this line's room while it shows (Composer.qml).
            opacity: composer.instantShown ? 0 : 1
            enabled: !composer.instantShown
            anchors { top: composer.bottom; horizontalCenter: composer.horizontalCenter }
            width: composer.width
            height: Style.space(34)
            AppAction {
                id: earlier
                flat: true
                visible: list.count > 0
                anchors.bottom: parent.bottom
                height: Style.space(30)
                radius: Style.buttonRadius
                width: Math.min(parent.width * 0.44, earlierLabel.implicitWidth + Style.iconSmall + Style.stepRegionWide)
                accessibleName: Words.tr("Earlier")
                selected: page.historyOpen
                onClicked: page.toggleHistory()
                Icon {
                    id: earlierIcon
                    anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    name: "history"; color: page.historyOpen ? Theme.accent : Theme.foreground; size: Style.iconSmall
                }
                Label {
                    id: earlierLabel
                    anchors { left: earlierIcon.right; leftMargin: Style.stepSnug; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    text: Words.tr("Earlier")
                    font.pixelSize: Style.caption
                    dim: page.historyOpen ? 1 : Style.textDim
                }
            }
            AppAction {
                id: engine
                anchors { right: parent.right; bottom: parent.bottom }
                width: Math.min(parent.width - (earlier.visible ? earlier.width : 0), engineLabel.implicitWidth + Style.iconSmall + Style.stepRegionWide)
                height: earlier.height
                radius: Style.buttonRadius
                flat: true
                accessibleName: Words.tr("Models") + " · " + engineLabel.text
                onClicked: page.openModels()
                Label {
                    id: engineLabel
                    anchors { left: parent.left; leftMargin: Style.stepItem; right: next.left; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                    text: page.store.engineWords || Words.tr("Models")
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    elide: Text.ElideMiddle
                }
                Icon {
                    id: next
                    anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    name: "chevron"; color: Theme.foreground; size: Style.iconSmall; opacity: Style.textDim
                }
            }
        }
        Composer {
            id: composer
            x: (parent.width - width) / 2
            y: Style.stepGroup
            width: page.measure
            talk: page.talk
            ear: page.ear
            ready: !page.needsSetup || (page.talk.live && page.talk.meta.kind === "setup")
            onOpenModels: page.openModels()
            onOpenRoutines: page.openRoutines()
            onSend: text => { list.resume(); page.ask(text); }
            about: page.about
            onAboutDropped: page.aboutDropped()
            onApprove: page.talk.reply("yes")
            onSkip: page.talk.reply("no")
            commands: page.store ? page.store.commands : []
            onAct: (argv, words) => { list.resume(); page.act(argv, words); }
        }
    }
}
