// What Space shows: the item under the keys, without opening anything. A picture as itself, with how many pixels
// it has; a PDF's first page and how many pages; a video's frame a tenth of the way in and how long it runs; a
// song's title and length; text's first lines; a folder's first names; what an archive holds, without taking
// it out. Under it, the readings: kind, size to the byte, when it changed to the second, where it is, each said
// in full: in two columns where Peek is wide, in one where it is narrow, a long value wrapping onto more lines.
// The arrows walk on and it follows. Space or Escape closes it. Everything but a picture is read by takumi
// files peek.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"

Rectangle {
    id: peek
    property var store: null
    readonly property var d: store ? store.peekData : null
    readonly property string k: d ? d.kind : ""
    readonly property bool texty: k === "text" || k === "code"   // read as its first lines
    readonly property bool holds: k === "archive" && !!d && d.inside === "read"
    color: Theme.surface
    clip: true
    function clockOf(s) {
        s = Math.round(s);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = s % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : String(m)) + ":" + String(x).padStart(2, "0");
    }
    function bytes(n) { return Words.count(n); }

    property bool beside: true   // beside the folder in Files: a hairline between them; alone in a window, none
    Rectangle { visible: peek.beside; anchors { left: parent.left; top: parent.top; bottom: parent.bottom } width: Style.hairline; color: Theme.tint(Style.lineHair) }

    // Its name, and what it says of itself (or how to leave). Alone in a window (peek.qml) they are the window's bar.
    readonly property string said: d && d.title ? d.title + (d.artist ? " · " + d.artist : "") : Words.tr("Space closes · the arrows walk on")
    Column {
        id: title
        visible: peek.beside
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepBlock }
        spacing: Style.stepTight
        FileName {
            width: parent.width
            name: peek.d ? peek.d.path.replace(/^.*\//, "") : ""
            folder: peek.k === "folder"
            pixelSize: Style.subtitle
            weight: Font.DemiBold
        }
        Label {
            width: parent.width
            font.pixelSize: Style.caption
            dim: Style.textFaint
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: peek.said
        }
    }

    // What it truly is, when that is not what its name says (lib/files/what.py): said above it, with the name that fits.
    readonly property var truth: d && d.truth && (d.truth.wrong || d.truth.risky || d.truth.to) ? d.truth : null
    Column {
        id: truly
        visible: peek.truth !== null
        anchors { left: parent.left; right: parent.right; top: peek.beside ? title.bottom : parent.top; margins: Style.stepBlock }
        height: visible ? implicitHeight : 0
        spacing: Style.stepTight
        Label {
            width: parent.width
            font.pixelSize: Style.caption
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: peek.truth && peek.truth.risky ? Theme.dangerText : Theme.foreground
            text: !peek.truth ? "" : peek.truth.wrong ? Words.tr("Not {ext}. Its contents: {what}", { ext: peek.truth.says, what: Words.tr(peek.truth.name) })
                : peek.truth.risky ? Words.tr("A program with a name made to hide it") : Words.tr("Its contents: {what}", { what: Words.tr(peek.truth.name) })
        }
        TextAct {
            x: -inset
            strong: true
            visible: peek.beside && !!peek.truth && !!peek.truth.to && !peek.store.inTrash
            text: visible ? Words.tr("Rename to {name}", { name: peek.truth.to }) : ""
            width: Math.min(implicitWidth, parent.width + inset * 2)
            onClicked: peek.store.rename(peek.d.path.replace(/^.*\//, ""), peek.truth.to)
        }
    }

    // A photo held upright is kept lying down, with a note to turn it: its figures are said as it is seen.
    readonly property bool turned: !!(d && d.width) && picture.status === Image.Ready && d.width !== d.height && (d.width > d.height) !== (picture.implicitWidth > picture.implicitHeight)
    // --- The thing itself ---
    Item {
        id: stage
        anchors { left: parent.left; right: parent.right; top: truly.visible ? truly.bottom : peek.beside ? title.bottom : parent.top; bottom: details.top; margins: Style.stepBlock }
        clip: true
        Image {
            id: picture
            anchors.fill: parent
            visible: (peek.k === "picture" || !!(peek.d && peek.d.image)) && status === Image.Ready
            source: !peek.d ? "" : peek.k === "picture" ? peek.store.url(peek.d.path) : peek.d.image ? peek.store.url(peek.d.image) : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            // No larger than it is drawn: a 48 megapixel photo whole takes 600 MB. In steps, so a window being sized does not read it anew at every pixel.
            sourceSize: Qt.size(Math.ceil(stage.width * Screen.devicePixelRatio / 256) * 256, Math.ceil(stage.height * Screen.devicePixelRatio / 256) * 256)
            autoTransform: true
            smooth: true
            mipmap: true
        }
        Rectangle {
            x: picture.x + (picture.width - picture.paintedWidth) / 2
            y: picture.y + (picture.height - picture.paintedHeight) / 2
            width: picture.paintedWidth
            height: picture.paintedHeight
            visible: picture.visible
            color: "transparent"
            border.width: Style.hairline
            border.color: Theme.tint(Style.lineHair)
        }
        // Text: its first lines, as they are. Code keeps its lines, in mono, cut at the edge; prose (a note, a
        // README) is set in the UI face and wraps at words, splitting only a run longer than the line.
        Text {
            anchors.fill: parent
            visible: peek.texty && !!peek.d && peek.d.text !== undefined
            text: peek.d && peek.d.text ? peek.d.text : ""
            textFormat: Text.PlainText
            wrapMode: peek.k === "code" ? Text.NoWrap : Text.Wrap
            elide: Text.ElideRight
            clip: true
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            font.family: peek.k === "code" ? Style.monoFamily : Style.uiFamily
            font.features: peek.k === "code" ? { "liga": 0, "calt": 0 } : {}   // "->" stays two characters, as in the file
            lineHeight: peek.k === "code" ? 1 : 1.25
            font.pixelSize: Style.caption
            renderType: Text.NativeRendering
        }
        // A folder: what is in it first.
        Column {
            anchors.fill: parent
            visible: peek.k === "folder" && !!peek.d && Array.isArray(peek.d.names)
            spacing: Style.stepTight
            Repeater {
                model: peek.d && peek.d.names ? peek.d.names : []
                Label { required property string modelData; width: parent.width; text: modelData; dim: Style.textDim; elide: Text.ElideMiddle }
            }
        }
        // An archive: what it holds, as bsdtar lists it, each name with its size. Nothing is taken out.
        ListView {
            id: held
            Fades { view: held; ground: peek.color }
            anchors.fill: parent
            visible: peek.holds
            model: peek.holds ? peek.d.entries : []
            spacing: Style.stepTight
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: entry
                required property var modelData
                width: held.width
                height: entryName.implicitHeight
                Label {
                    id: entryName
                    anchors { left: parent.left; right: entrySize.left; rightMargin: Style.stepItem }
                    text: entry.modelData.name + (entry.modelData.folder ? "/" : "")
                    dim: entry.modelData.folder ? Style.textFaint : Style.textDim
                    elide: Text.ElideMiddle
                }
                Label {
                    id: entrySize
                    anchors { right: parent.right; verticalCenter: entryName.verticalCenter }
                    text: entry.modelData.folder ? "" : peek.store.size(entry.modelData.size)
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                }
            }
            footer: Label {
                width: held.width
                topPadding: Style.stepItem
                visible: peek.holds && peek.d.whole === false
                text: visible ? Words.n(peek.d.files + peek.d.folders - peek.d.entries.length, "and {n} more", "and {n} more") : ""
                font.pixelSize: Style.caption
                dim: Style.textFaint
            }
        }
        // Nothing to draw: the kind's mark, and why.
        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: Style.stepGroup
            visible: !picture.visible && !peek.texty && peek.k !== "folder" && !peek.holds || (peek.texty && peek.d && peek.d.text === undefined)
                     || (!!peek.d && peek.d.unreadable === true)
            Kind {
                anchors.horizontalCenter: parent.horizontalCenter
                // Under a false name it is drawn with the ending it should have.
                item: peek.d ? { name: peek.truth && peek.truth.wrong ? "x." + peek.truth.ext : peek.d.path.replace(/^.*\//, ""), kind: peek.k, mark: peek.d.mark, tint: peek.d.tint } : null
                side: Sizes.thumb
            }
            Centred {
                width: parent.width
                font.pixelSize: Style.caption
                dim: Style.textFaint
                text: !peek.d ? "" : peek.d.unreadable ? Words.tr("It cannot be read: it may have gone, or not be yours to read")
                    : peek.d.reading || picture.status === Image.Loading ? Words.tr("Reading…")
                    : picture.status === Image.Error ? Words.tr("Its contents are not a picture that can be drawn")
                    : peek.d.inside === "unreadable" ? Words.tr("Its contents cannot be read as an archive")
                    : peek.d.inside === "nobsdtar" ? Words.tr("What it holds cannot be read without bsdtar")
                    : peek.d.binary ? Words.tr("Not text that can be shown")
                    : peek.k === "pdf" ? Words.tr("No page can be drawn without pdftoppm")
                    : peek.k === "video" ? Words.tr("No frame can be drawn without ffmpeg") : ""
            }
        }
    }

    // --- The readings, each in full ---
    Scroller {
        id: details
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepBlock }
        height: Math.min(readings.implicitHeight, Math.max(0, (peek.height - (peek.beside ? title.y + title.height : 0) - truly.height) * 0.5))
        ground: peek.color
        foot: 0
        Connections { target: peek; function onDChanged() { details.toTop(); } }
        Grid {
            id: readings
            width: parent.width
            columns: peek.width >= Sizes.peekTwo ? 2 : 1
            columnSpacing: Style.stepRegion
            rowSpacing: Style.stepGroup
            readonly property int cell: columns === 2 ? (width - columnSpacing) / 2 : width
            component Reading: Column {
                property string head: ""
                property string value: ""
                property bool mono: true
                width: readings.cell
                visible: value !== ""
                spacing: Style.stepHair
                Head { text: parent.head }
                Label {
                    width: parent.width
                    text: parent.value
                    font.family: parent.mono ? Style.monoFamily : Style.uiFamily
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    elide: Text.ElideNone
                }
            }
            Reading { head: Words.tr("Kind"); mono: false; value: peek.d ? peek.store.kindWords(peek.k, peek.d.lang) : "" }
            Reading {
                head: Words.tr("Size")
                // A file that went, or cannot be read, has no size: the stage says why, and no reading is made up.
                value: !peek.d ? "" : peek.k === "folder" ? (peek.d.count !== undefined ? Words.n(peek.d.count, "{n} item", "{n} items") : "")
                     : !Number.isFinite(peek.d.size) ? ""
                     : peek.store.size(peek.d.size) + (peek.d.size >= 1024 ? " · " + Words.tr("{n} bytes", { n: peek.bytes(peek.d.size) }) : "")
            }
            Reading { head: Words.tr("Changed"); value: peek.d ? peek.store.exactly(peek.d.modified) : "" }
            Reading {
                head: peek.k === "pdf" ? Words.tr("Pages") : peek.k === "video" || peek.k === "audio" ? Words.tr("Runs for") : peek.texty ? Words.tr("Lines")
                    : peek.k === "archive" ? Words.tr("Holds") : Words.tr("Pixels")
                value: !peek.d ? "" : peek.holds ? Words.n(peek.d.files, "{n} file", "{n} files")
                                        + (peek.d.folders > 0 ? " · " + Words.n(peek.d.folders, "{n} folder", "{n} folders") : "")
                                        + (peek.d.bytes > 0 ? " · " + Words.tr("{size} once taken out", { size: peek.store.size(peek.d.bytes) }) : "")
                     : peek.k === "picture" && peek.d.width ? Words.tr("{w} × {h}", peek.turned ? { w: peek.d.height, h: peek.d.width } : { w: peek.d.width, h: peek.d.height })
                     : peek.k === "pdf" && peek.d.pages ? String(peek.d.pages)
                     : (peek.k === "video" || peek.k === "audio") && peek.d.seconds ? peek.clockOf(peek.d.seconds) + (peek.d.width ? " · " + peek.d.width + " × " + peek.d.height : "")
                     : peek.texty && peek.d.lines ? String(peek.d.lines) : peek.texty && peek.d.whole === false ? Words.tr("more than shown") : ""
            }
            Reading { head: Words.tr("Where"); value: peek.d ? peek.store.said(peek.d.path.replace(/\/[^\/]*$/, "") || "/") : "" }
        }
    }
}
