// A build while it runs: what the assistant is doing and for how long, the files as they are written, each one to read,
// and a change to ask for meanwhile. It shows text that is not saved yet; Kata checks the whole answer first.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: build
    property var store: null
    readonly property var files: store?.written ?? []
    readonly property bool wide: width >= Sizes.split
    property string picked: ""               // the file the reader chose; "" follows the one being written
    readonly property string current: picked || (store?.writingTo ?? "")
    readonly property int quiet: Math.floor((store?.silent ?? 0) / 60)
    function clock(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
    onVisibleChanged: {
        picked = "";
        if (!visible) return;
        wish.text = store.unsent;
        Qt.callLater(stop.forceActiveFocus);
    }
    onCurrentChanged: code.restart(store?.texts[current] ?? "")
    Connections {
        target: build.store
        function onGrew(path, piece) { if (path === build.current) code.add(piece); }
        function onRestarted() { build.picked = ""; }
    }

    Rectangle {
        id: rail
        visible: build.wide
        width: visible ? Sizes.sidebar : 0
        height: parent.height
        color: Theme.surface
        Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
    }
    Scroller {
        id: page
        anchors { left: rail.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        Column {
            id: body
            x: build.wide ? Style.stepRegion : Style.stepBlock
            y: Style.stepRegion
            width: Math.max(0, parent.width - x * 2)
            spacing: Style.stepGroup
            Item {
                width: parent.width
                height: Math.max(status.height, stop.height)
                Column {
                    id: status
                    width: parent.width - stop.width - Style.stepGroup
                    spacing: Style.stepTight
                    Label {
                        objectName: "build-phase"
                        width: parent.width
                        text: build.store?.phase === "thinking" ? Words.tr("Thinking…")
                            : build.store?.phase === "writing" ? Words.tr("Writing {name}…", { name: build.store.writingTo })
                            : build.store?.phase === "checking" ? Words.tr("Checking…") : Words.tr("Building…")
                        font.pixelSize: Style.title
                        font.weight: Font.DemiBold
                        elide: Text.ElideMiddle
                        Accessible.role: Accessible.AlertMessage
                        Accessible.name: text
                    }
                    Label {
                        objectName: "build-time"
                        width: parent.width
                        text: build.clock(build.store?.elapsed ?? 0) + (build.files.length ? " · " + Words.n(build.files.length, "{n} file", "{n} files") : "")
                        tracked: false
                        dim: Style.textDim
                        font.pixelSize: Style.caption
                    }
                }
                Verb {
                    id: stop
                    objectName: "stop-build"
                    anchors.right: parent.right
                    enabled: !build.store?.stopping
                    text: Words.tr("Stop")
                    onClicked: build.store.stopBuild()
                }
            }
            Label {
                width: parent.width
                visible: build.quiet > 0
                text: Words.n(build.quiet, "Nothing new for {n} minute. The assistant may still be thinking.", "Nothing new for {n} minutes. The assistant may still be thinking.")
                color: Theme.waitingText
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Item {
                id: slot
                visible: !build.wide && build.files.length > 0
                width: parent.width
                height: Math.min(Style.space(180), listing.height + Style.stepGroup * 2)
            }
            Label {
                width: parent.width
                visible: build.files.length === 0
                text: Words.tr("The files show here while they are written. Large projects can take ten minutes or more.")
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label { width: parent.width; visible: build.files.length > 0; text: build.current; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
            Code {
                id: code
                objectName: "build-source"
                live: true
                visible: build.files.length > 0
                path: build.current
                width: parent.width
                height: Math.max(Style.space(220), page.height - y - body.y - asking.height - body.spacing - page.foot)
            }
            Column {
                id: asking
                width: parent.width
                spacing: Style.stepItem
                TypeBox {
                    id: wish
                    objectName: "wish"
                    width: parent.width
                    visible: !build.store?.wish
                    most: 2000
                    hint: Words.tr("Something to change? It is made as soon as this version is saved")
                    onEdited: build.store.unsent = text
                    onAccepted: if (text.trim()) { build.store.wish = text.trim(); build.store.unsent = text = ""; }
                }
                Row {
                    width: parent.width
                    visible: !!build.store?.wish
                    spacing: Style.stepGroup
                    Label {
                        objectName: "wished"
                        width: parent.width - drop.width - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        text: Words.tr("Next change: {text}", { text: build.store?.wish ?? "" })
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                    Verb { id: drop; small: true; text: Words.tr("Edit"); onClicked: { build.store.unsent = wish.text = build.store.wish; build.store.wish = ""; wish.take(); } }
                }
            }
        }
    }
    Scroller {
        id: tree
        // The newest is in sight, unless the reader chose one.
        onRoomChanged: if (!build.picked) offset = room
        parent: build.wide ? rail : slot
        anchors.fill: parent
        ground: build.wide ? Theme.surface : Theme.background
        foot: Style.stepGroup
        Column {
            id: listing
            x: Style.stepGroup
            y: build.wide ? Style.stepRegion : Style.stepGroup
            width: Math.max(0, parent.width - x * 2)
            spacing: Style.stepTight
            Label { x: Style.stepItem; width: parent.width - x * 2; text: Words.tr("Project files"); font.pixelSize: Style.title; font.weight: Font.DemiBold }
            Repeater {
                // By number, so that a row keeps the keyboard while its size grows.
                model: build.files.length
                delegate: ChoiceRow {
                    required property int index
                    readonly property var file: build.files[index] ?? null
                    objectName: "build-file-" + index
                    keyboard: true
                    title: file?.path ?? ""
                    detail: build.store?.phase === "writing" && title === build.store.writingTo ? Words.tr("Writing…") : Words.size(file?.bytes ?? 0)
                    chosen: title === build.current
                    onClicked: build.picked = build.picked === title ? "" : title
                }
            }
        }
    }
}
