// The window's one page: your katas, or the kata that is open: what it may touch, then what it is, or only its mistakes.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null
    readonly property var kata: store ? store.shown : null

    Scroller {
        id: scroller
        anchors.fill: parent
        visible: !failed.visible
        Connections { target: page.store; function onFileChanged() { scroller.toTop(); } }

        Column {
            x: (parent.width - width) / 2
            y: Style.stepRegionWide
            width: Math.min(Sizes.column, parent.width - Style.stepRegion * 2)
            spacing: Style.stepRegionWide

            Library { width: parent.width; store: page.store; visible: !!page.store && page.store.file === "" }

            Column {
                width: parent.width
                visible: !!page.kata && page.store.file !== ""
                spacing: Style.stepTight
                Label { width: parent.width; visible: !!page.kata && page.kata.from === "agent"; text: Words.tr("Written by an agent"); color: Theme.waitingText; font.pixelSize: Style.caption }
                Label { width: parent.width; visible: page.names("may") !== ""; text: Words.tr("May change: {list}", { list: page.names("may") }); dim: Style.textDim; font.pixelSize: Style.caption; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                Label { width: parent.width; visible: !!page.kata && page.kata.ok && page.names("may") === "" && Object.keys(page.kata.memory).length > 0; text: Words.tr("Changes nothing but what it remembers"); dim: Style.textDim; font.pixelSize: Style.caption; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                Label { width: parent.width; visible: page.names("never") !== ""; text: Words.tr("Never touches: {list}", { list: page.names("never") }); dim: Style.textDim; font.pixelSize: Style.caption; wrapMode: Text.WordWrap; elide: Text.ElideNone }
            }
            Mistakes { width: parent.width; visible: errors.length > 0; errors: page.kata && page.store.file !== "" ? page.kata.errors : [] }
            PlanView { width: parent.width; store: page.store; visible: !!page.kata && page.kata.kind === "plan" && page.kata.ok && page.store.file !== "" }
            AppView { width: parent.width; store: page.store; visible: !!page.kata && page.kata.kind === "app" && page.store.file !== "" }
        }
    }
    function names(which) { return ((kata ?? {})[which] ?? []).map(a => a.name).join(", "); }

    ReadFailed {
        id: failed
        anchors.centerIn: parent
        visible: !!page.store && page.store.readFailed
        title: Words.tr("Could not read this kata")
        why: page.store ? page.store.readWhy : ""
        onRetry: page.store.read()
    }
}
