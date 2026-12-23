// A plan or simple app declares its limits. A project opens on its own page for review before it can run.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: library
    property var store: null
    spacing: Style.stepRegion
    property bool manual: false
    readonly property bool busy: !store || store.making
    readonly property bool revising: !!store?.refining
    readonly property int length: Array.from(description.text).length
    readonly property bool ready: !busy && length <= 4000 && description.text.trim() !== ""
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
    Connections {
        target: library.store
        function onCreated() { description.text = ""; name.clear(); library.manual = false; }
        function onRefiningChanged() {
            library.manual = false;
            description.text = ""; name.clear();
            if (library.store.refining) Qt.callLater(description.take);
        }
    }
    Column {
        width: parent.width
        spacing: Style.stepGroup
        Label {
            width: parent.width
            text: library.revising ? Words.tr("Refine") : library.manual ? Words.tr("A new kata") : Words.tr("What do you want to build?")
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Style.heading
            font.weight: Font.DemiBold
        }
        Label {
            visible: library.revising
            width: parent.width
            text: library.store?.refining ?? ""
            font.pixelSize: Style.caption
            dim: Style.textDim
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Description {
            id: description
            objectName: "description"
            width: parent.width
            visible: !library.manual
            enabled: !library.busy
            hint: library.revising ? Words.tr("Describe the changes you want") : Words.tr("Describe a timer, a habit tracker or any app you need.")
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
        Centred {
            width: parent.width
            visible: !library.manual
            horizontalAlignment: Text.AlignLeft
            leftPadding: 0
            rightPadding: spare * 2
            text: library.revising ? Words.tr("Send the description and source file to your assistant. Saved data stays here. You get a new copy.")
                : Words.tr("Send the name and description to your assistant. Review the result before you run it.")
            dim: Style.textDim
            font.pixelSize: Style.caption
            font.weight: Font.Normal
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Label {
            width: parent.width
            visible: library.manual
            text: Words.tr("Plans and simple apps stay within the limits you set. Projects run QML and JavaScript with your account’s permissions.")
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
                most: library.width
                enabled: library.ready
                primary: true
                text: library.revising ? Words.tr("Refine") : Words.tr("Build")
                onClicked: if (enabled) library.store.build(name.text, description.text)
                Accessible.description: Words.tr("Ctrl+Enter to build")
            }
            Verb {
                objectName: "template"
                flat: true
                most: library.width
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
                most: library.width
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
            Verb { most: library.width; primary: name.text.trim() !== ""; text: Words.tr("New plan"); onClicked: library.template(false) }
            Verb { most: library.width; text: Words.tr("New app"); onClicked: library.template(true) }
            Verb {
                objectName: "new-project"
                most: library.width
                enabled: name.text.trim() !== ""
                text: Words.tr("New project")
                onClicked: if (enabled) library.store.project(name.text.trim())
            }
            Verb { most: library.width; flat: true; text: Words.tr("Build with Ask"); onClicked: library.switchMode() }
        }
        Said { width: parent.width; store: library.store; item: -1 }
    }
    Rectangle {
        width: parent.width
        visible: !library.revising && choices.count > 0
        height: content.height + Style.stepTight * 2
        radius: Style.tileRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        Column {
            id: content
            x: Style.stepTight; y: x
            width: parent.width - x * 2
            Repeater {
                id: choices
                model: library.store ? library.store.katas : []
                delegate: ChoiceRow {
                    required property var modelData
                    icon: modelData.kind === "project" ? "folder" : modelData.kind === "app" ? "apps" : "play"
                    title: modelData.name
                    tag: [modelData.kind === "project" ? Words.tr("Project") : "",
                          modelData.pinned ? Words.tr("Pinned") : modelData.yours ? "" : Words.tr("Example")].filter(s => s).join(" · ")
                    keyboard: true
                    opens: true
                    enabled: !library.store.making
                    Accessible.role: Accessible.Button
                    Accessible.checkable: false
                    onClicked: library.store.open(modelData.file)
                }
            }
        }
    }
}
