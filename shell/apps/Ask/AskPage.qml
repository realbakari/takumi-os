// The Ask page: the conversations Intent kept, oldest at the top and the one going on now at the bottom, over the
// field. A conversation started in the Core (typed, or Super+Space held and spoken) appears here as Intent writes
// it down, its words as they were heard. With no assistant set up, the page offers to set one up instead.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property AskState store: null
    property Talk talk: null
    property Ear ear: null
    property string why: ""                    // why Intent could not be asked, when it was not set up
    signal ask(string text)
    signal setUp(string engine)
    signal goOn(string routine, int step)
    signal openRoutines()
    readonly property bool needsSetup: !store.ready || why !== ""
    readonly property bool talkShown: talk.meta.kind === "ask" || talk.meta.kind === "routine"
    function focusField() { composer.focusField(); }

    readonly property int measure: Math.max(1, Math.min(Style.space(820), width - history.width - AskStyle.pad * 2))

    // Jump within the same transcript. A live decision always stays in the
    // conversation and its controls remain connected to the original Talk.
    Rectangle {
        id: history
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        visible: !page.needsSetup && page.width >= Style.space(960) && list.count > 1
        width: visible ? Math.min(Style.space(272), Math.round(page.width * 0.24)) : 0
        color: Theme.surface
        clip: true
        Label {
            id: heading
            x: Style.stepBlock
            y: AskStyle.pad
            text: Words.tr("Earlier")
            micro: true
        }
        ListView {
            anchors { top: heading.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepItem }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: history.visible ? page.store.runModel : null
            delegate: AppAction {
                id: jump
                required property int index
                required property string rid
                required property string json
                readonly property var entry: JSON.parse(json)
                width: ListView.view.width
                height: summary.implicitHeight + Style.stepGroup * 2
                radius: Style.stepItem
                flat: true
                accessibleName: summary.text
                onClicked: {
                    list.cancelFlick();
                    list.following = index === list.count - 1 || (page.talkShown && rid === page.talk.runId);
                    if (list.following) list.positionViewAtEnd();
                    else list.positionViewAtIndex(index, ListView.Beginning);
                }
                Label {
                    id: summary
                    anchors.centerIn: parent
                    width: parent.width - Style.stepItem * 2
                    text: jump.entry.request || jump.entry.routine || Words.tr("Ask")
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 2
                    font.pixelSize: Style.caption
                }
            }
        }
    }

    // Requests can also start through IPC or Routines, without Composer.send.
    Connections {
        target: page.talk
        function onLiveChanged() { if (page.talk.live) list.resume(); }
        function onQuestionChanged() { if (page.talk.question) list.resume(); }
    }

    ListView {
        id: list
        anchors { top: parent.top; bottom: composerBox.top; left: history.right; right: parent.right }
        visible: !page.needsSetup
        clip: true
        model: page.store.runModel
        spacing: Style.stepRegionWide
        boundsBehavior: Flickable.StopAtBounds
        header: Item { width: list.width; height: AskStyle.pad }
        // Follow the newest while you are at the bottom; reading further up, the view stays where you are.
        property bool following: true
        function followEnd() { if (following && !moving) positionViewAtEnd(); }
        function resume() {
            cancelFlick();
            following = true;
            Qt.callLater(followEnd);
        }
        onHeightChanged: if (following) Qt.callLater(followEnd)
        onMovementStarted: following = false
        onMovementEnded: following = atYEnd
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
                canRecall: composer.canRecall
                onRecall: request => composer.recall(request)
                onGoOn: (routine, step) => page.goOn(routine, step)
                onOpenRoutines: page.openRoutines()
            }
        }
        footer: Item {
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
                onApprove: page.talk.reply("yes")
                onSkip: page.talk.reply("no")
                onInspecting: list.following = false
                canRecall: composer.canRecall
                onRecall: request => composer.recall(request)
                onGoOn: (routine, step) => page.goOn(routine, step)
                onOpenRoutines: page.openRoutines()
            }
        }
    }

    // Nothing asked yet.
    Flickable {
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
            Label {
                width: parent.width
                text: Words.tr("Ask your computer to do something")
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
            }
            Label {
                width: parent.width
                text: Words.tr("Review each step before it runs. Changes need your approval. Save what worked as a routine to run every morning, at login or when you plug in.")
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                horizontalAlignment: Text.AlignHCenter
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Style.stepTight
                Repeater {
                    model: [Words.tr("Turn on the night light and dim the screen to 40"), Words.tr("Make everything a little bigger"), Words.tr("Install Docker")]
                    delegate: Pressable {
                        required property string modelData
                        // A long example in a longer language wraps inside the page's width rather than run past it.
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(example.implicitWidth + Style.stepRegion, page.measure)
                        height: Math.max(AskStyle.button, example.height + Style.stepTight * 2)
                        radius: AskStyle.button / 2
                        accessibleName: Words.tr("Ask: {request}", { request: modelData })
                        onClicked: page.ask(modelData)
                        Label {
                            id: example
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, page.measure - Style.stepRegion)
                            text: Words.tr("“{request}”", { request: parent.modelData })
                            dim: Style.textDim
                            wrapMode: Text.WordWrap
                            elide: Text.ElideNone
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }
        }
    }

    SetupPanel {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -composerBox.height / 2
        width: page.measure
        visible: page.needsSetup
        talk: page.talk
        why: page.why
        onSetUp: engine => page.setUp(engine)
    }

    // The field, at the bottom, on the window's ground.
    Rectangle {
        id: composerBox
        color: Theme.background
        anchors { left: history.right; right: parent.right; bottom: parent.bottom }
        height: composer.implicitHeight + Style.stepGroup * 2
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: Style.hairline
            color: Theme.tint(Style.lineHair)
        }
        Composer {
            id: composer
            x: (parent.width - width) / 2
            y: Style.stepGroup
            width: page.measure
            talk: page.talk
            ear: page.ear
            ready: !page.needsSetup || (page.talk.live && page.talk.meta.kind === "setup")
            onSend: text => { list.resume(); page.ask(text); }
            onApprove: page.talk.reply("yes")
            onSkip: page.talk.reply("no")
        }
    }
}
