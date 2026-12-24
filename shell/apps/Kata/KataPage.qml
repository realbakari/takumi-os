// The window's one page: your katas, or the kata that is open: what it may touch, then what it is, or only its mistakes.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null
    readonly property var kata: store ? store.shown : null
    readonly property bool opened: !!kata && store.file !== ""
    readonly property bool project: opened && store.projectFile && kata.kind === "project"

    Library {
        anchors.fill: parent
        store: page.store
        visible: !!page.store && page.store.file === "" && !page.store.building
    }
    BuildView {
        anchors.fill: parent
        store: page.store
        visible: !!page.store?.building
    }
    ProjectView {
        anchors.fill: parent
        visible: page.project && !failed.visible
        store: page.project ? page.store : null
    }
    Scroller {
        id: scroller
        anchors.fill: parent
        visible: page.opened && !page.project && !failed.visible
        Connections { target: page.store; function onFileChanged() { scroller.toTop(); } }

        Column {
            x: Math.round((parent.width - width) / 2)
            y: Style.stepRegion
            width: Math.min(page.kata?.items?.some(i => i.layout) ? Sizes.spread : Sizes.column, Math.max(0, parent.width - Style.stepBlock * 2))
            spacing: Style.stepBlock

            Column {
                width: parent.width
                visible: page.opened && !page.project
                spacing: Style.stepTight
                Label { width: parent.width; visible: !!page.kata && page.kata.from === "agent"; text: Words.tr("Written by an agent"); color: Theme.waitingText; font.pixelSize: Style.caption }
                Label { width: parent.width; visible: page.names("may") !== ""; text: Words.tr("May change: {list}", { list: page.names("may") }); dim: Style.textDim; font.pixelSize: Style.caption; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                Label { width: parent.width; visible: !!page.kata?.ok && page.names("may") === "" && Object.keys(page.kata.memory).length > 0; text: Words.tr("Changes nothing but what it remembers"); dim: Style.textDim; font.pixelSize: Style.caption; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                Label { width: parent.width; visible: page.names("never") !== ""; text: Words.tr("Never touches: {list}", { list: page.names("never") }); dim: Style.textDim; font.pixelSize: Style.caption; wrapMode: Text.WordWrap; elide: Text.ElideNone }
            }
            Rectangle {
                width: parent.width
                height: warning.height + Style.stepGroup * 2
                visible: page.opened && warning.text !== ""
                radius: Style.rowRadius
                color: Theme.withAlpha(Theme.waiting, Style.fillHover)
                Label {
                    id: warning
                    x: Style.stepGroup; y: x
                    width: parent.width - x * 2
                    text: page.kata?.recovery ?? ""
                    color: Theme.waitingText
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    Accessible.role: Accessible.AlertMessage
                    Accessible.name: text
                }
            }
            Said { width: parent.width; store: page.opened && (page.kata.kind !== "plan" || !page.kata.ok) ? page.store : null; item: 0 }
            Mistakes { width: parent.width; store: page.store; visible: errors.length > 0; errors: page.kata?.errors ?? [] }
            PlanView { width: parent.width; store: page.project ? null : page.store; visible: page.opened && page.kata.kind === "plan" && page.kata.ok }
            AppView { width: parent.width; store: page.store; visible: page.opened && page.kata.kind === "app" }
            Verb {
                objectName: page.project ? "" : "refine"
                visible: page.opened && !page.store.confirmingRun
                enabled: page.opened && page.store.busy < 0 && !page.store.making
                flat: true
                text: Words.tr("Refine")
                most: parent.width
                onClicked: page.store.refine()
            }
        }
    }
    function names(which) { return ((kata ?? {})[which] ?? []).map(a => a.name).join(", "); }

    ReadFailed {
        id: failed
        anchors.centerIn: parent
        visible: !!page.store && page.store.readFailed
        title: page.store?.projectFile ? Words.tr("Kata could not open this project") : Words.tr("Could not read this kata")
        why: page.store ? page.store.readWhy : ""
        onRetry: page.store.read()
    }
}
