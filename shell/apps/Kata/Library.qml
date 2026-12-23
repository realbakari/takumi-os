// Your katas and Takumi's examples, and a new one: a name, then a plan or an app. The new file opens beside its picture, in
// the text editor, and the picture follows each save.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: library
    property var store: null
    spacing: Style.stepRegion
    function make(app) { if (name.text.trim() === "") name.take(); else store.create(name.text.trim(), app); }

    Label {
        width: parent.width
        text: Words.tr("Write what you want in plain lines, and it becomes a plan to run or an app to use. It touches only what its first lines say.")
        dim: Style.textDim
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
    }
    Column {
        width: parent.width
        spacing: Style.stepItem
        TypeBox { id: name; width: parent.width; label: Words.tr("A new kata"); hint: Words.tr("Movie night"); most: 60; onAccepted: library.make(false) }
        Row {
            spacing: Style.stepItem
            Verb { text: Words.tr("New plan"); enabled: !!library.store && !library.store.making; onClicked: library.make(false) }
            Verb { text: Words.tr("New app"); enabled: !!library.store && !library.store.making; onClicked: library.make(true) }
        }
        Said { width: parent.width; store: library.store; item: -1 }
    }
    Column {
        width: parent.width
        Repeater {
            model: library.store ? library.store.katas : []
            delegate: ChoiceRow {
                required property var modelData
                icon: modelData.kind === "app" ? "apps" : "play"
                title: modelData.name
                detail: modelData.yours ? "" : Words.tr("Example")
                keyboard: true
                opens: true
                onClicked: library.store.open(modelData.file)
            }
        }
    }
}
