// A plan: what it may touch, its steps, and Run. Running, each step is ticked as it is done, and Stop puts back what the
// plan says it puts back. Afterwards, Undo is beside Run for as long as there is something to undo.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: plan
    property var store: null
    readonly property var kata: store?.shown?.kind === "plan" ? store.shown : null
    readonly property bool running: !!store && store.busy === 0
    readonly property bool risky: !!kata && kata.steps.some(s => s.runs && s.how === "never")
    readonly property bool any: !!kata && kata.steps.some(s => s.runs)
    spacing: Style.stepGroup

    Steps {
        width: parent.width
        steps: plan.kata ? plan.kata.steps : []
        at: plan.running ? plan.store.at : -1
        done: plan.running ? plan.store.done : 0
    }
    Label {
        width: parent.width
        visible: text !== ""
        text: !plan.kata ? "" : !plan.any ? Words.tr("Nothing here is for now") : plan.kata.all ? Words.tr("If a step does not work, everything goes back") : ""
        font.pixelSize: Style.caption
        dim: Style.textDim
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Flow {
        width: parent.width
        spacing: Style.stepItem
        visible: !!plan.kata && plan.kata.ok
        Verb {
            id: go
            most: plan.width
            readonly property bool sure: !!plan.store && plan.store.sureOf === 0
            primary: true
            danger: sure && !plan.running
            text: plan.running ? Words.tr("Stop") : sure ? Words.tr("Run it, it cannot be taken back") : Words.tr("Run")
            enabled: plan.running || !!plan.store && plan.store.busy < 0 && plan.any
            onClicked: if (plan.running) plan.store.stop(); else plan.store.press(0, "", plan.risky)
        }
        Verb {
            most: plan.width
            visible: !!plan.kata && plan.kata.last !== "" && !plan.running
            enabled: !!plan.store && plan.store.busy < 0
            text: Words.tr("Undo")
            onClicked: plan.store.undo()
        }
    }
    Said { width: parent.width; store: plan.store; item: 0 }
}
