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

    Scroller {
        id: scroller
        anchors.fill: parent
        visible: !failed.visible
        Connections { target: page.store; function onFileChanged() { scroller.toTop(); } }

        Column {
            x: Math.round((parent.width - width) / 2)
            y: Style.stepRegion
            width: Math.min(Sizes.column, Math.max(0, parent.width - Style.stepBlock * 2))
            spacing: Style.stepBlock

            Library { width: parent.width; store: page.store; visible: !!page.store && page.store.file === "" }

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
            Column {
                id: projectView
                width: parent.width
                spacing: Style.stepGroup
                visible: page.project
                enabled: page.project && page.store.busy < 0
                readonly property bool confirming: page.project && page.store.confirmingRun
                Label {
                    width: parent.width
                    text: page.kata?.generated ? Words.tr("Written by an agent") : Words.tr("Project")
                    font.pixelSize: Style.heading
                    font.weight: Font.DemiBold
                }
                Label {
                    width: parent.width
                    text: page.project ? page.store.file : ""
                    dim: Style.textDim
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    visible: !projectView.confirming
                    Verb { most: parent.width; primary: true; text: Words.tr("Edit"); onClicked: page.store.edit() }
                    Verb { objectName: "project-run"; most: parent.width; text: Words.tr("Run"); onClicked: page.store.projectAction("run") }
                    Verb {
                        objectName: "project-pin"
                        most: parent.width
                        text: page.kata?.pinned ? Words.tr("Unpin") : Words.tr("Pin")
                        onClicked: page.store.projectAction(page.kata.pinned ? "unpin" : "pin")
                    }
                    Verb { most: parent.width; flat: true; text: Words.tr("Open project folder"); onClicked: page.store.folder() }
                }
                Label {
                    width: parent.width
                    visible: projectView.confirming
                    text: Words.tr("Only run projects you trust. They can access your files and run commands.")
                    color: Theme.waitingText
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    Accessible.role: Accessible.AlertMessage
                    Accessible.name: text
                }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    visible: projectView.confirming
                    onVisibleChanged: if (visible) cancel.forceActiveFocus()
                    Verb { id: cancel; objectName: "project-cancel"; most: parent.width; text: Words.tr("Cancel"); onClicked: page.store.hush() }
                    Verb { objectName: "project-confirm"; most: parent.width; text: Words.tr("Trust and run"); onClicked: page.store.projectAction("confirm") }
                }
                Shortcut { sequence: "Escape"; enabled: projectView.confirming; onActivated: page.store.hush() }
            }
            Said { width: parent.width; store: page.opened && (page.kata.kind !== "plan" || !page.kata.ok) ? page.store : null; item: 0 }
            Mistakes { width: parent.width; store: page.store; visible: errors.length > 0; errors: page.kata?.errors ?? [] }
            PlanView { width: parent.width; store: page.project ? null : page.store; visible: page.opened && page.kata.kind === "plan" && page.kata.ok }
            AppView { width: parent.width; store: page.store; visible: page.opened && page.kata.kind === "app" }
            Verb {
                objectName: "refine"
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
