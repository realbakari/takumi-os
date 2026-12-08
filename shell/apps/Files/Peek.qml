// What Space shows: the item under the keys, without opening anything. A picture as itself, with how many pixels
// it has; a PDF's first page and how many pages; a video's frame a tenth of the way in and how long it runs; a
// song's title and length; text's first lines; a folder's first names. Under it, the readings: kind, size to
// the byte, when it changed to the second, where it is. The arrows walk on and it follows. Space or Escape
// closes it. Everything but a picture is read by takumi files peek.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: peek
    property var store: null
    readonly property var d: store ? store.peekData : null
    readonly property string k: d ? d.kind : ""
    readonly property bool texty: k === "text" || k === "code"   // read as its first lines
    color: Theme.surface
    function clockOf(s) {
        s = Math.round(s);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = s % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : String(m)) + ":" + String(x).padStart(2, "0");
    }
    function bytes(n) { return Number(n).toLocaleString(Qt.locale(), "f", 0); }

    Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom } width: Style.hairline; color: Theme.tint(Style.lineHair) }

    Column {
        id: title
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepBlock }
        spacing: Style.stepTight
        Label {
            width: parent.width
            text: peek.d ? peek.d.path.replace(/^.*\//, "") : ""
            font.pixelSize: Style.subtitle
            font.weight: Font.DemiBold
            elide: Text.ElideMiddle
        }
        Label {
            width: parent.width
            font.pixelSize: Style.caption
            dim: Style.textFaint
            text: peek.d && peek.d.title ? peek.d.title + (peek.d.artist ? " · " + peek.d.artist : "") : Words.tr("Space closes · the arrows walk on")
        }
    }

    // --- The thing itself ---
    Item {
        id: stage
        anchors { left: parent.left; right: parent.right; top: title.bottom; bottom: readings.top; margins: Style.stepBlock }
        clip: true
        Image {
            id: picture
            anchors.fill: parent
            visible: (peek.k === "picture" || !!(peek.d && peek.d.image)) && status === Image.Ready
            source: !peek.d ? "" : peek.k === "picture" ? peek.store.url(peek.d.path) : peek.d.image ? peek.store.url(peek.d.image) : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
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
        // Text: its first lines, as they are.
        Text {
            anchors.fill: parent
            visible: peek.texty && !!peek.d && peek.d.text !== undefined
            text: peek.d && peek.d.text ? peek.d.text : ""
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideRight
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            font.family: Style.monoFamily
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
        // Nothing to draw: the kind's mark, and why.
        Column {
            anchors.centerIn: parent
            spacing: Style.stepGroup
            visible: !picture.visible && !peek.texty && peek.k !== "folder" || (peek.texty && peek.d && peek.d.text === undefined)
            Kind {
                anchors.horizontalCenter: parent.horizontalCenter
                item: peek.d ? { name: peek.d.path.replace(/^.*\//, ""), kind: peek.k, mark: peek.d.mark, tint: peek.d.tint } : null
                side: Sizes.thumb
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: Style.caption
                dim: Style.textFaint
                text: !peek.d ? "" : peek.d.reading || picture.status === Image.Loading ? Words.tr("Reading…")
                    : picture.status === Image.Error ? Words.tr("Its contents are not a picture that can be drawn")
                    : peek.d.binary ? Words.tr("Not text that can be shown")
                    : peek.k === "pdf" ? Words.tr("No page can be drawn without pdftoppm")
                    : peek.k === "video" ? Words.tr("No frame can be drawn without ffmpeg") : ""
            }
        }
    }

    // --- The readings ---
    Grid {
        id: readings
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepBlock }
        columns: 2
        columnSpacing: Style.stepRegion
        rowSpacing: Style.stepGroup
        readonly property int half: (width - columnSpacing) / 2
        component Reading: Column {
            property string head: ""
            property string value: ""
            property bool mono: true
            width: readings.half
            visible: value !== ""
            spacing: Style.stepHair
            Head { text: parent.head }
            Label { width: parent.width; text: parent.value; font.family: parent.mono ? Style.monoFamily : Style.uiFamily; font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideMiddle }
        }
        Reading { head: Words.tr("Kind"); mono: false; value: peek.d ? peek.store.kindWords(peek.k, peek.d.lang) : "" }
        Reading {
            head: Words.tr("Size")
            value: !peek.d ? "" : peek.k === "folder" ? (peek.d.count !== undefined ? Words.n(peek.d.count, "{n} item", "{n} items") : "")
                 : peek.store.size(peek.d.size) + (peek.d.size >= 1024 ? " · " + Words.tr("{n} bytes", { n: peek.bytes(peek.d.size) }) : "")
        }
        Reading { head: Words.tr("Changed"); value: peek.d ? peek.store.exactly(peek.d.modified) : "" }
        Reading {
            head: peek.k === "pdf" ? Words.tr("Pages") : peek.k === "video" || peek.k === "audio" ? Words.tr("Runs for") : peek.texty ? Words.tr("Lines") : Words.tr("Pixels")
            value: !peek.d ? "" : peek.k === "picture" && picture.status === Image.Ready ? Words.tr("{w} × {h}", { w: picture.implicitWidth, h: picture.implicitHeight })
                 : peek.k === "pdf" && peek.d.pages ? String(peek.d.pages)
                 : (peek.k === "video" || peek.k === "audio") && peek.d.seconds ? peek.clockOf(peek.d.seconds) + (peek.d.width ? " · " + peek.d.width + " × " + peek.d.height : "")
                 : peek.texty && peek.d.lines ? String(peek.d.lines) : peek.texty && peek.d.whole === false ? Words.tr("more than shown") : ""
        }
        Reading { head: Words.tr("Where"); value: peek.d ? peek.store.said(peek.d.path.replace(/\/[^\/]*$/, "") || "/") : "" }
    }
}
