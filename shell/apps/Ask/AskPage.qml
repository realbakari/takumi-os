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

    readonly property int measure: Math.min(AskStyle.column, width - AskStyle.pad * 2)

    ListView {
        id: list
        anchors { top: parent.top; bottom: composerBox.top; left: parent.left; right: parent.right }
        visible: !page.needsSetup
        clip: true
        model: page.store.runModel
        spacing: Style.stepRegionWide
        boundsBehavior: Flickable.StopAtBounds
        header: Item { width: list.width; height: AskStyle.pad }
        // Follow the newest while you are at the bottom; reading further up, the view stays where you are.
        property bool following: true
        onMovementEnded: following = atYEnd
        onContentHeightChanged: if (following) Qt.callLater(positionViewAtEnd)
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
                canRecall: composer.canRecall
                onRecall: request => composer.recall(request)
                onGoOn: (routine, step) => page.goOn(routine, step)
                onOpenRoutines: page.openRoutines()
            }
        }
    }

    // Nothing asked yet.
    Column {
        anchors.centerIn: list
        width: page.measure
        visible: !page.needsSetup && list.count === 0 && !page.talkShown
        spacing: Style.stepGroup
        Label {
            width: parent.width
            text: Words.tr("Ask your computer to do something")
            font.pixelSize: Style.heading
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
        }
        Label {
            width: parent.width
            text: Words.tr("Each step shows here before it runs. Anything that changes the system waits for your Approve. What worked can be kept as a routine, to run again every morning, at login, or when you plug in.")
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
    Item {
        id: composerBox
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: composer.implicitHeight + AskStyle.pad * 2
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: Style.hairline
            color: Theme.tint(Style.lineHair)
        }
        Composer {
            id: composer
            x: (parent.width - width) / 2
            y: AskStyle.pad
            width: page.measure
            talk: page.talk
            ear: page.ear
            ready: !page.needsSetup || (page.talk.live && page.talk.meta.kind === "setup")
            onSend: text => { list.following = true; page.ask(text); Qt.callLater(list.positionViewAtEnd); }
            onApprove: page.talk.reply("yes")
            onSkip: page.talk.reply("no")
        }
    }
}
