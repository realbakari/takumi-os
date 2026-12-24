// One composer. At smaller widths its library moves below the request without rebuilding the input.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: library
    property var store: null
    property bool manual: false
    readonly property bool busy: !store || store.making || store.choosing
    readonly property bool revising: !!store?.refining
    readonly property bool custom: store?.original?.kind === "project"
    readonly property bool wide: width >= Sizes.split && (!revising || custom)
    readonly property int length: Array.from(description.text).length
    readonly property bool ready: !busy && length <= 4000 && description.text.trim() !== ""
    readonly property var files: store?.assets ?? []
    function template(app) {
        if (busy) return;
        if (!name.text.trim()) name.take();
        else store.create(name.text.trim(), app);
    }
    function switchMode() {
        store.hush();
        manual = !manual;
        if (manual) name.take(); else description.take();
    }
    function reset() {
        description.text = ""; name.clear(); manual = false;
        store.assets = []; store.asProject = false;
    }
    Connections {
        target: library.store
        function onCreated() { library.reset(); filter.clear(); }
        function onRefiningChanged() {
            library.reset();
            if (library.store.refining) Qt.callLater(description.take);
        }
    }
    function focusRequest() {
        if (visible && !busy) {
            request.toTop();
            if (manual) name.take(); else description.take();
        }
    }
    onVisibleChanged: if (visible) Qt.callLater(focusRequest)
    Component.onCompleted: Qt.callLater(focusRequest)
    Shortcut {
        sequence: "Ctrl+F"
        enabled: library.visible && !library.revising && !library.busy
        onActivated: { filter.take(); filter.selectAll(); }
    }
    Rectangle {
        id: rail
        visible: library.wide
        width: visible ? Sizes.sidebar : 0
        height: parent.height
        color: Theme.surface
        Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
    }
    Scroller {
        id: request
        anchors { left: rail.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        Column {
            id: body
            x: Math.round((parent.width - width) / 2)
            // Keep the caret still as the draft grows or files are attached.
            y: request.width >= Sizes.column ? Math.max(Style.stepRegion, Math.min(Style.space(144),
                Math.round((request.height - Style.space(488)) / 3))) : Style.stepRegion
            width: Math.min(Sizes.composer, Math.max(0, parent.width - (request.width >= Sizes.column ? Style.stepRegionWide : Style.stepBlock) * 2))
            spacing: Style.stepBlock
            Label {
                width: parent.width
                text: library.revising ? Words.tr("Refine") : library.manual ? Words.tr("A new kata") : Words.tr("What do you want to build?")
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: width >= Style.space(420) ? Style.display : Style.heading
                font.weight: Font.DemiBold
            }
            Label {
                visible: library.revising
                width: parent.width
                text: library.store?.original?.name || library.store?.refining || ""
                color: Theme.accentText
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Description {
                id: description
                objectName: "description"
                width: parent.width
                visible: !library.manual
                enabled: !library.busy
                height: Math.max(implicitHeight, Math.min(Style.space(220), Math.round(request.height * 0.23)))
                hint: library.revising ? Words.tr("Describe the changes you want") : Words.tr("Describe what it should do and how it should look.")
                invalid: library.length > 4000
                onAccepted: if (library.ready) build.clicked()
            }
            Label {
                width: parent.width
                visible: !library.manual && library.length >= 3600
                text: library.length > 4000 ? Words.tr("Use a description of 1 to 4000 characters")
                    : Words.tr("{n} of {total}", { n: library.length, total: 4000 })
                color: library.length > 4000 ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                font.pixelSize: Style.caption
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            TypeBox {
                id: name
                objectName: "new-name"
                visible: !library.revising
                width: parent.width
                enabled: !library.busy
                hint: library.manual ? Words.tr("Movie night") : Words.tr("Name (optional)")
                most: 60
                clears: true
                onAccepted: if (library.manual) library.template(false); else description.take()
            }
            Column {
                width: parent.width
                visible: !library.manual && (!library.revising || library.custom)
                spacing: Style.stepItem
                enabled: !library.busy
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    CheckRow {
                        objectName: "project-mode"
                        visible: !library.revising
                        height: Math.max(implicitHeight, add.height)
                        width: Math.min(parent.width, Math.max(Style.space(170), parent.width - add.width - parent.spacing))
                        checked: !!library.store?.asProject
                        locked: library.files.length > 0
                        text: Words.tr("Multi-file project")
                        onToggled: if (!locked) library.store.asProject = !checked
                    }
                    Verb {
                        id: add
                        objectName: "add-asset"
                        most: body.width
                        text: Words.tr("Add files…")
                        onClicked: library.store.chooseAssets()
                    }
                }
                Repeater {
                    model: library.files
                    delegate: Row {
                        required property string modelData
                        required property int index
                        width: body.width
                        spacing: Style.stepGroup
                        Label {
                            width: parent.width - remove.width - parent.spacing
                            text: parent.modelData.split("/").pop()
                            elide: Text.ElideMiddle
                            anchors.verticalCenter: parent.verticalCenter
                            Accessible.description: parent.modelData
                        }
                        Verb {
                            id: remove
                            most: Math.floor(body.width / 2)
                            small: true
                            text: Words.tr("Remove")
                            accessibleName: text + " " + parent.modelData
                            onClicked: library.store.assets = library.files.filter((_, i) => i !== parent.index)
                        }
                    }
                }
                Label {
                    width: parent.width
                    visible: library.files.length > 0 || !!library.store?.original?.files?.some(f => f.kind === "asset")
                    text: Words.tr("Files stay on this device. Your assistant receives their names, sizes and structure.")
                        + (library.custom ? " " + Words.tr("A file with the same name replaces it in the new copy.") : "")
                    font.pixelSize: Style.caption
                    font.weight: Font.Normal
                    dim: Style.textDim
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            Label {
                width: parent.width
                text: library.manual ? Words.tr("Plans and simple apps stay within the limits you set. Projects run QML and JavaScript with your account’s permissions.")
                    : library.custom ? Words.tr("Your assistant receives the description and project source. Data files stay on this device. You get a new copy.")
                    : library.revising ? Words.tr("Send the description and source file to your assistant. Saved data stays here. You get a new copy.")
                    : Words.tr("Send the name and description to your assistant. Review the result before you run it.")
                dim: Style.textDim
                font.pixelSize: Style.caption
                font.weight: Font.Normal
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                width: parent.width
                spacing: Style.stepItem
                visible: !library.manual && !library.store?.building
                Verb {
                    id: build
                    objectName: "build"
                    most: body.width
                    enabled: library.ready
                    primary: true
                    text: library.revising ? Words.tr("Refine") : Words.tr("Build")
                    onClicked: if (enabled) library.store.build(name.text, description.text)
                    Accessible.description: Words.tr("Ctrl+Enter to build")
                }
                Verb {
                    objectName: "template"
                    flat: true
                    most: body.width
                    enabled: !library.busy
                    text: library.revising ? Words.tr("Cancel") : Words.tr("Start from a template")
                    onClicked: if (library.revising) library.store.open(library.store.refining); else library.switchMode()
                }
            }
            Flow {
                width: parent.width
                spacing: Style.stepItem
                visible: !!library.store?.building
                Verb {
                    objectName: "stop-build"
                    most: body.width
                    enabled: !library.store?.stopping
                    text: Words.tr("Stop")
                    onClicked: library.store.stopBuild()
                }
                Label {
                    height: Sizes.verb
                    text: Words.tr("Building…")
                    dim: Style.textDim
                    Accessible.role: Accessible.AlertMessage
                    Accessible.name: text
                }
            }
            Flow {
                width: parent.width
                spacing: Style.stepItem
                visible: library.manual
                enabled: !library.busy
                Verb { most: body.width; primary: name.text.trim() !== ""; text: Words.tr("New plan"); onClicked: library.template(false) }
                Verb { most: body.width; text: Words.tr("New app"); onClicked: library.template(true) }
                Verb {
                    objectName: "new-project"
                    most: body.width
                    enabled: name.text.trim() !== ""
                    text: Words.tr("New project")
                    onClicked: if (enabled) library.store.project(name.text.trim())
                }
                Verb { most: body.width; flat: true; text: Words.tr("Build with Ask"); onClicked: library.switchMode() }
            }
            Said { width: parent.width; store: library.store; item: -1 }
            // In a narrow column this slot gives the list its place in the scrollable page.
            Item {
                id: slot
                visible: !library.wide && (!library.revising || library.custom)
                width: parent.width
                height: library.custom ? Math.min(Style.space(240), originals.height + Style.stepRegion * 2) : Style.space(380)
            }
        }
    }
    Scroller {
        parent: library.wide ? rail : slot
        visible: library.custom
        anchors.fill: parent
        ground: library.wide ? Theme.surface : Theme.background
        Column {
            id: originals
            x: library.wide ? Style.stepRegion : 0
            y: Style.stepRegion
            width: Math.max(0, parent.width - x * 2)
            spacing: Style.stepBlock
            Label {
                width: parent.width
                text: Words.tr("Project files")
                font.pixelSize: Style.title
                font.weight: Font.DemiBold
            }
            Repeater {
                model: library.store?.original?.files ?? []
                delegate: Column {
                    required property var modelData
                    width: originals.width
                    spacing: Style.stepTight
                    Label { width: parent.width; text: parent.modelData.path; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    Label {
                        width: parent.width
                        text: (parent.modelData.kind === "asset" ? Words.tr("Local file") + " · " : "") + Words.size(parent.modelData.bytes)
                        dim: Style.textDim
                        font.pixelSize: Style.caption
                    }
                }
            }
        }
    }
    Item {
        id: shelf
        parent: library.wide ? rail : slot
        visible: !library.revising
        anchors.fill: parent
        anchors.margins: library.wide ? Style.stepGroup : 0
        enabled: !library.busy
        readonly property string needle: filter.text.toLowerCase().trim()
        readonly property var entries: (library.store?.katas ?? []).filter(k => !needle || k.name.toLowerCase().includes(needle))
        Label {
            id: title
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepItem }
            text: Words.tr("Your library")
            font.pixelSize: Style.title
            font.weight: Font.DemiBold
        }
        FindBox {
            id: filter
            objectName: "library-filter"
            anchors { left: parent.left; right: parent.right; top: title.bottom; topMargin: Style.stepGroup }
            compact: true
            hint: Words.tr("Search")
            onAccepted: if (shelf.entries.length) library.store.open(shelf.entries[0].file)
        }
        Label {
            visible: shelf.needle !== "" && !shelf.entries.length
            anchors { top: filter.bottom; left: parent.left; right: parent.right; margins: Style.stepGroup }
            text: Words.tr("No matches for “{query}”", { query: filter.text })
            dim: Style.textDim
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        ListView {
            id: items
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: filter.bottom; topMargin: Style.stepGroup }
            clip: true
            model: shelf.entries
            boundsBehavior: Flickable.StopAtBounds
            onModelChanged: positionViewAtBeginning()
            Follow { view: items }
            Fades { view: items; ground: library.wide ? Theme.surface : Theme.background }
            delegate: Column {
                id: entry
                required property var modelData
                required property int index
                width: items.width
                Label {
                    visible: !parent.modelData.yours && (parent.index === 0 || !!shelf.entries[parent.index - 1]?.yours)
                    width: parent.width - 2 * x
                    x: Style.stepGroup
                    text: Words.tr("Examples")
                    font.pixelSize: Style.caption
                    topPadding: Style.stepItem
                    bottomPadding: Style.stepItem
                    dim: Style.textDim
                }
                ChoiceRow {
                    icon: entry.modelData.kind === "project" ? "folder" : entry.modelData.kind === "app" ? "apps" : "play"
                    title: entry.modelData.name
                    tag: entry.modelData.pinned ? Words.tr("Pinned") : entry.modelData.kind === "project" ? Words.tr("Project") : ""
                    keyboard: true
                    opens: true
                    Accessible.role: Accessible.Button
                    Accessible.checkable: false
                    onClicked: library.store.open(entry.modelData.file)
                }
            }
        }
    }
}
