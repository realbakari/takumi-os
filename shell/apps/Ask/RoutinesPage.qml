// The Routines page: every routine, by name, read with takumi routine list --json when the page shows and every
// half minute while it does, and again after each change. Empty, it says how a routine is made.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property AskState store: null
    signal runIt(string id, string name, int from)
    signal ask()
    readonly property int measure: Math.min(AskStyle.column, width - AskStyle.pad * 2)
    Timer { interval: AskStyle.refresh; repeat: true; running: page.visible; triggeredOnStart: true; onTriggered: page.store.readRoutines() }

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        model: page.store.routineModel
        spacing: Style.stepGroup
        boundsBehavior: Flickable.StopAtBounds
        header: Item { width: list.width; height: AskStyle.pad }
        footer: Item { width: list.width; height: AskStyle.pad }
        delegate: Item {
            id: slot
            required property string json
            width: list.width
            height: card.height
            RoutineRow {
                id: card
                x: (list.width - width) / 2
                width: page.measure
                routine: JSON.parse(slot.json)
                store: page.store
                onRunIt: (id, name, from) => page.runIt(id, name, from)
            }
        }
    }

    Column {
        anchors.centerIn: parent
        width: page.measure
        visible: page.store.routinesRead && page.store.routines.length === 0
        spacing: Style.stepGroup
        Label {
            width: parent.width
            text: Words.tr("No routines yet")
            font.pixelSize: Style.heading
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
        }
        Label {
            width: parent.width
            text: Words.tr("After Ask does something for you, Keep as a routine saves its steps to run again: when you choose, every day or every week at a time, at login, when you plug in, or when a drive is connected. Each run leaves a notice saying what happened.")
            dim: Style.textDim
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
        }
        AskButton { anchors.horizontalCenter: parent.horizontalCenter; text: Words.tr("Ask for something"); onClicked: page.ask() }
    }
    // The first listing failed: say so in place of an empty page, with the reason and Try again.
    ReadFailed {
        anchors.centerIn: parent
        visible: !page.store.routinesRead && page.store.routinesFailed
        title: Words.tr("Could not read your routines")
        why: page.store.routinesWhy
        onRetry: page.store.readRoutines()
    }
}
