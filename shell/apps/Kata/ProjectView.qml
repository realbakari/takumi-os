// Review a snapshot as plain text. Nothing in a project is loaded as a component here.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: project
    property var store: null
    readonly property var info: store?.shown ?? null
    readonly property var files: info?.files ?? []
    readonly property bool confirming: !!store?.confirmingRun
    readonly property bool wide: width >= Sizes.split
    readonly property string entry: info?.file ?? ""
    property string selection: ""
    readonly property var current: files.find(f => f.path === selection) ?? files.find(f => f.path === "Main.qml") ?? files[0] ?? null
    readonly property bool ready: !!store && store.busy < 0 && !store.readFailed
    onEntryChanged: {
        selection = "";
        review.toTop();
        tree.toTop();
    }

    Rectangle {
        id: rail
        visible: project.wide
        width: visible ? Sizes.sidebar : 0
        height: parent.height
        color: Theme.surface
        Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
    }
    Scroller {
        id: review
        enabled: !finder.opened
        anchors { left: rail.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        Column {
            id: body
            x: project.wide ? Style.stepRegion : Style.stepBlock
            y: Style.stepRegion
            width: Math.max(0, parent.width - x * 2)
            spacing: Style.stepGroup
            Label {
                width: parent.width
                text: project.info?.generated ? Words.tr("Written by an agent") : Words.tr("Project")
                font.pixelSize: Style.title
                font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                text: project.info?.folder ?? ""
                dim: Style.textDim
                font.pixelSize: Style.caption
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                width: parent.width
                spacing: Style.stepItem
                visible: !project.confirming
                enabled: project.ready
                Verb { objectName: project.store ? "refine" : ""; most: parent.width; primary: true; text: Words.tr("Refine"); onClicked: project.store.refine() }
                Verb { objectName: "project-run"; most: parent.width; text: Words.tr("Run"); onClicked: project.store.projectAction("run") }
                Verb {
                    objectName: "project-pin"
                    most: parent.width
                    text: project.info?.pinned ? Words.tr("Unpin") : Words.tr("Pin")
                    onClicked: project.store.projectAction(project.info.pinned ? "unpin" : "pin")
                }
                Verb { most: parent.width; flat: true; text: Words.tr("Open project folder"); onClicked: project.store.folder() }
            }
            Label {
                width: parent.width
                visible: project.confirming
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
                visible: project.confirming
                onVisibleChanged: if (visible) cancel.forceActiveFocus()
                Verb { id: cancel; objectName: "project-cancel"; most: parent.width; text: Words.tr("Cancel"); onClicked: project.store.hush() }
                Verb { objectName: "project-confirm"; most: parent.width; text: Words.tr("Trust and run"); onClicked: project.store.projectAction("confirm") }
            }
            Shortcut { sequence: "Escape"; enabled: project.confirming; onActivated: project.store.hush() }
            Said { width: parent.width; store: project.store; item: 0 }
            Item {
                id: slot
                visible: !project.wide
                width: parent.width
                height: Math.min(Style.space(220), listing.height + Style.stepGroup * 2)
            }
            Row {
                width: parent.width
                spacing: Style.stepGroup
                Label {
                    width: parent.width - (edit.visible ? edit.width + parent.spacing : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    text: project.current?.path ?? Words.tr("Choose a file to review")
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.weight: Font.DemiBold
                }
                Verb {
                    id: edit
                    visible: project.current?.kind === "source" && !project.confirming
                    enabled: project.ready
                    small: true
                    most: Math.floor(body.width / 2)
                    text: Words.tr("Edit")
                    onClicked: project.store.edit(project.current.path)
                }
            }
            Label {
                width: parent.width
                visible: project.current?.kind === "asset"
                text: Words.tr("Local file") + " · " + Words.size(project.current?.bytes ?? 0)
                dim: Style.textDim
            }
            Rectangle {
                visible: project.current?.kind === "source"
                width: parent.width
                height: Math.max(Style.space(300), review.height - y - body.y - review.foot)
                color: Theme.surface
                radius: Style.rowRadius
                border.width: Style.hairline
                border.color: Theme.tint(Style.lineHair)
                FocusRing { shown: code.activeFocus }
                ListView {
                    id: code
                    objectName: "project-source"
                    readonly property string source: project.current?.text ?? ""
                    readonly property string path: project.current?.path ?? ""
                    anchors.fill: parent
                    anchors.margins: Style.stepGroup
                    model: visible ? source.split("\n") : []
                    clip: true
                    activeFocusOnTab: true
                    keyNavigationEnabled: false
                    boundsBehavior: Flickable.StopAtBounds
                    onModelChanged: positionViewAtBeginning()
                    // Scroll from the reader's current position, even after using the wheel.
                    function scrollBy(amount) {
                        cancelFlick();
                        contentY = Math.max(originY, Math.min(originY + contentHeight - height, contentY + amount));
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Up) scrollBy(-Style.stepRegion);
                        else if (event.key === Qt.Key_Down) scrollBy(Style.stepRegion);
                        else if (event.key === Qt.Key_PageUp) scrollBy(-height + Style.stepRegion);
                        else if (event.key === Qt.Key_PageDown) scrollBy(height - Style.stepRegion);
                        else if (event.key === Qt.Key_Home) positionViewAtBeginning();
                        else if (event.key === Qt.Key_End) positionViewAtEnd();
                        else return;
                        event.accepted = true;
                    }
                    Accessible.role: Accessible.StaticText
                    Accessible.name: path
                    Follow { view: code }
                    Fades { view: code; ground: Theme.surface }
                    delegate: Row {
                        id: line
                        required property int index
                        required property string modelData
                        width: code.width
                        spacing: Style.stepGroup
                        Label {
                            id: number
                            width: Style.space(48)
                            text: String(line.index + 1)
                            horizontalAlignment: Text.AlignRight
                            tracked: false
                            dim: Style.textDim
                            font.family: Style.monoFamily
                            font.pixelSize: Style.caption
                        }
                        Label {
                            width: Math.max(0, line.width - number.width - line.spacing)
                            text: line.modelData || " "
                            tracked: false
                            font.family: Style.monoFamily
                            font.pixelSize: Style.caption
                            font.weight: Font.Normal
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                }
            }
        }
    }
    Scroller {
        id: tree
        enabled: !finder.opened
        parent: project.wide ? rail : slot
        anchors.fill: parent
        ground: project.wide ? Theme.surface : Theme.background
        foot: Style.stepGroup
        Column {
            id: listing
            x: Style.stepGroup
            y: project.wide ? Style.stepRegion : Style.stepGroup
            width: Math.max(0, parent.width - x * 2)
            spacing: Style.stepTight
            Label {
                x: Style.stepItem
                width: parent.width - x * 2
                text: Words.tr("Project files")
                font.pixelSize: Style.title
                font.weight: Font.DemiBold
            }
            Flow {
                width: parent.width
                spacing: Style.stepTight
                enabled: project.ready && !project.confirming
                Verb {
                    most: parent.width
                    flat: true
                    small: true
                    text: Words.tr("Search") + "  Ctrl+P"
                    onClicked: finder.show(project.current?.path)
                }
                Verb {
                    most: parent.width
                    flat: true
                    small: true
                    text: Words.tr("Reload files")
                    onClicked: { project.store.hush(); project.store.read(); }
                }
            }
            Repeater {
                objectName: "project-files"
                model: project.files
                delegate: ChoiceRow {
                    required property var modelData
                    required property int index
                    objectName: "project-file-" + index
                    keyboard: true
                    title: modelData.path
                    detail: (modelData.change === "added" ? Words.tr("New file") : modelData.change === "changed" ? Words.tr("Modified file") : Words.tr("Unchanged"))
                            + " · " + Words.size(modelData.bytes)
                    chosen: title === project.current?.path
                    onClicked: project.selection = title
                }
            }
            Repeater {
                model: project.info?.removed ?? []
                delegate: Label {
                    required property string modelData
                    x: Style.stepItem
                    width: listing.width - x * 2
                    text: Words.tr("Removed") + " · " + modelData
                    color: Theme.dangerText
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }
    ActionSearch {
        id: finder
        objectName: "project-search"
        anchors.fill: parent
        enabled: project.ready && !project.confirming
        hint: Words.tr("Project files")
        shortcut: "Ctrl+P"
        actions: project.files.map(f => ({key: f.path, label: f.path, detail: Words.size(f.bytes)}))
        onChosen: key => project.selection = key
    }
}
